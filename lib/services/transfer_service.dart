import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';
import '../models/protocol.dart';
import '../models/transfer_item.dart';
import 'nearby_service.dart';
import 'transfer_engine.dart';

/// Orchestrates transfers over two planes:
///  * control: small HMAC-authenticated BYTES messages ([ProtocolMessage]);
///  * data: native AES-256-GCM record streams ([TransferEngine]).
///
/// A file only counts as delivered once the receiver has saved it and the
/// SHA-256 it computed while writing matches the sender's.
class TransferService {
  TransferService({
    required this._engine,
    required this._controlStream,
    required Future<void> Function(Uint8List) sendControl,
    required this._receiveDirectory,
    String? Function()? endpointId,
    this.responseTimeout = AppConstants.responseTimeout,
    this.helloTimeout = AppConstants.helloTimeout,
    this.stallTimeout = AppConstants.stallTimeout,
    this.verificationTimeout = AppConstants.verificationTimeout,
    this.progressInterval = const Duration(milliseconds: 200),
    this.retryWindow = const Duration(seconds: 60),
    this.retryDelay = _defaultRetryDelay,
  }) : _sendControlBytes = sendControl,
       _endpointId = endpointId ?? (() => null);

  static final TransferService instance = TransferService(
    engine: NativeTransferEngine.instance,
    controlStream: NearbyService.instance.payloadStream,
    sendControl: NearbyService.instance.sendPayload,
    receiveDirectory: defaultReceiveDirectory,
    endpointId: () => NearbyService.instance.connectedEndpointId,
  );

  final TransferEngine _engine;
  final Stream<Uint8List> _controlStream;
  final Future<void> Function(Uint8List) _sendControlBytes;
  final Future<Directory> Function() _receiveDirectory;
  final String? Function() _endpointId;
  final Duration responseTimeout;
  final Duration helloTimeout;
  final Duration stallTimeout;
  final Duration verificationTimeout;
  final Duration progressInterval;

  /// How long the receiver waits for the sender to retry a failed file.
  final Duration retryWindow;

  /// Pause before the sender's retry number [attempt] (1-based).
  final Duration Function(int attempt) retryDelay;

  /// Attempts per file before giving up (first try included).
  static const int maxAttempts = 4;

  static Duration _defaultRetryDelay(int attempt) => Duration(seconds: attempt);

  final _progress = StreamController<TransferProgress>.broadcast();
  Stream<TransferProgress> get progressStream => _progress.stream;

  /// This phone's Wi-Fi state, shared with the peer (null if unknown).
  bool? localWifiEnabled;

  /// Called on the sender when the receiver reports its Wi-Fi state.
  void Function(bool enabled)? onPeerWifi;

  _Job? _sendJob;
  _Job? _session;
  _Job? _fileJob;
  Completer<void>? _wake;

  bool get isBusy => _sendJob != null || _session != null;

  // ── Sender ────────────────────────────────────────────────────────────

  /// Sends [item], retrying transient failures (a dropped stream, a stall)
  /// while [stillConnected] holds. Each retry resumes from the receiver's
  /// checkpoint. On a final failure the receiver is told the session is over.
  Future<void> sendFileReliably({
    required TransferItem item,
    required Uint8List sessionKey,
    bool Function()? stillConnected,
    void Function(int attempt, TransferFailure failure)? onRetry,
  }) async {
    for (var attempt = 1; ; attempt++) {
      try {
        await sendFile(item: item, sessionKey: sessionKey);
        return;
      } on TransferFailure catch (failure) {
        final connected = stillConnected?.call() ?? true;
        if (!failure.retryable || attempt >= maxAttempts || !connected) {
          await _quietly(
            () => _sendControlRaw(sessionKey, MessageType.error, failure.toPayload(null)),
          );
          rethrow;
        }
        onRetry?.call(attempt, failure);
        await Future<void>.delayed(retryDelay(attempt));
      }
    }
  }

