import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/event_model.dart';

/// Widget kartu acara yang dapat digunakan kembali di seluruh aplikasi.
///
/// Menampilkan:
/// - Gambar banner acara (dengan placeholder dan error fallback)
/// - Badge kategori
/// - Nama acara
/// - Tanggal (format: dd MMMM yyyy, locale id_ID)
/// - Lokasi
/// - Harga tiket terendah (format Rupiah atau "Gratis" jika 0)
///
/// Requirements: 3.1, 3.6
class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.event,
    this.onTap,
    this.isHorizontal = false,
  });

  /// Data acara yang akan ditampilkan.
  final EventModel event;

  /// Callback saat kartu ditekan.
  final VoidCallback? onTap;

  /// Jika `true`, kartu ditampilkan dalam mode horizontal scroll (lebar tetap).
  /// Jika `false`, kartu ditampilkan dalam mode vertikal (lebar penuh).
  final bool isHorizontal;

  @override
  Widget build(BuildContext context) {
    if (isHorizontal) {
      return _HorizontalEventCard(event: event, onTap: onTap);
    }
    return _VerticalEventCard(event: event, onTap: onTap);
  }
}

// ---------------------------------------------------------------------------
// Horizontal card (untuk featured events)
// ---------------------------------------------------------------------------

class _HorizontalEventCard extends StatelessWidget {
  const _HorizontalEventCard({required this.event, this.onTap});

  final EventModel event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: 'Acara: ${event.name}',
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 220,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner image
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                child: _EventBannerImage(
                  bannerUrl: event.bannerUrl,
                  height: 130,
                  width: double.infinity,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Badge kategori
                      _CategoryBadge(category: event.category),
                      const SizedBox(height: 6),
                      // Nama acara
                      Text(
                        event.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      // Tanggal
                      _EventDateRow(date: event.startDate),
                      const SizedBox(height: 2),
                      // Lokasi
                      _EventLocationRow(location: event.location),
                      const SizedBox(height: 6),
                      // Harga
                      _EventPriceText(lowestPrice: event.lowestPrice),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Vertical card (untuk upcoming events dan list)
// ---------------------------------------------------------------------------

class _VerticalEventCard extends StatelessWidget {
  const _VerticalEventCard({required this.event, this.onTap});

  final EventModel event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      label: 'Acara: ${event.name}',
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner image
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                ),
                child: _EventBannerImage(
                  bannerUrl: event.bannerUrl,
                  height: 110,
                  width: 110,
                ),
              ),
              // Info
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge kategori
                      _CategoryBadge(category: event.category),
                      const SizedBox(height: 4),
                      // Nama acara
                      Text(
                        event.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      // Tanggal
                      _EventDateRow(date: event.startDate),
                      const SizedBox(height: 2),
                      // Lokasi
                      _EventLocationRow(location: event.location),
                      const SizedBox(height: 6),
                      // Harga
                      _EventPriceText(lowestPrice: event.lowestPrice),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sub-widgets
// ---------------------------------------------------------------------------

/// Gambar banner acara dengan placeholder shimmer dan fallback icon.
class _EventBannerImage extends StatelessWidget {
  const _EventBannerImage({
    required this.bannerUrl,
    required this.height,
    required this.width,
  });

  final String? bannerUrl;
  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (bannerUrl == null || bannerUrl!.isEmpty) {
      return _BannerPlaceholder(height: height, width: width);
    }

    return CachedNetworkImage(
      imageUrl: bannerUrl!,
      height: height,
      width: width,
      fit: BoxFit.cover,
      placeholder: (context, url) => _BannerPlaceholder(
        height: height,
        width: width,
      ),
      errorWidget: (context, url, error) => Container(
        height: height,
        width: width,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: theme.colorScheme.onSurfaceVariant,
          size: 32,
        ),
      ),
    );
  }
}

/// Placeholder abu-abu saat gambar belum dimuat.
class _BannerPlaceholder extends StatelessWidget {
  const _BannerPlaceholder({required this.height, required this.width});

  final double height;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      width: width,
      color: theme.colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.event,
        color: theme.colorScheme.onSurfaceVariant,
        size: 32,
      ),
    );
  }
}

/// Badge kategori acara.
class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _capitalizeFirst(category),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

/// Baris tanggal acara dengan ikon kalender.
class _EventDateRow extends StatelessWidget {
  const _EventDateRow({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatted = DateFormat('dd MMMM yyyy', 'id_ID').format(date);

    return Row(
      children: [
        Icon(
          Icons.calendar_today_outlined,
          size: 12,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            formatted,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Baris lokasi acara dengan ikon pin.
class _EventLocationRow extends StatelessWidget {
  const _EventLocationRow({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(
          Icons.location_on_outlined,
          size: 12,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            location,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Teks harga tiket terendah dalam format Rupiah.
class _EventPriceText extends StatelessWidget {
  const _EventPriceText({required this.lowestPrice});

  final double? lowestPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    String priceText;
    if (lowestPrice == null) {
      priceText = 'Harga belum tersedia';
    } else if (lowestPrice == 0) {
      priceText = 'Gratis';
    } else {
      final formatter = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );
      priceText = 'Mulai ${formatter.format(lowestPrice)}';
    }

    return Text(
      priceText,
      style: theme.textTheme.labelLarge?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
