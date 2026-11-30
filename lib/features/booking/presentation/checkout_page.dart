import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/sticky_bottom_bar.dart';
import '../domain/booking_provider.dart';

/// Halaman ringkasan checkout sebelum pembayaran dengan countdown 15 menit.
class CheckoutPage extends ConsumerStatefulWidget {
  final String bookingId;
  final List<String>? batchIds;

  const CheckoutPage({
    super.key,
    required this.bookingId,
    this.batchIds,
  });

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  DateTime? _expiresAt;
  bool _expiredDialogShown = false;

  List<String> get _effectiveIds =>
      (widget.batchIds != null && widget.batchIds!.isNotEmpty)
          ? widget.batchIds!
          : [widget.bookingId];

  String get _idsQuery =>
      _effectiveIds.length > 1 ? '?ids=${_effectiveIds.join(',')}' : '';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _ensureCountdown(DateTime? expiresAt) {
    if (expiresAt == null || _expiresAt == expiresAt) return;
    _expiresAt = expiresAt;
    _timer?.cancel();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateRemaining();
    });
  }

  void _updateRemaining() {
    if (_expiresAt == null || !mounted) return;
    final diff = _expiresAt!.difference(DateTime.now());
    setState(() {
      _remaining = diff.isNegative ? Duration.zero : diff;
    });
    if (diff.isNegative) {
      _timer?.cancel();
      _showExpiredDialogOnce();
    }
  }

  void _showExpiredDialogOnce() {
    if (_expiredDialogShown || !mounted) return;
    _expiredDialogShown = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Waktu Pemesanan Habis'),
        content: const Text(
          'Batas waktu 15 menit telah berakhir dan stok tiket telah dikembalikan. Silakan ulangi pemesanan.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              if (mounted) context.go(AppRoutes.beranda);
            },
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }

  String _formatCountdown(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkout'),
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
              : Builder(
                  builder: (context) {
                    final bookings = asyncList.map((a) => a.requireValue).toList();
                    final booking = bookings.first;
                    final allPaid = bookings.every(
                      (b) => b.status == BookingStatus.berhasil,
                    );
                    final anyExpired = bookings.any(
                      (b) =>
                          b.status == BookingStatus.kadaluarsa || b.isExpired,
                    );

                    if (allPaid) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          context.go(
                            '/pembayaran-berhasil/${booking.id}$_idsQuery',
                          );
                        }
                      });
                    } else if (anyExpired) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _showExpiredDialogOnce();
                      });
                    } else {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _ensureCountdown(booking.expiresAt);
                      });
                    }

                    return _buildBody(context, bookings);
                  },
                ),
    );
  }

  Widget _buildBody(BuildContext context, List<BookingModel> bookings) {
    final booking = bookings.first;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final isUrgent = _remaining.inMinutes < 3;
    final subtotal = bookings.fold<double>(
      0.0,
      (sum, b) => sum + (b.pricePerTicket * b.quantity),
    );
    final serviceFee = bookings.fold<double>(0.0, (sum, b) => sum + b.serviceFee);
    final grandTotal = bookings.fold<double>(0.0, (sum, b) => sum + b.totalAmount);
    final canPay = bookings.any(
      (b) => b.status == BookingStatus.menungguPembayaran && !b.isExpired,
    );

    return Column(
      children: [
        // ── Progress Stepper ──────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border(bottom: BorderSide(color: c.subtleBorder)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StepChip(label: '1. Keranjang', active: false, done: true),
              SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 18),
              SizedBox(width: 8),
              _StepChip(label: '2. Checkout', active: true, done: false),
              SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 18),
              SizedBox(width: 8),
              _StepChip(label: '3. Bayar', active: false, done: false),
            ],
          ),
        ),

        Expanded(
          child: ResponsiveCenter(
            maxWidth: 740,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (canPay && booking.expiresAt != null) ...[
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    color: isUrgent ? c.dangerContainer : c.warningContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            color: isUrgent
                                ? c.onDangerContainer
                                : c.onWarningContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Selesaikan pembayaran sebelum stok dikembalikan',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: isUrgent
                                    ? c.onDangerContainer
                                    : c.onWarningContainer,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isUrgent ? c.danger : c.warning,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _formatCountdown(_remaining),
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SectionHeader(title: 'Ringkasan Pesanan'),
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                bookings.length > 1
                                    ? '${bookings.length} Pesanan Tiket'
                                    : booking.eventName,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge.booking(context, booking.status),
                          ],
                        ),
                        if (bookings.length == 1) ...[
                          if (booking.eventDate != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              AppFormatters.formatDate(booking.eventDate!),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (booking.eventLocation != null &&
                              booking.eventLocation!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              booking.eventLocation!,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ],
                        const Divider(height: 22),
                        if (bookings.length == 1) ...[
                          _CheckoutRow(
                            label: 'Jenis Tiket',
                            value:
                                '${booking.ticketTypeName} × ${booking.quantity}',
                          ),
                          if (booking.seatNumbers != null &&
                              booking.seatNumbers!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            _CheckoutRow(
                              label: 'Nomor Kursi',
                              value: booking.seatNumbers!.join(', '),
                            ),
                          ],
                        ] else ...[
                          for (final b in bookings) ...[
                            _CheckoutRow(
                              label: b.eventName,
                              value: '${b.ticketTypeName} × ${b.quantity}',
                            ),
                            if (b.seatNumbers != null &&
                                b.seatNumbers!.isNotEmpty)
                              _CheckoutRow(
                                label: 'Kursi (${b.ticketTypeName})',
                                value: b.seatNumbers!.join(', '),
                              ),
                            const SizedBox(height: 6),
                          ],
                        ],
                        const SizedBox(height: 6),
                        _CheckoutRow(
                          label: 'Subtotal Tiket',
                          value: AppFormatters.formatCurrencyOrFree(subtotal),
                        ),
                        const SizedBox(height: 6),
                        _CheckoutRow(
                          label: 'Biaya Layanan',
                          value: serviceFee == 0
                              ? 'Gratis'
                              : AppFormatters.formatCurrency(serviceFee),
                        ),
                        const Divider(height: 20),
                        _CheckoutRow(
                          label: 'Total Pembayaran',
                          value: AppFormatters.formatCurrencyOrFree(grandTotal),
                          bold: true,
                          valueColor: cs.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                const SectionHeader(title: 'Data Pemesan'),
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _CheckoutRow(label: 'Nama', value: booking.ordererName),
                        const SizedBox(height: 6),
                        _CheckoutRow(label: 'Email', value: booking.ordererEmail),
                        const SizedBox(height: 6),
                        _CheckoutRow(
                          label: 'Telepon',
                          value: booking.ordererPhone,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (canPay)
          StickyBottomBar(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Tagihan', style: theme.textTheme.bodySmall),
                      Text(
                        AppFormatters.formatCurrencyOrFree(grandTotal),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () =>
                      context.push('/pembayaran/${booking.id}$_idsQuery'),
                  icon: const Icon(Icons.payment_rounded),
                  label: const Text('Pilih Metode Bayar'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool done;

  const _StepChip({
    required this.label,
    required this.active,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active
            ? cs.primaryContainer
            : done
                ? c.successContainer
                : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          color: active
              ? cs.onPrimaryContainer
              : done
                  ? c.onSuccessContainer
                  : c.mutedText,
        ),
      ),
    );
  }
}

class _CheckoutRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _CheckoutRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: bold
                ? theme.textTheme.titleMedium
                : theme.textTheme.bodyMedium?.copyWith(
                    color: context.appColors.mutedText,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: (bold ? theme.textTheme.titleLarge : theme.textTheme.bodyMedium)
                ?.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
