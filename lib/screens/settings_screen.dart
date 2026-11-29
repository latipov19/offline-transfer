import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;

import '../core/constants/app_constants.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/glass.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  bool _editing = false;
  String _deviceName = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final name = await StorageService.instance.getDeviceName();
    if (!mounted) return;
    setState(() {
      _deviceName = name;
      _nameController.text = name;
    });
  }

  void _startEditing() {
    setState(() {
      _editing = true;
      _nameController.text = _deviceName;
    });
    _nameFocus.requestFocus();
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    await StorageService.instance.setDeviceName(name);
    if (!mounted) return;
    setState(() {
      _deviceName = name;
      _editing = false;
    });
    showGlassToast(
      context,
      'Device name updated',
      icon: CupertinoIcons.checkmark_circle_fill,
      color: context.palette.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return GlassPage(
      title: 'Settings',
      children: [
        GlassSection(
          header: 'This device',
          footer: 'Senders and receivers see this name while pairing.',
          dividerIndent: 60,
          children: [
            if (_editing)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameController,
                        focusNode: _nameFocus,
                        maxLength: 40,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _saveName(),
                        style: AppText.body.copyWith(color: c.label),
                        decoration: const InputDecoration(
                          hintText: 'Device name',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GlassIconButton(
                      icon: CupertinoIcons.xmark,
                      tooltip: 'Cancel editing',
                      size: 40,
                      onPressed: () => setState(() => _editing = false),
                    ),
                    const SizedBox(width: 6),
                    GlassIconButton(
                      icon: CupertinoIcons.checkmark_alt,
                      tooltip: 'Save device name',
                      size: 40,
                      color: c.accent,
                      onPressed: _saveName,
                    ),
                  ],
                ),
              )
            else
              GlassRow(
                leading: IconTile(icon: CupertinoIcons.device_phone_portrait, color: c.accent),
                title: _deviceName,
                subtitle: 'Device name',
                trailing: GlassIconButton(
                  icon: CupertinoIcons.pencil,
                  tooltip: 'Edit device name',
                  size: 36,
                  onPressed: _startEditing,
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Text(
            'Appearance',
            style: AppText.footnote.copyWith(
              color: c.secondaryLabel,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance,
          builder: (context, mode, _) => GlassSegmented<ThemeMode>(
            segments: const [
              (ThemeMode.system, 'System', CupertinoIcons.circle_lefthalf_fill),
              (ThemeMode.light, 'Light', CupertinoIcons.sun_max_fill),
              (ThemeMode.dark, 'Dark', CupertinoIcons.moon_fill),
            ],
            value: mode,
            onChanged: ThemeController.instance.set,
          ),
        ),
        const SizedBox(height: 26),
        GlassSection(
          header: 'Transfers',
          dividerIndent: 60,
          children: [
            GlassRow(
              leading: IconTile(icon: CupertinoIcons.folder_fill, color: c.brand[1]),
              title: 'Saved to',
              subtitle: 'Download/${AppConstants.receivedFolder}',
            ),
            GlassRow(
              leading: IconTile(icon: CupertinoIcons.hand_raised_fill, color: c.brand[0]),
              title: 'Permissions',
              subtitle: 'Bluetooth, Wi-Fi, camera',
              chevron: true,
              onTap: openAppSettings,
            ),
          ],
        ),
        const SizedBox(height: 26),
        GlassSection(
          header: 'About',
          children: const [
            _AboutRow('Version', AppConstants.appVersion),
            _AboutRow('Protocol', 'v${AppConstants.protocolVersion}'),
            _AboutRow('Encryption', 'AES-256-GCM'),
            _AboutRow('Integrity', 'SHA-256 per file'),
            _AboutRow('Transport', 'Wi-Fi Direct · Bluetooth'),
            _AboutRow('Internet', 'Not required'),
          ],
        ),
      ],
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: AppText.body.copyWith(color: c.label)),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppText.body.copyWith(color: c.secondaryLabel),
            ),
          ),
        ],
      ),
    );
  }
}
