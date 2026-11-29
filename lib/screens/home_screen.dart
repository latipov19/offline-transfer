import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../core/constants/app_constants.dart';
import '../core/permissions/permission_service.dart';
import '../core/utils/app_utils.dart';
import '../models/transfer_item.dart';
import '../theme/app_theme.dart';
import '../widgets/file_visuals.dart';
import '../widgets/glass.dart';
import 'history_screen.dart';
import 'receive_screen.dart';
import 'send_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;

  Future<void> _start(bool isSender) async {
    if (_busy) return;
    _busy = true;
    try {
      final result = await PermissionService.instance.requestNearbyPermissions(
        needsCamera: isSender,
        needsStorage: !isSender,
      );
      if (!mounted) return;
      switch (result) {
        case PermissionResult.permanentlyDenied:
          await _explainPermissions();
          return;
        case PermissionResult.denied:
          showGlassToast(
            context,
            'Nearby, Bluetooth and Wi-Fi access are needed to find the other device',
            icon: CupertinoIcons.exclamationmark_triangle_fill,
            color: context.palette.warning,
          );
          return;
        case PermissionResult.locationServiceOff:
          showGlassToast(
            context,
            'Turn on Location so this phone can discover nearby devices',
            icon: CupertinoIcons.location_slash_fill,
            color: context.palette.warning,
          );
          return;
        case PermissionResult.granted:
          await Navigator.of(context).push(
            CupertinoPageRoute<void>(
              builder: (_) =>
                  isSender ? const SendScreen() : const ReceiveScreen(),
            ),
          );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _explainPermissions() async {
    final open = await showGlassDialog<bool>(
      context: context,
      title: 'Permissions needed',
      message:
          'Offline Transfer uses Bluetooth, Wi-Fi and the camera to pair devices. '
          'Enable them in Settings.',
      actions: const [
        GlassDialogAction(label: 'Not now', value: false),
        GlassDialogAction(label: 'Open Settings', value: true, isDefault: true),
      ],
    );
    if (open == true) await openAppSettings();
  }

  void _open(Widget page) =>
      Navigator.of(context)
          .push(CupertinoPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Scaffold(
      backgroundColor: c.base,
      body: AuroraBackground(
        child: SafeArea(
          bottom: false,
          child: PageContent(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Row(
                        children: [
                          const AppLogo(size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppConstants.appName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.headline.copyWith(
                                    color: c.label,
                                  ),
                                ),
                                Text(
                                  'Ready · no internet needed',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.footnote.copyWith(
                                    color: c.secondaryLabel,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          GlassIconButton(
                            icon: CupertinoIcons.gear_alt_fill,
                            tooltip: 'Settings',
                            onPressed: () => _open(const SettingsScreen()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 34),
                      Text(
                        'Share anything.\nAt full speed.',
                        style: AppText.largeTitle.copyWith(
                          color: c.label,
                          fontSize: 38,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Device to device over Wi-Fi Direct. Encrypted, verified, any size.',
                        style: AppText.subhead.copyWith(
                          color: c.secondaryLabel,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _ActionCard(
                        title: 'Send',
                        subtitle: 'Pick files, then scan the receiver’s code',
                        icon: CupertinoIcons.arrow_up,
                        primary: true,
                        onTap: () => _start(true),
                      ),
                      const SizedBox(height: 14),
                      _ActionCard(
                        title: 'Receive',
                        subtitle: 'Show a code to the sending device',
                        icon: CupertinoIcons.arrow_down,
                        onTap: () => _start(false),
                      ),
                      const SizedBox(height: 30),
                      _RecentTransfers(
                        onOpenHistory: () => _open(const HistoryScreen()),
                      ),
                      const SizedBox(height: 26),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          StatusPill(
                            label: 'AES-256-GCM',
                            icon: CupertinoIcons.lock_fill,
                            color: c.success,
                          ),
                          StatusPill(
                            label: 'SHA-256 verified',
                            icon: CupertinoIcons.checkmark_seal_fill,
                            color: c.accent,
                          ),
                          StatusPill(
                            label: 'Resumes after drops',
                            icon: CupertinoIcons.arrow_clockwise,
                            color: c.secondaryLabel,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Fills leftover height so the credit sits at the bottom on tall
                // screens and simply follows the content on short ones.
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _Credit(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        32,
        20,
        MediaQuery.paddingOf(context).bottom + 18,
      ),
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Created by '),
            TextSpan(
              text: 'Latipov',
              style: TextStyle(
                color: c.secondaryLabel,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: AppText.footnote.copyWith(
          color: c.tertiaryLabel,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final foreground = primary ? Colors.white : c.label;
    final secondary = primary
        ? Colors.white.withValues(alpha: 0.82)
        : c.secondaryLabel;
    return Glass(
      onTap: onTap,
      semanticLabel: title,
      radius: 30,
      padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
      gradient: primary ? c.brandGradient : null,
      strong: !primary,
      elevation: primary ? 22 : 0,
      child: Row(
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: primary
                  ? Colors.white.withValues(alpha: 0.22)
                  : c.accent.withValues(alpha: 0.16),
              shape: const CircleBorder(),
            ),
            child: SizedBox.square(
              dimension: 52,
              child: Icon(
                icon,
                size: 26,
                color: primary ? Colors.white : c.accent,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.title2.copyWith(color: foreground)),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: AppText.footnote.copyWith(color: secondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(CupertinoIcons.chevron_forward, size: 18, color: secondary),
        ],
      ),
    );
  }
}

class _RecentTransfers extends StatelessWidget {
  const _RecentTransfers({required this.onOpenHistory});

  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return ValueListenableBuilder<Box<TransferItem>>(
      valueListenable: Hive.box<TransferItem>(AppConstants.transferBox)
          .listenable(),
      builder: (context, box, _) {
        final recent = box.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return GlassSection(
          header: 'Recent',
          dividerIndent: recent.isEmpty ? 16 : 66,
          children: [
            for (final item in recent.take(3))
              GlassRow(
                leading: FileGlyph(fileName: item.fileName, size: 36),
                title: item.fileName,
                subtitle:
                    '${item.isSender ? 'Sent' : 'Received'} · ${formatBytes(item.fileSize)}'
                    ' · ${item.statusLabel}',
                onTap: onOpenHistory,
              ),
            GlassRow(
              leading: IconTile(
                icon: CupertinoIcons.clock_fill,
                color: c.brand[0],
              ),
              title: 'Transfer history',
              subtitle: recent.isEmpty ? 'Nothing sent or received yet' : null,
              chevron: true,
              onTap: onOpenHistory,
            ),
          ],
        );
      },
    );
  }
}
