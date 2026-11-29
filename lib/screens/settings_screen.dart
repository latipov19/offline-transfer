import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;

import '../core/constants/app_constants.dart';
import '../l10n/l10n.dart';
import '../l10n/locale_controller.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/glass.dart';
import 'home_screen.dart';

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
      context.l10n.deviceNameUpdated,
      icon: CupertinoIcons.checkmark_circle_fill,
      color: context.palette.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    return GlassPage(
      title: l.settings,
      children: [
        GlassSection(
          header: l.thisDevice,
          footer: l.deviceNameFooter,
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
                        decoration: InputDecoration(hintText: l.deviceName, counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GlassIconButton(
                      icon: CupertinoIcons.xmark,
                      tooltip: l.cancelEditing,
                      size: 40,
                      onPressed: () => setState(() => _editing = false),
                    ),
                    const SizedBox(width: 6),
                    GlassIconButton(
                      icon: CupertinoIcons.checkmark_alt,
                      tooltip: l.saveDeviceName,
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
                subtitle: l.deviceName,
                trailing: GlassIconButton(
                  icon: CupertinoIcons.pencil,
                  tooltip: l.editDeviceName,
                  size: 36,
                  onPressed: _startEditing,
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
        const _LanguageSection(),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Text(
            l.appearance,
            style: AppText.footnote.copyWith(color: c.secondaryLabel, fontWeight: FontWeight.w600),
          ),
        ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance,
          builder: (context, mode, _) => GlassSegmented<ThemeMode>(
            segments: [
              (ThemeMode.system, l.themeSystem, CupertinoIcons.circle_lefthalf_fill),
              (ThemeMode.light, l.themeLight, CupertinoIcons.sun_max_fill),
              (ThemeMode.dark, l.themeDark, CupertinoIcons.moon_fill),
            ],
            value: mode,
            onChanged: ThemeController.instance.set,
          ),
        ),
        const SizedBox(height: 26),
        GlassSection(
          header: l.transfers,
          dividerIndent: 60,
          children: [
            GlassRow(
              leading: IconTile(icon: CupertinoIcons.folder_fill, color: c.brand[1]),
              title: l.savedToLabel,
              subtitle: 'Download/${AppConstants.receivedFolder}',
            ),
            GlassRow(
              leading: IconTile(icon: CupertinoIcons.hand_raised_fill, color: c.brand[0]),
              title: l.permissions,
              subtitle: l.permissionsSubtitle,
              chevron: true,
              onTap: openAppSettings,
            ),
          ],
        ),
        const SizedBox(height: 26),
        GlassSection(
          header: l.about,
          children: [
            _AboutRow(l.version, AppConstants.appVersion),
            _AboutRow(l.protocol, 'v${AppConstants.protocolVersion}'),
            _AboutRow(l.encryption, 'AES-256-GCM'),
            _AboutRow(l.integrity, l.integrityValue),
            _AboutRow(l.transport, 'Wi-Fi Direct · Bluetooth'),
            _AboutRow(l.internet, l.notRequired),
            _AboutRow(l.developer, CreditLine.author),
          ],
        ),
        const CreditLine(),
      ],
    );
  }
}

class _LanguageSection extends StatelessWidget {
  const _LanguageSection();

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    final controller = LocaleController.instance;
    return ValueListenableBuilder<Locale?>(
      valueListenable: controller,
      builder: (context, selected, _) {
        final system = LocaleController.resolve(
          WidgetsBinding.instance.platformDispatcher.locales,
        );
        Widget check(bool on) => AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Icon(CupertinoIcons.checkmark_alt, color: c.accent, size: 22),
        );
        return GlassSection(
          header: l.language,
          dividerIndent: 60,
          children: [
            GlassRow(
              leading: IconTile(icon: CupertinoIcons.globe, color: c.brand[1]),
              title: l.languageSystem,
              subtitle: l.languageCurrent(languageNames[system.languageCode]!),
              trailing: check(selected == null),
              onTap: () => controller.set(null),
            ),
            for (final code in LocaleController.supported)
              GlassRow(
                leading: _LanguageBadge(code: code),
                title: languageNames[code]!,
                trailing: check(selected?.languageCode == code),
                onTap: () => controller.set(Locale(code)),
              ),
          ],
        );
      },
    );
  }
}

class _LanguageBadge extends StatelessWidget {
  const _LanguageBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final color = switch (code) {
      'uz' => const Color(0xFF1EB980),
      'ru' => const Color(0xFF3D7BFF),
      _ => const Color(0xFF8A5CFF),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.18)!, color],
        ),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(9)),
      ),
      child: SizedBox.square(
        dimension: 30,
        child: Center(
          child: Text(
            code.toUpperCase(),
            style: AppText.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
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
          Expanded(child: Text(label, style: AppText.body.copyWith(color: c.label))),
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
