import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/validators.dart';
import '../../../features/auth/domain/auth_provider.dart';
import '../domain/cart_item.dart';
import '../domain/cart_provider.dart';
import '../domain/checkout_provider.dart';

/// Halaman keranjang belanja.
///
/// Menampilkan daftar tiket yang dipilih, jumlah, harga per tiket,
/// dan total harga keseluruhan.
///
/// Requirements: 5.1, 5.2, 5.3, 5.4, 13.6
class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  /// Format harga ke format Rupiah Indonesia.
  static String formatPrice(double price) {
    if (price == 0) return 'Gratis';
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(price);
  }

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  // Form untuk data pemesan — ditampilkan dalam dialog sebelum checkout
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _emailController = TextEditingController();
  final _teleponController = TextEditingController();

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    _teleponController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final checkoutState = ref.watch(checkoutProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang'),
        actions: [
          if (cartState.items.isNotEmpty)
            Semantics(
              label: 'Kosongkan keranjang',
              button: true,
              child: TextButton(
                onPressed: () => _confirmClearCart(context),
                child: const Text('Kosongkan'),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          cartState.isEmpty
              ? _EmptyCartView(
                  onJelajahiAcara: () => context.go('/beranda'),
                )
              : _CartItemList(
                  items: cartState.items,
                  onUpdateQuantity: (eventId, ticketTypeId, qty) {
                    ref
                        .read(cartProvider.notifier)
                        .updateQuantity(eventId, ticketTypeId, qty);
                  },
                  onRemoveItem: (eventId, ticketTypeId) {
                    ref
                        .read(cartProvider.notifier)
                        .removeItem(eventId, ticketTypeId);
                  },
                ),
          // Loading overlay saat membuat booking
          if (checkoutState.isLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Memproses pemesanan...'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: cartState.isEmpty
          ? null
          : _CartBottomBar(
              totalPrice: cartState.totalPrice,
              isLoading: checkoutState.isLoading,
              onLanjutPembayaran: () => _mulaiCheckout(context),
            ),
    );
  }

  /// Menampilkan dialog form data pemesan, lalu membuat booking.
  Future<void> _mulaiCheckout(BuildContext context) async {
    // Auto-fill dari data profil user yang sedang login
    final user = ref.read(authStateProvider).valueOrNull;
    _namaController.text = user?.name ?? '';
    _emailController.text = user?.email ?? '';
    _teleponController.text = user?.phone ?? '';
    _formKey.currentState?.reset();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _OrdererDialog(
        formKey: _formKey,
        namaController: _namaController,
        emailController: _emailController,
        teleponController: _teleponController,
      ),
    );

    if (confirmed != true || !mounted) return;

    final booking = await ref.read(checkoutProvider.notifier).buatBooking(
          ordererName: _namaController.text.trim(),
          ordererEmail: _emailController.text.trim(),
          ordererPhone: _teleponController.text.trim(),
        );

    if (!mounted) return;

    if (booking != null) {
      // Navigasi ke halaman checkout dengan bookingId
      context.go('/checkout/${booking.id}');
    } else {
      // Tampilkan error
      final error = ref.read(checkoutProvider).errorMessage;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        ref.read(checkoutProvider.notifier).clearError();
      }
    }
  }

  Future<void> _confirmClearCart(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan Keranjang'),
        content: const Text(
          'Semua tiket yang dipilih akan dihapus dari keranjang. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ref.read(cartProvider.notifier).clearCart();
    }
  }
}

// ---------------------------------------------------------------------------
// Dialog form data pemesan
// ---------------------------------------------------------------------------

