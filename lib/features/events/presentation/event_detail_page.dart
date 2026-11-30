import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../../../shared/models/seat_map_model.dart';
import '../../../shared/models/ticket_type_model.dart';
import '../../../shared/providers/seat_map_provider.dart';
import '../../../shared/widgets/app_image.dart';
import '../../../shared/widgets/app_state_views.dart';
import '../../../shared/widgets/quantity_stepper.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../../shared/widgets/seat_map_widget.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/sticky_bottom_bar.dart';
import '../../auth/domain/auth_provider.dart';
import '../../booking/domain/cart_item.dart';
import '../../booking/domain/cart_provider.dart';
import '../domain/event_provider.dart';

/// Halaman detail acara lengkap dengan banner hero, deskripsi responsif,
/// pemilihan jenis tiket / peta kursi interaktif, dan sticky CTA bar.
class EventDetailPage extends ConsumerStatefulWidget {
  final String eventId;

  const EventDetailPage({super.key, required this.eventId});

  @override
  ConsumerState<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends ConsumerState<EventDetailPage> {
  final Map<String, int> _quantities = {};
  List<String> _selectedSeats = [];
  bool _descriptionExpanded = false;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _ticketSectionKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  int get _totalSelectedNonSeatCount =>
      _quantities.values.fold(0, (sum, q) => sum + q);

  int _totalSelectedCount(EventModel event) => event.hasSeatMap
      ? _selectedSeats.length
      : _totalSelectedNonSeatCount;

  double _totalSelectedPrice(EventModel event, SeatMapModel? seatMap) {
    if (event.hasSeatMap && seatMap != null) {
      double total = 0;
      for (final seatNum in _selectedSeats) {
        final seat = seatMap.findSeat(seatNum);
        if (seat == null) continue;
        final tt = event.ticketTypes.cast<TicketTypeModel?>().firstWhere(
              (t) => t?.id == seat.ticketTypeId,
              orElse: () =>
                  event.ticketTypes.isNotEmpty ? event.ticketTypes.first : null,
            );
        if (tt != null) total += tt.price;
      }
      return total;
    }

    double total = 0;
    for (final tt in event.ticketTypes) {
      total += tt.price * (_quantities[tt.id] ?? 0);
    }
    return total;
  }

  void _updateQuantity(
    EventModel event,
    TicketTypeModel ticketType,
    int newQty,
  ) {
    if (newQty < 0) return;
    final currentOther = _totalSelectedNonSeatCount - (_quantities[ticketType.id] ?? 0);
    if (currentOther + newQty > kMaxTicketsPerBooking) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maksimal 5 tiket per pemesanan.'),
        ),
      );
      return;
    }
    if (newQty > ticketType.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stok ${ticketType.name} tersisa ${ticketType.available}.'),
        ),
      );
      return;
    }
    setState(() {
      if (newQty == 0) {
        _quantities.remove(ticketType.id);
      } else {
        _quantities[ticketType.id] = newQty;
      }
    });
  }

  Future<void> _openGoogleMaps(EventModel event) async {
    final query = Uri.encodeComponent('${event.location}, ${event.city}');
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka Google Maps.')),
      );
    }
  }

  Future<void> _shareEvent(EventModel event) async {
    await Share.share(
      'Yuk hadiri "${event.name}"!\n'
      'Jadwal: ${AppFormatters.formatDate(event.startDate)}\n'
      'Lokasi: ${event.location}, ${event.city}\n'
      'Harga mulai ${AppFormatters.formatCurrencyOrFree(event.lowestPrice ?? 0)} di TiketKu!',
    );
  }

  void _scrollToTicketSection() {
    final ctx = _ticketSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool _addSelectionToCart(EventModel event, SeatMapModel? seatMap) {
    final cartNotifier = ref.read(cartProvider.notifier);

    if (event.hasSeatMap && seatMap != null) {
      if (_selectedSeats.isEmpty) {
        _scrollToTicketSection();
        return false;
      }

      // Kelompokkan kursi berdasarkan ticketTypeId
      final groupedSeats = <String, List<String>>{};
      for (final seatNum in _selectedSeats) {
        final seat = seatMap.findSeat(seatNum);
        if (seat == null) continue;
        groupedSeats.putIfAbsent(seat.ticketTypeId, () => []).add(seatNum);
      }

      for (final entry in groupedSeats.entries) {
        final tt = event.ticketTypes.cast<TicketTypeModel?>().firstWhere(
              (t) => t?.id == entry.key,
              orElse: () =>
                  event.ticketTypes.isNotEmpty ? event.ticketTypes.first : null,
            );
        if (tt == null) continue;
        final ok = cartNotifier.addOrUpdateItem(
          CartItem(
            eventId: event.id,
            eventName: event.name,
            ticketTypeId: tt.id,
            ticketTypeName: tt.name,
            price: tt.price,
            quantity: entry.value.length,
            eventDate: event.startDate,
            eventLocation: '${event.location}, ${event.city}',
            seatNumbers: entry.value,
            eventBannerUrl: event.bannerUrl,
          ),
        );
        if (!ok) {
          final err = ref.read(cartProvider).errorMessage;
          if (err != null && mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(err)));
          }
          return false;
        }
      }
      return true;
    }

    if (_totalSelectedNonSeatCount == 0) {
      _scrollToTicketSection();
      return false;
    }

    for (final entry in _quantities.entries) {
      if (entry.value <= 0) continue;
      final tt = event.ticketTypes.firstWhere((t) => t.id == entry.key);
      final ok = cartNotifier.addOrUpdateItem(
        CartItem(
          eventId: event.id,
          eventName: event.name,
          ticketTypeId: tt.id,
          ticketTypeName: tt.name,
          price: tt.price,
          quantity: entry.value,
          eventDate: event.startDate,
          eventLocation: '${event.location}, ${event.city}',
          eventBannerUrl: event.bannerUrl,
        ),
      );
      if (!ok) {
        final err = ref.read(cartProvider).errorMessage;
        if (err != null && mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(err)));
        }
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final eventAsync = ref.watch(eventDetailProvider(widget.eventId));
    final cartCount = ref.watch(cartProvider.select((c) => c.totalQuantity));

    return eventAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Detail Acara')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              AppShimmer(width: double.infinity, height: 220),
              SizedBox(height: 16),
              AppShimmer(width: double.infinity, height: 100),
              SizedBox(height: 16),
              AppShimmer(width: double.infinity, height: 160),
            ],
          ),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Detail Acara')),
        body: AppErrorState(
          error: err,
          onRetry: () => ref.invalidate(eventDetailProvider(widget.eventId)),
        ),
      ),
      data: (event) => _buildContent(context, event, cartCount),
    );
  }

  Widget _buildContent(
    BuildContext context,
    EventModel event,
    int cartCount,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final user = ref.watch(authStateProvider).valueOrNull;
    final isOwnEvent = user != null && user.id == event.organizerId;
    final seatMapAsync = event.hasSeatMap
        ? ref.watch(seatMapProvider(event.id))
        : null;
    final seatMap = seatMapAsync?.valueOrNull;

    final canBook = (event.status == EventStatus.akanDatang ||
            event.status == EventStatus.berlangsung) &&
        !isOwnEvent;
    final selectedCount = _totalSelectedCount(event);
    final totalPrice = _totalSelectedPrice(event, seatMap);

    return Scaffold(
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: cs.surface,
            foregroundColor: cs.onSurface,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: cs.surface.withValues(alpha: 0.85),
                child: IconButton(
                  tooltip: 'Kembali',
                  icon: Icon(Icons.arrow_back_rounded, color: cs.onSurface),
                  onPressed: () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go(AppRoutes.beranda);
                    }
                  },
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: CircleAvatar(
                  backgroundColor: cs.surface.withValues(alpha: 0.85),
                  child: IconButton(
                    tooltip: 'Bagikan acara',
                    icon: Icon(Icons.share_outlined, color: cs.onSurface),
                    onPressed: () => _shareEvent(event),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 12, 8),
                child: CircleAvatar(
                  backgroundColor: cs.surface.withValues(alpha: 0.85),
                  child: IconButton(
                    tooltip: 'Keranjang',
                    icon: Badge.count(
                      count: cartCount,
                      isLabelVisible: cartCount > 0,
                      child: Icon(
                        Icons.shopping_cart_outlined,
                        color: cs.onSurface,
                      ),
                    ),
                    onPressed: () => context.push(AppRoutes.keranjang),
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(
                    imageUrl: event.bannerUrl,
                    category: event.category,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x66000000),
                          Colors.transparent,
                          Color(0x99000000),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 14,
                    child: Row(
                      children: [
                        CategoryBadge(category: event.category, overlay: true),
                        const SizedBox(width: 8),
                        StatusBadge.event(context, event.status),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: ResponsiveCenter(
              maxWidth: 860,
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.name, style: theme.textTheme.headlineLarge),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.verified_outlined, size: 16, color: cs.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Diselenggarakan oleh ${event.organizerName}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: c.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (!canBook) ...[
                    Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      color: c.dangerContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: c.onDangerContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                event.status == EventStatus.dibatalkan
                                    ? 'Acara ini telah dibatalkan oleh penyelenggara.'
                                    : 'Acara ini telah selesai.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: c.onDangerContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // ── Info Jadwal & Lokasi ────────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.calendar_month_rounded,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppFormatters.formatDayAndDate(
                                        event.startDate,
                                      ),
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${AppFormatters.formatTime(event.startDate)} – ${AppFormatters.formatDate(event.endDate)}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: cs.secondaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.location_on_rounded,
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      event.location,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      event.city,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openGoogleMaps(event),
                                icon: const Icon(Icons.map_outlined, size: 18),
                                label: const Text('Maps'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // ── Tentang Acara ───────────────────────────────────────
                  const SectionHeader(title: 'Tentang Acara'),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final style = theme.textTheme.bodyMedium!;
                      final painter = TextPainter(
                        text: TextSpan(text: event.description, style: style),
                        maxLines: 4,
                        textDirection: TextDirection.ltr,
                      )..layout(maxWidth: constraints.maxWidth);
                      final overflows = painter.didExceedMaxLines;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.description,
                            style: style,
                            maxLines: _descriptionExpanded ? null : 4,
                            overflow: _descriptionExpanded
                                ? null
                                : TextOverflow.ellipsis,
                          ),
                          if (overflows)
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  _descriptionExpanded = !_descriptionExpanded;
                                });
                              },
                              child: Text(
                                _descriptionExpanded
                                    ? 'Tampilkan Lebih Sedikit'
                                    : 'Selengkapnya',
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 22),

                  // ── Pemilihan Tiket / Peta Kursi ────────────────────────
                  Container(
                    key: _ticketSectionKey,
                    child: SectionHeader(
                      title: event.hasSeatMap
                          ? 'Pilih Kursi'
                          : 'Pilih Jenis Tiket',
                      subtitle: 'Maksimal 5 tiket per pemesanan',
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (event.hasSeatMap)
                    seatMapAsync!.when(
                      loading: () => const SeatMapSkeleton(),
                      error: (err, _) => AppErrorState(
                        error: err,
                        onRetry: () => ref.invalidate(seatMapProvider(event.id)),
                      ),
                      data: (sm) => SeatMapWidget(
                        seatMap: sm,
                        ticketTypes: event.ticketTypes,
                        selectedSeatNumbers: _selectedSeats,
                        maxSelection: kMaxTicketsPerBooking,
                        onSelectionChanged: canBook
                            ? (seats) => setState(() => _selectedSeats = seats)
                            : (_) {},
                      ),
                    )
                  else
                    ...event.ticketTypes.map((tt) {
                      final qty = _quantities[tt.id] ?? 0;
                      final available = tt.available;
                      final isSoldOut = available <= 0 || !canBook;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tt.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    if (tt.description != null &&
                                        tt.description!.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        tt.description!,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Text(
                                          AppFormatters.formatCurrencyOrFree(
                                            tt.price,
                                          ),
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                            color: tt.price == 0
                                                ? c.success
                                                : cs.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          available > 0
                                              ? 'Tersisa $available'
                                              : 'Habis',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: available > 0
                                                ? c.mutedText
                                                : c.danger,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              if (isSoldOut)
                                const StatusBadge(
                                  label: 'Tidak Tersedia',
                                  backgroundColor: Color(0xFFE2E8F0),
                                  foregroundColor: Color(0xFF475569),
                                )
                              else
                                QuantityStepper(
                                  value: qty,
                                  min: 0,
                                  max: available.clamp(0, kMaxTicketsPerBooking),
                                  itemLabel: tt.name,
                                  onChanged: (next) =>
                                      _updateQuantity(event, tt, next),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: isOwnEvent
          ? StickyBottomBar(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Anda adalah penyelenggara acara ini',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () =>
                        context.push('/penyelenggara/acara/${event.id}'),
                    icon: const Icon(Icons.edit_calendar_rounded),
                    label: const Text('Kelola Acara'),
                  ),
                ],
              ),
            )
          : !canBook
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
                              selectedCount > 0
                                  ? '$selectedCount tiket dipilih'
                                  : 'Mulai dari',
                              style: theme.textTheme.bodySmall,
                            ),
                            Text(
                              selectedCount > 0
                                  ? AppFormatters.formatCurrencyOrFree(
                                      totalPrice,
                                    )
                                  : AppFormatters.formatCurrencyOrFree(
                                      event.lowestPrice ?? 0,
                                    ),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: cs.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (selectedCount == 0)
                        ElevatedButton.icon(
                          onPressed: _scrollToTicketSection,
                          icon: const Icon(Icons.confirmation_number_outlined),
                          label: const Text('Pilih Tiket'),
                        )
                      else ...[
                        OutlinedButton(
                          onPressed: () {
                            if (user == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Silakan masuk terlebih dahulu untuk memesan tiket.',
                                  ),
                                ),
                              );
                              context.push(AppRoutes.masuk);
                              return;
                            }
                            if (_addSelectionToCart(event, seatMap)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Tiket ditambahkan ke keranjang.'),
                                ),
                              );
                            }
                          },
                          child: const Text('+ Keranjang'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            if (user == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Silakan masuk terlebih dahulu untuk memesan tiket.',
                                  ),
                                ),
                              );
                              context.push(AppRoutes.masuk);
                              return;
                            }
                            if (_addSelectionToCart(event, seatMap)) {
                              context.push(AppRoutes.keranjang);
                            }
                          },
                          child: const Text('Pesan'),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