  /// Announces this device to the receiver; must precede any file.
  Future<void> sendHello(Uint8List key, HelloPayload hello) =>
      _sendControlRaw(key, MessageType.hello, hello.toJson());

  Future<void> sendBatch(Uint8List key, BatchPayload batch) =>
      _sendControlRaw(key, MessageType.batch, batch.toJson());

  /// Completes once the receiver confirmed the saved file's SHA-256.
  /// Throws [TransferCancelled] or [TransferFailure].
  Future<void> sendFile({
    required TransferItem item,
    required Uint8List sessionKey,
  }) async {
    if (isBusy) throw StateError('Another transfer is active');
    final id = item.transferId;
    final size = item.fileSize;
    final job = _Job(id, sessionKey)..bytes = 0;
    _sendJob = job;
    int? offset;
    String? digest;
    var verified = false;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    final subscriptions = <StreamSubscription<Object?>>[];

    void emit(TransferProgressStatus status, {String? error}) {
      _progress.add(
        TransferProgress(
          transferId: id,
          fileName: item.fileName,
          outgoing: true,
          bytesTransferred: job.bytes,
          totalBytes: size,
          speedBps: job.speed.bps,
          status: status == TransferProgressStatus.transferring && job.paused
              ? TransferProgressStatus.paused
              : status,
          errorMessage: error,
        ),
      );
    }

    try {
      final source = item.sourcePath;
      if (source == null || source.isEmpty) {
        throw const TransferFailure(FailureReason.sourceMissing);
      }
      subscriptions.add(
        _controlStream.listen((raw) {
          final message = _parse(raw, sessionKey);
          if (message == null || message.transferId != id) return;
          switch (message.type) {
            case MessageType.transferResume:
              offset ??= (message.payload['off'] as num?)?.toInt();
              final peerWifi = message.payload['w'];
              if (peerWifi is bool) onPeerWifi?.call(peerWifi);
            case MessageType.progress:
              job.touch();
            case MessageType.verified:
              verified = true;
            case MessageType.pause:
              job.remotePaused = true;
              unawaited(_quietly(() => _engine.pauseSend(id)));
              emit(TransferProgressStatus.paused);
            case MessageType.resume:
              job.remotePaused = false;
              job.touch();
              if (!job.localPaused) unawaited(_quietly(() => _engine.resumeSend(id)));
              emit(TransferProgressStatus.transferring);
            case MessageType.cancel:
              job.cancelled = true;
            case MessageType.error:
              job.remoteFailed = true;
              job.error ??= TransferFailure.fromPayload(message.payload);
            default:
              break;
          }
          _notify();
        }),
      );
      subscriptions.add(
        _engine.events.listen((event) {
          if (event.transferId != id) return;
          switch (event.type) {
            case EngineEventType.progress:
              job.bytes = event.bytes;
              job.touch();
              final now = DateTime.now();
              job.speed.add(event.bytes, now);
              if (now.difference(lastEmit) >= progressInterval) {
                lastEmit = now;
                emit(TransferProgressStatus.transferring);
              }
            case EngineEventType.sendDone:
              job.bytes = size;
              digest = event.sha256;
            case EngineEventType.sendError:
              job.error ??= event.cancelled
                  ? const TransferCancelled()
                  : _classify(event.message);
            default:
              break;
          }
          _notify();
        }),
      );

      emit(TransferProgressStatus.connecting);
      await _sendControl(
        job,
        MessageType.transferInit,
        TransferInitPayload(
          transferId: id,
          fileName: item.fileName,
          fileSize: size,
          mimeType: item.mimeType,
        ).toJson(),
      );
      await _waitFor(
        [job],
        () => offset != null,
        timeout: responseTimeout,
        reason: FailureReason.noResponse,
      );
      final start = offset!;
      if (start < 0 ||
          start > size ||
          (start % AppConstants.recordSize != 0 && start != size)) {
        throw const TransferFailure(FailureReason.invalidResume);
      }
      job.bytes = start;
      job.speed.reset(start);
      job.touch();
      await _engine.startSend(
        endpointId: _endpointId() ?? '',
        transferId: id,
        key: sessionKey,
        source: source,
        size: size,
        offset: start,
      );
      if (job.paused) await _engine.pauseSend(id);
      emit(TransferProgressStatus.transferring);
      await _waitFor(
        [job],
        () => digest != null,
        stall: stallTimeout,
        reason: FailureReason.stalled,
      );
      emit(TransferProgressStatus.verifying);
      await _sendControl(job, MessageType.complete, {'tid': id, 'fh': digest});
      await _waitFor(
        [job],
        () => verified,
        timeout: verificationTimeout,
        stall: stallTimeout,
        reason: FailureReason.notConfirmed,
      );
      emit(TransferProgressStatus.completed);
    } on TransferCancelled {
      emit(TransferProgressStatus.cancelled);
      await _quietly(() => _engine.cancelSend(id));
      rethrow;
    } catch (error) {
      final failure = _asFailure(error);
      emit(TransferProgressStatus.failed, error: failure.toString());
      await _quietly(() => _engine.cancelSend(id));
      if (!job.remoteFailed) {
        await _quietly(
          () => _sendControl(job, MessageType.error, failure.toPayload(id)),
        );
      }
      throw failure;
    } finally {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      if (identical(_sendJob, job)) _sendJob = null;
    }
  }

