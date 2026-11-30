import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../firebase_options.dart';
import '../theme/theme_provider.dart';

const String _kForceDemoModeKey = 'force_demo_mode';

/// Mengelola preferensi apakah aplikasi dipaksa berjalan di Mode Demo Lokal.
class ForceDemoModeNotifier extends StateNotifier<bool> {
  ForceDemoModeNotifier() : super(_loadInitial());

  static bool _loadInitial() {
    if (!DefaultFirebaseOptions.isConfigured) return true;
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return false;
    final stored =
        Hive.box<dynamic>(kAppSettingsBoxName).get(_kForceDemoModeKey);
    if (stored is bool) return stored;
    return false;
  }

  Future<void> setForceDemoMode(bool value) async {
    if (!DefaultFirebaseOptions.isConfigured && !value) {
      // Tidak dapat beralih ke Firebase jika firebase_options belum dikonfigurasi
      state = true;
      return;
    }
    state = value;
    if (Hive.isBoxOpen(kAppSettingsBoxName)) {
      await Hive.box<dynamic>(kAppSettingsBoxName).put(_kForceDemoModeKey, value);
    }
  }
}

final forceDemoModeProvider =
    StateNotifierProvider<ForceDemoModeNotifier, bool>(
  (ref) => ForceDemoModeNotifier(),
);

/// Bernilai `true` jika aplikasi berjalan menggunakan [LocalDemoStore]
/// (baik karena Firebase belum dikonfigurasi maupun diaktifkan manual).
final isDemoModeProvider = Provider<bool>((ref) {
  if (!DefaultFirebaseOptions.isConfigured) return true;
  return ref.watch(forceDemoModeProvider);
});
