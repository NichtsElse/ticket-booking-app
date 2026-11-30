import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Nama Hive box untuk pengaturan aplikasi lokal (tema & mode backend).
const String kAppSettingsBoxName = 'app_settings';
const String _kThemeModeKey = 'theme_mode';

/// Mengelola pilihan tema aplikasi (Sistem / Terang / Gelap) secara persisten.
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(_loadSavedThemeMode());

  static ThemeMode _loadSavedThemeMode() {
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return ThemeMode.system;
    final raw = Hive.box<dynamic>(kAppSettingsBoxName).get(_kThemeModeKey);
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return;
    final box = Hive.box<dynamic>(kAppSettingsBoxName);
    await box.put(_kThemeModeKey, mode.name);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);