  // ── Receiver ──────────────────────────────────────────────────────────

  /// Receives files until the session is cancelled, the peer disconnects or a
  /// file fails. Throws [TransferCancelled] or [TransferFailure].
  Future<void> receiveSession({
    required Uint8List sessionKey,
    required void Function(HelloPayload hello) onHello,
    required Future<void> Function(TransferInitPayload init) onFileStart,
    required Future<void> Function(TransferInitPayload init, String path) onFileSaved,
    void Function(BatchPayload batch)? onBatch,
    void Function(TransferInitPayload init, TransferFailure failure)? onFileRetry,
  }) async {
    if (isBusy) throw StateError('Another transfer is active');
    final session = _Job('session', sessionKey);
    _session = session;
    HelloPayload? hello;
    final queue = <TransferInitPayload>[];
    final state = _ReceiveState();
    final subscriptions = <StreamSubscription<Object?>>[];

    subscriptions.add(
      _controlStream.listen((raw) {
        final message = _parse(raw, sessionKey);
        if (message == null) return;
        final file = _fileJob;
        final forFile = file != null && message.transferId == file.id;
        switch (message.type) {
          case MessageType.hello:
            final parsed = _tryParse(() => HelloPayload.fromJson(message.payload));
            if (parsed == null || parsed.protocolVersion != AppConstants.protocolVersion) {
              session.error ??= const TransferFailure(FailureReason.versionMismatch);
            } else {
              hello = parsed;
            }
          case MessageType.batch:
            final batch = _tryParse(() => BatchPayload.fromJson(message.payload));
            if (batch != null) onBatch?.call(batch);
          case MessageType.transferInit:
            final init = _tryParse(() => TransferInitPayload.fromJson(message.payload));
            if (hello == null) {
              session.error ??= const TransferFailure(FailureReason.unverified);
            } else if (init == null) {
              session.error ??= const TransferFailure(FailureReason.invalidMetadata);
            } else {
              queue.add(init);
            }
          case MessageType.complete:
            if (forFile) state.remoteDigest = message.payload['fh'] as String?;
          case MessageType.pause:
          case MessageType.resume:
            if (forFile) {
              file.remotePaused = message.type == MessageType.pause;
              file.touch();
              state.emit?.call(TransferProgressStatus.transferring);
            }
          case MessageType.cancel:
            session.cancelled = true;
            file?.cancelled = true;
          case MessageType.error:
            final failure = TransferFailure.fromPayload(message.payload);
            if (message.transferId == null) {
              // Session-level: the sender gave up.
              session.remoteFailed = true;
              session.error ??= failure;
            } else if (forFile) {
              // One attempt failed; the sender may retry the same file.
              file.remoteFailed = true;
              file.error ??= failure;
            }
          default:
            break;
        }
        _notify();
      }),
    );

    subscriptions.add(
      _engine.events.listen((event) {
        final file = _fileJob;
        if (file == null || event.transferId != file.id) return;
        switch (event.type) {
          case EngineEventType.progress:
            file.bytes = event.bytes;
            file.touch();
            final now = DateTime.now();
            file.speed.add(event.bytes, now);
            if (now.difference(state.lastEmit) >= progressInterval) {
              state.lastEmit = now;
              state.emit?.call(TransferProgressStatus.transferring);
            }
            if (now.difference(state.lastAck) >= AppConstants.progressAckInterval) {
              state.lastAck = now;
              unawaited(
                _quietly(
                  () => _sendControl(file, MessageType.progress, {
                    'tid': file.id,
                    'b': event.bytes,
                  }),
                ),
              );
            }
          case EngineEventType.recvDone:
            file.bytes = event.bytes;
            state.localDigest = event.sha256;
          case EngineEventType.recvError:
            state.savedBytes = event.checkpoint;
            if (event.cancelled) {
              file.error ??= const TransferCancelled();
            } else if (event.code == 'noSpace') {
              file.error ??= TransferFailure(
                FailureReason.noSpace,
                needed: event.needed,
                available: event.available,
              );
            } else {
              file.error ??= _classify(event.message);
            }
          default:
            break;
        }
        _notify();
      }),
    );

    try {
      await _waitFor(
        [session],
        () => hello != null,
        timeout: helloTimeout,
        reason: FailureReason.unverified,
      );
      onHello(hello!);
      TransferFailure? pending;
      while (true) {
        try {
          await _waitFor(
            [session],
            () => queue.isNotEmpty,
            // After a failed attempt, give the sender a window to retry.
            timeout: pending == null ? null : retryWindow,
            reason: pending?.reason ?? FailureReason.stalled,
          );
        } on TransferFailure {
          // A session error (e.g. the sender gave up) is more precise than ours.
          if (session.error != null || pending == null) rethrow;
          throw pending;
        }
        final init = queue.removeAt(0);
        await onFileStart(init);
        try {
          final path = await _receiveFile(init, session, state);
          pending = null;
          await onFileSaved(init, path);
        } on TransferFailure catch (failure) {
          if (!failure.retryable) rethrow;
          pending = failure;
          onFileRetry?.call(init, failure);
        }
      }
    } finally {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      if (identical(_session, session)) _session = null;
      _fileJob = null;
    }
  }

