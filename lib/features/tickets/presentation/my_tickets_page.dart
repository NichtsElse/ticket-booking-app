import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../../../features/booking/domain/booking_provider.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';

/// Halaman "Tiket Saya" — menampilkan semua tiket pengguna dikelompokkan
/// berdasarkan status pemesanan dalam 4 tab.
///
/// Requirements: 7.1
class MyTicketsPage extends ConsumerWidget {
  const MyTicketsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final user = authState.valueOrNull;

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Tiket Saya'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go(AppRoutes.beranda),
          ),
          bottom: const TabBar(
            isScrollable: false,
            tabs: [
              Tab(text: 'Menunggu'),
              Tab(text: 'Selesai'),
              Tab(text: 'Dibatalkan'),
            ],
          ),
        ),
        body: _BookingTabView(userId: user.id),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab view — loads bookings once and distributes to each tab
// ---------------------------------------------------------------------------

class _BookingTabView extends ConsumerWidget {
  const _BookingTabView({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(userBookingsProvider(userId));

    return bookingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text(
                'Gagal memuat tiket.',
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
                    ref.invalidate(userBookingsProvider(userId)),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
      data: (bookings) {
        final menunggu = bookings
            .where((b) => b.status == BookingStatus.menungguPembayaran)
            .toList();
        final selesai = bookings
            .where((b) =>
                b.status == BookingStatus.selesai ||
                b.status == BookingStatus.berhasil ||
                b.status == BookingStatus.kadaluarsa)
            .toList();
        final dibatalkan = bookings
            .where((b) =>
                b.status == BookingStatus.dibatalkan ||
                b.status == BookingStatus.gagal)
            .toList();

        return TabBarView(
          children: [
            _PendingBookingList(bookings: menunggu, userId: userId),
            _BookingList(bookings: selesai, emptyLabel: 'Selesai'),
            _BookingList(bookings: dibatalkan, emptyLabel: 'Dibatalkan'),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Booking list per tab
// ---------------------------------------------------------------------------

class _BookingList extends StatelessWidget {
  const _BookingList({
    required this.bookings,
    required this.emptyLabel,
  });

  final List<BookingModel> bookings;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'Tidak ada tiket $emptyLabel.',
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

    return RefreshIndicator(
      onRefresh: () async {},
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: bookings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) =>
            _BookingCard(booking: bookings[index]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pending booking list — tab Menunggu dengan auto-cancel & lanjut bayar
// ---------------------------------------------------------------------------

class _PendingBookingList extends ConsumerWidget {
  const _PendingBookingList({required this.bookings, required this.userId});

  final List<BookingModel> bookings;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.confirmation_number_outlined, size: 64,
                  color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 16),
              Text('Tidak ada tiket Menunggu.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.outline),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(userBookingsProvider(userId)),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: bookings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) =>
            _PendingBookingCard(booking: bookings[index], userId: userId),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pending booking card — countdown + auto-cancel + lanjut bayar
// ---------------------------------------------------------------------------

class _PendingBookingCard extends ConsumerStatefulWidget {
  const _PendingBookingCard({required this.booking, required this.userId});

  final BookingModel booking;
  final String userId;

  @override
  ConsumerState<_PendingBookingCard> createState() => _PendingBookingCardState();
}

class _PendingBookingCardState extends ConsumerState<_PendingBookingCard> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _expired = false;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    final expiresAt = widget.booking.expiresAt;
    if (expiresAt == null) {
      setState(() => _expired = true);
      return;
    }
    _updateRemaining(expiresAt);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateRemaining(expiresAt);
    });
  }

  void _updateRemaining(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative || diff == Duration.zero) {
      setState(() { _remaining = Duration.zero; _expired = true; });
      _timer?.cancel();
      _autoCancel();
    } else {
      setState(() { _remaining = diff; _expired = false; });
    }
  }

  Future<void> _autoCancel() async {
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      final repo = ref.read(bookingRepositoryProvider);
      await repo.cancelBooking(widget.booking.id);
      if (mounted) ref.invalidate(userBookingsProvider(widget.userId));
    } catch (_) {}
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormatter = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    final isUrgent = _remaining.inMinutes < 5;
    final timerColor = _expired ? Colors.red : isUrgent ? Colors.orange : Colors.green;

    if (_expired && _cancelling) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Text('Membatalkan pemesanan...', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nama acara + badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(widget.booking.eventName,
                      style: theme.textTheme.titleMedium,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                _StatusBadge(status: widget.booking.status),
              ],
            ),
            const SizedBox(height: 8),
            _InfoRow(icon: Icons.confirmation_number_outlined,
                text: widget.booking.ticketTypeName),
            const SizedBox(height: 4),
            _InfoRow(icon: Icons.people_outline,
                text: '${widget.booking.quantity} tiket'),
            const SizedBox(height: 4),
            _InfoRow(icon: Icons.calendar_today_outlined,
                text: dateFormatter.format(widget.booking.createdAt)),
            const SizedBox(height: 12),

            // Countdown timer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: timerColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: timerColor.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.timer_outlined, size: 14, color: timerColor),
                  const SizedBox(width: 6),
                  Text(
                    _expired ? 'Waktu habis — dibatalkan' : 'Batas bayar: ${_formatDuration(_remaining)}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: timerColor),
                  ),
                ],
              ),
            ),

            // Tombol lanjut bayar (hanya jika belum expired)
            if (!_expired) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.payment_outlined, size: 16),
                  label: const Text('Lanjut Bayar'),
                  onPressed: () => context.push('/checkout/${widget.booking.id}'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Booking card
// ---------------------------------------------------------------------------

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormatter = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    final isAktif = booking.status == BookingStatus.berhasil;
    final isKadaluarsa = booking.status == BookingStatus.kadaluarsa;
    final dotColor = isAktif
        ? const Color(0xFF057A55)
        : isKadaluarsa
            ? theme.colorScheme.outline.withValues(alpha: 0.4)
            : theme.colorScheme.outline;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          final path = AppRoutes.tiket.replaceFirst(':ticketId', booking.id);
          context.push(path);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Indikator aktif/kadaluarsa
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dotColor,
                        boxShadow: isAktif
                            ? [BoxShadow(color: dotColor.withValues(alpha: 0.5), blurRadius: 6, spreadRadius: 1)]
                            : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      booking.eventName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: isKadaluarsa ? theme.colorScheme.outline : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatusBadge(status: booking.status),
                ],
              ),
              const SizedBox(height: 8),
              _InfoRow(icon: Icons.confirmation_number_outlined, text: booking.ticketTypeName),
              const SizedBox(height: 4),
              _InfoRow(icon: Icons.people_outline, text: '${booking.quantity} tiket'),
              const SizedBox(height: 4),
              _InfoRow(icon: Icons.calendar_today_outlined, text: dateFormatter.format(booking.createdAt)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Info row helper
// ---------------------------------------------------------------------------

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.outline,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Status badge
// ---------------------------------------------------------------------------

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      BookingStatus.berhasil => ('Aktif', const Color(0xFF057A55)),
      BookingStatus.menungguPembayaran => ('Menunggu', const Color(0xFFD97706)),
      BookingStatus.kadaluarsa => ('Selesai', const Color(0xFF6B7280)),
      BookingStatus.dibatalkan => ('Dibatalkan', const Color(0xFFE02424)),
      BookingStatus.gagal => ('Gagal', const Color(0xFFE02424)),
      BookingStatus.selesai => ('Selesai', const Color(0xFF057A55)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