class _OrdererDialog extends StatelessWidget {
  const _OrdererDialog({
    required this.formKey,
    required this.namaController,
    required this.emailController,
    required this.teleponController,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController namaController;
  final TextEditingController emailController;
  final TextEditingController teleponController;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Data Pemesan'),
      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Masukkan data pemesan untuk melanjutkan checkout.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: namaController,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  hintText: 'Masukkan nama lengkap',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: Validators.validateFullName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'contoh@email.com',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: Validators.validateEmail,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: teleponController,
                decoration: const InputDecoration(
                  labelText: 'Nomor Telepon',
                  hintText: '08xxxxxxxxxx',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                validator: Validators.validatePhone,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(context).pop(true);
            }
          },
          child: const Text('Lanjutkan'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Empty cart view
// ---------------------------------------------------------------------------

class _EmptyCartView extends StatelessWidget {
  const _EmptyCartView({required this.onJelajahiAcara});

  final VoidCallback onJelajahiAcara;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 80,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Keranjang Anda kosong.',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Temukan acara menarik dan tambahkan tiket.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Semantics(
              label: 'Jelajahi Acara',
              button: true,
              child: ElevatedButton.icon(
                onPressed: onJelajahiAcara,
                icon: const Icon(Icons.explore_outlined),
                label: const Text('Jelajahi Acara'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(200, 48),
                  textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cart item list
// ---------------------------------------------------------------------------

class _CartItemList extends StatelessWidget {
  const _CartItemList({
    required this.items,
    required this.onUpdateQuantity,
    required this.onRemoveItem,
  });

  final List<CartItem> items;
  final void Function(String eventId, String ticketTypeId, int qty)
      onUpdateQuantity;
  final void Function(String eventId, String ticketTypeId) onRemoveItem;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        return _CartItemCard(
          item: item,
          onUpdateQuantity: (qty) =>
              onUpdateQuantity(item.eventId, item.ticketTypeId, qty),
          onRemove: () => onRemoveItem(item.eventId, item.ticketTypeId),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Cart item card
// ---------------------------------------------------------------------------

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onUpdateQuantity,
    required this.onRemove,
  });

  final CartItem item;
  final void Function(int qty) onUpdateQuantity;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nama acara + tombol hapus
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.eventName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.ticketTypeName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'Hapus ${item.ticketTypeName} dari keranjang',
                  button: true,
                  child: IconButton(
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline),
                    color: theme.colorScheme.error,
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Lokasi acara
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.eventLocation,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Harga per tiket + quantity selector + subtotal
            Row(
              children: [
                // Harga per tiket
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Harga per tiket',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        CartPage.formatPrice(item.price),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                // Quantity selector
                _CartQuantitySelector(
                  quantity: item.quantity,
                  onDecrement: () => onUpdateQuantity(item.quantity - 1),
                  onIncrement: () => onUpdateQuantity(item.quantity + 1),
                  ticketName: item.ticketTypeName,
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Subtotal
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Subtotal: ${CartPage.formatPrice(item.subtotal)}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cart quantity selector
// ---------------------------------------------------------------------------

class _CartQuantitySelector extends StatelessWidget {
  const _CartQuantitySelector({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
    required this.ticketName,
  });

  final int quantity;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final String ticketName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: 'Kurangi jumlah $ticketName',
          button: true,
          child: SizedBox(
            width: 32,
            height: 32,
            child: OutlinedButton(
              onPressed: quantity > 1 ? onDecrement : null,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(32, 32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: const Icon(Icons.remove, size: 16),
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Center(
            child: Text(
              '$quantity',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Semantics(
          label: 'Tambah jumlah $ticketName',
          button: true,
          child: SizedBox(
            width: 32,
            height: 32,
            child: ElevatedButton(
              onPressed: quantity < kMaxTicketsPerBooking ? onIncrement : null,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(32, 32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              child: const Icon(Icons.add, size: 16),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cart bottom bar
// ---------------------------------------------------------------------------

class _CartBottomBar extends StatelessWidget {
  const _CartBottomBar({
    required this.totalPrice,
    required this.onLanjutPembayaran,
    this.isLoading = false,
  });

  final double totalPrice;
  final VoidCallback onLanjutPembayaran;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Total harga
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Pembayaran',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  CartPage.formatPrice(totalPrice),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Tombol lanjut ke pembayaran
          Semantics(
            label: 'Lanjut ke Pembayaran',
            button: true,
            child: ElevatedButton(
              onPressed: isLoading ? null : onLanjutPembayaran,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(160, 48),
                textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Lanjut ke Pembayaran'),
            ),
          ),
        ],
      ),
    );
  }
}
