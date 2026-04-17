import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/notification_model.dart';
import '../../core/exceptions/app_exception.dart';

/// Interface abstrak untuk operasi data notifikasi pengguna.
abstract class NotificationRepository {
  /// Mengambil semua notifikasi milik pengguna tertentu.
  ///
  /// Diurutkan berdasarkan `createdAt` secara descending.
  Future<List<NotificationModel>> getUserNotifications(String userId);

  /// Stream real-time untuk memantau notifikasi pengguna.
  Stream<List<NotificationModel>> watchUserNotifications(String userId);

  /// Menandai notifikasi sebagai sudah dibaca.
  ///
  /// Throws [ServerException] jika notifikasi tidak ditemukan.
  Future<void> markAsRead(String notificationId);
}

/// Implementasi [NotificationRepository] menggunakan Cloud Firestore.
///
/// Koleksi Firestore: `notifications/{notificationId}`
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
          .toList();
      notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notifications;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil notifikasi.');
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat mengambil notifikasi.');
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
              .toList();
          notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return notifications;
        })
        .handleError((Object error) {
      if (error is FirebaseException) {
        throw ServerException(
            error.message ?? 'Gagal memantau notifikasi.');
      }
      throw ServerException('Terjadi kesalahan saat memantau notifikasi.');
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
          e.message ?? 'Gagal menandai notifikasi sebagai dibaca.');
    } catch (e) {
      throw ServerException(
          'Terjadi kesalahan saat memperbarui notifikasi.');
    }
  }
}
