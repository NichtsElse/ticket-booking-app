import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/providers/connectivity_provider.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/booking_provider.dart';

/// Halaman daftar tiket & riwayat pemesanan dengan 4 tab status jelas
/// dan dukungan akses tiket offline melalui Hive cache.
class MyTicketsPage extends ConsumerWidget {
  const MyTicketsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final isOnline = ref.watch(connectivityProvider).valueOrNull ?? true;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tiket Saya'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Aktif'),
              Tab(text: 'Menunggu'),
              Tab(text: 'Selesai'),
              Tab(text: 'Dibatalkan'),
            ],
          ),
        ),
        body: user == null
            ? AppEmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Silakan masuk terlebih dahulu',
                actionLabel: 'Masuk',
                onAction: () => context.go(AppRoutes.masuk),
              )
            : _MyTicketsBody(userId: user.id, isOnline: isOnline),
      ),
    );
  }
}

class _MyTicketsBody extends ConsumerWidget {
  final String userId;
  final bool isOnline;

  const _MyTicketsBody({required this.userId, required this.isOnline});

  Future<void> _onRefresh(WidgetRef ref) async {
    ref.invalidate(userBookingsProvider(userId));
    await ref
        .read(userBookingsProvider(userId).future)
        .catchError((_) => <BookingModel>[]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(userBookingsProvider(userId));

    return bookingsAsync.when(
      loading: () => ResponsiveCenter(
        maxWidth: 780,
        padding: const EdgeInsets.all(16),
        child: ListView.separated(
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, __) => const EventCardSkeleton(),
        ),
      ),
      error: (err, _) {
        final cached = TicketCacheService().getAllTickets(userId: userId);
        if (!isOnline && cached.isNotEmpty) {
          return _buildTabViews(context, ref, cached, isOfflineFallback: true);
        }
        return AppErrorState(
          error: err,
          onRetry: () => ref.invalidate(userBookingsProvider(userId)),
        );
      },
      data: (bookings) {
        final cached = TicketCacheService().getAllTickets(userId: userId);
        final list = (!isOnline && bookings.isEmpty && cached.isNotEmpty)
            ? cached
            : bookings;
        return _buildTabViews(context, ref, list);
      },
    );
  }

  Widget _buildTabViews(
    BuildContext context,
    WidgetRef ref,
    List<BookingModel> bookings, {
    bool isOfflineFallback = false,
  }) {
    final active = bookings
        .where((b) => b.status == BookingStatus.berhasil)
        .toList();
    final pending = bookings
        .where((b) => b.status == BookingStatus.menungguPembayaran)
        .toList();
    final completed = bookings
        .where((b) => b.status == BookingStatus.selesai)
        .toList();
    final cancelled = bookings
        .where(
          (b) =>
              b.status == BookingStatus.dibatalkan ||
              b.status == BookingStatus.kadaluarsa ||
              b.status == BookingStatus.gagal,
        )
        .toList();

    return Column(
      children: [
        if (isOfflineFallback)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: context.appColors.infoContainer,
            child: Text(
              'Menampilkan tiket aktif yang tersimpan secara offline.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.appColors.onInfoContainer,
                  ),
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: ResponsiveCenter(
            maxWidth: 780,
            child: TabBarView(
              children: [
                _BookingTabList(
                  bookings: active,
                  emptyIcon: Icons.confirmation_number_outlined,
                  emptyTitle: 'Belum ada tiket aktif',
                  emptySubtitle:
                      'Tiket yang sudah dibayar akan muncul di sini dan tersedia secara offline.',
                  onRefresh: () => _onRefresh(ref),
                ),
                _BookingTabList(
                  bookings: pending,
                  emptyIcon: Icons.schedule_rounded,
                  emptyTitle: 'Tidak ada pesanan menunggu pembayaran',
                  emptySubtitle:
                      'Pesanan yang belum dibayar akan tampil di sini.',
                  onRefresh: () => _onRefresh(ref),
                ),
                _BookingTabList(
                  bookings: completed,
                  emptyIcon: Icons.verified_outlined,
                  emptyTitle: 'Belum ada acara yang selesai',
                  emptySubtitle: 'Riwayat acara yang telah dihadiri tampil di sini.',
                  onRefresh: () => _onRefresh(ref),
                ),
                _BookingTabList(
                  bookings: cancelled,
                  emptyIcon: Icons.cancel_outlined,
                  emptyTitle: 'Tidak ada pesanan dibatalkan',
                  emptySubtitle:
                      'Pesanan yang dibatalkan atau kadaluarsa akan muncul di sini.',
                  onRefresh: () => _onRefresh(ref),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BookingTabList extends StatelessWidget {
  final List<BookingModel> bookings;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final Future<void> Function() onRefresh;

  const _BookingTabList({
    required this.bookings,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            AppEmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              subtitle: emptySubtitle,
              actionLabel: 'Jelajahi Acara',
              onAction: () => context.go(AppRoutes.cari),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        itemCount: bookings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _BookingCard(booking: bookings[index]),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  final BookingModel booking;

  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final isPending = booking.status == BookingStatus.menungguPembayaran;
    final isActive = booking.status == BookingStatus.berhasil;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/tiket/${booking.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      booking.eventName,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge.booking(context, booking.status),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.confirmation_number_outlined,
                    size: 15,
                    color: cs.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${booking.ticketTypeName} • ${booking.quantity} tiket'
                      '${booking.seatNumbers != null && booking.seatNumbers!.isNotEmpty ? ' (Kursi ${booking.seatNumbers!.join(', ')})' : ''}',
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.schedule_rounded, size: 15, color: c.mutedText),
                  const SizedBox(width: 6),
                  Text(
                    AppFormatters.formatDate(
                      booking.eventDate ?? booking.createdAt,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppFormatters.formatCurrencyOrFree(booking.totalAmount),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isPending)
                    ElevatedButton(
                      onPressed: () => context.push('/pembayaran/${booking.id}'),
                      child: const Text('Lanjut Bayar'),
                    )
                  else if (isActive)
                    OutlinedButton.icon(
                      onPressed: () => context.push('/tiket/${booking.id}'),
                      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('Lihat QR'),
                    )
                  else
                    TextButton(
                      onPressed: () => context.push('/tiket/${booking.id}'),
                      child: const Text('Lihat Detail'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