  Future<String> _receiveFile(
    TransferInitPayload init,
    _Job session,
    _ReceiveState state,
  ) async {
    final id = init.transferId;
    final job = _Job(id, session.key);
    String? partPath;
    void emit(TransferProgressStatus status, {String? error, String? destination}) {
      _progress.add(
        TransferProgress(
          transferId: id,
          fileName: init.fileName,
          outgoing: false,
          bytesTransferred: job.bytes,
          totalBytes: init.fileSize,
          speedBps: job.speed.bps,
          status: status == TransferProgressStatus.transferring && job.paused
              ? TransferProgressStatus.paused
              : status,
          errorMessage: error,
          destinationPath: destination ?? partPath,
        ),
      );
    }

    state
      ..localDigest = null
      ..remoteDigest = null
      ..savedBytes = null
      ..emit = ((status) => emit(status));
    _fileJob = job;
    try {
      if (!RegExp(r'^[a-zA-Z0-9-]{1,64}$').hasMatch(id) || init.fileSize < 0) {
        throw const TransferFailure(FailureReason.invalidMetadata);
      }
      final directory = await _receiveDirectory();
      final incoming = Directory(p.join(directory.path, AppConstants.incomingFolder));
      await incoming.create(recursive: true);
      final part = File(p.join(incoming.path, '$id.part'));
      partPath = part.path;
      final meta = File('${part.path}.json');
      final checkpoint = File('${part.path}.ckpt');
      final offset = await _resumeOffset(init, part, meta, checkpoint);
      if (offset == 0) await _deleteQuietly(checkpoint);
      await meta.writeAsString(
        jsonEncode({
          'v': AppConstants.protocolVersion,
          'tid': id,
          'name': init.fileName,
          'size': init.fileSize,
        }),
        flush: true,
      );
      job
        ..bytes = offset
        ..touch();
      job.speed.reset(offset);
      emit(TransferProgressStatus.connecting);
      try {
        await _engine.armReceive(
          transferId: id,
          key: session.key,
          partPath: part.path,
          offset: offset,
          size: init.fileSize,
        );
      } on PlatformException catch (error) {
        if (error.code != 'NO_SPACE') rethrow;
        final details = error.details is Map ? error.details as Map : const {};
        throw TransferFailure(
          FailureReason.noSpace,
          needed: (details['needed'] as num?)?.toInt(),
          available: (details['available'] as num?)?.toInt(),
        );
      }
      await _sendControl(job, MessageType.transferResume, {
        'tid': id,
        'off': offset,
        'w': ?localWifiEnabled,
      });
      emit(TransferProgressStatus.transferring);
      await _waitFor(
        [session, job],
        () => state.localDigest != null && state.remoteDigest != null,
        stall: stallTimeout,
        reason: FailureReason.stalled,
      );
      emit(TransferProgressStatus.verifying);
      if (state.localDigest != state.remoteDigest) {
        await _deleteQuietly(part);
        await _deleteQuietly(meta);
        await _deleteQuietly(checkpoint);
        throw const TransferFailure(FailureReason.integrity);
      }
      final destination = await _uniquePath(directory, sanitizeFileName(init.fileName));
      await part.rename(destination);
      await _deleteQuietly(meta);
      await _deleteQuietly(checkpoint);
      await _sendControl(job, MessageType.verified, {'tid': id});
      emit(TransferProgressStatus.completed, destination: destination);
      return destination;
    } on TransferCancelled {
      emit(TransferProgressStatus.cancelled);
      await _quietly(() => _engine.cancelReceive(id));
      rethrow;
    } catch (error) {
      final failure = _asFailure(error, savedBytes: state.savedBytes);
      if (state.savedBytes != null) job.bytes = state.savedBytes!;
      emit(TransferProgressStatus.failed, error: failure.toString());
      await _quietly(() => _engine.cancelReceive(id));
      if (!job.remoteFailed && !session.remoteFailed) {
        await _quietly(
          () => _sendControl(job, MessageType.error, failure.toPayload(id)),
        );
      }
      throw failure;
    } finally {
      if (identical(_fileJob, job)) _fileJob = null;
      state.emit = null;
    }
  }

