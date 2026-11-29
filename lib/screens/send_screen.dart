import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/constants/app_constants.dart';
import '../l10n/l10n.dart';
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

  /// Status line; resolved against the current language at build time.
  String Function(AppLocalizations l) _status = (l) => l.scanHint;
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

  void _setStatus(String Function(AppLocalizations l) status) {
    if (mounted) setState(() => _status = status);
  }

  void _warn(String message) => showGlassToast(
    context,
    message,
    icon: CupertinoIcons.exclamationmark_triangle_fill,
    color: context.palette.warning,
  );

  Future<void> _verifyResumeSource(TransferItem item) async {
    final stat = await NativeFiles.stat(item.sourcePath!);
    if (!mounted) return;
    if (!stat.exists) {
      _warn(context.l10n.failSourceMissing);
      Navigator.of(context).maybePop();
    } else if (stat.size >= 0 && stat.size != item.fileSize) {
      _warn(context.l10n.resumeChanged);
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
        _warn(context.l10n.skippedFiles(picked.length - readable.length));
      }
      setState(() {
        final known = _files.map((file) => file.uri).toSet();
        _files.addAll(readable.where((file) => known.add(file.uri)));
      });
    } on MissingPluginException {
      if (mounted) showGlassToast(context, context.l10n.pickerAndroidOnly);
    } on PlatformException {
      if (mounted) showGlassToast(context, context.l10n.pickerFailed);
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
      _status = (l) => l.scanHint;
      _scanner ??= _createScanner();
    });
  }

  void _back() {
    if (_step == _Step.connecting) {
      unawaited(_resetScanner((l) => l.connectionCancelled));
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
      _setStatus((l) => l.notOurCode);
      return;
    }
    if (!pairing.isSameProtocol) {
      _setStatus((l) => l.updateBoth);
      return;
    }
    if (!pairing.isValid) {
      _setStatus((l) => l.codeExpired);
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
      _status = (l) => l.lookingFor(pairing.deviceName);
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
          _setStatus((l) => l.foundConnecting(pairing.deviceName));
          try {
            await NearbyService.instance.requestConnection(
              deviceName: deviceName,
              endpointId: endpointId,
            );
          } catch (e) {
            attempted = false;
            _setStatus((l) => l.retrying);
          }
        },
        onEndpointLost: (_) => attempted = false,
      );
      _connectionTimer?.cancel();
      _connectionTimer = Timer(const Duration(seconds: 40), () {
        if (mounted && _connecting) _resetScanner((l) => l.unreachable);
      });
    } catch (e) {
      await _resetScanner((l) => l.discoveryFailed);
    }
  }

  Future<void> _resetScanner(String Function(AppLocalizations l) message) async {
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
        builder: (context) => TransferScreen(
          isReceiver: false,
          sessionKey: NearbyService.instance.sessionKey!,
          peerName: _pairing?.deviceName ?? context.l10n.receiverName,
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
    tooltip: context.l10n.back,
    onPressed: _back,
  );

  Widget _buildSelect() {
    final c = context.palette;
    final l = context.l10n;
    return GlassPage(
      title: l.send,
      subtitle: _files.isEmpty
          ? l.sendEmptySubtitle
          : '${l.fileCount(_files.length)} · ${l.bytes(_totalBytes)}',
      leading: _backButton(),
      bottom: _files.isEmpty
          ? GlassButton(
              label: l.chooseFiles,
              icon: CupertinoIcons.plus,
              loading: _picking,
              onPressed: () => _pick(),
            )
          : Row(
              children: [
                Expanded(
                  child: GlassButton(
                    label: l.add,
                    icon: CupertinoIcons.plus,
                    kind: GlassButtonKind.secondary,
                    onPressed: () => _pick(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: GlassButton(
                    label: l.continueAction,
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
            semanticLabel: l.chooseFiles,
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
                  l.whatSharing,
                  textAlign: TextAlign.center,
                  style: AppText.title3.copyWith(color: c.label),
                ),
                const SizedBox(height: 6),
                Text(
                  l.noSizeLimit,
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
              l.quickPick,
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
                  subtitle: l.bytes(file.size),
                  trailing: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _remove(file),
                    child: Tooltip(
                      message: l.removeFile(file.name),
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
                GlassRow(title: l.andMore(_files.length - _listLimit)),
            ],
          ),
      ],
    );
  }

  Widget _buildScan() {
    final c = context.palette;
    final l = context.l10n;
    return GlassPage(
      title: l.scanTitle,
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
                      _files.length == 1 ? _files.first.name : l.fileCount(_files.length),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.headline.copyWith(color: c.label),
                    ),
                    Text(
                      l.bytes(_totalBytes),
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
                child: Text(_status(l), style: AppText.subhead.copyWith(color: c.label)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConnecting() {
    final c = context.palette;
    final l = context.l10n;
    return GlassPage(
      title: l.connecting,
      largeTitle: false,
      leading: _backButton(),
      bottom: GlassButton(
        label: l.cancel,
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
                child: Icon(
                  CupertinoIcons.antenna_radiowaves_left_right,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          _pairing?.deviceName ?? l.receiverName,
          textAlign: TextAlign.center,
          style: AppText.title2.copyWith(color: c.label),
        ),
        const SizedBox(height: 8),
        Text(
          _status(l),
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
    final l = context.l10n;
    final style = fileStyle(kind);
    final label = switch (kind) {
      FileKind.image => l.kindPhotos,
      FileKind.video => l.kindVideos,
      FileKind.audio => l.kindMusic,
      _ => l.kindDocuments,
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
          Flexible(
            child: Text(
              label,
              style: AppText.subhead.copyWith(color: c.label, fontWeight: FontWeight.w500),
            ),
          ),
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
