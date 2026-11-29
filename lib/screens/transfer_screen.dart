import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:open_file/open_file.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/app_utils.dart';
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
  String? _error;
  int? _savedBytes;
  bool _paused = false;
  bool _wifiOff = false;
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
    NativeFiles.isWifiEnabled().then((enabled) {
      if (mounted && !enabled) setState(() => _wifiOff = true);
    });
    unawaited(_run());
  }

  @override
  void dispose() {
    _progressSub?.cancel();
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
    // The foreground service keeps radios awake; a refusal must not stop the transfer.
    await _quietly(BackgroundTransferService.start);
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
          _progress = null;
          _phase = _Phase.transferring;
        });
        await _service.sendFile(item: item, sessionKey: key);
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
      _fail(failure.message, failure.savedBytes);
    } catch (error) {
      _fail(_disconnected ? 'The connection was lost' : 'The transfer failed: $error', null);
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
            _progress = null;
            _phase = _Phase.transferring;
            _fileIndex = _delivered.length;
            if (_fileCount <= _delivered.length) _fileCount = _delivered.length + 1;
            if (_batchBytes < _doneBytes + init.fileSize) {
              _batchBytes = _doneBytes + init.fileSize;
            }
          });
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
      if (_phase != _Phase.completed) _fail(failure.message, failure.savedBytes);
    } catch (error) {
      if (_phase != _Phase.completed) _fail('The transfer failed: $error', null);
    }
  }

  // ── State changes ──────────────────────────────────────────────────────

  void _onProgress(TransferProgress progress) {
    _persist(progress);
    if (!mounted || _finished) return;
    setState(() {
      _progress = progress;
      _paused = progress.status == TransferProgressStatus.paused;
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
    _fail(
      _disconnected
          ? 'The connection was lost. Keep the phones close and send again; it continues where it stopped.'
          : 'The other device cancelled the transfer.',
      null,
    );
  }

  void _complete() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.completed;
      _finishedAt = DateTime.now();
    });
  }

  void _fail(String message, int? savedBytes) {
    if (!mounted || _phase == _Phase.completed) return;
    setState(() {
      _phase = _Phase.failed;
      _error = message;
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
    final stop = await showGlassDialog<bool>(
      context: context,
      title: 'Stop the transfer?',
      message: 'Data already received is kept, so sending again continues where it stopped.',
      actions: const [
        GlassDialogAction(label: 'Keep going', value: false, isDefault: true),
        GlassDialogAction(label: 'Stop', value: true, isDestructive: true),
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
    showGlassToast(
      context,
      result.type == ResultType.noAppToOpen
          ? 'No app on this phone can open this file type'
          : 'Could not open the file',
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
    final progress = _progress;
    final current = progress?.bytesTransferred ?? 0;
    final overallDone = _doneBytes + current;
    final overall = _batchBytes > 0
        ? overallDone / _batchBytes
        : progress?.progressFraction ?? 0;
    final speed = progress?.speedBps ?? 0;
    final remaining = (_batchBytes > 0 ? _batchBytes - overallDone : 0).clamp(0, 1 << 62);
    final waiting = _phase == _Phase.waiting;
    final status = switch (progress?.status) {
      _ when waiting => widget.isReceiver ? 'Waiting for files' : 'Connecting',
      TransferProgressStatus.connecting || null => 'Preparing',
      TransferProgressStatus.verifying => 'Verifying SHA-256',
      _ => 'End-to-end encrypted',
    };
    return TransferPanel(
      title: widget.isReceiver ? 'Receiving' : 'Sending',
      peerName: _peerName,
      outgoing: !widget.isReceiver,
      waiting: waiting,
      fileName: _currentName,
      fileLabel: progress == null
          ? (waiting ? 'Waiting for the sender…' : 'Starting…')
          : '${formatBytes(progress.bytesTransferred)} of ${formatBytes(progress.totalBytes)}',
      fileFraction: progress?.progressFraction ?? 0,
      overallFraction: overall,
      overallLabel: 'of ${formatBytes(_batchBytes > 0 ? _batchBytes : progress?.totalBytes ?? 0)}',
      status: status,
      speed: formatSpeed(speed),
      eta: _paused || speed < 1024 ? '—' : formatDuration(remaining / speed),
      queueLabel: _fileCount > 1 ? '${_fileIndex + 1} of $_fileCount' : null,
      paused: _paused,
      wifiOff: _wifiOff,
      onPause: _togglePause,
      onCancel: _confirmCancel,
    );
  }

  List<(IconData, String)> _facts() {
    final elapsed = (_finishedAt ?? DateTime.now()).difference(_startedAt);
    final seconds = elapsed.inMilliseconds / 1000;
    return [
      (CupertinoIcons.square_stack_3d_up_fill, formatBytes(_doneBytes)),
      (CupertinoIcons.timer, formatDuration(seconds)),
      if (seconds > 0 && _doneBytes > 0)
        (CupertinoIcons.speedometer, formatSpeed(_doneBytes / seconds)),
    ];
  }

  List<ResultFile> _results() => [
    for (final file in _delivered)
      ResultFile(name: file.name, size: formatBytes(file.size), path: file.path),
  ];

  String get _savedLocation {
    final path = _delivered.map((file) => file.path).nonNulls.firstOrNull ?? '';
    return path.contains('/Download/')
        ? 'Download/${AppConstants.receivedFolder}'
        : 'the app’s ${AppConstants.receivedFolder} folder';
  }

  Widget _buildCompleted() {
    final count = _delivered.length;
    final noun = count == 1 ? 'file' : 'files';
    return TransferResultPanel(
      completed: true,
      headline: widget.isReceiver ? 'Received $count $noun' : 'Sent $count $noun',
      message: widget.isReceiver
          ? 'Verified with SHA-256 and saved to $_savedLocation.'
          : 'Delivered to $_peerName and verified with SHA-256.',
      facts: _facts(),
      files: _results(),
      onOpen: widget.isReceiver ? _open : null,
      onDone: _goHome,
    );
  }

  Widget _buildFailed() {
    final saved = _savedBytes;
    return TransferResultPanel(
      completed: false,
      headline: 'Transfer interrupted',
      message: _error ?? 'The transfer stopped.',
      savedLabel: saved != null && saved > 0
          ? '${formatBytes(saved)} is saved. Send the file again to continue from there.'
          : widget.isReceiver
          ? null
          : 'Resume any time from History; the receiver keeps what already arrived.',
      files: _results(),
      onOpen: widget.isReceiver ? _open : null,
      onDone: _goHome,
    );
  }
}