  Future<int> _resumeOffset(
    TransferInitPayload init,
    File part,
    File meta,
    File checkpoint,
  ) async {
    try {
      if (!await part.exists() || !await meta.exists() || !await checkpoint.exists()) {
        return 0;
      }
      final saved = jsonDecode(await meta.readAsString()) as Map<String, dynamic>;
      if (saved['v'] != AppConstants.protocolVersion ||
          saved['size'] != init.fileSize ||
          saved['name'] != init.fileName) {
        return 0;
      }
      final offset = int.parse((await checkpoint.readAsString()).trim());
      final aligned =
          offset % AppConstants.recordSize == 0 || offset == init.fileSize;
      if (offset < 0 || offset > init.fileSize || !aligned) return 0;
      if (await part.length() < offset) return 0;
      return offset;
    } catch (_) {
      return 0;
    }
  }

  // ── Controls ──────────────────────────────────────────────────────────

  void pause() {
    final job = _sendJob ?? _fileJob;
    if (job == null || job.localPaused) return;
    job.localPaused = true;
    if (identical(job, _sendJob)) unawaited(_quietly(() => _engine.pauseSend(job.id)));
    unawaited(_quietly(() => _sendControl(job, MessageType.pause, {'tid': job.id})));
    _notify();
  }

  void resume() {
    final job = _sendJob ?? _fileJob;
    if (job == null || !job.localPaused) return;
    job
      ..localPaused = false
      ..touch();
    if (identical(job, _sendJob) && !job.remotePaused) {
      unawaited(_quietly(() => _engine.resumeSend(job.id)));
    }
    unawaited(_quietly(() => _sendControl(job, MessageType.resume, {'tid': job.id})));
    _notify();
  }

