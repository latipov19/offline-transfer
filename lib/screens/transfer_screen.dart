import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:open_file/open_file.dart';

import '../core/constants/app_constants.dart';
import '../l10n/l10n.dart';
import '../models/protocol.dart';
import '../models/transfer_item.dart';
import '../repositories/transfer_repository.dart';
import '../services/background_transfer_service.dart';
import '../services/nearby_service.dart';
import '../services/storage_service.dart';
import '../services/transfer_engine.dart';
import '../services/transfer_service.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import '../widgets/transfer_panels.dart';

class TransferScreen extends StatefulWidget {
  const TransferScreen({
    super.key,
    required this.isReceiver,
    required this.sessionKey,
    required this.peerName,
    this.peerDeviceId,
    this.files = const [],
  });

  final bool isReceiver;
  final Uint8List sessionKey;
  final String peerName;
  final String? peerDeviceId;

  /// Files to send (sender only).
  final List<PickedFile> files;

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

enum _Phase { waiting, transferring, completed, failed }

class _Delivered {
  const _Delivered(this.name, this.size, this.path);

  final String name;
  final int size;
  final String? path;
}

/// Text resolved against the current language when shown.
typedef _Text = String Function(AppLocalizations l);

class _TransferScreenState extends State<TransferScreen> {
  final _service = TransferService.instance;
  final _repository = TransferRepository.instance;

  _Phase _phase = _Phase.waiting;
  TransferProgress? _progress;
  late String _peerName = widget.peerName;
  late String? _peerDeviceId = widget.peerDeviceId;
  String _currentName = '';
  int _fileIndex = 0;
  late int _fileCount = widget.isReceiver ? 0 : widget.files.length;
  late int _batchBytes =
      widget.isReceiver ? 0 : widget.files.fold<int>(0, (sum, file) => sum + file.size);
  int _doneBytes = 0;
  final List<_Delivered> _delivered = [];
  _Text? _error;
  int? _savedBytes;
  bool _paused = false;

  /// A file attempt failed and is being resumed automatically.
  bool _retrying = false;
  String? _errorDetail;
  bool _wifiOff = false;
  bool _peerWifiOff = false;

  /// When the current file started moving data (for slow-link detection).
  DateTime? _fileStartedAt;
  bool _disconnected = false;
  bool _userCancelled = false;
  final DateTime _startedAt = DateTime.now();
  DateTime? _finishedAt;

  StreamSubscription<TransferProgress>? _progressSub;
  StreamSubscription<String>? _disconnectSub;
  TransferProgressStatus? _persistedStatus;
  DateTime _persistedAt = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _persistQueue = Future<void>.value();

  bool get _finished => _phase == _Phase.completed || _phase == _Phase.failed;

  @override
  void initState() {
    super.initState();
    _progressSub = _service.progressStream.listen(_onProgress);
    _disconnectSub = NearbyService.instance.disconnectionStream.listen((_) => _onDisconnected());
    _service.onPeerWifi = (enabled) {
      if (mounted) setState(() => _peerWifiOff = !enabled);
    };
    // Starts after the first frame so the notification can use the app language.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_run());
    });
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    _service.onPeerWifi = null;
    _service.localWifiEnabled = null;
    _disconnectSub?.cancel();
    _service.cancel(notifyPeer: !_finished);
    NearbyService.instance.stopAll();
    unawaited(_quietly(BackgroundTransferService.stop));
    super.dispose();
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  Future<void> _run() async {
    final l = context.l10n;
    // Shared with the peer: Wi-Fi off on either phone keeps the link on Bluetooth.
    final wifi = await NativeFiles.isWifiEnabled();
    _service.localWifiEnabled = wifi;
    if (!mounted) return;
    setState(() => _wifiOff = !wifi);
    // The foreground service keeps radios awake; a refusal must not stop the transfer.
    await _quietly(
      () => BackgroundTransferService.start(
        labels: {
          'preparing': l.notifPreparing,
          'sending': l.notifSending,
          'receiving': l.notifReceiving,
          'progress': l.notifProgress('{p}'),
          'channel': l.notifChannel,
        },
      ),
    );
    try {
      if (widget.isReceiver) {
        await _receive();
      } else {
        await _send();
      }
    } finally {
      await _quietly(BackgroundTransferService.stop);
    }
  }

  // ── Sender ─────────────────────────────────────────────────────────────

