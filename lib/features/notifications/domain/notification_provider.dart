import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/services/notification_repository.dart';

part 'notification_provider.g.dart';

@riverpod
NotificationRepository notificationRepository(
  NotificationRepositoryRef ref,
) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo
      ? DemoNotificationRepository()
      : FirestoreNotificationRepository();
}

@riverpod
Stream<List<NotificationModel>> userNotifications(
  UserNotificationsRef ref,
  String userId,
) {
  final repository = ref.watch(notificationRepositoryProvider);
  return repository.watchUserNotifications(userId);
}