  /// Stops whatever is running. With [notifyPeer] the other device is told.
  void cancel({bool notifyPeer = true}) {
    final send = _sendJob;
    final file = _fileJob;
    final session = _session;
    final active = send ?? file ?? session;
    for (final job in [send, file, session]) {
      job?.cancelled = true;
    }
    if (send != null) unawaited(_quietly(() => _engine.cancelSend(send.id)));
    if (file != null) unawaited(_quietly(() => _engine.cancelReceive(file.id)));
    if (notifyPeer && active != null) {
      final tid = (send ?? file)?.id;
      unawaited(
        _quietly(() => _sendControl(active, MessageType.cancel, {'tid': ?tid})),
      );
    }
    _notify();
  }

  // ── Helpers ───────────────────────────────────────────────────────────

  void _notify() {
    final wake = _wake;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  /// Waits until [ready], failing fast on cancel/error. [timeout] bounds the
  /// total wait and [stall] the time without activity; paused time counts
  /// toward neither.
  Future<void> _waitFor(
    List<_Job> jobs,
    bool Function() ready, {
    Duration? timeout,
    Duration? stall,
    FailureReason reason = FailureReason.stalled,
  }) async {
    var deadline = timeout == null ? null : DateTime.now().add(timeout);
    while (true) {
      for (final job in jobs) {
        job.check();
      }
      if (ready()) return;
      final now = DateTime.now();
      final paused = jobs.any((job) => job.paused);
      if (paused) {
        if (timeout != null) deadline = now.add(timeout);
        for (final job in jobs) {
          job.touch();
        }
      } else {
        if (deadline != null && now.isAfter(deadline)) throw TransferFailure(reason);
        if (stall != null && jobs.any((job) => now.difference(job.lastActivity) > stall)) {
          throw TransferFailure(reason);
        }
      }
      final wake = _wake = Completer<void>();
      await wake.future.timeout(const Duration(milliseconds: 250), onTimeout: () {});
    }
  }

  ProtocolMessage? _parse(Uint8List raw, Uint8List key) {
    try {
      return ProtocolMessage.fromAuthenticatedBytes(raw, key);
    } on FormatException {
      return null; // not ours, or not authentic: ignore
    } catch (_) {
      return null;
    }
  }

  T? _tryParse<T>(T Function() parse) {
    try {
      return parse();
    } catch (_) {
      return null;
    }
  }

  Future<void> _sendControl(_Job job, MessageType type, Map<String, dynamic> payload) =>
      _sendControlRaw(job.key, type, payload);

  Future<void> _sendControlRaw(
    Uint8List key,
    MessageType type,
    Map<String, dynamic> payload,
  ) async {
    final bytes = ProtocolMessage(type: type, payload: payload).authenticatedBytes(key);
    if (bytes.length > AppConstants.maxControlPayload) {
      throw const TransferFailure(FailureReason.metadataTooLarge);
    }
    await _sendControlBytes(bytes);
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Best effort: the connection may already be gone.
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<String> _uniquePath(Directory directory, String name) async {
    var candidate = p.join(directory.path, name);
    var suffix = 1;
    final base = p.basenameWithoutExtension(name);
    final extension = p.extension(name);
    while (await File(candidate).exists() || await Directory(candidate).exists()) {
      candidate = p.join(directory.path, '$base (${suffix++})$extension');
    }
    return candidate;
  }

  TransferFailure _asFailure(Object error, {int? savedBytes}) {
    final failure = switch (error) {
      TransferFailure() => error,
      PlatformException() => _classify(error.message),
      FileSystemException() => TransferFailure(
        FailureReason.writeFailed,
        detail: error.osError?.message ?? error.message,
      ),
      _ => _classify(error.toString()),
    };
    return failure.withSaved(savedBytes);
  }

  /// Maps a native or platform error message onto a [FailureReason].
  static TransferFailure _classify(String? message) {
    final text = (message ?? '').trim();
    final lower = text.toLowerCase();
    final reason = switch (lower) {
      _ when lower.contains('connection lost') ||
              lower.contains('closed before') ||
              lower.contains('broken pipe') ||
              lower.contains('epipe') ||
              lower.contains('not connected') =>
        FailureReason.connectionLost,
      _ when lower.contains('integrity') || lower.contains('tampered') =>
        FailureReason.corrupted,
      _ when lower.contains('changed') => FailureReason.fileChanged,
      _ when lower.contains('no longer available') || lower.contains('filenotfound') =>
        FailureReason.sourceMissing,
      _ => FailureReason.unknown,
    };
    return TransferFailure(reason, detail: text.isEmpty ? null : text);
  }

  static String sanitizeFileName(String name) {
    var safe = name
        .replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1f]'), '_')
        .replaceAll('..', '_')
        .trim();
    while (safe.startsWith('.')) {
      safe = safe.substring(1);
    }
    if (safe.isEmpty) safe = 'received_file';
    if (safe.length > 160) {
      final extension = p.extension(safe);
      final keep = extension.length < 20 ? extension : '';
      safe = '${safe.substring(0, 160 - keep.length)}$keep';
    }
    return safe;
  }

  static Future<Directory> defaultReceiveDirectory() async {
    if (Platform.isAndroid) {
      try {
        final directory = Directory(
          '/storage/emulated/0/Download/${AppConstants.receivedFolder}',
        );
        await directory.create(recursive: true);
        final probe = File(p.join(directory.path, '.write_probe'));
        await probe.writeAsString('ok');
        await probe.delete();
        return directory;
      } catch (_) {
        // Scoped storage without access: fall back to app storage below.
      }
      final external = await getExternalStorageDirectory();
      if (external != null) {
        return Directory(p.join(external.path, AppConstants.receivedFolder));
      }
    }
    final documents = await getApplicationDocumentsDirectory();
    return Directory(p.join(documents.path, AppConstants.receivedFolder));
  }
}

class _Job {
  _Job(this.id, this.key);

