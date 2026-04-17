import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Service untuk mendeteksi dan memantau status koneksi internet.
///
/// Menggunakan `connectivity_plus` untuk mendengarkan perubahan koneksi
/// secara real-time dan mengekspos stream status online/offline.
///
/// Catatan: Di platform Web, `connectivity_plus` tidak dapat mendeteksi
/// status koneksi secara akurat (selalu mengembalikan `none`). Oleh karena
/// itu, di Web kita selalu menganggap perangkat online dan membiarkan
/// browser menangani error jaringan secara native.
class ConnectivityService {
  ConnectivityService._();

  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();

  /// Stream yang memancarkan `true` saat perangkat online, `false` saat offline.
  ///
  /// Di Web selalu memancarkan `true` karena `connectivity_plus` tidak
  /// mendukung deteksi koneksi yang akurat di browser.
  Stream<bool> get onlineStatusStream {
    if (kIsWeb) {
      // Di Web, kembalikan stream yang selalu online.
      return Stream.value(true).asBroadcastStream();
    }
    // connectivity_plus v6+ mengembalikan List<ConnectivityResult>
    return _connectivity.onConnectivityChanged.map(_isOnlineFromList);
  }

  /// Memeriksa status koneksi saat ini secara async.
  ///
  /// Di Web selalu mengembalikan `true`.
  Future<bool> isCurrentlyOnline() async {
    if (kIsWeb) return true;
    final results = await _connectivity.checkConnectivity();
    return _isOnlineFromList(results);
  }

  /// Mengonversi `List<ConnectivityResult>` menjadi nilai boolean online/offline.
  bool _isOnlineFromList(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }
}
