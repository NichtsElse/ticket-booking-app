import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/quantity_stepper.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/sticky_bottom_bar.dart';
import '../../auth/domain/auth_provider.dart';
import '../domain/cart_item.dart';
import '../domain/cart_provider.dart';
import '../domain/checkout_provider.dart';

/// Halaman keranjang belanja tiket.
class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  Future<void> _openOrdererSheet() async {
    final user = ref.read(authStateProvider).valueOrNull;
    final confirmed = await showModalBottomSheet<_OrdererInfo>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OrdererBottomSheet(
        initialName: user?.name ?? '',
        initialEmail: user?.email ?? '',
        initialPhone: user?.phone ?? '',
      ),
    );

    if (confirmed == null || !mounted) return;

    final booking = await ref.read(checkoutProvider.notifier).buatBooking(
          ordererName: confirmed.name,
          ordererEmail: confirmed.email,
          ordererPhone: confirmed.phone,
        );

    if (!mounted) return;

    if (booking == null) {
      final err = ref.read(checkoutProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'Gagal membuat pemesanan.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    final createdList = ref.read(checkoutProvider).createdBookings;
    final pending = createdList
        .where((b) => b.status == BookingStatus.menungguPembayaran)
        .toList();

    if (pending.isEmpty) {
      final idsParam = createdList.length > 1
          ? '?ids=${createdList.map((b) => b.id).join(',')}'
          : '';
      context.go('/pembayaran-berhasil/${createdList.first.id}$idsParam');
    } else {
      final idsParam = pending.length > 1
          ? '?ids=${pending.map((b) => b.id).join(',')}'
          : '';
      context.push('/checkout/${pending.first.id}$idsParam');
    }
  }

  Future<void> _confirmClearCart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan Keranjang?'),
        content: const Text(
          'Semua tiket yang ada di keranjang akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(cartProvider.notifier).clearCart();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CartState>(cartProvider, (prev, next) {
      if (next.errorMessage != null &&
          next.errorMessage != prev?.errorMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
        ref.read(cartProvider.notifier).clearError();
      }
    });

    final cartState = ref.watch(cartProvider);
    final checkoutLoading =
        ref.watch(checkoutProvider.select((s) => s.isLoading));
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;

    final subtotal = cartState.totalPrice;
    final serviceFee = cartState.items.fold<double>(
      0.0,
      (sum, item) => sum + CheckoutNotifier.hitungBiayaLayanan(item.subtotal),
    );
    final grandTotal = subtotal + serviceFee;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang Belanja'),
        actions: [
          if (!cartState.isEmpty)
            TextButton.icon(
              onPressed: checkoutLoading ? null : _confirmClearCart,
              icon: Icon(Icons.delete_outline_rounded, color: c.danger),
              label: Text('Kosongkan', style: TextStyle(color: c.danger)),
            ),
        ],
      ),
      body: cartState.isEmpty
          ? AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Keranjang Anda masih kosong',
              subtitle:
                  'Pilih tiket acara favorit Anda terlebih dahulu sebelum checkout.',
              actionLabel: 'Jelajahi Acara',
              onAction: () => context.go(AppRoutes.cari),
            )
          : ResponsiveCenter(
              maxWidth: 760,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  ...cartState.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _CartItemCard(
                        item: item,
                        onUpdateQty: (qty) => ref
                            .read(cartProvider.notifier)
                            .updateQuantity(
                              item.eventId,
                              item.ticketTypeId,
                              qty,
                            ),
                        onRemove: () => ref
                            .read(cartProvider.notifier)
                            .removeItem(item.eventId, item.ticketTypeId),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ringkasan Biaya',
                            style: theme.textTheme.titleLarge,
                          ),
                          const Divider(height: 20),
                          _PriceRow(
                            label:
                                'Subtotal (${cartState.totalQuantity} tiket)',
                            value: AppFormatters.formatCurrencyOrFree(subtotal),
                          ),
                          const SizedBox(height: 8),
                          _PriceRow(
                            label: 'Biaya Layanan (2,5%)',
                            value: serviceFee == 0
                                ? 'Gratis'
                                : AppFormatters.formatCurrency(serviceFee),
                          ),
                          const Divider(height: 20),
                          _PriceRow(
                            label: 'Total Estimasi',
                            value:
                                AppFormatters.formatCurrencyOrFree(grandTotal),
                            bold: true,
                            valueColor: cs.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: cartState.isEmpty
          ? null
          : StickyBottomBar(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Pembayaran',
                          style: theme.textTheme.bodySmall,
                        ),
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
                    onPressed: checkoutLoading ? null : _openOrdererSheet,
                    icon: checkoutLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_rounded),
                    label: Text(
                      checkoutLoading ? 'Memproses...' : 'Lanjut Checkout',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  final CartItem item;
  final ValueChanged<int> onUpdateQty;
  final VoidCallback onRemove;

  const _CartItemCard({
    required this.item,
    required this.onUpdateQty,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final hasSeats = item.seatNumbers != null && item.seatNumbers!.isNotEmpty;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.eventName,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${AppFormatters.formatShortDate(item.eventDate)} • ${item.eventLocation}',
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus item',
                  onPressed: onRemove,
                  icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.ticketTypeName,
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppFormatters.formatCurrencyOrFree(item.price)} / tiket',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (hasSeats) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: item.seatNumbers!
                              .map(
                                (seat) => Chip(
                                  label: Text('Kursi $seat'),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasSeats)
                  Text(
                    '${item.quantity} kursi',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: cs.primary,
                    ),
                  )
                else
                  QuantityStepper(
                    value: item.quantity,
                    min: 1,
                    max: kMaxTicketsPerBooking,
                    itemLabel: item.ticketTypeName,
                    onChanged: onUpdateQty,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _PriceRow({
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
      children: [
        Text(
          label,
          style: bold
              ? theme.textTheme.titleMedium
              : theme.textTheme.bodyMedium?.copyWith(
                  color: context.appColors.mutedText,
                ),
        ),
        Text(
          value,
          style: (bold ? theme.textTheme.titleLarge : theme.textTheme.bodyMedium)
              ?.copyWith(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _OrdererInfo {
  final String name;
  final String email;
  final String phone;

  const _OrdererInfo({
    required this.name,
    required this.email,
    required this.phone,
  });
}

class _OrdererBottomSheet extends StatefulWidget {
  final String initialName;
  final String initialEmail;
  final String initialPhone;

  const _OrdererBottomSheet({
    required this.initialName,
    required this.initialEmail,
    required this.initialPhone,
  });

  @override
  State<_OrdererBottomSheet> createState() => _OrdererBottomSheetState();
}

class _OrdererBottomSheetState extends State<_OrdererBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
    _phoneController = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _OrdererInfo(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.subtleBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Data Pemesan Tiket', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'E-tiket dan kode QR akan diterbitkan atas nama pemesan berikut.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: Validators.validateFullName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: Validators.validateEmail,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor Telepon',
                  hintText: '08xxxxxxxxxx',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: Validators.validatePhone,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  child: const Text('Konfirmasi & Buat Pesanan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
