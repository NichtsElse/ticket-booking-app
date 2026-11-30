import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cart_item.dart';

/// Batas maksimal tiket per pemesanan.
const int kMaxTicketsPerBooking = 5;

// ---------------------------------------------------------------------------
// Cart state
// ---------------------------------------------------------------------------

/// State keranjang belanja.
///
/// Menyimpan daftar [CartItem] dan pesan error validasi (jika ada).
///
/// Requirements: 4.5, 4.6, 4.7
class CartState {
  /// Daftar item dalam keranjang.
  final List<CartItem> items;

  /// Pesan error validasi, null jika tidak ada error.
  final String? errorMessage;

  const CartState({
    this.items = const [],
    this.errorMessage,
  });

  /// Total harga semua item dalam keranjang.
  double get totalPrice =>
      items.fold(0.0, (sum, item) => sum + item.subtotal);

  /// Total jumlah tiket dalam keranjang.
  int get totalQuantity =>
      items.fold(0, (sum, item) => sum + item.quantity);

  /// Apakah keranjang kosong.
  bool get isEmpty => items.isEmpty;

  CartState copyWith({
    List<CartItem>? items,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CartState(
      items: items ?? this.items,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

// ---------------------------------------------------------------------------
// Cart notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola state keranjang belanja.
///
/// Mendukung operasi:
/// - Tambah item ke keranjang
/// - Perbarui jumlah item
/// - Hapus item dari keranjang
/// - Kosongkan keranjang
///
/// Validasi: maksimal [kMaxTicketsPerBooking] tiket per pemesanan.
///
/// Requirements: 4.5, 4.6, 4.7, 5.1, 5.2, 5.3
class CartNotifier extends StateNotifier<CartState> {
  CartNotifier() : super(const CartState());

  /// Menambahkan atau memperbarui item dalam keranjang.
  ///
  /// Jika item dengan [eventId] + [ticketTypeId] yang sama sudah ada,
  /// jumlahnya akan diperbarui. Jika belum ada, item baru ditambahkan.
  ///
  /// Mengembalikan `true` jika berhasil, `false` jika validasi gagal.
  ///
  /// Requirements: 4.5, 4.6
  bool addOrUpdateItem(CartItem item) {
    // Hitung total tiket yang sudah ada (tidak termasuk item yang akan diperbarui)
    final existingIndex = state.items.indexWhere(
      (i) => i.eventId == item.eventId && i.ticketTypeId == item.ticketTypeId,
    );

    int currentOtherQuantity = 0;
    for (int i = 0; i < state.items.length; i++) {
      if (i != existingIndex) {
        currentOtherQuantity += state.items[i].quantity;
      }
    }

    final newTotal = currentOtherQuantity + item.quantity;

    if (newTotal > kMaxTicketsPerBooking) {
      state = state.copyWith(
        errorMessage: 'Maksimal $kMaxTicketsPerBooking tiket per pemesanan.',
      );
      return false;
    }

    if (item.quantity <= 0) {
      // Hapus item jika jumlah 0 atau kurang
      if (existingIndex >= 0) {
        final updated = List<CartItem>.from(state.items)
          ..removeAt(existingIndex);
        state = state.copyWith(items: updated, clearError: true);
      }
      return true;
    }

    final updated = List<CartItem>.from(state.items);
    if (existingIndex >= 0) {
      updated[existingIndex] = item;
    } else {
      updated.add(item);
    }

    state = state.copyWith(items: updated, clearError: true);
    return true;
  }

  /// Memperbarui jumlah tiket untuk item tertentu.
  ///
  /// Jika [quantity] <= 0, item akan dihapus dari keranjang.
  ///
  /// Requirements: 4.5, 4.6, 5.2
  bool updateQuantity(String eventId, String ticketTypeId, int quantity) {
    final index = state.items.indexWhere(
      (i) => i.eventId == eventId && i.ticketTypeId == ticketTypeId,
    );

    if (index < 0) return false;

    final currentItem = state.items[index];
    if (currentItem.seatNumbers != null &&
        currentItem.seatNumbers!.isNotEmpty &&
        currentItem.seatNumbers!.length != quantity) {
      state = state.copyWith(
        errorMessage:
            'Untuk tiket bernomor kursi, ubah pilihan langsung pada peta kursi.',
      );
      return false;
    }

    if (quantity <= 0) {
      return removeItem(eventId, ticketTypeId);
    }

    // Hitung total tiket baru
    int otherQuantity = 0;
    for (int i = 0; i < state.items.length; i++) {
      if (i != index) otherQuantity += state.items[i].quantity;
    }

    if (otherQuantity + quantity > kMaxTicketsPerBooking) {
      state = state.copyWith(
        errorMessage: 'Maksimal $kMaxTicketsPerBooking tiket per pemesanan.',
      );
      return false;
    }

    final updated = List<CartItem>.from(state.items);
    updated[index] = updated[index].copyWith(quantity: quantity);
    state = state.copyWith(items: updated, clearError: true);
    return true;
  }

  /// Menghapus item dari keranjang berdasarkan [eventId] dan [ticketTypeId].
  ///
  /// Requirements: 5.3
  bool removeItem(String eventId, String ticketTypeId) {
    final updated = state.items
        .where(
          (i) => !(i.eventId == eventId && i.ticketTypeId == ticketTypeId),
        )
        .toList();

    state = state.copyWith(items: updated, clearError: true);
    return true;
  }

  /// Mengosongkan seluruh keranjang.
  void clearCart() {
    state = const CartState();
  }

  /// Menghapus pesan error.
  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

/// Provider untuk [CartNotifier].
///
/// Menggunakan [StateNotifierProvider] (bukan auto-dispose) agar state
/// keranjang tetap ada selama sesi pengguna.
///
/// Requirements: 4.5, 4.6, 4.7, 5.1, 5.2, 5.3
final cartProvider = StateNotifierProvider<CartNotifier, CartState>(
  (ref) => CartNotifier(),
);