  Future<void> _send() async {
    final key = widget.sessionKey;
    try {
      final deviceId = await StorageService.instance.getDeviceId();
      final deviceName = await StorageService.instance.getDeviceName();
      await _service.sendHello(
        key,
        HelloPayload(
          protocolVersion: AppConstants.protocolVersion,
          deviceId: deviceId,
          deviceName: deviceName,
          wifiEnabled: _service.localWifiEnabled,
        ),
      );
      await _service.sendBatch(
        key,
        BatchPayload(fileCount: widget.files.length, totalBytes: _batchBytes),
      );
      for (var i = 0; i < widget.files.length; i++) {
        if (!mounted) return;
        final file = widget.files[i];
        final item = await _repository.findOrCreateOutgoing(
          fileName: file.name,
          fileSize: file.size,
          sourcePath: file.uri,
          mimeType: file.mimeType,
          peerDeviceId: _peerDeviceId,
          peerDeviceName: _peerName,
        );
        if (!mounted) return;
        setState(() {
          _fileIndex = i;
          _currentName = file.name;
          _fileStartedAt = null;
          _progress = null;
          _phase = _Phase.transferring;
        });
        await _service.sendFileReliably(
          item: item,
          sessionKey: key,
          stillConnected: () =>
              !_disconnected && NearbyService.instance.connectedEndpointId != null,
          onRetry: (attempt, failure) {
            debugPrint('[Transfer] retry $attempt for ${file.name}: $failure');
            if (mounted) setState(() => _retrying = true);
          },
        );
        await _persistQueue;
        await _repository.updateProgress(
          transferId: item.transferId,
          bytesTransferred: file.size,
          status: TransferStatus.completed,
        );
        unawaited(NativeFiles.release(file.uri));
        _doneBytes += file.size;
        _delivered.add(_Delivered(file.name, file.size, null));
      }
      _complete();
    } on TransferCancelled {
      _onStopped();
    } on TransferFailure catch (failure) {
      _fail((l) => l.failure(failure), failure.savedBytes, failure);
    } catch (_) {
      _fail((l) => _disconnected ? l.failConnectionLost : l.failGeneric, null);
    }
  }

  // ── Receiver ───────────────────────────────────────────────────────────

  Future<void> _receive() async {
    try {
      await _service.receiveSession(
        sessionKey: widget.sessionKey,
        onHello: (hello) {
          if (!mounted) return;
          setState(() {
            _peerName = hello.deviceName;
            _peerDeviceId = hello.deviceId;
            _peerWifiOff = hello.wifiEnabled == false;
          });
        },
        onBatch: (batch) {
          if (!mounted) return;
          setState(() {
            _fileCount = batch.fileCount;
            _batchBytes = batch.totalBytes;
          });
        },
        onFileStart: (init) async {
          await _repository.upsertIncoming(
            init: init,
            peerDeviceId: _peerDeviceId,
            peerDeviceName: _peerName,
          );
          if (!mounted) return;
          setState(() {
            _currentName = init.fileName;
            _fileStartedAt = null;
            _progress = null;
            _phase = _Phase.transferring;
            _fileIndex = _delivered.length;
            if (_fileCount <= _delivered.length) _fileCount = _delivered.length + 1;
            if (_batchBytes < _doneBytes + init.fileSize) {
              _batchBytes = _doneBytes + init.fileSize;
            }
          });
        },
        onFileRetry: (init, failure) {
          debugPrint('[Transfer] waiting for retry of ${init.fileName}: $failure');
          if (mounted) setState(() => _retrying = true);
        },
        onFileSaved: (init, path) async {
          await _persistQueue;
          await _repository.updateProgress(
            transferId: init.transferId,
            bytesTransferred: init.fileSize,
            status: TransferStatus.completed,
            destinationPath: path,
          );
          unawaited(NativeFiles.scanFile(path));
          if (!mounted) return;
          setState(() {
            _doneBytes += init.fileSize;
            _delivered.add(_Delivered(init.fileName, init.fileSize, path));
          });
          if (_fileCount > 0 && _delivered.length >= _fileCount) _complete();
        },
      );
    } on TransferCancelled {
      if (_phase != _Phase.completed) _onStopped();
    } on TransferFailure catch (failure) {
      if (_phase != _Phase.completed) {
        _fail((l) => l.failure(failure), failure.savedBytes, failure);
      }
    } catch (_) {
      if (_phase != _Phase.completed) _fail((l) => l.failGeneric, null);
    }
  }

