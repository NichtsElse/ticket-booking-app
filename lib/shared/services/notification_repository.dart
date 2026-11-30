import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/exceptions/app_exception.dart';
import '../models/notification_model.dart';
import 'local_demo_store.dart';

/// Interface abstrak untuk operasi data notifikasi pengguna.
abstract class NotificationRepository {
  Future<List<NotificationModel>> getUserNotifications(String userId);

  Stream<List<NotificationModel>> watchUserNotifications(String userId);

  Future<void> markAsRead(String notificationId);

  Future<void> markAllAsRead(String userId);
}

/// Implementasi [NotificationRepository] berbasis [LocalDemoStore] (Mode Demo Gratis).
class DemoNotificationRepository implements NotificationRepository {
  final LocalDemoStore _store;

  DemoNotificationRepository({LocalDemoStore? store})
      : _store = store ?? LocalDemoStore.instance;

  @override
  Future<List<NotificationModel>> getUserNotifications(String userId) async {
    return _store.getUserNotifications(userId);
  }

  @override
  Stream<List<NotificationModel>> watchUserNotifications(String userId) {
    return _store.watchUserNotifications(userId);
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    _store.markNotificationRead(notificationId);
  }

  @override
  Future<void> markAllAsRead(String userId) async {
    _store.markAllNotificationsRead(userId);
  }
}

/// Implementasi [NotificationRepository] menggunakan Cloud Firestore (Spark Free Tier).
class FirestoreNotificationRepository implements NotificationRepository {
  final FirebaseFirestore _firestore;

  FirestoreNotificationRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<NotificationModel>> getUserNotifications(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();

      final notifications = snapshot.docs
          .map((doc) => NotificationModel.fromFirestore(doc))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notifications;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil notifikasi.');
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat mengambil notifikasi.');
    }
  }

  @override
  Stream<List<NotificationModel>> watchUserNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final notifications = snapshot.docs
          .map((doc) => NotificationModel.fromFirestore(doc))
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notifications;
    }).handleError((Object error) {
      if (error is FirebaseException) {
        throw ServerException(error.message ?? 'Gagal memantau notifikasi.');
      }
      throw const ServerException('Terjadi kesalahan saat memantau notifikasi.');
    });
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } on FirebaseException catch (e) {
      throw ServerException(
        e.message ?? 'Gagal menandai notifikasi sebagai dibaca.',
      );
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat memperbarui notifikasi.',
      );
    }
  }

  @override
  Future<void> markAllAsRead(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();
      if (snapshot.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw ServerException(
        e.message ?? 'Gagal menandai semua notifikasi sebagai dibaca.',
      );
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat memperbarui notifikasi.',
      );
    }
  }
}
