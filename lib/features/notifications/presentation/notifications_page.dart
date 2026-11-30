import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/notification_model.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../auth/domain/auth_provider.dart';
import '../domain/notification_provider.dart';

/// Halaman riwayat notifikasi pengguna dengan batch "Baca Semua",
/// shimmer loading, dan navigasi deep link.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _markingAll = false;

  Future<void> _markAllAsRead(String userId) async {
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationRepositoryProvider).markAllAsRead(userId);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _onTapNotification(NotificationModel notif) async {
    if (!notif.isRead) {
      await ref.read(notificationRepositoryProvider).markAsRead(notif.id);
    }
    if (!mounted) return;
    final route = notif.targetRoute;
    if (route != null && route.isNotEmpty) {
      context.push(route);
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'booking_success':
        return Icons.confirmation_number_rounded;
      case 'event_cancelled':
        return Icons.event_busy_rounded;
      case 'event_updated':
        return Icons.edit_calendar_rounded;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifikasi')),
        body: AppEmptyState(
          icon: Icons.notifications_off_outlined,
          title: 'Silakan masuk terlebih dahulu',
          actionLabel: 'Masuk',
          onAction: () => context.go(AppRoutes.masuk),
        ),
      );
    }

    final notifsAsync = ref.watch(userNotificationsProvider(user.id));
    final hasUnread =
        notifsAsync.valueOrNull?.any((n) => !n.isRead) ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markingAll ? null : () => _markAllAsRead(user.id),
              child: Text(_markingAll ? 'Menandai...' : 'Baca Semua'),
            ),
        ],
      ),
      body: notifsAsync.when(
        loading: () => ResponsiveCenter(
          maxWidth: 740,
          padding: const EdgeInsets.all(16),
          child: ListView.separated(
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, __) =>
                const AppShimmer(width: double.infinity, height: 86),
          ),
        ),
        error: (err, _) => AppErrorState(
          error: err,
          onRetry: () => ref.invalidate(userNotificationsProvider(user.id)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const AppEmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Belum ada notifikasi',
              subtitle:
                  'Informasi tiket, pembayaran, dan pengingat acara akan muncul di sini.',
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(userNotificationsProvider(user.id));
            },
            child: ResponsiveCenter(
              maxWidth: 740,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final n = list[index];
                  final theme = Theme.of(context);
                  final cs = theme.colorScheme;

                  return Card(
                    margin: EdgeInsets.zero,
                    color: n.isRead
                        ? cs.surface
                        : cs.primaryContainer.withValues(alpha: 0.28),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _onTapNotification(n),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: n.isRead
                                  ? cs.surfaceContainerHigh
                                  : cs.primaryContainer,
                              child: Icon(
                                _iconForType(n.type),
                                color: n.isRead
                                    ? context.appColors.mutedText
                                    : cs.onPrimaryContainer,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          n.title,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: n.isRead
                                                ? FontWeight.w600
                                                : FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (!n.isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: cs.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    n.body,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    AppFormatters.formatDate(n.createdAt),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
