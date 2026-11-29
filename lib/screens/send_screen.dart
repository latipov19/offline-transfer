import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/app_utils.dart';
import '../models/pairing_info.dart';
import '../models/transfer_item.dart';
import '../services/nearby_service.dart';
import '../services/storage_service.dart';
import '../services/transfer_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/file_visuals.dart';
import '../widgets/glass.dart';
import 'transfer_screen.dart';

enum _Step { select, scan, connecting }

class SendScreen extends StatefulWidget {
  const SendScreen({super.key, this.resumeTransfer});

  /// Resend an interrupted transfer; the receiver continues from its checkpoint.
  final TransferItem? resumeTransfer;

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  static const int _listLimit = 60;

  _Step _step = _Step.select;
  final List<PickedFile> _files = [];
  bool _picking = false;
  PairingInfo? _pairing;
  bool _connecting = false;
  bool _navigated = false;
  String _status = 'Point the camera at the code on the receiving device';
  MobileScannerController? _scanner;
  StreamSubscription<String>? _connectionSub;
  Timer? _connectionTimer;

  int get _totalBytes => _files.fold<int>(0, (sum, file) => sum + file.size);

  @override
  void initState() {
    super.initState();
    final resume = widget.resumeTransfer;
    if (resume != null && resume.sourcePath != null) {
      _files.add(
        PickedFile(
          uri: resume.sourcePath!,
          name: resume.fileName,
          size: resume.fileSize,
          mimeType: resume.mimeType,
        ),
      );
      _step = _Step.scan;
      _scanner = _createScanner();
      unawaited(_verifyResumeSource(resume));
    }
  }

  @override
  void dispose() {
    _scanner?.dispose();
    _connectionSub?.cancel();
    _connectionTimer?.cancel();
    if (!_navigated) NearbyService.instance.stopAll();
    super.dispose();
  }