  // ── State changes ──────────────────────────────────────────────────────

  void _onProgress(TransferProgress progress) {
    _persist(progress);
    if (!mounted || _finished) return;
    setState(() {
      _progress = progress;
      _paused = progress.status == TransferProgressStatus.paused;
      if (progress.status == TransferProgressStatus.transferring) {
        _fileStartedAt ??= DateTime.now();
      }
      _retrying = switch (progress.status) {
        TransferProgressStatus.failed => true,
        TransferProgressStatus.connecting => _retrying,
        _ => false,
      };
    });
  }

  /// Hive writes are throttled: status changes and at most every 2 seconds.
  void _persist(TransferProgress progress) {
    final now = DateTime.now();
    if (progress.status == _persistedStatus &&
        now.difference(_persistedAt) < const Duration(seconds: 2)) {
      return;
    }
    _persistedStatus = progress.status;
    _persistedAt = now;
    final status = switch (progress.status) {
      TransferProgressStatus.connecting => TransferStatus.connecting,
      TransferProgressStatus.transferring => TransferStatus.transferring,
      TransferProgressStatus.paused => TransferStatus.paused,
      TransferProgressStatus.verifying => TransferStatus.verifying,
      TransferProgressStatus.completed => TransferStatus.completed,
      TransferProgressStatus.failed => TransferStatus.failed,
      TransferProgressStatus.cancelled => TransferStatus.cancelled,
    };
    _persistQueue = _persistQueue.then(
      (_) => _quietly(
        () => _repository.updateProgress(
          transferId: progress.transferId,
          bytesTransferred: progress.bytesTransferred,
          status: status,
          destinationPath: progress.destinationPath,
        ),
      ),
    );
  }

  void _onDisconnected() {
    if (_phase == _Phase.completed) {
      _service.cancel(notifyPeer: false);
      return;
    }
    _disconnected = true;
    _service.cancel(notifyPeer: false);
  }

  void _onStopped() {
    if (_userCancelled) return; // the screen is closing
    _fail((l) => _disconnected ? l.connectionLostResume : l.peerCancelled, null);
  }