  final String id;
  final Uint8List key;
  bool cancelled = false;
  bool localPaused = false;
  bool remotePaused = false;
  bool remoteFailed = false;
  Object? error;
  int bytes = 0;
  DateTime lastActivity = DateTime.now();
  final speed = _SpeedMeter();

  bool get paused => localPaused || remotePaused;

  void touch() => lastActivity = DateTime.now();

  void check() {
    if (cancelled) throw const TransferCancelled();
    final failure = error;
    if (failure is TransferCancelled) throw failure;
    if (failure is TransferFailure) throw failure;
    if (failure != null) throw TransferFailure(FailureReason.unknown, detail: '$failure');
  }
}

class _ReceiveState {
  String? localDigest;
  String? remoteDigest;
  int? savedBytes;
  DateTime lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime lastAck = DateTime.fromMillisecondsSinceEpoch(0);
  void Function(TransferProgressStatus status)? emit;
}

/// Exponentially smoothed throughput.
class _SpeedMeter {
  int _bytes = 0;
  DateTime? _at;
  double bps = 0;

  void reset(int bytes) {
    _bytes = bytes;
    _at = null;
    bps = 0;
  }

  void add(int bytes, DateTime now) {
    final at = _at;
    if (at == null) {
      _at = now;
      _bytes = bytes;
      return;
    }
    final elapsed = now.difference(at).inMilliseconds;
    if (elapsed < 400) return;
    final instant = max(0, bytes - _bytes) * 1000 / elapsed;
    bps = bps == 0 ? instant : bps * 0.65 + instant * 0.35;
    _at = now;
    _bytes = bytes;
  }
}

class TransferCancelled implements Exception {
  const TransferCancelled();

