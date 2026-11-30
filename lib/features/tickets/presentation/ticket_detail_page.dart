import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/ticket_model.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../../../shared/services/ticket_pdf_service.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/qr_ticket_pass_card.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/sticky_bottom_bar.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/booking_provider.dart';

/// Halaman detail pemesanan & E-Tiket QR Code dengan carousel pass,
/// ekspor PDF lintas platform, pembatalan, dan fallback offline Hive.
class TicketDetailPage extends ConsumerStatefulWidget {
  final String bookingId;

  const TicketDetailPage({super.key, required this.bookingId});

  @override
  ConsumerState<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends ConsumerState<TicketDetailPage> {
  final PageController _pageController = PageController(viewportFraction: 0.94);
  int _currentPassIndex = 0;
  bool _isExportingPdf = false;
  bool _isCancelling = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(BookingModel booking) async {
    setState(() => _isExportingPdf = true);
    try {
      final service = TicketPdfService();
      final bytes = await service.generateTicketPdfBytes(booking);
      final fileName = service.buildFileName(booking);
      await Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName)],
        subject: 'E-Tiket ${booking.eventName}',
        text: 'E-Tiket resmi untuk ${booking.eventName}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengekspor PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _confirmCancelBooking(BookingModel booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pemesanan?'),
        content: Text(
          booking.status == BookingStatus.berhasil
              ? 'Tiket yang sudah dibatalkan tidak lagi berlaku di pintu masuk. '
                  'Kebijakan pengembalian dana mengikuti syarat penyelenggara (maks. H-24 jam).'
              : 'Pesanan ini akan dibatalkan dan stok tiket akan dilepaskan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tidak'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      await ref.read(bookingRepositoryProvider).cancelBooking(booking.id);
      final user = ref.read(authStateProvider).valueOrNull;
      if (user != null) {
        ref.invalidate(userBookingsProvider(user.id));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pemesanan berhasil dibatalkan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppException.extractMessage(e)),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(watchBookingProvider(widget.bookingId));
    final ticketsAsync = ref.watch(bookingTicketsProvider(widget.bookingId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail E-Tiket'),
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.tiketSaya);
            }
          },
        ),
      ),
      body: bookingAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) {
          final cached = TicketCacheService().getTicket(widget.bookingId);
          if (cached != null) {
            return _buildBody(context, cached, const []);
          }
          return AppErrorState(
            error: err,
            onRetry: () =>
                ref.invalidate(watchBookingProvider(widget.bookingId)),
          );
        },
        data: (booking) => _buildBody(
          context,
          booking,
          ticketsAsync.valueOrNull ?? const [],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    BookingModel booking,
    List<TicketModel> ticketModels,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final codes = booking.ticketCodes;
    final ticketStatusByCode = {for (final t in ticketModels) t.code: t.status};

    final hasUsedTicket =
        ticketModels.any((t) => t.status == TicketStatus.sudahDigunakan);
    final within24Hours = booking.eventDate != null &&
        booking.eventDate!.difference(DateTime.now()) <
            const Duration(hours: 24);
    final isPaid = booking.status == BookingStatus.berhasil;
    final isPending = booking.status == BookingStatus.menungguPembayaran;
    final canCancel = isPending || (isPaid && !hasUsedTicket && !within24Hours);

    return Column(
      children: [
        Expanded(
          child: ResponsiveCenter(
            maxWidth: 680,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                // ── Event & Status Header ─────────────────────────────────
                Card(
                  margin: EdgeInsets.zero,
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
                                style: theme.textTheme.headlineSmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge.booking(context, booking.status),
                          ],
                        ),
                        if (booking.eventDate != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 15,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppFormatters.formatDate(booking.eventDate!),
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ],
                        if (booking.eventLocation != null &&
                            booking.eventLocation!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: c.mutedText,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  booking.eventLocation!,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // ── QR Pass Carousel ──────────────────────────────────────
                if (isPaid && codes.isNotEmpty) ...[
                  SizedBox(
                    height: 492,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: codes.length,
                      onPageChanged: (idx) =>
                          setState(() => _currentPassIndex = idx),
                      itemBuilder: (context, index) {
                        final code = codes[index];
                        final seat = (booking.seatNumbers != null &&
                                index < booking.seatNumbers!.length)
                            ? booking.seatNumbers![index]
                            : null;
                        final status =
                            ticketStatusByCode[code] ?? TicketStatus.aktif;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: QrTicketPassCard(
                              ticketCode: code,
                              eventName: booking.eventName,
                              ticketTypeName: booking.ticketTypeName,
                              index: index + 1,
                              totalCount: codes.length,
                              seatNumber: seat,
                              status: status,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (codes.length > 1) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        codes.length,
                        (i) => Container(
                          width: i == _currentPassIndex ? 20 : 8,
                          height: 8,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i == _currentPassIndex
                                ? cs.primary
                                : c.subtleBorder,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                ],

                // ── Rincian Pembayaran & Pemesan ──────────────────────────
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Informasi Pemesanan',
                          style: theme.textTheme.titleMedium,
                        ),
                        const Divider(height: 20),
                        _DetailIconRow(
                          icon: Icons.confirmation_number_outlined,
                          label: 'Jenis Tiket',
                          value: '${booking.ticketTypeName} (${booking.quantity}×)',
                        ),
                        if (booking.seatNumbers != null &&
                            booking.seatNumbers!.isNotEmpty)
                          _DetailIconRow(
                            icon: Icons.event_seat_outlined,
                            label: 'Kursi',
                            value: booking.seatNumbers!.join(', '),
                          ),
                        _DetailIconRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Pemesan',
                          value: booking.ordererName,
                        ),
                        _DetailIconRow(
                          icon: Icons.email_outlined,
                          label: 'Email',
                          value: booking.ordererEmail,
                        ),
                        _DetailIconRow(
                          icon: Icons.phone_outlined,
                          label: 'Telepon',
                          value: booking.ordererPhone,
                        ),
                        if (booking.paymentMethod != null)
                          _DetailIconRow(
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'Metode Bayar',
                            value: booking.paymentMethod!,
                          ),
                        _DetailIconRow(
                          icon: Icons.payments_outlined,
                          label: 'Total Pembayaran',
                          value: AppFormatters.formatCurrencyOrFree(
                            booking.totalAmount,
                          ),
                          highlight: true,
                        ),
                      ],
                    ),
                  ),
                ),

                if (canCancel) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.danger,
                        side: BorderSide(color: c.danger),
                      ),
                      onPressed: _isCancelling
                          ? null
                          : () => _confirmCancelBooking(booking),
                      icon: _isCancelling
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.danger,
                              ),
                            )
                          : const Icon(Icons.cancel_outlined),
                      label: Text(
                        _isCancelling
                            ? 'Membatalkan...'
                            : 'Batalkan Pemesanan',
                      ),
                    ),
                  ),
                ] else if (isPaid) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.infoContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: c.onInfoContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            hasUsedTicket
                                ? 'Pembatalan tidak tersedia karena tiket sudah digunakan.'
                                : 'Pembatalan ditutup karena kurang dari 24 jam sebelum acara dimulai.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.onInfoContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (isPending || (isPaid && codes.isNotEmpty))
          StickyBottomBar(
            child: SizedBox(
              width: double.infinity,
              child: isPending
                  ? ElevatedButton.icon(
                      onPressed: () =>
                          context.push('/pembayaran/${booking.id}'),
                      icon: const Icon(Icons.payment_rounded),
                      label: const Text('Lanjutkan Pembayaran'),
                    )
                  : ElevatedButton.icon(
                      onPressed:
                          _isExportingPdf ? null : () => _exportPdf(booking),
                      icon: _isExportingPdf
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(
                        _isExportingPdf
                            ? 'Menyiapkan PDF...'
                            : 'Unduh / Bagikan E-Tiket PDF',
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}

class _DetailIconRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  const _DetailIconRow({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.appColors.mutedText),
          const SizedBox(width: 10),
          SizedBox(
            width: 122,
            child: Text(
              label,
              style: theme.textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (highlight
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.bodyMedium)
                  ?.copyWith(
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlight ? cs.primary : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
