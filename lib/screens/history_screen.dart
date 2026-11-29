import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';

import '../core/constants/app_constants.dart';
import '../core/permissions/permission_service.dart';
import '../l10n/l10n.dart';
import '../models/transfer_item.dart';
import '../repositories/transfer_repository.dart';
import '../services/transfer_engine.dart';
import '../theme/app_theme.dart';
import '../widgets/file_visuals.dart';
import '../widgets/glass.dart';
import 'send_screen.dart';

enum _Filter { all, sent, received }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Filter _filter = _Filter.all;

  Future<void> _clearFinished() async {
    final l = context.l10n;
    final clear = await showGlassDialog<bool>(
      context: context,
      title: l.clearTitle,
      message: l.clearMessage,
      actions: [
        GlassDialogAction(label: l.cancel, value: false),
        GlassDialogAction(label: l.clear, value: true, isDestructive: true),
      ],
    );
    if (clear == true) await TransferRepository.instance.clearCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    return ValueListenableBuilder<Box<TransferItem>>(
      valueListenable: Hive.box<TransferItem>(AppConstants.transferBox).listenable(),
      builder: (context, box, _) {
        final items = box.values
            .where(
              (item) => switch (_filter) {
                _Filter.all => true,
                _Filter.sent => item.isSender,
                _Filter.received => !item.isSender,
              },
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final groups = <String, List<TransferItem>>{};
        for (final item in items) {
          groups.putIfAbsent(_dayLabel(l, item.createdAt), () => []).add(item);
        }
        return GlassPage(
          title: l.history,
          actions: [
            GlassIconButton(
              icon: CupertinoIcons.trash,
              tooltip: l.clearCompleted,
              onPressed: box.isEmpty ? null : _clearFinished,
            ),
          ],
          children: [
            GlassSegmented<_Filter>(
              segments: [
                (_Filter.all, l.filterAll, null),
                (_Filter.sent, l.filterSent, CupertinoIcons.arrow_up),
                (_Filter.received, l.filterReceived, CupertinoIcons.arrow_down),
              ],
              value: _filter,
              onChanged: (value) => setState(() => _filter = value),
            ),
            const SizedBox(height: 22),
            if (items.isEmpty)
              _EmptyHistory(filtered: box.isNotEmpty)
            else
              for (final entry in groups.entries) ...[
                GlassSection(
                  header: entry.key,
                  dividerIndent: 70,
                  children: [for (final item in entry.value) _HistoryRow(item: item)],
                ),
                const SizedBox(height: 22),
              ],
            if (items.isNotEmpty)
              Text(
                l.swipeHint,
                textAlign: TextAlign.center,
                style: AppText.footnote.copyWith(color: c.tertiaryLabel),
              ),
          ],
        );
      },
    );
  }

  static String _dayLabel(AppLocalizations l, DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final difference = today.difference(day).inDays;
    if (difference == 0) return l.today;
    if (difference == 1) return l.yesterday;
    final pattern = date.year == now.year ? DateFormat.MMMMd(l.localeName) : DateFormat.yMMMMd(l.localeName);
    return pattern.format(date);
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});

  final TransferItem item;

  bool get _canResume => item.isSender && !item.isComplete && item.sourcePath != null;

  bool get _canOpen => !item.isSender && item.isComplete && item.destinationPath != null;

  Future<void> _resume(BuildContext context) async {
    final permission = await PermissionService.instance.requestNearbyPermissions();
    if (!context.mounted) return;
    if (permission != PermissionResult.granted) {
      final l = context.l10n;
      showGlassToast(
        context,
        permission == PermissionResult.locationServiceOff ? l.resumeLocation : l.resumePermissions,
        icon: CupertinoIcons.exclamationmark_triangle_fill,
        color: context.palette.warning,
      );
      return;
    }
    await Navigator.of(context).push(
      CupertinoPageRoute<void>(builder: (_) => SendScreen(resumeTransfer: item)),
    );
  }

  Future<void> _open(BuildContext context) async {
    final path = item.destinationPath!;
    if (!await File(path).exists()) {
      if (context.mounted) {
        showGlassToast(
          context,
          context.l10n.fileMoved,
          icon: CupertinoIcons.exclamationmark_triangle_fill,
          color: context.palette.warning,
        );
      }
      return;
    }
    await OpenFile.open(path);
  }

  Future<void> _delete() async {
    final source = item.sourcePath;
    if (item.isSender && source != null) await NativeFiles.release(source);
    await TransferRepository.instance.deleteTransfer(item.transferId);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    final peer = item.peerDeviceName;
    final direction = item.isSender
        ? (peer == null ? l.directionSent : l.toPeer(peer))
        : (peer == null ? l.directionReceived : l.fromPeer(peer));
    final progress = item.isComplete || item.fileSize == 0
        ? ''
        : ' · ${(item.progress * 100).clamp(0, 100).toStringAsFixed(0)}%';
    final row = GlassRow(
      leading: FileGlyph(fileName: item.fileName, size: 40),
      title: item.fileName,
      subtitle: '$direction · ${l.bytes(item.fileSize)}$progress',
      onTap: _canOpen
          ? () => _open(context)
          : _canResume
          ? () => _resume(context)
          : null,
      trailing: _canResume
          ? Tooltip(
              message: l.resumeTransfer,
              child: Icon(CupertinoIcons.arrow_clockwise_circle_fill, color: c.accent, size: 28),
            )
          : _StatusIcon(status: item.status),
    );
    return Dismissible(
      key: ValueKey(item.transferId),
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: c.danger,
        child: const Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: EdgeInsets.only(right: 24),
            child: Icon(CupertinoIcons.trash_fill, color: Colors.white),
          ),
        ),
      ),
      onDismissed: (_) => _delete(),
      child: row,
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.status});

  final TransferStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final (icon, color) = switch (status) {
      TransferStatus.completed => (CupertinoIcons.checkmark_circle_fill, c.success),
      TransferStatus.failed => (CupertinoIcons.exclamationmark_circle_fill, c.danger),
      TransferStatus.paused => (CupertinoIcons.pause_circle_fill, c.warning),
      TransferStatus.cancelled => (CupertinoIcons.xmark_circle_fill, c.tertiaryLabel),
      _ => (CupertinoIcons.clock_fill, c.accent),
    };
    return Tooltip(
      message: context.l10n.statusLabel(status),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.filtered});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    return Glass(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        children: [
          IconTile(icon: CupertinoIcons.clock, color: c.brand[0], size: 56),
          const SizedBox(height: 16),
          Text(
            filtered ? l.nothingHere : l.noTransfers,
            textAlign: TextAlign.center,
            style: AppText.title3.copyWith(color: c.label),
          ),
          const SizedBox(height: 6),
          Text(
            filtered ? l.tryAnotherFilter : l.noTransfersHint,
            textAlign: TextAlign.center,
            style: AppText.footnote.copyWith(color: c.secondaryLabel),
          ),
        ],
      ),
    );
  }
}