  @override
  String toString() => 'Transfer cancelled';
}

/// Why a transfer failed. The UI turns this into text in the user's language,
/// and it is what peers exchange, so each side reads the error in its own.
enum FailureReason {
  noResponse,
  invalidResume,
  stalled,
  notConfirmed,
  versionMismatch,
  unverified,
  invalidMetadata,
  peerStopped,
  noSpace,
  integrity,
  connectionLost,
  corrupted,
  fileChanged,
  sourceMissing,
  writeFailed,
  metadataTooLarge,
  unknown,
}

class TransferFailure implements Exception {
  const TransferFailure(
    this.reason, {
    this.detail,
    this.savedBytes,
    this.needed,
    this.available,
    this.remote = false,
  });

  final FailureReason reason;

  /// Technical detail (English, for logs and unknown errors).
  final String? detail;

  /// Bytes kept on the receiver for resuming, when known.
  final int? savedBytes;

  /// For [FailureReason.noSpace]: bytes required and free.
  final int? needed;
  final int? available;

  /// Reported by the other device rather than detected here.
  final bool remote;

  /// Transient: resending the same file (resuming) can succeed.
  bool get retryable => switch (reason) {
    FailureReason.connectionLost ||
    FailureReason.stalled ||
    FailureReason.corrupted ||
    FailureReason.notConfirmed ||
    FailureReason.noResponse ||
    FailureReason.peerStopped ||
    FailureReason.unknown => true,
    _ => false,
  };

  TransferFailure withSaved(int? bytes) => bytes == null
      ? this
      : TransferFailure(
          reason,
          detail: detail,
          savedBytes: bytes,
          needed: needed,
          available: available,
          remote: remote,
        );

  /// Error payload for the peer.
  /// Error payload for the peer; without [tid] it ends the whole session.
  Map<String, dynamic> toPayload(String? tid) => {
    'tid': ?tid,
    'r': reason.name,
    'm': ?detail,
    'n': ?needed,
    'a': ?available,
  };

  factory TransferFailure.fromPayload(Map<String, dynamic> payload) {
    final name = payload['r'];
    final reason = FailureReason.values.where((r) => r.name == name).firstOrNull;
    return TransferFailure(
      reason == null || reason == FailureReason.unknown ? FailureReason.peerStopped : reason,
      detail: payload['m'] as String?,
      needed: (payload['n'] as num?)?.toInt(),
      available: (payload['a'] as num?)?.toInt(),
      remote: true,
    );
  }

  @override
  String toString() => detail == null ? reason.name : '${reason.name}: $detail';
}

enum TransferProgressStatus {
  connecting,
  transferring,
  paused,
  verifying,
  completed,
  failed,
  cancelled,
}

class TransferProgress {
  final String transferId;
  final String fileName;
  final bool outgoing;
  final int bytesTransferred;
  final int totalBytes;
  final double speedBps;
  final TransferProgressStatus status;
  final String? errorMessage;
  final String? destinationPath;

  const TransferProgress({
    required this.transferId,
    required this.fileName,
    required this.outgoing,
    required this.bytesTransferred,
    required this.totalBytes,
    required this.speedBps,
    required this.status,
    this.errorMessage,
    this.destinationPath,
  });

  double get progressFraction => totalBytes > 0
      ? (bytesTransferred / totalBytes).clamp(0.0, 1.0)
      : (status == TransferProgressStatus.completed ? 1.0 : 0.0);

  /// Seconds left, or null while the speed is unknown.
  double? get eta => speedBps < 1024 || status == TransferProgressStatus.paused
      ? null
      : max(0, totalBytes - bytesTransferred) / speedBps;
}
