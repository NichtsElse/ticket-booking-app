import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/router/app_router.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/seat_map_model.dart';
import '../../../shared/models/ticket_type_model.dart';
import '../../../shared/widgets/seat_map_widget.dart';
import '../../booking/domain/cart_item.dart';
import '../../booking/domain/cart_provider.dart';
import '../domain/event_provider.dart';

/// Halaman detail acara.
///
/// Menampilkan informasi lengkap acara beserta daftar jenis tiket yang tersedia.
/// Menggunakan [eventDetailProvider] (StreamProvider) untuk mendapatkan
/// pembaruan real-time dari Firestore — termasuk perubahan stok tiket.
///
/// Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.10, 13.5, 13.6
class EventDetailPage extends ConsumerWidget {
  const EventDetailPage({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventDetailProvider(eventId));

    return eventAsync.when(
      loading: () => const _EventDetailSkeleton(),
      error: (error, _) => _EventDetailError(
        onRetry: () => ref.invalidate(eventDetailProvider(eventId)),
      ),
      data: (event) => _EventDetailContent(event: event),
    );
  }
}

// ---------------------------------------------------------------------------
// Main content scaffold
// ---------------------------------------------------------------------------

class _EventDetailContent extends ConsumerStatefulWidget {
  const _EventDetailContent({required this.event});

  final EventModel event;

  @override
  ConsumerState<_EventDetailContent> createState() =>
      _EventDetailContentState();
}

class _EventDetailContentState extends ConsumerState<_EventDetailContent> {
  bool _isDescriptionExpanded = false;

  /// Map ticketTypeId → jumlah yang dipilih (lokal, sebelum ditambah ke keranjang).
  final Map<String, int> _selectedQuantities = {};

  /// Daftar kursi yang dipilih (digunakan saat acara memiliki peta kursi).
  List<SeatModel> _selectedSeats = [];

  static const int _descriptionMaxLines = 4;
  static const int _maxTickets = kMaxTicketsPerBooking;

  /// Format tanggal ke "dd MMMM yyyy, HH:mm WIB" dengan locale id_ID.
  String _formatDate(DateTime date) {
    final formatter = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
    return '${formatter.format(date)} WIB';
  }

  /// Format harga ke format Rupiah Indonesia.
  String _formatPrice(double price) {
    if (price == 0) return 'Gratis';
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(price);
  }

  /// Total tiket yang dipilih di halaman ini.
  int get _totalSelectedQuantity {
    if (widget.event.hasSeatMap) {
      return _selectedSeats.length;
    }
    return _selectedQuantities.values.fold(0, (sum, q) => sum + q);
  }

  /// Total harga berdasarkan pilihan lokal.
  double get _totalSelectedPrice {
    if (widget.event.hasSeatMap) {
      return _selectedSeats
          .map((seat) {
            final ticketType = widget.event.ticketTypes
                .firstWhere((t) => t.id == seat.ticketTypeId);
            return ticketType.price;
          })
          .fold(0.0, (sum, price) => sum + price);
    }
    double total = 0;
    for (final ticketType in widget.event.ticketTypes) {
      final qty = _selectedQuantities[ticketType.id] ?? 0;
      total += ticketType.price * qty;
    }
    return total;
  }

