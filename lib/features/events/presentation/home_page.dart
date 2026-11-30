import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/event_card.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/cart_provider.dart';
import '../../notifications/domain/notification_provider.dart';
import '../domain/event_provider.dart';

/// Halaman utama penemuan acara.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _onRefresh(WidgetRef ref) async {
    ref.invalidate(featuredEventsProvider);
    ref.invalidate(upcomingEventsProvider);
    await Future.wait([
      ref.read(featuredEventsProvider.future).catchError((_) => <EventModel>[]),
      ref.read(upcomingEventsProvider.future).catchError((_) => <EventModel>[]),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final featuredAsync = ref.watch(featuredEventsProvider);
    final upcomingAsync = ref.watch(upcomingEventsProvider);
    final cartCount = ref.watch(cartProvider.select((c) => c.totalQuantity));
    final unreadNotif = user == null
        ? 0
        : ref
                .watch(userNotificationsProvider(user.id))
                .valueOrNull
                ?.where((n) => !n.isRead)
                .length ??
            0;
    final isDemoMode = ref.watch(isDemoModeProvider);

    final theme = Theme.of(context);
    final c = context.appColors;
    final isDark = theme.brightness == Brightness.dark;
    final themeMode = ref.watch(themeModeProvider);

    final greetingName =
        (user?.name.trim().isNotEmpty ?? false) ? user!.name.split(' ').first : 'Sobat';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (MediaQuery.sizeOf(context).width < 768) ...[
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: c.heroGradient),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.confirmation_number_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
            ],
            const Text('TiketKu'),
            if (isDemoMode) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: c.infoContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'DEMO',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.onInfoContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            onPressed: () {
              final next = themeMode == ThemeMode.dark ||
                      (themeMode == ThemeMode.system && isDark)
                  ? ThemeMode.light
                  : ThemeMode.dark;
              ref.read(themeModeProvider.notifier).setThemeMode(next);
            },
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Keranjang belanja',
            onPressed: () => context.push(AppRoutes.keranjang),
            icon: Badge.count(
              count: cartCount,
              isLabelVisible: cartCount > 0,
              child: const Icon(Icons.shopping_cart_outlined),
            ),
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
      body: RefreshIndicator(
        onRefresh: () => _onRefresh(ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // ── Hero Banner & Search Bar ──────────────────────────────────
            SliverToBoxAdapter(
              child: ResponsiveCenter(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: c.heroGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Halo, $greetingName!',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Temukan Acara Seru di Sekitarmu',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Semantics(
                        label: 'Cari acara, artis, atau kota',
                        button: true,
                        child: Material(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () {
                              ref
                                  .read(searchFilterProvider.notifier)
                                  .resetAll();
                              context.go(AppRoutes.cari);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Cari konser, seminar, olahraga, atau kota...',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: c.mutedText),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 20,
                                    color: c.mutedText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Kategori Populer ──────────────────────────────────────────
            SliverToBoxAdapter(
              child: ResponsiveCenter(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'Kategori'),
                    const SizedBox(height: 10),
                    _CategoryChipsRow(
                      onCategoryTap: (category) {
                        final notifier =
                            ref.read(searchFilterProvider.notifier);
                        notifier.resetAll();
                        if (category != null) {
                          notifier.updateCategory(category);
                        }
                        context.go(AppRoutes.cari);
                      },
                    ),
                  ],
                ),
              ),
            ),

            // ── Acara Unggulan ────────────────────────────────────────────
            SliverToBoxAdapter(
              child: ResponsiveCenter(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: SectionHeader(
                  title: 'Acara Unggulan',
                  subtitle: 'Pilihan terbaik minggu ini',
                  actionLabel: 'Lihat Semua',
                  onAction: () {
                    ref.read(searchFilterProvider.notifier).resetAll();
                    context.go(AppRoutes.cari);
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ResponsiveCenter(
                child: featuredAsync.when(
                  data: (events) {
                    if (events.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: AppEmptyState(
                          icon: Icons.event_busy_rounded,
                          title: 'Belum ada acara unggulan',
                        ),
                      );
                    }
                    return SizedBox(
                      height: 316,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        itemCount: events.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final event = events[index];
                          return EventCard(
                            event: event,
                            isHorizontal: true,
                            onTap: () => context.push('/acara/${event.id}'),
                          );
                        },
                      ),
                    );
                  },
                  loading: () => SizedBox(
                    height: 316,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: 3,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, __) =>
                          const EventCardSkeleton(horizontal: true),
                    ),
                  ),
                  error: (error, _) => AppErrorState(
                    error: error,
                    onRetry: () => ref.invalidate(featuredEventsProvider),
                  ),
                ),
              ),
            ),

            // ── Acara Akan Datang ─────────────────────────────────────────
            SliverToBoxAdapter(
              child: ResponsiveCenter(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                child: SectionHeader(
                  title: 'Akan Datang',
                  subtitle: 'Jangan sampai kehabisan tiket',
                  actionLabel: 'Jelajahi',
                  onAction: () {
                    ref.read(searchFilterProvider.notifier).resetAll();
                    context.go(AppRoutes.cari);
                  },
                ),
              ),
            ),
            upcomingAsync.when(
              data: (events) {
                if (events.isEmpty) {
                  return const SliverToBoxAdapter(
                    child: AppEmptyState(
                      icon: Icons.calendar_today_outlined,
                      title: 'Belum ada acara akan datang',
                      subtitle: 'Coba lagi beberapa saat lagi.',
                    ),
                  );
                }

                return SliverToBoxAdapter(
                  child: ResponsiveCenter(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 680;
                        if (!isWide) {
                          return ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: events.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final event = events[index];
                              return EventCard(
                                event: event,
                                onTap: () =>
                                    context.push('/acara/${event.id}'),
                              );
                            },
                          );
                        }
                        final cols = constraints.maxWidth >= 980 ? 3 : 2;
                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: events.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 180,
                          ),
                          itemBuilder: (context, index) {
                            final event = events[index];
                            return EventCard(
                              event: event,
                              onTap: () => context.push('/acara/${event.id}'),
                            );
                          },
                        );
                      },
                    ),
                  ),
                );
              },
              loading: () => SliverToBoxAdapter(
                child: ResponsiveCenter(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: List.generate(
                      3,
                      (_) => const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: EventCardSkeleton(),
                      ),
                    ),
                  ),
                ),
              ),
              error: (error, _) => SliverToBoxAdapter(
                child: AppErrorState(
                  error: error,
                  onRetry: () => ref.invalidate(upcomingEventsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChipsRow extends StatelessWidget {
  final ValueChanged<String?> onCategoryTap;

  const _CategoryChipsRow({required this.onCategoryTap});

  static const _items = [
    (label: 'Semua', value: null, icon: Icons.apps_rounded),
    (label: 'Musik', value: 'musik', icon: Icons.music_note_rounded),
    (label: 'Olahraga', value: 'olahraga', icon: Icons.sports_soccer_rounded),
    (label: 'Teater', value: 'teater', icon: Icons.theater_comedy_rounded),
    (label: 'Seminar', value: 'seminar', icon: Icons.mic_external_on_rounded),
    (label: 'Pameran', value: 'pameran', icon: Icons.palette_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _items.map((item) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              avatar: Icon(item.icon, size: 17, color: cs.primary),
              label: Text(item.label),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              onPressed: () => onCategoryTap(item.value),
            ),
          );
        }).toList(),
      ),
    );
  }
}
