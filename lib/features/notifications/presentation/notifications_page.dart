import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../features/auth/domain/auth_provider.dart';
import '../../../features/notifications/domain/notification_provider.dart';
import '../../../shared/models/notification_model.dart';

/// Halaman Notifikasi — menampilkan riwayat semua notifikasi pengguna
/// dari koleksi `notifications` di Firestore secara real-time.
///
/// Requirements: 8.4, 8.5, 8.6
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return _NotificationsView(userId: user.id);
  }
}

// ---------------------------------------------------------------------------
// Main view — watches the stream and builds the scaffold
// ---------------------------------------------------------------------------

class _NotificationsView extends ConsumerWidget {
  const _NotificationsView({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(userNotificationsProvider(userId));

    return notificationsAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Notifikasi')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Notifikasi')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(
                  'Gagal memuat notifikasi.',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () =>
                      ref.invalidate(userNotificationsProvider(userId)),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (notifications) {
        final hasUnread = notifications.any((n) => !n.isRead);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifikasi'),
            actions: [
              if (hasUnread)
                TextButton(
                  onPressed: () =>
                      _markAllAsRead(ref, userId, notifications),
                  child: const Text('Tandai Semua Dibaca'),
                ),
            ],
          ),
          body: notifications.isEmpty
              ? _EmptyState()
              : _NotificationList(
                  notifications: notifications,
                  userId: userId,
                ),
        );
      },
    );
  }

  Future<void> _markAllAsRead(
    WidgetRef ref,
    String userId,
    List<NotificationModel> notifications,
  ) async {
    final repository = ref.read(notificationRepositoryProvider);
    final unread = notifications.where((n) => !n.isRead).toList();
    for (final notification in unread) {
      await repository.markAsRead(notification.id);
    }
  }
}

// ---------------------------------------------------------------------------
// Notification list
// ---------------------------------------------------------------------------

class _NotificationList extends StatelessWidget {
  const _NotificationList({
    required this.notifications,
    required this.userId,
  });

  final List<NotificationModel> notifications;
  final String userId;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: notifications.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) =>
          _NotificationItem(notification: notifications[index]),
    );
  }
}

// ---------------------------------------------------------------------------
// Individual notification item
// ---------------------------------------------------------------------------

class _NotificationItem extends ConsumerWidget {
  const _NotificationItem({required this.notification});

  final NotificationModel notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final (icon, iconColor) = _iconForType(notification.type);
    final isUnread = !notification.isRead;

    return InkWell(
      onTap: () => _onTap(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Unread indicator dot
            SizedBox(
              width: 8,
              child: isUnread
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF1A56DB),
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
            // Type icon
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isUnread
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.body,
                    style: theme.textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatRelativeTime(notification.createdAt),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onTap(BuildContext context, WidgetRef ref) async {
    // Mark as read
    if (!notification.isRead) {
      final repository = ref.read(notificationRepositoryProvider);
      await repository.markAsRead(notification.id);
    }

    // Navigate to target route if available
    if (notification.targetRoute != null && context.mounted) {
      context.push(notification.targetRoute!);
    }
  }

  /// Returns the icon and color for a given notification type.
  (IconData, Color) _iconForType(String type) {
    return switch (type) {
      'booking_success' => (Icons.check_circle, const Color(0xFF057A55)),
      'event_reminder' => (Icons.alarm, const Color(0xFF1A56DB)),
      'event_cancelled' => (Icons.cancel, const Color(0xFFE02424)),
      _ => (Icons.notifications, const Color(0xFF6B7280)),
    };
  }

  /// Formats a [DateTime] as a human-readable relative time string in
  /// Bahasa Indonesia.
  String _formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays == 1) return 'Kemarin';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return DateFormat('dd MMM yyyy', 'id_ID').format(dateTime);
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_outlined,
              size: 72,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada notifikasi.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
