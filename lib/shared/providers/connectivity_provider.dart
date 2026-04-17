import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/connectivity_service.dart';

/// Provider yang mengekspos status koneksi internet sebagai stream boolean.
///
/// - `true`  → perangkat online
/// - `false` → perangkat offline
///
/// Menggunakan [StreamProvider] agar UI otomatis di-rebuild saat status
/// koneksi berubah. Nilai awal diambil dari pemeriksaan koneksi saat ini.
final connectivityProvider = StreamProvider<bool>((ref) async* {
  // Pancarkan status koneksi saat ini sebagai nilai pertama
  final isOnline = await ConnectivityService.instance.isCurrentlyOnline();
  yield isOnline;

  // Kemudian terus pantau perubahan koneksi
  yield* ConnectivityService.instance.onlineStatusStream;
});
