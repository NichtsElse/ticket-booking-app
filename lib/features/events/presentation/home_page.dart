import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/router/app_router.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/widgets/event_card.dart';
import '../domain/event_provider.dart';

/// Halaman beranda aplikasi pemesanan tiket.
///
/// Menampilkan:
/// - Section "Acara Unggulan" — horizontal scroll
/// - Section "Acara Akan Datang" — vertical list
/// - Section "Jelajahi Kategori" — grid chips kategori
///
/// Fitur:
/// - Skeleton loading saat data dimuat
/// - Pull-to-refresh menggunakan [RefreshIndicator]
/// - Bottom navigation bar ke Beranda, Tiket, dan Profil
///
/// Requirements: 3.1, 3.6, 12.1, 12.8
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _currentIndex = 0;

  /// Daftar kategori acara yang tersedia.
  static const List<_CategoryItem> _categories = [
    _CategoryItem(label: 'Musik', icon: Icons.music_note_outlined, value: 'musik'),
    _CategoryItem(label: 'Olahraga', icon: Icons.sports_soccer_outlined, value: 'olahraga'),
    _CategoryItem(label: 'Teater', icon: Icons.theater_comedy_outlined, value: 'teater'),
    _CategoryItem(label: 'Seminar', icon: Icons.school_outlined, value: 'seminar'),
    _CategoryItem(label: 'Pameran', icon: Icons.museum_outlined, value: 'pameran'),
  ];

  /// Memuat ulang semua provider acara.
  Future<void> _onRefresh() async {
    ref.invalidate(featuredEventsProvider);
    ref.invalidate(upcomingEventsProvider);
    await Future.delayed(const Duration(milliseconds: 300));
  }

  void _onNavTap(int index) {
    switch (index) {
      case 0:
        setState(() => _currentIndex = 0);
        break;
      case 1:
        context.push(AppRoutes.tiketSaya);
        break;
      case 2:
        context.push(AppRoutes.profil);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authAsync = ref.watch(authStateProvider);
    final user = authAsync.valueOrNull;
    final isPenyelenggara = user?.role == UserRole.penyelenggara || user?.role == UserRole.admin;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Beranda'),
        actions: [
          if (isPenyelenggara)
            Semantics(
              label: 'Dasbor Penyelenggara',
              button: true,
              child: IconButton(
                icon: const Icon(Icons.dashboard_outlined),
                tooltip: 'Dasbor Penyelenggara',
                onPressed: () => context.push(AppRoutes.penyelenggara),
              ),
            ),
          Semantics(
            label: 'Keranjang',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.shopping_cart_outlined),
              tooltip: 'Keranjang',
              onPressed: () => context.push(AppRoutes.keranjang),
            ),
          ),
          Semantics(
            label: 'Cari acara',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.search_outlined),
              tooltip: 'Cari acara',
              onPressed: () => context.push(AppRoutes.cari),
            ),
          ),
          Semantics(
            label: 'Notifikasi',
            button: true,
            child: IconButton(
              icon: const Icon(Icons.notifications_outlined),
              tooltip: 'Notifikasi',
              onPressed: () => context.push(AppRoutes.notifikasi),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onNavTap,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.confirmation_number_outlined),
            activeIcon: Icon(Icons.confirmation_number),
            label: 'Tiket Saya',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outlined),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Section: Acara Unggulan ──────────────────────────────────
              _SectionHeader(
                title: 'Acara Unggulan',
                onLihatSemua: () => context.push(AppRoutes.cari),
              ),
              _FeaturedEventsSection(
                onEventTap: (id) => context.push('/acara/$id'),
              ),
              const SizedBox(height: 8),

              // ── Section: Acara Akan Datang ───────────────────────────────
              _SectionHeader(
                title: 'Acara Akan Datang',
                onLihatSemua: () => context.push(AppRoutes.cari),
              ),
              _UpcomingEventsSection(
                onEventTap: (id) => context.push('/acara/$id'),
              ),
              const SizedBox(height: 8),

              // ── Section: Jelajahi Kategori ───────────────────────────────
              _SectionHeader(
                title: 'Jelajahi Kategori',
              ),
              _CategoryGrid(
                categories: _categories,
                onCategoryTap: (value) => context.push(AppRoutes.cari),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section header
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.onLihatSemua,
  });

  final String title;
  final VoidCallback? onLihatSemua;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: theme.textTheme.headlineSmall,
          ),
          if (onLihatSemua != null)
            Semantics(
              label: 'Lihat semua $title',
              button: true,
              child: TextButton(
                onPressed: onLihatSemua,
                child: Text(
                  'Lihat Semua',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Featured events section (horizontal scroll)
// ---------------------------------------------------------------------------

class _FeaturedEventsSection extends ConsumerWidget {
  const _FeaturedEventsSection({required this.onEventTap});

  final void Function(String id) onEventTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featuredAsync = ref.watch(featuredEventsProvider);

    return featuredAsync.when(
      loading: () => _FeaturedSkeleton(),
      error: (error, _) => _ErrorWidget(
        message: 'Gagal memuat acara unggulan.',
        onRetry: () => ref.invalidate(featuredEventsProvider),
      ),
      data: (events) {
        if (events.isEmpty) {
          return const _EmptySection(
            message: 'Belum ada acara unggulan saat ini.',
          );
        }
        return SizedBox(
          height: 300,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return EventCard(
                event: event,
                isHorizontal: true,
                onTap: () => onEventTap(event.id),
              );
            },
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Upcoming events section (vertical list)
// ---------------------------------------------------------------------------

class _UpcomingEventsSection extends ConsumerWidget {
  const _UpcomingEventsSection({required this.onEventTap});

  final void Function(String id) onEventTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcomingAsync = ref.watch(upcomingEventsProvider);

    return upcomingAsync.when(
      loading: () => _VerticalSkeleton(),
      error: (error, _) => _ErrorWidget(
        message: 'Gagal memuat acara akan datang.',
        onRetry: () => ref.invalidate(upcomingEventsProvider),
      ),
      data: (events) {
        if (events.isEmpty) {
          return const _EmptySection(
            message: 'Belum ada acara akan datang.',
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: events.length > 5 ? 5 : events.length,
            itemBuilder: (context, index) {
              final event = events[index];
              return EventCard(
                event: event,
                isHorizontal: false,
                onTap: () => onEventTap(event.id),
              );
            },
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Category grid
// ---------------------------------------------------------------------------

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.categories,
    required this.onCategoryTap,
  });

  final List<_CategoryItem> categories;
  final void Function(String value) onCategoryTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: categories.map((cat) {
          return Semantics(
            label: 'Kategori ${cat.label}',
            button: true,
            child: ActionChip(
              avatar: Icon(
                cat.icon,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              label: Text(
                cat.label,
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              backgroundColor: theme.colorScheme.primaryContainer,
              side: BorderSide.none,
              onPressed: () => onCategoryTap(cat.value),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Skeleton loading widgets
// ---------------------------------------------------------------------------

/// Skeleton untuk section featured events (horizontal).
class _FeaturedSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 300,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 3,
        itemBuilder: (context, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey.shade300,
            highlightColor: Colors.grey.shade100,
            child: Container(
              width: 220,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image placeholder
                  Container(
                    height: 130,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Badge placeholder
                        Container(
                          height: 18,
                          width: 60,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Title placeholder
                        Container(
                          height: 14,
                          width: double.infinity,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 14,
                          width: 140,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 8),
                        // Date placeholder
                        Container(
                          height: 12,
                          width: 120,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        // Location placeholder
                        Container(
                          height: 12,
                          width: 100,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 8),
                        // Price placeholder
                        Container(
                          height: 14,
                          width: 90,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Skeleton untuk section upcoming events (vertical).
class _VerticalSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: List.generate(3, (index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey.shade300,
            highlightColor: Colors.grey.shade100,
            child: Container(
              height: 110,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  // Image placeholder
                  Container(
                    width: 110,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  // Info placeholder
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            height: 14,
                            width: double.infinity,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            height: 12,
                            width: 120,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 12,
                            width: 100,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helper widgets
// ---------------------------------------------------------------------------

/// Widget pesan error dengan tombol coba lagi.
class _ErrorWidget extends StatelessWidget {
  const _ErrorWidget({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          Icon(
            Icons.error_outline,
            color: theme.colorScheme.error,
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

/// Widget pesan kosong.
class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Center(
        child: Text(
          message,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Data class untuk kategori
// ---------------------------------------------------------------------------

class _CategoryItem {
  const _CategoryItem({
    required this.label,
    required this.icon,
    required this.value,
  });

  final String label;
  final IconData icon;
  final String value;
}
