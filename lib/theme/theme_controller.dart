import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../services/storage_service.dart';

/// App-wide appearance; changes apply immediately, no restart needed.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);
  static final ThemeController instance = ThemeController._();

  static ThemeMode parse(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  void load() {
    value = parse(StorageService.instance.getSetting(AppConstants.keyThemeMode));
  }

  Future<void> set(ThemeMode mode) async {
    value = mode;
    await StorageService.instance.putSetting(AppConstants.keyThemeMode, mode.name);
  }
}
