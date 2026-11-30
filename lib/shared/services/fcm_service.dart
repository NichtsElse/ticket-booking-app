import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FCM] Pesan background diterima: ${message.messageId}');
}

/// Layanan Firebase Cloud Messaging (hanya aktif saat mode Firebase terkonfigurasi).
class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  static const String _channelId = 'ticket_booking';
  static const String _channelName = 'Pemesanan Tiket';
  static const String _channelDescription =
      'Notifikasi untuk pemesanan tiket, pengingat acara, dan informasi penting lainnya.';
  static const String _vapidKey =
      String.fromEnvironment('FIREBASE_VAPID_KEY', defaultValue: '');

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;

  Future<void> initialize(BuildContext context, GoRouter router) async {
    if (_initialized) return;
    // Pada Web tanpa VAPID key, lewati inisialisasi FCM agar tidak error
    if (kIsWeb && _vapidKey.isEmpty) {
      debugPrint('[FCM] Web VAPID key belum diset, melewati inisialisasi FCM.');
      return;
    }

    _initialized = true;

    try {
      final messaging = FirebaseMessaging.instance;

      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
        await _initLocalNotifications(router);
      }

      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!kIsWeb) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      await _saveFcmToken(messaging);

      _tokenRefreshSub = messaging.onTokenRefresh.listen(_onTokenRefresh);
      _onMessageSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => _handleNotificationNavigation(message, router),
      );

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleNotificationNavigation(initialMessage, router);
        });
      }
    } catch (e) {
      debugPrint('[FCM] Inisialisasi dilewati: $e');
      _initialized = false;
    }
  }

  /// Melepas semua listener dan menghapus token FCM user saat logout.
  Future<void> reset({String? clearTokenForUserId}) async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
    _tokenRefreshSub = null;
    _onMessageSub = null;
    _onOpenedSub = null;
    _initialized = false;

    if (clearTokenForUserId != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(clearTokenForUserId)
            .update({
          'fcmToken': null,
          'updatedAt': Timestamp.fromDate(DateTime.now()),
        });
      } catch (_) {
        // Abaikan error saat membersihkan token
      }
    }
  }

  Future<void> _initLocalNotifications(GoRouter router) async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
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
        final payload = details.payload;
        if (payload != null && payload.isNotEmpty) {
          router.push(payload);
        }
      },
    );

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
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

  Future<void> _saveFcmToken(FirebaseMessaging messaging) async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      final token = kIsWeb
          ? await messaging.getToken(
              vapidKey: _vapidKey.isNotEmpty ? _vapidKey : null,
            )
          : await messaging.getToken();

      if (token == null) return;
      await _updateTokenInFirestore(userId, token);
    } catch (e) {
      debugPrint('[FCM] Gagal menyimpan token FCM: $e');
    }
  }

  Future<void> _onTokenRefresh(String newToken) async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;
      await _updateTokenInFirestore(userId, newToken);
    } catch (e) {
      debugPrint('[FCM] Gagal memperbarui token FCM: $e');
    }
  }

  Future<void> _updateTokenInFirestore(String userId, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      'fcmToken': token,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    await showLocalNotification(message);
  }

  Future<void> showLocalNotification(RemoteMessage message) async {
    if (kIsWeb) return;
    final notification = message.notification;
    final title = notification?.title ??
        message.data['title'] as String? ??
        'Pemesanan Tiket';
    final body =
        notification?.body ?? message.data['body'] as String? ?? '';
    final route = message.data['route'] as String?;

    const androidDetails = AndroidNotificationDetails(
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
    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    final notificationId =
        DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _localNotifications.show(
      notificationId,
      title,
      body,
      notificationDetails,
      payload: route,
    );
  }

  void _handleNotificationNavigation(RemoteMessage message, GoRouter router) {
    final route = message.data['route'] as String?;
    if (route != null && route.isNotEmpty) {
      router.push(route);
    }
  }
}
