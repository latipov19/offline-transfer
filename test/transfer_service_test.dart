import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_transfer/core/constants/app_constants.dart';
import 'package:offline_transfer/models/protocol.dart';
import 'package:offline_transfer/models/transfer_item.dart';
import 'package:offline_transfer/services/encryption_service.dart';
import 'package:offline_transfer/services/transfer_engine.dart';
import 'package:offline_transfer/services/transfer_service.dart';
import 'package:path/path.dart' as p;

const _record = AppConstants.recordSize;

class ArmedJob {
  ArmedJob(this.transferId, this.partPath, this.offset, this.size);
  final String transferId;
  final String partPath;
  final int offset;
  final int size;
}

/// Mirrors the native engine contract: records land at the right offsets in
/// the receiver's part file, a dropped link leaves a durable checkpoint, and
/// each side reports the SHA-256 of what it read or wrote.
class FakeEngine implements TransferEngine {
  FakeEngine(this.link);

  final FakeLink link;
  final _events = StreamController<EngineEvent>.broadcast();
  final paused = <String>{};
  final cancelled = <String>{};

  void emit(EngineEvent event) => scheduleMicrotask(() {
    if (!_events.isClosed) _events.add(event);
  });

  @override
  Stream<EngineEvent> get events => _events.stream;

  @override
  Future<void> accept(String endpointId) async {}

  @override
  Future<void> sendBytes(String endpointId, Uint8List data) async {}

  @override
  Future<void> startSend({
    required String endpointId,
    required String transferId,
    required Uint8List key,
    required String source,
    required int size,
    required int offset,
  }) async {
    cancelled.remove(transferId);
    link.offsets.add(offset);
    link.pumps.add(link.pump(transferId, source, size, offset));
  }

  @override
  Future<void> pauseSend(String transferId) async => paused.add(transferId);

  @override
  Future<void> resumeSend(String transferId) async => paused.remove(transferId);

  @override
  Future<void> cancelSend(String transferId) async => cancelled.add(transferId);

  @override
  Future<void> armReceive({
    required String transferId,
    required Uint8List key,
    required String partPath,
    required int offset,
    required int size,
  }) async {
    cancelled.remove(transferId);
    if (link.noSpace) {
      // Like the native engine: refused synchronously, before any data moves.
      throw PlatformException(
        code: 'NO_SPACE',
        details: {'needed': size - offset, 'available': 1024},
      );
    }
    final file = File(partPath);
    if (!file.existsSync()) file.createSync(recursive: true);
    final raf = file.openSync(mode: FileMode.append)..truncateSync(offset);
    raf.closeSync();
    link.armed = ArmedJob(transferId, partPath, offset, size);
  }

  @override
  Future<void> cancelReceive(String transferId) async => cancelled.add(transferId);

  @override
  Future<void> reset() async {}

  Future<void> close() => _events.close();
}

class FakeLink {
  FakeLink(this.root) {
    sender = TransferService(
      engine: senderEngine,
      controlStream: toSender.stream,
      sendControl: (bytes) async => _deliver(toReceiver, bytes),
      receiveDirectory: () async => receiveDir,
      endpointId: () => 'receiver',
      responseTimeout: const Duration(seconds: 2),
      helloTimeout: const Duration(seconds: 1),
      stallTimeout: const Duration(seconds: 1),
      verificationTimeout: const Duration(seconds: 1),
      progressInterval: Duration.zero,
      retryWindow: const Duration(seconds: 2),
      retryDelay: (_) => Duration.zero,
    );
    receiver = TransferService(
      engine: receiverEngine,
      controlStream: toReceiver.stream,
      sendControl: (bytes) async {
        final type = MessageType.values[bytes[0]];
        if (dropVerified && type == MessageType.verified) return;
        _deliver(toSender, bytes);
      },
      receiveDirectory: () async => receiveDir,
      responseTimeout: const Duration(seconds: 2),
      helloTimeout: const Duration(seconds: 1),
      stallTimeout: const Duration(seconds: 1),
      verificationTimeout: const Duration(seconds: 1),
      progressInterval: Duration.zero,
      retryWindow: const Duration(seconds: 2),
      retryDelay: (_) => Duration.zero,
    );
    sender.progressStream.listen(sentProgress.add);
    receiver.progressStream.listen(receivedProgress.add);
  }