  MobileScannerController _createScanner() => MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    formats: const [BarcodeFormat.qrCode],
  );

  Future<void> _verifyResumeSource(TransferItem item) async {
    final stat = await NativeFiles.stat(item.sourcePath!);
    if (!mounted) return;
    if (!stat.exists || (stat.size >= 0 && stat.size != item.fileSize)) {
      showGlassToast(
        context,
        stat.exists
            ? 'The file changed since it was sent, so it will start over'
            : 'The original file is no longer available',
        icon: CupertinoIcons.exclamationmark_triangle_fill,
        color: context.palette.warning,
      );
      if (!stat.exists) Navigator.of(context).maybePop();
    }
  }

  // ── File selection ─────────────────────────────────────────────────────

  Future<void> _pick([FileKind? kind]) async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await NativeFiles.pick(
        mimeTypes: kind == null ? const [] : mimeTypesFor(kind),
      );
      if (!mounted || picked.isEmpty) return;
      final readable = picked.where((file) => file.size >= 0).toList();
      if (readable.length < picked.length) {
        showGlassToast(
          context,
          '${picked.length - readable.length} file(s) could not be read and were skipped',
          icon: CupertinoIcons.exclamationmark_triangle_fill,
          color: context.palette.warning,
        );
      }
      setState(() {
        final known = _files.map((file) => file.uri).toSet();
        _files.addAll(readable.where((file) => known.add(file.uri)));
      });
    } on MissingPluginException {
      if (mounted) showGlassToast(context, 'File picking is available on Android only');
    } on PlatformException catch (e) {
      if (mounted) showGlassToast(context, e.message ?? 'Could not open the file picker');
    } finally {
      _picking = false;
    }
  }

  void _remove(PickedFile file) {
    setState(() => _files.remove(file));
    unawaited(NativeFiles.release(file.uri));
  }

  void _goToScan() {
    if (_files.isEmpty) return;
    setState(() {
      _step = _Step.scan;
      _status = 'Point the camera at the code on the receiving device';
      _scanner ??= _createScanner();
    });
  }

  void _back() {
    if (_step == _Step.connecting) {
      unawaited(_resetScanner('Connection cancelled'));
      return;
    }
    if (_step == _Step.scan && widget.resumeTransfer == null) {
      _scanner?.dispose();
      setState(() {
        _scanner = null;
        _step = _Step.select;
      });
      return;
    }
    Navigator.of(context).maybePop();
  }

  // ── Pairing ────────────────────────────────────────────────────────────

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_connecting || _navigated || !mounted) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || !raw.startsWith(AppConstants.qrPrefix)) return;

    final PairingInfo pairing;
    try {
      pairing = PairingInfo.fromQrString(raw);
    } catch (_) {
      setState(() => _status = 'That is not an Offline Transfer code');
      return;
    }
    if (!pairing.isSameProtocol) {
      setState(() => _status = 'Update the app on both devices to pair');
      return;
    }
    if (!pairing.isValid) {
      setState(() => _status = 'This code expired. Refresh it on the receiver.');
      return;
    }

    _connecting = true;
    HapticFeedback.mediumImpact();
    try {
      await _scanner?.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _pairing = pairing;
      _step = _Step.connecting;
      _status = 'Looking for ${pairing.deviceName}…';
    });
    await _connect(pairing);
  }

  Future<void> _connect(PairingInfo pairing) async {
    try {
      final deviceName = await StorageService.instance.getDeviceName();
      if (!mounted) return;
      NearbyService.instance.setSession(
        sessionId: pairing.sessionId,
        sessionKey: pairing.keyBytes,
      );
      await _connectionSub?.cancel();
      _connectionSub = NearbyService.instance.connectionStream.listen((_) {
        if (!mounted || !_connecting || _navigated) return;
        _connectionTimer?.cancel();
        NearbyService.instance.stopDiscovery();
        _navigateToTransfer();
      });
      var attempted = false;
      await NearbyService.instance.startDiscovery(
        deviceName: deviceName,
        onEndpointFound: (endpointId, endpointName) async {
          final expected = '${AppConstants.qrPrefix}${pairing.sessionId}';
          if (endpointName != expected || attempted || !mounted || !_connecting) return;
          attempted = true;
          setState(() => _status = 'Found ${pairing.deviceName}. Connecting securely…');
          try {
            await NearbyService.instance.requestConnection(
              deviceName: deviceName,
              endpointId: endpointId,
            );
          } catch (e) {
            attempted = false;
            if (mounted) setState(() => _status = 'Retrying connection…');
          }
        },
        onEndpointLost: (_) => attempted = false,
      );
      _connectionTimer?.cancel();
      _connectionTimer = Timer(const Duration(seconds: 40), () {
        if (mounted && _connecting) {
          _resetScanner('Could not reach the receiver. Keep both phones close and try again.');
        }
      });
    } catch (e) {
      await _resetScanner('Could not start discovery. Check Bluetooth and Wi-Fi.');
    }
  }

  Future<void> _resetScanner(String message) async {
    _connectionTimer?.cancel();
    await _connectionSub?.cancel();
    await NearbyService.instance.stopAll();
    if (!mounted || _navigated) return;
    setState(() {
      _connecting = false;
      _step = _Step.scan;
      _status = message;
      _scanner ??= _createScanner();
    });
    try {
      await _scanner?.start();
    } catch (_) {
      // Already running.
    }
  }

  void _navigateToTransfer() {
    if (!mounted || _navigated) return;
    _navigated = true;
    _connecting = false;
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(
        builder: (_) => TransferScreen(
          isReceiver: false,
          sessionKey: NearbyService.instance.sessionKey!,
          peerName: _pairing?.deviceName ?? 'Receiver',
          peerDeviceId: _pairing?.deviceId,
          files: List.unmodifiable(_files),
        ),
      ),
    );
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final page = switch (_step) {
      _Step.select => _buildSelect(),
      _Step.scan => _buildScan(),
      _Step.connecting => _buildConnecting(),
    };
    return PopScope(
      canPop: _step == _Step.select || widget.resumeTransfer != null && _step == _Step.scan,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: page,
    );
  }

  Widget _backButton() => GlassIconButton(
    icon: CupertinoIcons.chevron_back,
    tooltip: 'Back',
    onPressed: _back,
  );

  Widget _buildSelect() {
    final c = context.palette;
    return GlassPage(
      title: 'Send',
      subtitle: _files.isEmpty
          ? 'Any type, any size. Files are streamed directly, never copied first.'
          : '${_files.length} ${_files.length == 1 ? 'file' : 'files'} · ${formatBytes(_totalBytes)}',
      leading: _backButton(),
      bottom: _files.isEmpty
          ? GlassButton(
              label: 'Choose files',
              icon: CupertinoIcons.plus,
              loading: _picking,
              onPressed: () => _pick(),
            )
          : Row(
              children: [
                Expanded(
                  child: GlassButton(
                    label: 'Add',
                    icon: CupertinoIcons.plus,
                    kind: GlassButtonKind.secondary,
                    onPressed: () => _pick(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: GlassButton(
                    label: 'Continue',
                    icon: CupertinoIcons.qrcode_viewfinder,
                    onPressed: _goToScan,
                  ),
                ),
              ],
            ),
      children: [
        if (_files.isEmpty) ...[
          Glass(
            onTap: () => _pick(),
            semanticLabel: 'Choose files',
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
            child: Column(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.brandGradient),
                  child: const SizedBox.square(
                    dimension: 76,
                    child: Icon(CupertinoIcons.doc_on_doc_fill, color: Colors.white, size: 34),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'What are you sharing?',
                  textAlign: TextAlign.center,
                  style: AppText.title3.copyWith(color: c.label),
                ),
                const SizedBox(height: 6),
                Text(
                  'Videos, photos, apps, archives: there is no size limit.',
                  textAlign: TextAlign.center,
                  style: AppText.footnote.copyWith(color: c.secondaryLabel),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.only(left: 18, bottom: 10),
            child: Text(
              'Quick pick',
              style: AppText.footnote.copyWith(
                color: c.secondaryLabel,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final kind in const [
                FileKind.image,
                FileKind.video,
                FileKind.audio,
                FileKind.document,
              ])
                _KindChip(kind: kind, onTap: () => _pick(kind)),
            ],
          ),
        ] else
          GlassSection(
            dividerIndent: 66,
            children: [
              for (final file in _files.take(_listLimit))
                GlassRow(
                  leading: FileGlyph(fileName: file.name, size: 36),
                  title: file.name,
                  subtitle: formatBytes(file.size),
                  trailing: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _remove(file),
                    child: Tooltip(
                      message: 'Remove ${file.name}',
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          CupertinoIcons.xmark_circle_fill,
                          size: 22,
                          color: c.tertiaryLabel,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_files.length > _listLimit)
                GlassRow(title: 'and ${_files.length - _listLimit} more'),
            ],
          ),
      ],
    );
  }

  Widget _buildScan() {
    final c = context.palette;
    return GlassPage(
      title: 'Scan code',
      leading: _backButton(),
      children: [
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              FileGlyph(fileName: _files.length == 1 ? _files.first.name : 'files', size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _files.length == 1 ? _files.first.name : '${_files.length} files',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.headline.copyWith(color: c.label),
                    ),
                    Text(
                      formatBytes(_totalBytes),
                      style: AppText.footnote.copyWith(color: c.secondaryLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(36),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.black),
                    if (_scanner != null)
                      MobileScanner(controller: _scanner, onDetect: _onDetect),
                    const IgnorePointer(child: CustomPaint(painter: _ScanFrame())),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Glass(
          child: Row(
            children: [
              Icon(CupertinoIcons.qrcode, color: c.accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(_status, style: AppText.subhead.copyWith(color: c.label)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConnecting() {
    final c = context.palette;
    return GlassPage(
      title: 'Connecting',
      largeTitle: false,
      leading: _backButton(),
      bottom: GlassButton(
        label: 'Cancel',
        kind: GlassButtonKind.secondary,
        onPressed: _back,
      ),
      children: [
        const SizedBox(height: 24),
        Center(
          child: PulseHalo(
            size: 230,
            color: c.accent,
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.brandGradient),
              child: const SizedBox.square(
                dimension: 92,
                child: Icon(CupertinoIcons.antenna_radiowaves_left_right, color: Colors.white, size: 40),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          _pairing?.deviceName ?? 'Receiver',
          textAlign: TextAlign.center,
          style: AppText.title2.copyWith(color: c.label),
        ),
        const SizedBox(height: 8),
        Text(
          _status,
          textAlign: TextAlign.center,
          style: AppText.subhead.copyWith(color: c.secondaryLabel),
        ),
      ],
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.kind, required this.onTap});

  final FileKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final style = fileStyle(kind);
    final label = switch (kind) {
      FileKind.image => 'Photos',
      FileKind.video => 'Videos',
      FileKind.audio => 'Music',
      _ => 'Documents',
    };
    return Glass(
      onTap: onTap,
      semanticLabel: label,
      strong: true,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTile(icon: style.icon, color: style.colors.last, size: 28),
          const SizedBox(width: 8),
          Text(label, style: AppText.subhead.copyWith(color: c.label, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

/// Corner brackets over the camera preview.
class _ScanFrame extends CustomPainter {
  const _ScanFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.shortestSide * 0.16;
    final rect = Rect.fromLTRB(inset, inset, size.width - inset, size.height - inset);
    final arm = rect.width * 0.18;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const r = 18.0;
    final path = Path()
      ..moveTo(rect.left, rect.top + arm)
      ..lineTo(rect.left, rect.top + r)
      ..arcToPoint(Offset(rect.left + r, rect.top), radius: const Radius.circular(r))
      ..lineTo(rect.left + arm, rect.top)
      ..moveTo(rect.right - arm, rect.top)
      ..lineTo(rect.right - r, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + r), radius: const Radius.circular(r))
      ..lineTo(rect.right, rect.top + arm)
      ..moveTo(rect.right, rect.bottom - arm)
      ..lineTo(rect.right, rect.bottom - r)
      ..arcToPoint(Offset(rect.right - r, rect.bottom), radius: const Radius.circular(r))
      ..lineTo(rect.right - arm, rect.bottom)
      ..moveTo(rect.left + arm, rect.bottom)
      ..lineTo(rect.left + r, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - r), radius: const Radius.circular(r))
      ..lineTo(rect.left, rect.bottom - arm);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..strokeWidth = 8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ScanFrame oldDelegate) => false;
}
