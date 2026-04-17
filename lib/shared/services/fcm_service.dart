import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

// ---------------------------------------------------------------------------
// Background message handler — harus top-level function
// ---------------------------------------------------------------------------

/// Handler pesan FCM saat aplikasi di background / terminated.
///
/// Fungsi ini dipanggil oleh Firebase Messaging di isolate terpisah,
/// sehingga harus berupa top-level function (bukan method kelas).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Tidak perlu inisialisasi Firebase di sini karena sudah dilakukan di main().
  // Handler ini hanya untuk logging; notifikasi ditampilkan otomatis oleh sistem.
  debugPrint('[FCM] Pesan background diterima: ${message.messageId}');
}

// ---------------------------------------------------------------------------
// FcmService
// ---------------------------------------------------------------------------

/// Layanan Firebase Cloud Messaging untuk mengelola notifikasi push.
///
/// Menangani tiga skenario pengiriman notifikasi:
/// - **Foreground**: aplikasi aktif → tampilkan notifikasi lokal
/// - **Background tap**: pengguna mengetuk notifikasi saat app di background → navigasi
/// - **Terminated state**: pengguna membuka app via notifikasi → navigasi
///
/// Gunakan [FcmService.instance] untuk mengakses singleton.
class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// ID channel notifikasi Android untuk pemesanan tiket.
  static const String _channelId = 'ticket_booking';

  /// Nama channel notifikasi Android yang ditampilkan di pengaturan sistem.
  static const String _channelName = 'Pemesanan Tiket';

  /// Deskripsi channel notifikasi Android.
  static const String _channelDescription =
      'Notifikasi untuk pemesanan tiket, pengingat acara, dan informasi penting lainnya.';

  /// ID notifikasi lokal yang digunakan untuk menampilkan pesan foreground.
  static const int _foregroundNotificationId = 1001;

  bool _initialized = false;

  // ─── Inisialisasi ─────────────────────────────────────────────────────────

  /// Menginisialisasi FCM service.
  ///
  /// Harus dipanggil setelah Firebase diinisialisasi dan pengguna sudah masuk.
  /// Memanggil metode ini lebih dari sekali tidak akan melakukan apa-apa.
  ///
  /// Parameter:
  /// - [context]: BuildContext untuk keperluan navigasi awal
  /// - [router]: GoRouter instance untuk navigasi deep link
  Future<void> initialize(BuildContext context, GoRouter router) async {
    if (_initialized) return;
    _initialized = true;

    // 1. Daftarkan background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // 2. Inisialisasi flutter_local_notifications
    await _initLocalNotifications(router);

    // 3. Minta izin notifikasi dari pengguna
    await _requestPermission();

    // 4. Konfigurasi opsi foreground untuk iOS
    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // 5. Ambil dan simpan FCM token
    await _saveFcmToken();

    // 6. Pantau pembaruan token
    _messaging.onTokenRefresh.listen(_onTokenRefresh);

    // 7. Pasang listener pesan foreground
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);

    // 8. Pasang listener ketuk notifikasi saat app di background
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _handleNotificationNavigation(message, router),
    );

    // 9. Periksa pesan awal (app dibuka dari terminated state via notifikasi)
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      // Tunda navigasi hingga frame pertama selesai dirender
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleNotificationNavigation(initialMessage, router);
      });
    }
  }

  // ─── Izin Notifikasi ──────────────────────────────────────────────────────

  /// Meminta izin notifikasi dari pengguna.
  Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    debugPrint(
      '[FCM] Status izin notifikasi: ${settings.authorizationStatus}',
    );
  }

  // ─── Inisialisasi Notifikasi Lokal ────────────────────────────────────────

  /// Menginisialisasi plugin flutter_local_notifications.
  Future<void> _initLocalNotifications(GoRouter router) async {
    // Konfigurasi Android
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

    // Konfigurasi iOS/macOS
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false, // Sudah diminta via FirebaseMessaging
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        // Pengguna mengetuk notifikasi lokal
        final payload = details.payload;
        if (payload != null && payload.isNotEmpty) {
          router.push(payload);
        }
      },
    );

    // Buat notification channel Android dengan prioritas tinggi
    if (!kIsWeb && Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }
  }

  // ─── Manajemen Token FCM ──────────────────────────────────────────────────

  /// Mengambil token FCM dan menyimpannya ke Firestore.
  Future<void> _saveFcmToken() async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) {
        debugPrint('[FCM] Pengguna belum masuk, token tidak disimpan.');
        return;
      }

      // Untuk web, gunakan VAPID key jika tersedia
      final token = kIsWeb
          ? await _messaging.getToken(
              vapidKey: null, // Ganti dengan VAPID key dari Firebase Console
            )
          : await _messaging.getToken();

      if (token == null) {
        debugPrint('[FCM] Token FCM tidak tersedia.');
        return;
      }

      await _updateTokenInFirestore(userId, token);
      debugPrint('[FCM] Token FCM berhasil disimpan.');
    } catch (e) {
      debugPrint('[FCM] Gagal menyimpan token FCM: $e');
    }
  }

  /// Callback saat token FCM diperbarui oleh Firebase.
  Future<void> _onTokenRefresh(String newToken) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;

      await _updateTokenInFirestore(userId, newToken);
      debugPrint('[FCM] Token FCM diperbarui.');
    } catch (e) {
      debugPrint('[FCM] Gagal memperbarui token FCM: $e');
    }
  }

  /// Menyimpan atau memperbarui token FCM di dokumen pengguna di Firestore.
  Future<void> _updateTokenInFirestore(String userId, String token) async {
    await _firestore.collection('users').doc(userId).update({
      'fcmToken': token,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // ─── Handler Pesan ────────────────────────────────────────────────────────

  /// Dipanggil saat pesan FCM diterima saat aplikasi di foreground.
  Future<void> _onForegroundMessage(RemoteMessage message) async {
    debugPrint('[FCM] Pesan foreground diterima: ${message.messageId}');
    await showLocalNotification(message);
  }

  // ─── Notifikasi Lokal ─────────────────────────────────────────────────────

  /// Menampilkan notifikasi lokal dari pesan FCM yang diterima di foreground.
  ///
  /// Menggunakan judul dan isi dari [message.notification], dengan fallback
  /// ke data payload jika notification null.
  Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ??
        message.data['title'] as String? ??
        'Pemesanan Tiket';
    final body = notification?.body ??
        message.data['body'] as String? ??
        '';

    // Payload untuk navigasi saat notifikasi diketuk
    final route = message.data['route'] as String?;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    await _localNotifications.show(
      _foregroundNotificationId,
      title,
      body,
      notificationDetails,
      payload: route,
    );
  }

  // ─── Navigasi ─────────────────────────────────────────────────────────────

  /// Menangani navigasi deep link dari notifikasi FCM.
  ///
  /// Membaca field `route` dari [message.data] dan menavigasi ke rute tersebut
  /// menggunakan [router]. Jika field `route` tidak ada, tidak melakukan apa-apa.
  void _handleNotificationNavigation(RemoteMessage message, GoRouter router) {
    final route = message.data['route'] as String?;
    if (route != null && route.isNotEmpty) {
      debugPrint('[FCM] Navigasi ke rute: $route');
      router.push(route);
    }
  }
}
