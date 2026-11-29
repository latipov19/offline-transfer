import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:open_file/open_file.dart';

import '../core/constants/app_constants.dart';
import '../core/permissions/permission_service.dart';
import '../core/utils/app_utils.dart';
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
    final clear = await showGlassDialog<bool>(
      context: context,
      title: 'Clear finished transfers?',
      message: 'Only the list is cleared. Received files stay on this phone.',
      actions: const [
        GlassDialogAction(label: 'Cancel', value: false),
        GlassDialogAction(label: 'Clear', value: true, isDestructive: true),
      ],
    );
    if (clear == true) await TransferRepository.instance.clearCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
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
          groups.putIfAbsent(_dayLabel(item.createdAt), () => []).add(item);
        }
        return GlassPage(
          title: 'History',
          actions: [
            GlassIconButton(
              icon: CupertinoIcons.trash,
              tooltip: 'Clear completed',
              onPressed: box.isEmpty ? null : _clearFinished,
            ),
          ],
          children: [
            GlassSegmented<_Filter>(
              segments: const [
                (_Filter.all, 'All', null),
                (_Filter.sent, 'Sent', CupertinoIcons.arrow_up),
                (_Filter.received, 'Received', CupertinoIcons.arrow_down),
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
                  children: [
                    for (final item in entry.value) _HistoryRow(item: item),
                  ],
                ),
                const SizedBox(height: 22),
              ],
            if (items.isNotEmpty)
              Text(
                'Swipe a transfer to the left to remove it.',
                textAlign: TextAlign.center,
                style: AppText.footnote.copyWith(color: c.tertiaryLabel),
              ),
          ],
        );
      },
    );
  }

  static String _dayLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final difference = today.difference(day).inDays;
    if (difference == 0) return 'Today';
    if (difference == 1) return 'Yesterday';
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', //
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    final label = '${months[date.month - 1]} ${date.day}';
    return date.year == now.year ? label : '$label, ${date.year}';
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.item});

  final TransferItem item;

  bool get _canResume =>
      item.isSender && !item.isComplete && item.sourcePath != null;

  bool get _canOpen =>
      !item.isSender && item.isComplete && item.destinationPath != null;

  Future<void> _resume(BuildContext context) async {
    final permission = await PermissionService.instance.requestNearbyPermissions();
    if (!context.mounted) return;
    if (permission != PermissionResult.granted) {
      showGlassToast(
        context,
        permission == PermissionResult.locationServiceOff
            ? 'Turn on Location to discover the receiver'
            : 'Nearby, Bluetooth and camera access are needed to resume',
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
          'This file was moved or deleted',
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
    final peer = item.peerDeviceName;
    final direction = item.isSender
        ? (peer == null ? 'Sent' : 'To $peer')
        : (peer == null ? 'Received' : 'From $peer');
    final progress = item.isComplete || item.fileSize == 0
        ? ''
        : ' · ${(item.progress * 100).clamp(0, 100).toStringAsFixed(0)}%';
    final row = GlassRow(
      leading: FileGlyph(fileName: item.fileName, size: 40),
      title: item.fileName,
      subtitle: '$direction · ${formatBytes(item.fileSize)}$progress',
      onTap: _canOpen
          ? () => _open(context)
          : _canResume
          ? () => _resume(context)
          : null,
      trailing: _canResume
          ? Tooltip(
              message: 'Resume transfer',
              child: Icon(CupertinoIcons.arrow_clockwise_circle_fill, color: c.accent, size: 28),
            )
          : _StatusDot(status: item.status),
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

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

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
      message: status.statusLabel,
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
    return Glass(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        children: [
          IconTile(icon: CupertinoIcons.clock, color: c.brand[0], size: 56),
          const SizedBox(height: 16),
          Text(
            filtered ? 'Nothing here' : 'No transfers yet',
            textAlign: TextAlign.center,
            style: AppText.title3.copyWith(color: c.label),
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Try another filter.'
                : 'Files you send or receive will appear here.',
            textAlign: TextAlign.center,
            style: AppText.footnote.copyWith(color: c.secondaryLabel),
          ),
        ],
      ),
    );
  }
}