  final Directory root;
  Directory get receiveDir => Directory(p.join(root.path, 'received'));
  final key = EncryptionService.instance.generateKey();
  final toSender = StreamController<Uint8List>.broadcast();
  final toReceiver = StreamController<Uint8List>.broadcast();
  late final senderEngine = FakeEngine(this);
  late final receiverEngine = FakeEngine(this);
  late final TransferService sender;
  late final TransferService receiver;
  final sentProgress = <TransferProgress>[];
  final receivedProgress = <TransferProgress>[];
  final offsets = <int>[];
  final pumps = <Future<void>>[];
  final saved = <String>[];
  final batches = <BatchPayload>[];
  final retries = <FailureReason>[];
  ArmedJob? armed;
  int? failAfterBytes;
  bool corrupt = false;
  bool stall = false;
  bool noSpace = false;
  bool dropVerified = false;
  void Function(int position)? onRecord;
  Future<void>? session;
  Object? sessionError;

  void _deliver(StreamController<Uint8List> to, Uint8List bytes) =>
      scheduleMicrotask(() {
        if (!to.isClosed) to.add(bytes);
      });

  Future<void> pump(String tid, String source, int size, int offset) async {
    final target = armed;
    if (target == null || target.transferId != tid || target.offset != offset) {
      senderEngine.emit(
        EngineEvent(
          type: EngineEventType.sendError,
          transferId: tid,
          message: 'Receiver not ready',
        ),
      );
      return;
    }
    if (stall) return;
    final input = await File(source).open();
    final output = await File(target.partPath).open(mode: FileMode.append);
    try {
      await input.setPosition(offset);
      var position = offset;
      while (position < size) {
        final stopped = senderEngine.cancelled.contains(tid) ||
            receiverEngine.cancelled.contains(tid);
        if (stopped) {
          final local = senderEngine.cancelled.contains(tid);
          senderEngine.emit(
            EngineEvent(
              type: EngineEventType.sendError,
              transferId: tid,
              message: 'Cancelled',
              cancelled: local,
            ),
          );
          receiverEngine.emit(
            EngineEvent(
              type: EngineEventType.recvError,
              transferId: tid,
              message: 'Connection lost',
              cancelled: receiverEngine.cancelled.contains(tid),
              checkpoint: position,
            ),
          );
          return;
        }
        if (senderEngine.paused.contains(tid)) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          continue;
        }
        final length = min(_record, size - position);
        final limit = failAfterBytes;
        if (limit != null && position + length > limit) {
          await output.flush();
          await File('${target.partPath}.ckpt').writeAsString('$position');
          senderEngine.emit(
            EngineEvent(
              type: EngineEventType.sendError,
              transferId: tid,
              message: 'Connection lost',
            ),
          );
          receiverEngine.emit(
            EngineEvent(
              type: EngineEventType.recvError,
              transferId: tid,
              message: 'Connection closed before the file was complete',
              checkpoint: position,
            ),
          );
          return;
        }
        final data = await input.read(length);
        if (corrupt && position == offset && data.isNotEmpty) data[0] ^= 1;
        await output.writeFrom(data);
        position += length;
        for (final engine in [senderEngine, receiverEngine]) {
          engine.emit(
            EngineEvent(type: EngineEventType.progress, transferId: tid, bytes: position),
          );
        }
        onRecord?.call(position);
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      await output.flush();
    } finally {
      await input.close();
      await output.close();
    }
    final sent = sha256.convert(await File(source).readAsBytes()).toString();
    final written = sha256.convert(await File(target.partPath).readAsBytes()).toString();
    senderEngine.emit(
      EngineEvent(type: EngineEventType.sendDone, transferId: tid, sha256: sent, bytes: size),
    );
    receiverEngine.emit(
      EngineEvent(type: EngineEventType.recvDone, transferId: tid, sha256: written, bytes: size),
    );
  }

