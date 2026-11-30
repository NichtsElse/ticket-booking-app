import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/domain/auth_provider.dart';
import '../../events/domain/event_provider.dart';
import '../../notifications/domain/notification_provider.dart';

/// Dashboard penyelenggara acara dengan ringkasan KPI Bento Grid, akses
/// langsung Pemindai QR Tiket, dan daftar acara yang dikelola.
class OrganizerDashboardPage extends ConsumerWidget {
  const OrganizerDashboardPage({super.key});

  Future<void> _onRefresh(WidgetRef ref, String organizerId) async {
    ref.invalidate(organizerEventsProvider(organizerId));
    await ref
        .read(organizerEventsProvider(organizerId).future)
        .catchError((_) => <EventModel>[]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final unreadNotif = user == null
        ? 0
        : ref
                .watch(userNotificationsProvider(user.id))
                .valueOrNull
                ?.where((n) => !n.isRead)
                .length ??
            0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Penyelenggara'),
        actions: [
          IconButton(
            tooltip: 'Pindai QR Tiket',
            onPressed: () => context.push(AppRoutes.pemindaiQr),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: () => context.push(AppRoutes.notifikasi),
            icon: Badge.count(
              count: unreadNotif,
              isLabelVisible: unreadNotif > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: user == null
          ? AppEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Silakan masuk terlebih dahulu',
              actionLabel: 'Masuk',
              onAction: () => context.go(AppRoutes.masuk),
            )
          : _DashboardBody(
              organizerId: user.id,
              onRefresh: () => _onRefresh(ref, user.id),
            ),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push(AppRoutes.buatAcara),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Buat Acara'),
            ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  final String organizerId;
  final Future<void> Function() onRefresh;

  const _DashboardBody({
    required this.organizerId,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(organizerEventsProvider(organizerId));

    return eventsAsync.when(
      loading: () => ResponsiveCenter(
        maxWidth: 980,
        padding: const EdgeInsets.all(16),
        child: ListView.separated(
          itemCount: 4,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, __) => const EventCardSkeleton(),
        ),
      ),
      error: (err, _) => AppErrorState(
        error: err,
        onRetry: () => ref.invalidate(organizerEventsProvider(organizerId)),
      ),
      data: (events) {
        int totalSold = 0;
        int totalQuota = 0;
        double totalRevenue = 0;
        for (final ev in events) {
          for (final tt in ev.ticketTypes) {
            totalSold += tt.sold;
            totalQuota += tt.quota;
            totalRevenue += tt.sold * tt.price;
          }
        }
        final occupancy = totalQuota > 0
            ? ((totalSold / totalQuota) * 100).round()
            : 0;

        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final c = context.appColors;

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ResponsiveCenter(
            maxWidth: 980,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                // ── Quick Actions Banner ──────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => context.push(AppRoutes.pemindaiQr),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('Pindai QR Tiket'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push(AppRoutes.buatAcara),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        label: const Text('Buat Acara'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // ── KPI Bento Grid ────────────────────────────────────────
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 680 ? 4 : 2;
                    return GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 118,
                      ),
                      children: [
                        _KpiCard(
                          icon: Icons.event_available_rounded,
                          label: 'Total Acara',
                          value: '${events.length}',
                          color: cs.primary,
                          bgColor: cs.primaryContainer,
                        ),
                        _KpiCard(
                          icon: Icons.confirmation_number_rounded,
                          label: 'Tiket Terjual',
                          value: '$totalSold',
                          color: c.success,
                          bgColor: c.successContainer,
                        ),
                        _KpiCard(
                          icon: Icons.payments_rounded,
                          label: 'Pendapatan',
                          value: AppFormatters.formatCompactCurrency(
                            totalRevenue,
                          ),
                          color: c.warning,
                          bgColor: c.warningContainer,
                        ),
                        _KpiCard(
                          icon: Icons.pie_chart_rounded,
                          label: 'Okupansi',
                          value: '$occupancy%',
                          color: cs.secondary,
                          bgColor: cs.secondaryContainer,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),

                SectionHeader(
                  title: 'Acara Saya',
                  subtitle: '${events.length} acara terdaftar',
                ),
                const SizedBox(height: 10),

                if (events.isEmpty)
                  AppEmptyState(
                    icon: Icons.event_note_outlined,
                    title: 'Belum ada acara yang dibuat',
                    subtitle:
                        'Mulai buat acara pertama Anda dan pantau penjualan tiket secara real-time.',
                    actionLabel: 'Buat Acara Sekarang',
                    onAction: () => context.push(AppRoutes.buatAcara),
                  )
                else
                  ...events.map((event) {
                    final sold = event.ticketTypes.fold<int>(
                      0,
                      (sum, t) => sum + t.sold,
                    );
                    final quota = event.ticketTypes.fold<int>(
                      0,
                      (sum, t) => sum + t.quota,
                    );
                    final revenue = event.ticketTypes.fold<double>(
                      0,
                      (sum, t) => sum + (t.sold * t.price),
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              context.push('/penyelenggara/acara/${event.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppImage(
                                      imageUrl: event.bannerUrl,
                                      category: event.category,
                                      width: 76,
                                      height: 76,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              StatusBadge.event(
                                                context,
                                                event.status,
                                              ),
                                              const Spacer(),
                                              CategoryBadge(
                                                category: event.category,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            event.name,
                                            style: theme.textTheme.titleMedium,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${AppFormatters.formatShortDate(event.startDate)} • ${event.city}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '$sold / $quota tiket terjual',
                                            style: theme.textTheme.labelMedium,
                                          ),
                                          Text(
                                            AppFormatters.formatCurrency(
                                              revenue,
                                            ),
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(color: cs.primary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => context.push(
                                        '/penyelenggara/acara/${event.id}',
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Kelola'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: theme.textTheme.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
