import 'package:flutter/widgets.dart';

import '../core/constants/app_constants.dart';
import '../services/storage_service.dart';

/// App language: null follows the phone; changes apply immediately.
class LocaleController extends ValueNotifier<Locale?> {
  LocaleController._() : super(null);
  static final LocaleController instance = LocaleController._();

  static const supported = ['uz', 'ru', 'en'];
  static const fallback = Locale('en');

  void load() {
    final code = StorageService.instance.getSetting(AppConstants.keyLanguage);
    value = supported.contains(code) ? Locale(code!) : null;
  }

  Future<void> set(Locale? locale) async {
    value = locale;
    await StorageService.instance.putSetting(
      AppConstants.keyLanguage,
      locale?.languageCode ?? 'system',
    );
  }

  /// First phone language the app speaks, else English.
  static Locale resolve(List<Locale>? preferred) {
    for (final locale in preferred ?? const <Locale>[]) {
      if (supported.contains(locale.languageCode)) return Locale(locale.languageCode);
    }
    return fallback;
  }
}