  void _complete() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.completed;
      _finishedAt = DateTime.now();
    });
  }

  void _fail(_Text message, int? savedBytes, [TransferFailure? failure]) {
    if (failure != null) debugPrint('[Transfer] failed: $failure');
    if (!mounted || _phase == _Phase.completed) return;
    setState(() {
      _phase = _Phase.failed;
      _error = message;
      _errorDetail = failure?.detail;
      _savedBytes = savedBytes;
      _finishedAt = DateTime.now();
    });
  }

  void _togglePause() {
    if (_paused) {
      _service.resume();
    } else {
      _service.pause();
    }
    setState(() => _paused = !_paused);
  }

  Future<void> _confirmCancel() async {
    final l = context.l10n;
    final stop = await showGlassDialog<bool>(
      context: context,
      title: l.stopTitle,
      message: l.stopMessage,
      actions: [
        GlassDialogAction(label: l.keepGoing, value: false, isDefault: true),
        GlassDialogAction(label: l.stop, value: true, isDestructive: true),
      ],
    );
    if (stop != true || !mounted) return;
    _userCancelled = true;
    _service.cancel();
    Navigator.of(context).pop();
  }

  void _goHome() => Navigator.of(context).popUntil((route) => route.isFirst);

  Future<void> _open(ResultFile file) async {
    final result = await OpenFile.open(file.path!);
    if (!mounted || result.type == ResultType.done) return;
    final l = context.l10n;
    showGlassToast(
      context,
      result.type == ResultType.noAppToOpen ? l.noAppToOpen : l.openFailed,
      icon: CupertinoIcons.exclamationmark_triangle_fill,
      color: context.palette.warning,
    );
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _finished,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _confirmCancel();
    },
    child: switch (_phase) {
      _Phase.completed => _buildCompleted(),
      _Phase.failed => _buildFailed(),
      _ => _buildTransferring(),
    },
  );

  Widget _buildTransferring() {
    final l = context.l10n;
    final progress = _progress;
    final current = progress?.bytesTransferred ?? 0;
    final overallDone = _doneBytes + current;
    final overall = _batchBytes > 0 ? overallDone / _batchBytes : progress?.progressFraction ?? 0;
    final speed = progress?.speedBps ?? 0;
    final remaining = (_batchBytes > 0 ? _batchBytes - overallDone : 0).clamp(0, 1 << 62);
    final waiting = _phase == _Phase.waiting;
    final startedAt = _fileStartedAt;
    // Under ~1 MB/s after 10 s with Wi-Fi on usually means the link stayed on Bluetooth.
    final slowLink = !waiting &&
        !_paused &&
        !_retrying &&
        !_wifiOff &&
        !_peerWifiOff &&
        startedAt != null &&
        DateTime.now().difference(startedAt) > const Duration(seconds: 10) &&
        speed > 0 &&
        speed < 1024 * 1024;
    final status = switch (progress?.status) {
      _ when _retrying => l.statusRetrying,
      _ when waiting => widget.isReceiver ? l.statusWaitingFiles : l.connecting,
      TransferProgressStatus.connecting || null => l.statusPreparing,
      TransferProgressStatus.verifying => l.statusVerifying,
      _ => l.statusEncrypted,
    };
    return TransferPanel(
      title: widget.isReceiver ? l.receiving : l.sending,
      peerName: _peerName,
      outgoing: !widget.isReceiver,
      waiting: waiting,
      fileName: _currentName,
      fileLabel: progress == null
          ? (waiting ? l.waitingSender : l.starting)
          : l.bytesOf(l.bytes(progress.bytesTransferred), l.bytes(progress.totalBytes)),
      fileFraction: progress?.progressFraction ?? 0,
      overallFraction: overall,
      overallLabel: l.ofTotal(l.bytes(_batchBytes > 0 ? _batchBytes : progress?.totalBytes ?? 0)),
      status: status,
      speed: l.speedOf(speed),
      eta: _paused || speed < 1024 ? '—' : l.durationOf(remaining / speed),
      queueLabel: _fileCount > 1 ? l.queuePosition(_fileIndex + 1, _fileCount) : null,
      paused: _paused,
      wifiOff: _wifiOff,
      peerWifiOff: _peerWifiOff,
      slowLink: slowLink,
      onPause: _togglePause,
      onCancel: _confirmCancel,
    );
  }

  List<(IconData, String)> _facts(AppLocalizations l) {
    final elapsed = (_finishedAt ?? DateTime.now()).difference(_startedAt);
    final seconds = elapsed.inMilliseconds / 1000;
    return [
      (CupertinoIcons.square_stack_3d_up_fill, l.bytes(_doneBytes)),
      (CupertinoIcons.timer, l.durationOf(seconds)),
      if (seconds > 0 && _doneBytes > 0) (CupertinoIcons.speedometer, l.speedOf(_doneBytes / seconds)),
    ];
  }

  List<ResultFile> _results(AppLocalizations l) => [
    for (final file in _delivered)
      ResultFile(name: file.name, size: l.bytes(file.size), path: file.path),
  ];

  String _savedLocation(AppLocalizations l) {
    final path = _delivered.map((file) => file.path).nonNulls.firstOrNull ?? '';
    return path.contains('/Download/')
        ? 'Download/${AppConstants.receivedFolder}'
        : l.locationAppFolder;
  }

  Widget _buildCompleted() {
    final l = context.l10n;
    final count = _delivered.length;
    return TransferResultPanel(
      completed: true,
      headline: widget.isReceiver ? l.receivedFiles(count) : l.sentFiles(count),
      message: widget.isReceiver ? l.savedTo(_savedLocation(l)) : l.deliveredTo(_peerName),
      facts: _facts(l),
      files: _results(l),
      onOpen: widget.isReceiver ? _open : null,
      onDone: _goHome,
    );
  }

  Widget _buildFailed() {
    final l = context.l10n;
    final saved = _savedBytes;
    return TransferResultPanel(
      completed: false,
      headline: l.transferInterrupted,
      message: _error?.call(l) ?? l.transferStopped,
      detail: _errorDetail,
      savedLabel: saved != null && saved > 0
          ? l.savedResume(l.bytes(saved))
          : widget.isReceiver
          ? null
          : l.resumeLater,
      files: _results(l),
      onOpen: widget.isReceiver ? _open : null,
      onDone: _goHome,
    );
  }
}
