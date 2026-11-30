import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'app_state_views.dart';

/// Menampilkan gambar dari Data URI Base64, URL HTTP(S), atau banner vektor
/// bergradasi sesuai kategori acara saat gambar tidak tersedia.
class AppImage extends StatelessWidget {
  final String? imageUrl;
  final String? category;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const AppImage({
    super.key,
    this.imageUrl,
    this.category,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    Widget imageWidget;
    final url = imageUrl?.trim();

    if (url != null && url.startsWith('data:image')) {
      final commaIndex = url.indexOf(',');
      if (commaIndex != -1) {
        try {
          final bytes = base64Decode(url.substring(commaIndex + 1));
          imageWidget = Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, __, ___) => _CategoryBannerPlaceholder(
              category: category,
              width: width,
              height: height,
            ),
          );
        } catch (_) {
          imageWidget = _CategoryBannerPlaceholder(
            category: category,
            width: width,
            height: height,
          );
        }
      } else {
        imageWidget = _CategoryBannerPlaceholder(
          category: category,
          width: width,
          height: height,
        );
      }
    } else if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      imageWidget = CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        placeholder: (_, __) => AppShimmer(
          width: width ?? double.infinity,
          height: height ?? double.infinity,
        ),
        errorWidget: (_, __, ___) => _CategoryBannerPlaceholder(
          category: category,
          width: width,
          height: height,
        ),
      );
    } else {
      imageWidget = _CategoryBannerPlaceholder(
        category: category,
        width: width,
        height: height,
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: imageWidget);
    }
    return imageWidget;
  }
}

class _CategoryBannerPlaceholder extends StatelessWidget {
  final String? category;
  final double? width;
  final double? height;

  const _CategoryBannerPlaceholder({
    this.category,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final style = _styleForCategory(category);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: style.colors,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -18,
            child: Icon(
              style.icon,
              size: 112,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(
                style.icon,
                size: 32,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _CategoryVisual _styleForCategory(String? cat) {
    switch (cat?.toLowerCase()) {
      case 'musik':
        return const _CategoryVisual(
          icon: Icons.music_note_rounded,
          colors: [Color(0xFF4F46E5), Color(0xFF9333EA)],
        );
      case 'olahraga':
        return const _CategoryVisual(
          icon: Icons.sports_soccer_rounded,
          colors: [Color(0xFF059669), Color(0xFF0284C7)],
        );
      case 'teater':
        return const _CategoryVisual(
          icon: Icons.theater_comedy_rounded,
          colors: [Color(0xFFBE185D), Color(0xFF7C3AED)],
        );
      case 'seminar':
        return const _CategoryVisual(
          icon: Icons.mic_external_on_rounded,
          colors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9)],
        );
      case 'pameran':
        return const _CategoryVisual(
          icon: Icons.palette_rounded,
          colors: [Color(0xFFD97706), Color(0xFFEA580C)],
        );
      default:
        return const _CategoryVisual(
          icon: Icons.confirmation_number_rounded,
          colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
        );
    }
  }
}

class _CategoryVisual {
  final IconData icon;
  final List<Color> colors;

  const _CategoryVisual({required this.icon, required this.colors});
}
