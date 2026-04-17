import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/models/notification_model.dart';
import '../../../shared/services/notification_repository.dart';

part 'notification_provider.g.dart';

// ---------------------------------------------------------------------------
// Repository provider
// ---------------------------------------------------------------------------

/// Menyediakan instance [FirestoreNotificationRepository].
///
/// Requirements: 8.4, 8.5, 8.6
@riverpod
FirestoreNotificationRepository notificationRepository(
  NotificationRepositoryRef ref,
) {
  return FirestoreNotificationRepository();
}

// ---------------------------------------------------------------------------
// User notifications stream provider
// ---------------------------------------------------------------------------

/// StreamProvider real-time untuk memantau notifikasi milik pengguna tertentu.
///
/// Diurutkan berdasarkan `createdAt` secara descending (terbaru di atas).
/// Digunakan oleh [NotificationsPage].
///
/// Requirements: 8.4, 8.5
@riverpod
Stream<List<NotificationModel>> userNotifications(
  UserNotificationsRef ref,
  String userId,
) {
  final repository = ref.watch(notificationRepositoryProvider);
  return repository.watchUserNotifications(userId);
}
