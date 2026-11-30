import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/booking_model.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/sticky_bottom_bar.dart';
import '../domain/payment_provider.dart';

/// Halaman Pembayaran Virtual Gateway 100% Gratis (QRIS, Virtual Account, E-Wallet).
/// Berjalan mulus di Android, iOS, Web, dan Desktop tanpa biaya Cloud Functions.
class PaymentPage extends ConsumerStatefulWidget {
  final String bookingId;
  final List<String>? batchIds;

  const PaymentPage({
    super.key,
    required this.bookingId,
    this.batchIds,
  });

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  PaymentMethodOption _selectedMethod = kFreePaymentMethods.first;
  Timer? _timer;
  Duration _remaining = Duration.zero;
  DateTime? _expiresAt;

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
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (_expiresAt == null || !mounted) return;
    final diff = _expiresAt!.difference(DateTime.now());
    setState(() {
      _remaining = diff.isNegative ? Duration.zero : diff;
    });
    if (diff.isNegative) _timer?.cancel();
  }

  String _formatCountdown(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _confirmCancelLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Pembayaran?'),
        content: const Text(
          'Pesanan Anda tetap tersimpan di menu Tiket Saya selama batas waktu belum berakhir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Lanjutkan Bayar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.tiketSaya);
      }
    }
  }

  Future<void> _handleConfirmPayment(BookingModel booking) async {
    final updated = await ref
        .read(paymentActionProvider.notifier)
        .confirmPayment(
          booking.id,
          paymentMethod: _selectedMethod.id,
          batchIds: _effectiveIds,
        );

    if (!mounted) return;
    if (updated == null) {
      final err = ref.read(paymentActionProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'Gagal memproses pembayaran.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }
    context.go('/pembayaran-berhasil/${updated.id}$_idsQuery');
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = [
      for (final id in _effectiveIds) ref.watch(watchBookingProvider(id)),
    ];
    final actionState = ref.watch(paymentActionProvider);

    final firstError = asyncList.cast<AsyncValue<BookingModel>?>().firstWhere(
          (a) => a!.hasError,
          orElse: () => null,
        );
    final isLoading = asyncList.any((a) => a.isLoading && !a.hasValue);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmCancelLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pembayaran'),
          leading: IconButton(
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _confirmCancelLeave,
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
                      final bookings =
                          asyncList.map((a) => a.requireValue).toList();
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
                      }
                      if (anyExpired) {
                        return AppEmptyState(
                          icon: Icons.timer_off_rounded,
                          title: 'Waktu Pembayaran Habis',
                          subtitle: 'Batas waktu 15 menit telah berakhir.',
                          actionLabel: 'Kembali ke Beranda',
                          onAction: () => context.go(AppRoutes.beranda),
                        );
                      }
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        _ensureCountdown(booking.expiresAt);
                      });

                      return _buildBody(context, bookings, actionState);
                    },
                  ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<BookingModel> bookings,
    PaymentActionState actionState,
  ) {
    final booking = bookings.first;
    final totalBill = bookings.fold<double>(0.0, (sum, b) => sum + b.totalAmount);
    final totalQty = bookings.fold<int>(0, (sum, b) => sum + b.quantity);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;

    final qrisMethods = kFreePaymentMethods
        .where((m) => m.group == PaymentMethodGroup.qris)
        .toList();
    final vaMethods = kFreePaymentMethods
        .where((m) => m.group == PaymentMethodGroup.virtualAccount)
        .toList();
    final walletMethods = kFreePaymentMethods
        .where((m) => m.group == PaymentMethodGroup.eWallet)
        .toList();

    return Column(
      children: [
        Expanded(
          child: ResponsiveCenter(
            maxWidth: 740,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                // ── Total & Timer Card ────────────────────────────────────
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Tagihan',
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppFormatters.formatCurrencyOrFree(totalBill),
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  color: cs.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bookings.length > 1
                                    ? '${bookings.length} pesanan • $totalQty tiket'
                                    : '${booking.eventName} (${booking.quantity}× ${booking.ticketTypeName})',
                                style: theme.textTheme.bodySmall,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (booking.expiresAt != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: c.warningContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 16,
                                  color: c.onWarningContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatCountdown(_remaining),
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    color: c.onWarningContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // ── Gateway Info Banner ───────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.infoContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: c.onInfoContainer,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Simulasi Virtual Payment Gateway — 100% gratis tanpa biaya transaksi & langsung menerbitkan e-tiket QR resmi.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: c.onInfoContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // ── Preview Instruksi Metode Terpilih ─────────────────────
                _SelectedMethodInstructionCard(
                  method: _selectedMethod,
                  booking: booking,
                  totalBill: totalBill,
                ),
                const SizedBox(height: 20),

                // ── Daftar Metode Pembayaran ──────────────────────────────
                _MethodSection(
                  title: 'QRIS Instan',
                  methods: qrisMethods,
                  selected: _selectedMethod,
                  onSelect: (m) => setState(() => _selectedMethod = m),
                ),
                const SizedBox(height: 14),
                _MethodSection(
                  title: 'Virtual Account Bank',
                  methods: vaMethods,
                  selected: _selectedMethod,
                  onSelect: (m) => setState(() => _selectedMethod = m),
                ),
                const SizedBox(height: 14),
                _MethodSection(
                  title: 'E-Wallet',
                  methods: walletMethods,
                  selected: _selectedMethod,
                  onSelect: (m) => setState(() => _selectedMethod = m),
                ),
              ],
            ),
          ),
        ),
        StickyBottomBar(
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: actionState.isProcessing
                  ? null
                  : () => _handleConfirmPayment(booking),
              icon: actionState.isProcessing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                actionState.isProcessing
                    ? 'Memverifikasi Pembayaran...'
                    : 'Konfirmasi Pembayaran (${_selectedMethod.label})',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectedMethodInstructionCard extends StatelessWidget {
  final PaymentMethodOption method;
  final BookingModel booking;
  final double totalBill;

  const _SelectedMethodInstructionCard({
    required this.method,
    required this.booking,
    required this.totalBill,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Instruksi Pembayaran • ${method.label}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (method.group == PaymentMethodGroup.qris) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.subtleBorder),
                ),
                child: QrImageView(
                  data: 'TIKETKU-QRIS:${booking.id}:${totalBill.toInt()}',
                  size: 150,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Scan QRIS di atas lalu tekan Konfirmasi Pembayaran.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ] else if (method.group == PaymentMethodGroup.virtualAccount) ...[
              Builder(
                builder: (context) {
                  final vaNumber = method.buildVirtualAccount(booking.id);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.subtleBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nomor Virtual Account',
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                vaNumber,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Salin nomor VA',
                          icon: Icon(Icons.copy_rounded, color: cs.primary),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: vaNumber));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nomor Virtual Account disalin.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ] else ...[
              Text(
                'Pembayaran via ${method.label} untuk pesanan #${booking.id.substring(0, booking.id.length.clamp(0, 8)).toUpperCase()} siap dikonfirmasi.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MethodSection extends StatelessWidget {
  final String title;
  final List<PaymentMethodOption> methods;
  final PaymentMethodOption selected;
  final ValueChanged<PaymentMethodOption> onSelect;

  const _MethodSection({
    required this.title,
    required this.methods,
    required this.selected,
    required this.onSelect,
  });

  IconData _iconForGroup(PaymentMethodGroup group) {
    switch (group) {
      case PaymentMethodGroup.qris:
        return Icons.qr_code_2_rounded;
      case PaymentMethodGroup.virtualAccount:
        return Icons.account_balance_rounded;
      case PaymentMethodGroup.eWallet:
        return Icons.account_balance_wallet_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: methods.asMap().entries.map((entry) {
              final m = entry.value;
              final isSelected = m.id == selected.id;
              return Column(
                children: [
                  ListTile(
                    onTap: () => onSelect(m),
                    selected: isSelected,
                    selectedTileColor: cs.primaryContainer.withValues(alpha: 0.35),
                    leading: Icon(
                      _iconForGroup(m.group),
                      color: isSelected ? cs.primary : context.appColors.mutedText,
                    ),
                    title: Text(m.label, style: theme.textTheme.titleSmall),
                    subtitle: Text(m.subtitle, style: theme.textTheme.bodySmall),
                    trailing: Icon(
                      isSelected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: isSelected ? cs.primary : context.appColors.mutedText,
                    ),
                  ),
                  if (entry.key < methods.length - 1) const Divider(height: 1),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