  /// Menambah jumlah tiket untuk jenis tiket tertentu.
  void _increment(TicketTypeModel ticketType) {
    final current = _selectedQuantities[ticketType.id] ?? 0;
    final newTotal = _totalSelectedQuantity - current + (current + 1);

    if (newTotal > _maxTickets) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 5 tiket per pemesanan.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Pastikan tidak melebihi stok tersedia
    if (current + 1 > ticketType.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stok tiket ${ticketType.name} tidak mencukupi.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _selectedQuantities[ticketType.id] = current + 1;
    });
  }

  /// Mengurangi jumlah tiket untuk jenis tiket tertentu.
  void _decrement(String ticketTypeId) {
    final current = _selectedQuantities[ticketTypeId] ?? 0;
    if (current <= 0) return;

    setState(() {
      if (current == 1) {
        _selectedQuantities.remove(ticketTypeId);
      } else {
        _selectedQuantities[ticketTypeId] = current - 1;
      }
    });
  }

  /// Menambahkan semua tiket yang dipilih ke keranjang dan navigasi ke /keranjang.
  void _tambahKeKeranjang() {
    if (_totalSelectedQuantity == 0) return;

    final cartNotifier = ref.read(cartProvider.notifier);
    final event = widget.event;

    // Bersihkan item lama dari acara ini sebelum menambah yang baru
    for (final ticketType in event.ticketTypes) {
      cartNotifier.removeItem(event.id, ticketType.id);
    }

    bool hasError = false;

    if (event.hasSeatMap) {
      // Mode peta kursi: kelompokkan kursi berdasarkan ticketTypeId
      final Map<String, List<SeatModel>> seatsByType = {};
      for (final seat in _selectedSeats) {
        seatsByType.putIfAbsent(seat.ticketTypeId, () => []).add(seat);
      }

      for (final entry in seatsByType.entries) {
        final ticketTypeId = entry.key;
        final seats = entry.value;

        final ticketType = event.ticketTypes.firstWhere(
          (t) => t.id == ticketTypeId,
          orElse: () => event.ticketTypes.first,
        );

        final item = CartItem(
          eventId: event.id,
          eventName: event.name,
          ticketTypeId: ticketTypeId,
          ticketTypeName: ticketType.name,
          price: ticketType.price,
          quantity: seats.length,
          eventDate: event.startDate,
          eventLocation: '${event.location}, ${event.city}',
        );

        final success = cartNotifier.addOrUpdateItem(item);
        if (!success) {
          hasError = true;
          break;
        }
      }
    } else {
      // Mode pilih jumlah tiket biasa
      for (final ticketType in event.ticketTypes) {
        final qty = _selectedQuantities[ticketType.id] ?? 0;
        if (qty <= 0) continue;

        final item = CartItem(
          eventId: event.id,
          eventName: event.name,
          ticketTypeId: ticketType.id,
          ticketTypeName: ticketType.name,
          price: ticketType.price,
          quantity: qty,
          eventDate: event.startDate,
          eventLocation: '${event.location}, ${event.city}',
        );

        final success = cartNotifier.addOrUpdateItem(item);
        if (!success) {
          hasError = true;
          break;
        }
      }
    }

    if (hasError) {
      final errorMsg = ref.read(cartProvider).errorMessage;
      if (errorMsg != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMsg)),
        );
      }
      return;
    }

    if (mounted) {
      context.push(AppRoutes.keranjang);
    }
  }

  /// Membuka Google Maps dengan query nama lokasi + kota.
  Future<void> _openMaps(BuildContext context) async {
    final query = Uri.encodeComponent(
      '${widget.event.location}, ${widget.event.city}',
    );
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$query');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka Google Maps.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = widget.event;
    final hasSelection = _totalSelectedQuantity > 0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // ── Transparent AppBar + Banner ──────────────────────────────────
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: theme.colorScheme.surface,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: _EventBanner(bannerUrl: event.bannerUrl),
            ),
            leading: Semantics(
              label: 'Kembali',
              button: true,
              child: IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.arrow_back, size: 20),
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),

          // ── Event info body ───────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                20,
                16,
                // Extra bottom padding saat ada summary bar
                hasSelection ? 120 : 100,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges: status + kategori
                  Row(
                    children: [
                      _StatusBadge(status: event.status),
                      const SizedBox(width: 8),
                      _CategoryBadge(category: event.category),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Nama acara
                  Text(
                    event.name,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 20),

                  // Tanggal & waktu
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Tanggal & Waktu',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mulai: ${_formatDate(event.startDate)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Selesai: ${_formatDate(event.endDate)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Lokasi + tombol buka maps
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'Lokasi',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.location,
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          event.city,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Semantics(
                          label: 'Buka lokasi di Google Maps',
                          button: true,
                          child: OutlinedButton.icon(
                            onPressed: () => _openMaps(context),
                            icon: const Icon(Icons.map_outlined, size: 16),
                            label: const Text('Buka Maps'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Penyelenggara
                  _InfoRow(
                    icon: Icons.person_outline,
                    label: 'Penyelenggara',
                    child: Text(
                      event.organizerName,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Deskripsi acara (expandable)
                  Text(
                    'Tentang Acara',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _ExpandableDescription(
                    description: event.description,
                    maxLines: _descriptionMaxLines,
                    isExpanded: _isDescriptionExpanded,
                    onToggle: () {
                      setState(() {
                        _isDescriptionExpanded = !_isDescriptionExpanded;
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // Section pilih tiket
                  Text(
                    'Pilih Tiket',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),

                  if (event.ticketTypes.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Belum ada jenis tiket tersedia.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else if (event.hasSeatMap)
                    // ── Mode peta kursi interaktif ──────────────────────────
                    SeatMapWidget(
                      eventId: event.id,
                      ticketTypes: event.ticketTypes,
                      onSeatsSelected: (selectedSeats) {
                        setState(() {
                          _selectedSeats = selectedSeats;
                        });
                      },
                    )
                  else
                    // ── Mode pilih jumlah tiket biasa ───────────────────────
                    ...event.ticketTypes.map(
                      (ticketType) => _TicketTypeCard(
                        ticketType: ticketType,
                        quantity: _selectedQuantities[ticketType.id] ?? 0,
                        formatPrice: _formatPrice,
                        onIncrement: () => _increment(ticketType),
                        onDecrement: () => _decrement(ticketType.id),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),

      // ── Bottom summary bar (muncul saat ada tiket dipilih) ──────────────
      bottomNavigationBar: hasSelection
          ? _BottomSummaryBar(
              totalQuantity: _totalSelectedQuantity,
              totalPrice: _totalSelectedPrice,
              formatPrice: _formatPrice,
              onTambahKeKeranjang: _tambahKeKeranjang,
            )
          : (event.hasAvailableTickets ? null : null),

      // ── FAB: Pesan Sekarang (hanya saat tidak ada pilihan aktif) ─────────
      floatingActionButton: !hasSelection && event.hasAvailableTickets
          ? FloatingActionButton.extended(
              onPressed: () {
                // Scroll ke bagian pilih tiket
                // Untuk UX sederhana, cukup tampilkan snackbar petunjuk
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pilih jumlah tiket di bawah.'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              icon: const Icon(Icons.confirmation_number_outlined),
              label: const Text(
                'Pesan Sekarang',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom summary bar
// ---------------------------------------------------------------------------

class _BottomSummaryBar extends StatelessWidget {
  const _BottomSummaryBar({
    required this.totalQuantity,
    required this.totalPrice,
    required this.formatPrice,
    required this.onTambahKeKeranjang,
  });

  final int totalQuantity;
  final double totalPrice;
  final String Function(double) formatPrice;
  final VoidCallback onTambahKeKeranjang;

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
          // Info tiket dipilih + total harga
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalQuantity tiket dipilih',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Total: ${formatPrice(totalPrice)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Tombol tambah ke keranjang
          Semantics(
            label: 'Tambah ke Keranjang',
            button: true,
            child: ElevatedButton(
              onPressed: onTambahKeKeranjang,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(160, 48),
                textStyle: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Tambah ke Keranjang'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Banner image
// ---------------------------------------------------------------------------

class _EventBanner extends StatelessWidget {
  const _EventBanner({required this.bannerUrl});

  final String? bannerUrl;

  @override
  Widget build(BuildContext context) {
    if (bannerUrl == null || bannerUrl!.isEmpty) {
      return Container(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Center(
          child: Icon(
            Icons.event_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: bannerUrl!,
      fit: BoxFit.cover,
      width: double.infinity,
      placeholder: (context, url) => Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: Container(color: Colors.white),
      ),
      errorWidget: (context, url, error) => Container(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Center(
          child: Icon(
            Icons.broken_image_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Status badge
// ---------------------------------------------------------------------------

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final EventStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      EventStatus.akanDatang => ('Akan Datang', const Color(0xFF1A56DB)),
      EventStatus.berlangsung => ('Berlangsung', const Color(0xFF057A55)),
      EventStatus.selesai => ('Selesai', const Color(0xFF6B7280)),
      EventStatus.dibatalkan => ('Dibatalkan', const Color(0xFFE02424)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category badge
// ---------------------------------------------------------------------------

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = _capitalize(category);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.secondary,
        ),
      ),
    );
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}

// ---------------------------------------------------------------------------
// Info row (icon + label + content)
// ---------------------------------------------------------------------------

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.child,
  });

  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 20,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Expandable description
// ---------------------------------------------------------------------------

class _ExpandableDescription extends StatelessWidget {
  const _ExpandableDescription({
    required this.description,
    required this.maxLines,
    required this.isExpanded,
    required this.onToggle,
  });

  final String description;
  final int maxLines;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          description,
          style: theme.textTheme.bodyMedium?.copyWith(
            height: 1.6,
          ),
          maxLines: isExpanded ? null : maxLines,
          overflow: isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Semantics(
          label: isExpanded ? 'Tampilkan lebih sedikit' : 'Tampilkan selengkapnya',
          button: true,
          child: GestureDetector(
            onTap: onToggle,
            child: Text(
              isExpanded ? 'Tampilkan lebih sedikit' : 'Selengkapnya',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Ticket type card (with quantity selector)
// ---------------------------------------------------------------------------

class _TicketTypeCard extends StatelessWidget {
  const _TicketTypeCard({
    required this.ticketType,
    required this.quantity,
    required this.formatPrice,
    required this.onIncrement,
    required this.onDecrement,
  });

  final TicketTypeModel ticketType;
  final int quantity;
  final String Function(double) formatPrice;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSoldOut = !ticketType.isAvailable;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nama tiket + badge habis terjual
            Row(
              children: [
                Expanded(
                  child: Text(
                    ticketType.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isSoldOut)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Habis Terjual',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),

            // Harga
            Text(
              formatPrice(ticketType.price),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),

            // Deskripsi tiket (jika ada)
            if (ticketType.description != null &&
                ticketType.description!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                ticketType.description!,
                style: theme.textTheme.bodySmall,
              ),
            ],

            const SizedBox(height: 10),

            // Stok tersisa + quantity selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Jumlah tiket tersisa
                Row(
                  children: [
                    Icon(
                      Icons.confirmation_number_outlined,
                      size: 14,
                      color: isSoldOut
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isSoldOut
                          ? 'Stok habis'
                          : '${ticketType.available} tiket tersisa',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isSoldOut
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),

                // Quantity selector: [ - | count | + ]
                if (!isSoldOut)
                  _QuantitySelector(
                    quantity: quantity,
                    onDecrement: onDecrement,
                    onIncrement: onIncrement,
                    ticketName: ticketType.name,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quantity selector widget
// ---------------------------------------------------------------------------

class _QuantitySelector extends StatelessWidget {
  const _QuantitySelector({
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
        // Tombol kurang
        Semantics(
          label: 'Kurangi jumlah tiket $ticketName',
          button: true,
          child: SizedBox(
            width: 36,
            height: 36,
            child: OutlinedButton(
              onPressed: quantity > 0 ? onDecrement : null,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Icon(Icons.remove, size: 18),
            ),
          ),
        ),

        // Jumlah
        SizedBox(
          width: 40,
          child: Center(
            child: Text(
              '$quantity',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // Tombol tambah
        Semantics(
          label: 'Tambah jumlah tiket $ticketName',
          button: true,
          child: SizedBox(
            width: 36,
            height: 36,
            child: ElevatedButton(
              onPressed: onIncrement,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(36, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Icon(Icons.add, size: 18),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Skeleton loading
// ---------------------------------------------------------------------------

class _EventDetailSkeleton extends StatelessWidget {
  const _EventDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Shimmer.fromColors(
        baseColor: Colors.grey.shade300,
        highlightColor: Colors.grey.shade100,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 250,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(color: Colors.white),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badges
                    Row(
                      children: [
                        Container(
                          height: 24,
                          width: 90,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          height: 24,
                          width: 70,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Title
                    Container(height: 24, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(height: 24, width: 200, color: Colors.white),
                    const SizedBox(height: 20),
                    // Info rows
                    ...List.generate(
                      3,
                      (_) => Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: [
                            Container(
                              height: 20,
                              width: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    height: 12,
                                    width: 80,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    height: 14,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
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
// Error state
// ---------------------------------------------------------------------------

class _EventDetailError extends StatelessWidget {
  const _EventDetailError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Acara')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Gagal memuat detail acara.',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Periksa koneksi internet Anda dan coba lagi.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(160, 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