  /// Starts a receiving session the way TransferScreen does.
  void listen() {
    session = receiver
        .receiveSession(
          sessionKey: key,
          onHello: (_) {},
          onBatch: batches.add,
          onFileStart: (_) async {},
          onFileSaved: (_, path) async => saved.add(path),
          onFileRetry: (_, failure) => retries.add(failure.reason),
        )
        .catchError((Object error) {
          sessionError = error;
        });
  }

  Future<void> hello({int version = AppConstants.protocolVersion}) => sender.sendHello(
    key,
    HelloPayload(protocolVersion: version, deviceId: 'phone-a', deviceName: 'Phone A'),
  );

  Future<void> close() async {
    receiver.cancel(notifyPeer: false);
    sender.cancel(notifyPeer: false);
    await session?.timeout(const Duration(seconds: 3), onTimeout: () {});
    // Let in-flight pumps notice the cancel and close their files.
    await Future.wait(pumps).timeout(const Duration(seconds: 3), onTimeout: () => []);
    await senderEngine.close();
    await receiverEngine.close();
    await toSender.close();
    await toReceiver.close();
  }
}

void main() {
  late Directory temporary;
  late FakeLink link;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('offline_transfer_test_');
    link = FakeLink(temporary);
  });

  tearDown(() async {
    await link.close();
    await temporary.delete(recursive: true);
  });

  Future<TransferItem> source(String id, int size, {String name = 'sample.bin'}) async {
    final file = File(p.join(temporary.path, 'source-$id'));
    await file.writeAsBytes(Uint8List.fromList(List.generate(size, (i) => (i * 13 + 7) % 256)));
    return TransferItem(
      transferId: id,
      fileName: name,
      fileSize: size,
      sourcePath: file.path,
      totalChunks: AppConstants.recordCount(size),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isSender: true,
    );
  }

  Future<List<int>> bytesOf(String path) => File(path).readAsBytes();

  test('delivers a multi-record file byte for byte and verifies it', () async {
    link.listen();
    await link.hello();
    final item = await source('large-file', 3 * _record + 17, name: 'movie.mp4');
    await link.sender.sendFile(item: item, sessionKey: link.key);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(link.sentProgress.last.status, TransferProgressStatus.completed);
    expect(link.saved, hasLength(1));
    expect(p.basename(link.saved.single), 'movie.mp4');
    expect(await bytesOf(link.saved.single), await bytesOf(item.sourcePath!));
    expect(link.offsets, [0]);
    // The partial file and its resume metadata are cleaned up.
    final incoming = Directory(p.join(link.receiveDir.path, AppConstants.incomingFolder));
    expect(incoming.listSync(), isEmpty);
  });

  test('sends a batch: empty files, duplicate names and the batch summary', () async {
    link.listen();
    await link.hello();
    await link.sender.sendBatch(link.key, const BatchPayload(fileCount: 3, totalBytes: 2003));
    for (var i = 0; i < 3; i++) {
      final item = await source('file-$i', i == 0 ? 0 : 1000 + i, name: 'same.bin');
      await link.sender.sendFile(item: item, sessionKey: link.key);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(link.batches.single.fileCount, 3);
    expect(link.saved.map(p.basename), ['same.bin', 'same (1).bin', 'same (2).bin']);
    expect(await File(link.saved.first).length(), 0);
  });

  test('each phone learns whether Wi-Fi is off on the other one', () async {
    HelloPayload? hello;
    link.receiver.localWifiEnabled = false;
    final reported = <bool>[];
    link.sender.onPeerWifi = reported.add;
    link.session = link.receiver
        .receiveSession(
          sessionKey: link.key,
          onHello: (h) => hello = h,
          onFileStart: (_) async {},
          onFileSaved: (_, path) async => link.saved.add(path),
        )
        .catchError((Object error) => link.sessionError = error);
    await link.sender.sendHello(
      link.key,
      const HelloPayload(
        protocolVersion: AppConstants.protocolVersion,
        deviceId: 'phone-a',
        deviceName: 'Phone A',
        wifiEnabled: true,
      ),
    );
    final item = await source('wifi', 1000);
    await link.sender.sendFile(item: item, sessionKey: link.key);
    expect(hello?.wifiEnabled, isTrue);
    expect(reported, [false]);
  });

  test('a dropped stream keeps the session and resumes from the checkpoint', () async {
    link.listen();
    await link.hello();
    final item = await source('resume-me', 3 * _record + 7);
    link.failAfterBytes = 2 * _record + 100;
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(
        isA<TransferFailure>().having((f) => f.retryable, 'retryable', isTrue),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    // The receiver keeps its session open, waiting for the retry.
    expect(link.sessionError, isNull);
    expect(link.retries, [FailureReason.connectionLost]);

    link.failAfterBytes = null;
    await link.sender.sendFile(item: item, sessionKey: link.key);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(link.offsets, [0, 2 * _record]);
    expect(await bytesOf(link.saved.single), await bytesOf(item.sourcePath!));
    expect(link.sessionError, isNull);
  });

  test('sendFileReliably resumes automatically after a drop', () async {
    link.listen();
    await link.hello();
    final item = await source('auto-resume', 5 * _record + 3);
    link.failAfterBytes = 3 * _record + 10;
    final attempts = <int>[];
    await link.sender.sendFileReliably(
      item: item,
      sessionKey: link.key,
      onRetry: (attempt, failure) {
        attempts.add(attempt);
        link.failAfterBytes = null; // the link recovers
      },
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(attempts, [1]);
    expect(link.offsets, [0, 3 * _record]);
    expect(await bytesOf(link.saved.single), await bytesOf(item.sourcePath!));
  });

  test('after the last attempt the receiver is told why the session ended', () async {
    link.listen();
    await link.hello();
    final item = await source('hopeless', 3 * _record);
    link.failAfterBytes = _record + 1;
    var retries = 0;
    await expectLater(
      link.sender.sendFileReliably(
        item: item,
        sessionKey: link.key,
        onRetry: (_, _) => retries++,
      ),
      throwsA(isA<TransferFailure>()),
    );
    await link.session;
    expect(retries, TransferService.maxAttempts - 1);
    expect(
      link.sessionError,
      isA<TransferFailure>()
          .having((f) => f.reason, 'reason', FailureReason.connectionLost)
          .having((f) => f.remote, 'remote', isTrue),
    );
    // Every retry resumed from the first record boundary it had saved.
    expect(link.offsets, [0, _record, _record, _record]);
  });

  test('permanent failures are not retried', () async {
    link.listen();
    await link.hello();
    link.noSpace = true;
    final item = await source('no-room', 2 * _record);
    var retries = 0;
    await expectLater(
      link.sender.sendFileReliably(
        item: item,
        sessionKey: link.key,
        onRetry: (_, _) => retries++,
      ),
      throwsA(isA<TransferFailure>()),
    );
    expect(retries, 0);
  });

  test('a digest mismatch discards the file and fails both sides', () async {
    link.listen();
    await link.hello();
    final item = await source('corrupt', 2 * _record);
    link.corrupt = true;
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(isA<TransferFailure>()),
    );
    await link.session;
    expect(link.saved, isEmpty);
    expect(link.receiveDir.listSync().whereType<File>(), isEmpty);
    expect(
      link.sentProgress.any((p) => p.status == TransferProgressStatus.completed),
      isFalse,
    );
  });

  test('never reports success without the receiver confirming', () async {
    link.listen();
    await link.hello();
    link.dropVerified = true;
    final item = await source('unconfirmed', 1000);
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(isA<TransferFailure>()),
    );
    expect(
      link.sentProgress.any((p) => p.status == TransferProgressStatus.completed),
      isFalse,
    );
  });

  test('a stalled stream fails instead of hanging', () async {
    link.listen();
    await link.hello();
    link.stall = true;
    final item = await source('stalled', 2 * _record);
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key).timeout(const Duration(seconds: 5)),
      throwsA(
        isA<TransferFailure>().having((f) => f.reason, 'reason', FailureReason.stalled),
      ),
    );
  });

  test('pausing on the receiver holds the sender until resumed', () async {
    link.listen();
    await link.hello();
    final item = await source('pause', 8 * _record);
    Future<void>? check;
    link.onRecord = (position) {
      if (position != 2 * _record) return;
      link.receiver.pause();
      check = Future<void>(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final before = link.sentProgress.length;
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(link.senderEngine.paused, contains('pause'));
        expect(
          link.sentProgress.skip(before).where((p) => p.status == TransferProgressStatus.transferring),
          isEmpty,
        );
        link.receiver.resume();
      });
    };
    await link.sender.sendFile(item: item, sessionKey: link.key);
    await check;
    expect(link.sentProgress.any((p) => p.status == TransferProgressStatus.paused), isTrue);
    expect(await bytesOf(link.saved.single), await bytesOf(item.sourcePath!));
  });

  test('cancelling on the sender stops both sides', () async {
    link.listen();
    await link.hello();
    final item = await source('cancel', 8 * _record);
    link.onRecord = (position) {
      if (position == 2 * _record) link.sender.cancel();
    };
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(isA<TransferCancelled>()),
    );
    await link.session;
    expect(link.sessionError, isA<TransferCancelled>());
    expect(link.saved, isEmpty);
  });

  test('files from an unverified sender are refused', () async {
    link.listen();
    final item = await source('no-hello', 100);
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(isA<TransferFailure>()),
    );
    await link.session;
    expect(link.sessionError, isA<TransferFailure>());
  });

  test('a different protocol version is rejected with a clear message', () async {
    link.listen();
    await link.hello(version: AppConstants.protocolVersion + 1);
    await link.session;
    expect(
      link.sessionError,
      isA<TransferFailure>().having((f) => f.reason, 'reason', FailureReason.versionMismatch),
    );
  });

  test('running out of storage is reported before any data moves', () async {
    link.listen();
    await link.hello();
    link.noSpace = true;
    final item = await source('big', 2 * _record);
    // The sender learns the reason as a code, so it can explain it in its own language.
    await expectLater(
      link.sender.sendFile(item: item, sessionKey: link.key),
      throwsA(
        isA<TransferFailure>()
            .having((f) => f.reason, 'reason', FailureReason.noSpace)
            .having((f) => f.remote, 'remote', isTrue),
      ),
    );
    await link.session;
    expect(
      link.sessionError,
      isA<TransferFailure>()
          .having((f) => f.reason, 'reason', FailureReason.noSpace)
          .having((f) => f.remote, 'remote', isFalse)
          .having((f) => f.needed, 'needed', 2 * _record),
    );
  });

  test('control messages with the wrong key or tampered bytes are rejected', () {
    final message = ProtocolMessage(type: MessageType.complete, payload: {'tid': 'test'});
    final bytes = message.authenticatedBytes(link.key);
    expect(ProtocolMessage.fromAuthenticatedBytes(bytes, link.key).type, MessageType.complete);
    final tampered = Uint8List.fromList(bytes)..[3] ^= 1;
    expect(
      () => ProtocolMessage.fromAuthenticatedBytes(tampered, link.key),
      throwsFormatException,
    );
    expect(
      () => ProtocolMessage.fromAuthenticatedBytes(
        bytes,
        EncryptionService.instance.generateKey(),
      ),
      throwsFormatException,
    );
  });

  test('received file names cannot escape the download folder', () {
    for (final name in ['../../bad\u0000.txt', '/etc/passwd', r'..\..\win.ini', '.hidden']) {
      final safe = TransferService.sanitizeFileName(name);
      expect(safe, isNot(anyOf(contains('/'), contains(r'\'), contains('..'), contains('\u0000'))));
      expect(safe.startsWith('.'), isFalse);
    }
    expect(TransferService.sanitizeFileName('.'), 'received_file');
    final long = TransferService.sanitizeFileName('${'a' * 300}.mp4');
    expect(long.length, lessThanOrEqualTo(160));
    expect(long.endsWith('.mp4'), isTrue);
  });
}
