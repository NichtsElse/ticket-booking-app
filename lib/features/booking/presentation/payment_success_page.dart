import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/services/ticket_pdf_service.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/qr_ticket_pass_card.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../domain/booking_provider.dart';

/// Halaman konfirmasi setelah pembayaran berhasil beserta e-tiket QR Code
/// dan ekspor PDF lintas platform.
class PaymentSuccessPage extends ConsumerStatefulWidget {
  final String bookingId;
  final List<String>? batchIds;

  const PaymentSuccessPage({
    super.key,
    required this.bookingId,
    this.batchIds,
  });

  @override
  ConsumerState<PaymentSuccessPage> createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends ConsumerState<PaymentSuccessPage> {
  final PageController _pageController = PageController(viewportFraction: 0.94);
  int _currentTicketIndex = 0;
  bool _isExportingPdf = false;

  List<String> get _effectiveIds =>
      (widget.batchIds != null && widget.batchIds!.isNotEmpty)
          ? widget.batchIds!
          : [widget.bookingId];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _exportPdf(List<BookingModel> bookings) async {
    setState(() => _isExportingPdf = true);
    try {
      final service = TicketPdfService();
      final files = <XFile>[];
      for (final b in bookings) {
        if (b.ticketCodes.isEmpty) continue;
        final bytes = await service.generateTicketPdfBytes(b);
        final fileName = service.buildFileName(b);
        files.add(XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName));
      }
      if (files.isEmpty) return;
      await Share.shareXFiles(
        files,
        subject: 'E-Tiket ${bookings.first.eventName}',
        text: 'E-Tiket resmi untuk ${bookings.first.eventName}',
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

  @override
  Widget build(BuildContext context) {
    final asyncList = [
      for (final id in _effectiveIds) ref.watch(watchBookingProvider(id)),
    ];
    final firstError = asyncList.cast<AsyncValue<BookingModel>?>().firstWhere(
          (a) => a!.hasError,
          orElse: () => null,
        );
    final isLoading = asyncList.any((a) => a.isLoading && !a.hasValue);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(AppRoutes.tiketSaya);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pembayaran Berhasil'),
          leading: IconButton(
            tooltip: 'Ke Tiket Saya',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.go(AppRoutes.tiketSaya),
          ),
        ),
        body: firstError != null
            ? AppErrorState(
                error: firstError.error!,
                onRetry: () {
                  for (final id in _effectiveIds) {
                    ref.invalidate(watchBookingProvider(id));
                  }
                },
              )
            : isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildContent(
                    context,
                    asyncList.map((a) => a.requireValue).toList(),
                  ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<BookingModel> bookings) {
    final booking = bookings.first;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;

    final passEntries = <({BookingModel booking, String code, String? seat})>[];
    for (final b in bookings) {
      for (var i = 0; i < b.ticketCodes.length; i++) {
        final seat = (b.seatNumbers != null && i < b.seatNumbers!.length)
            ? b.seatNumbers![i]
            : null;
        passEntries.add((booking: b, code: b.ticketCodes[i], seat: seat));
      }
    }

    final totalPaid = bookings.fold<double>(0.0, (sum, b) => sum + b.totalAmount);
    final totalQty = bookings.fold<int>(0, (sum, b) => sum + b.quantity);

    return ResponsiveCenter(
      maxWidth: 680,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // ── Celebration Card ────────────────────────────────────────────
          Card(
            margin: EdgeInsets.zero,
            color: c.successContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.success,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Pembayaran Berhasil!',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: c.onSuccessContainer,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    bookings.length > 1
                        ? '$totalQty E-Tiket untuk ${bookings.length} pesanan sudah aktif dan siap digunakan.'
                        : 'E-Tiket untuk ${booking.eventName} sudah aktif dan siap digunakan.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.onSuccessContainer,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // ── QR Pass Carousel ────────────────────────────────────────────
          if (passEntries.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      'Tiket Sedang Disiapkan',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 492,
              child: PageView.builder(
                controller: _pageController,
                itemCount: passEntries.length,
                onPageChanged: (idx) =>
                    setState(() => _currentTicketIndex = idx),
                itemBuilder: (context, index) {
                  final entry = passEntries[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: QrTicketPassCard(
                        ticketCode: entry.code,
                        eventName: entry.booking.eventName,
                        ticketTypeName: entry.booking.ticketTypeName,
                        index: index + 1,
                        totalCount: passEntries.length,
                        seatNumber: entry.seat,
                        status: TicketStatus.aktif,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (passEntries.length > 1) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  passEntries.length,
                  (i) => Container(
                    width: i == _currentTicketIndex ? 20 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _currentTicketIndex
                          ? cs.primary
                          : c.subtleBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),

          // ── Ringkasan Transaksi ─────────────────────────────────────────
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Detail Transaksi', style: theme.textTheme.titleMedium),
                  const Divider(height: 18),
                  _InfoRow(
                    label: 'ID Pesanan',
                    value: bookings.map((b) => b.id).join(', '),
                  ),
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Jenis Tiket',
                    value: bookings.length > 1
                        ? bookings
                            .map((b) => '${b.ticketTypeName} (${b.quantity}×)')
                            .join(', ')
                        : '${booking.ticketTypeName} (${booking.quantity}×)',
                  ),
                  if (booking.paymentMethod != null) ...[
                    const SizedBox(height: 6),
                    _InfoRow(
                      label: 'Metode Bayar',
                      value: booking.paymentMethod!,
                    ),
                  ],
                  const SizedBox(height: 6),
                  _InfoRow(
                    label: 'Total Dibayar',
                    value: AppFormatters.formatCurrencyOrFree(totalPaid),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // ── Action Buttons ──────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isExportingPdf || passEntries.isEmpty
                  ? null
                  : () => _exportPdf(bookings),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.go(AppRoutes.tiketSaya),
                  child: const Text('Lihat Tiket Saya'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.go(AppRoutes.beranda),
                  child: const Text('Ke Beranda'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: context.appColors.mutedText,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
