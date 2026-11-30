import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'file_visuals.dart';
import 'glass.dart';

/// Pairing screen body: the QR code the sender scans.
class ReceivePanel extends StatelessWidget {
  const ReceivePanel({
    super.key,
    required this.qrData,
    required this.status,
    this.deviceName,
    this.connected = false,
    this.onRefresh,
  });

  final String qrData;
  final String status;
  final String? deviceName;
  final bool connected;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    return GlassPage(
      title: l.receive,
      subtitle: l.receiveSubtitle,
      actions: [
        if (onRefresh != null && !connected)
          GlassIconButton(
            icon: CupertinoIcons.arrow_clockwise,
            tooltip: l.refreshCode,
            onPressed: onRefresh,
          ),
      ],
      children: [
        Center(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = math.min(constraints.maxWidth, 290.0);
              return DecoratedBox(
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(34)),
                  shadows: [
                    BoxShadow(
                      color: c.brand[0].withValues(alpha: c.isDark ? 0.45 : 0.25),
                      blurRadius: 40,
                      offset: const Offset(0, 16),
                    ),
                  ],
                ),
                child: SizedBox.square(
                  dimension: side,
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: RepaintBoundary(
                      child: qrData.isEmpty
                          ? const Center(child: Spinner(color: Color(0xFF3A3A48), radius: 13))
                          : QrImageView(
                              data: qrData,
                              padding: EdgeInsets.zero,
                              backgroundColor: Colors.white,
                              errorCorrectionLevel: QrErrorCorrectLevel.M,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: Color(0xFF14142B),
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.circle,
                                color: Color(0xFF14142B),
                              ),
                              semanticsLabel: l.qrSemantics,
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 26),
        Glass(
          child: Row(
            children: [
              if (connected)
                Icon(CupertinoIcons.checkmark_circle_fill, color: c.success, size: 22)
              else
                const Spinner(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(status, style: AppText.subhead.copyWith(color: c.label)),
              ),
            ],
          ),
        ),
        if (deviceName != null) ...[
          const SizedBox(height: 14),
          GlassSection(
            dividerIndent: 60,
            children: [
              GlassRow(
                leading: IconTile(icon: CupertinoIcons.device_phone_portrait, color: c.accent),
                title: deviceName!,
                subtitle: l.visibleAs,
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            StatusPill(label: 'AES-256-GCM', icon: CupertinoIcons.lock_fill, color: c.success),
            StatusPill(label: l.pillNoInternet, icon: CupertinoIcons.wifi_slash, color: c.accent),
            StatusPill(
              label: l.pillCodeRefresh,
              icon: CupertinoIcons.timer,
              color: c.secondaryLabel,
            ),
          ],
        ),
      ],
    );
  }
}

/// Live transfer view.
class TransferPanel extends StatelessWidget {
  const TransferPanel({
    super.key,
    required this.title,
    required this.peerName,
    required this.outgoing,
    required this.fileName,
    required this.fileLabel,
    required this.fileFraction,
    required this.overallFraction,
    required this.overallLabel,
    required this.status,
    required this.speed,
    required this.eta,
    required this.paused,
    required this.onPause,
    required this.onCancel,
    this.queueLabel,
    this.waiting = false,
    this.wifiOff = false,
    this.peerWifiOff = false,
    this.slowLink = false,
  });

  final String title;
  final String peerName;
  final bool outgoing;
  final String fileName;
  final String fileLabel;
  final double fileFraction;
  final double overallFraction;
  final String overallLabel;
  final String status;
  final String speed;
  final String eta;
  final String? queueLabel;
  final bool paused;
  final bool waiting;
  final bool wifiOff;

  /// Wi-Fi is off on the other phone (the link then stays on Bluetooth).
  final bool peerWifiOff;

  /// Throughput looks like Bluetooth although Wi-Fi seems on.
  final bool slowLink;
  final VoidCallback? onPause;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    final width = MediaQuery.sizeOf(context).width;
    final ring = (width * 0.62).clamp(180.0, 260.0);
    final percent = (overallFraction.isFinite ? overallFraction.clamp(0.0, 1.0) : 0.0) * 100;
    return GlassPage(
      title: title,
      largeTitle: false,
      leading: GlassIconButton(
        icon: CupertinoIcons.xmark,
        tooltip: l.cancelTransfer,
        onPressed: onCancel,
      ),
      bottom: Row(
        children: [
          Expanded(
            child: GlassButton(
              label: paused ? l.resume : l.pause,
              icon: paused ? CupertinoIcons.play_fill : CupertinoIcons.pause_fill,
              kind: GlassButtonKind.secondary,
              onPressed: waiting ? null : onPause,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GlassButton(
              label: l.cancel,
              icon: CupertinoIcons.stop_fill,
              kind: GlassButtonKind.destructive,
              onPressed: onCancel,
            ),
          ),
        ],
      ),
      children: [
        _PeerHeader(name: peerName, outgoing: outgoing),
        const SizedBox(height: 22),
        Center(
          child: waiting
              ? PulseHalo(
                  size: ring,
                  color: c.accent,
                  child: Icon(
                    outgoing ? CupertinoIcons.arrow_up : CupertinoIcons.arrow_down,
                    size: 44,
                    color: c.accent,
                  ),
                )
              : ProgressRing(
                  progress: overallFraction,
                  size: ring,
                  child: Padding(
                    padding: EdgeInsets.all(ring * 0.16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${percent.toStringAsFixed(percent >= 10 ? 0 : 1).replaceAll('.', l.decimalSeparator)}%',
                            style: AppText.largeTitle.copyWith(
                              color: c.label,
                              fontSize: 50,
                              fontFeatures: AppText.tabular,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            overallLabel,
                            style: AppText.footnote.copyWith(
                              color: c.secondaryLabel,
                              fontFeatures: AppText.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        Center(
          child: StatusPill(
            label: paused ? l.paused : status,
            icon: paused
                ? CupertinoIcons.pause_circle_fill
                : waiting
                ? CupertinoIcons.hourglass
                : CupertinoIcons.lock_shield_fill,
            color: paused ? c.warning : c.accent,
          ),
        ),
        const SizedBox(height: 22),
        Glass(
          child: Row(
            children: [
              FileGlyph(fileName: fileName.isEmpty ? 'file' : fileName),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName.isEmpty ? l.preparingFile : fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.headline.copyWith(color: c.label),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      fileLabel,
                      style: AppText.footnote.copyWith(
                        color: c.secondaryLabel,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ThinBar(value: fileFraction),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Metrics(
          items: [
            (CupertinoIcons.speedometer, l.speed, speed),
            (CupertinoIcons.timer, l.timeLeft, eta),
            if (queueLabel != null) (CupertinoIcons.square_stack_3d_up, l.files, queueLabel!),
          ],
        ),
        for (final (show, text, icon) in [
          (wifiOff, l.wifiOff, CupertinoIcons.wifi_exclamationmark),
          (peerWifiOff, l.wifiOffPeer, CupertinoIcons.wifi_slash),
          (slowLink, l.slowLink, CupertinoIcons.tortoise_fill),
        ])
          if (show) ...[
            const SizedBox(height: 10),
            // Multi-line card: these hints are sentences and must never be cut off.
            Glass(
              tint: c.warning,
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, color: c.warning, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(text, style: AppText.footnote.copyWith(color: c.label)),
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _PeerHeader extends StatelessWidget {
  const _PeerHeader({required this.name, required this.outgoing});

  final String name;
  final bool outgoing;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Glass(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.brandGradient),
            child: SizedBox.square(
              dimension: 40,
              child: Center(
                child: Text(initial, style: AppText.headline.copyWith(color: Colors.white)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outgoing ? l.sendingTo : l.receivingFrom,
                  style: AppText.caption.copyWith(color: c.secondaryLabel),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headline.copyWith(color: c.label),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: l.connected,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.success,
                boxShadow: [BoxShadow(color: c.success.withValues(alpha: 0.6), blurRadius: 8)],
              ),
              child: const SizedBox.square(dimension: 9),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinBar extends StatelessWidget {
  const _ThinBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final v = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: c.isDark ? const Color(0x1FFFFFFF) : const Color(0x14000000)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: DecoratedBox(decoration: BoxDecoration(gradient: c.brandGradient)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.items});

  final List<(IconData, String, String)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    Widget tile((IconData, String, String) item) => Glass(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.$1, size: 14, color: c.secondaryLabel),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: c.secondaryLabel),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              item.$3,
              maxLines: 1,
              style: AppText.title3.copyWith(color: c.label, fontFeatures: AppText.tabular),
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final perRow = constraints.maxWidth / (scale * 110);
        if (perRow >= items.length) {
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tile(items[i])),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              tile(items[i]),
            ],
          ],
        );
      },
    );
  }
}

/// A file listed on the result screen.
class ResultFile {
  const ResultFile({required this.name, required this.size, this.path});

  final String name;
  final String size;
  final String? path;
}

/// Completion or interruption summary.
class TransferResultPanel extends StatelessWidget {
  const TransferResultPanel({
    super.key,
    required this.completed,
    required this.headline,
    required this.message,
    required this.onDone,
    this.files = const [],
    this.facts = const [],
    this.savedLabel,
    this.onOpen,
    this.detail,
  });

  final bool completed;
  final String headline;
  final String message;

  /// Technical cause, shown small so a report can quote it.
  final String? detail;
  final List<ResultFile> files;
  final List<(IconData, String)> facts;
  final String? savedLabel;
  final VoidCallback onDone;
  final void Function(ResultFile file)? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    final tone = completed ? c.success : c.warning;
    return GlassPage(
      title: completed ? l.complete : l.interrupted,
      largeTitle: false,
      leading: const SizedBox.shrink(),
      bottom: GlassButton(
        label: completed ? l.done : l.backHome,
        icon: completed ? CupertinoIcons.checkmark_alt : CupertinoIcons.house_fill,
        onPressed: onDone,
      ),
      children: [
        const SizedBox(height: 8),
        Center(child: _ResultBadge(completed: completed, color: tone)),
        const SizedBox(height: 22),
        Text(headline, textAlign: TextAlign.center, style: AppText.title1.copyWith(color: c.label)),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.subhead.copyWith(color: c.secondaryLabel),
        ),
        if (detail != null) ...[
          const SizedBox(height: 10),
          SelectableText(
            l.technicalDetails(detail!),
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: c.tertiaryLabel),
          ),
        ],
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final fact in facts) StatusPill(label: fact.$2, icon: fact.$1, color: c.accent),
            ],
          ),
        ],
        if (savedLabel != null) ...[
          const SizedBox(height: 20),
          Glass(
            tint: c.accent,
            child: Row(
              children: [
                Icon(CupertinoIcons.arrow_clockwise_circle_fill, color: c.accent, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(savedLabel!, style: AppText.subhead.copyWith(color: c.label)),
                ),
              ],
            ),
          ),
        ],
        if (files.isNotEmpty) ...[
          const SizedBox(height: 24),
          GlassSection(
            header: files.length == 1 ? l.fileSingle : l.fileCount(files.length),
            dividerIndent: 66,
            children: [
              for (final file in files)
                GlassRow(
                  leading: FileGlyph(fileName: file.name, size: 36),
                  title: file.name,
                  subtitle: file.size,
                  onTap: onOpen != null && file.path != null ? () => onOpen!(file) : null,
                  trailing: onOpen != null && file.path != null
                      ? Text(
                          l.open,
                          style: AppText.subhead.copyWith(
                            color: c.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Icon(
                          CupertinoIcons.checkmark_seal_fill,
                          color: completed ? c.success : c.tertiaryLabel,
                          size: 20,
                        ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge({required this.completed, required this.color});

  final bool completed;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.6, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 650),
    curve: Curves.elasticOut,
    builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.25)!, color],
        ),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 36, offset: const Offset(0, 14)),
        ],
      ),
      child: SizedBox.square(
        dimension: 104,
        child: Icon(
          completed ? CupertinoIcons.checkmark_alt : CupertinoIcons.exclamationmark,
          color: Colors.white,
          size: 54,
        ),
      ),
    ),
  );
}
