import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../models/enums.dart';

/// Badge status semantik yang konsisten untuk Light & Dark Mode.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  factory StatusBadge.booking(BuildContext context, BookingStatus status) {
    final c = context.appColors;
    switch (status) {
      case BookingStatus.menungguPembayaran:
        return StatusBadge(
          label: 'Menunggu Bayar',
          backgroundColor: c.warningContainer,
          foregroundColor: c.onWarningContainer,
          icon: Icons.schedule_rounded,
        );
      case BookingStatus.berhasil:
        return StatusBadge(
          label: 'Aktif / Lunas',
          backgroundColor: c.successContainer,
          foregroundColor: c.onSuccessContainer,
          icon: Icons.check_circle_rounded,
        );
      case BookingStatus.selesai:
        return StatusBadge(
          label: 'Selesai',
          backgroundColor: c.infoContainer,
          foregroundColor: c.onInfoContainer,
          icon: Icons.verified_rounded,
        );
      case BookingStatus.dibatalkan:
        return StatusBadge(
          label: 'Dibatalkan',
          backgroundColor: c.dangerContainer,
          foregroundColor: c.onDangerContainer,
          icon: Icons.cancel_rounded,
        );
      case BookingStatus.kadaluarsa:
        return StatusBadge(
          label: 'Kadaluarsa',
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: c.mutedText,
          icon: Icons.timer_off_rounded,
        );
      case BookingStatus.gagal:
        return StatusBadge(
          label: 'Gagal',
          backgroundColor: c.dangerContainer,
          foregroundColor: c.onDangerContainer,
          icon: Icons.error_rounded,
        );
    }
  }

  factory StatusBadge.event(BuildContext context, EventStatus status) {
    final c = context.appColors;
    switch (status) {
      case EventStatus.akanDatang:
        return StatusBadge(
          label: 'Akan Datang',
          backgroundColor: c.infoContainer,
          foregroundColor: c.onInfoContainer,
        );
      case EventStatus.berlangsung:
        return StatusBadge(
          label: 'Berlangsung',
          backgroundColor: c.successContainer,
          foregroundColor: c.onSuccessContainer,
        );
      case EventStatus.selesai:
        return StatusBadge(
          label: 'Selesai',
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
          foregroundColor: c.mutedText,
        );
      case EventStatus.dibatalkan:
        return StatusBadge(
          label: 'Dibatalkan',
          backgroundColor: c.dangerContainer,
          foregroundColor: c.onDangerContainer,
        );
    }
  }

  factory StatusBadge.ticket(BuildContext context, TicketStatus status) {
    final c = context.appColors;
    switch (status) {
      case TicketStatus.aktif:
        return StatusBadge(
          label: 'Tiket Aktif',
          backgroundColor: c.successContainer,
          foregroundColor: c.onSuccessContainer,
          icon: Icons.qr_code_2_rounded,
        );
      case TicketStatus.sudahDigunakan:
        return StatusBadge(
          label: 'Sudah Digunakan',
          backgroundColor: c.infoContainer,
          foregroundColor: c.onInfoContainer,
          icon: Icons.done_all_rounded,
        );
      case TicketStatus.dibatalkan:
        return StatusBadge(
          label: 'Dibatalkan',
          backgroundColor: c.dangerContainer,
          foregroundColor: c.onDangerContainer,
          icon: Icons.block_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge kategori acara standar.
class CategoryBadge extends StatelessWidget {
  final String category;
  final bool overlay;

  const CategoryBadge({
    super.key,
    required this.category,
    this.overlay = false,
  });

  static String labelFor(String category) {
    switch (category.toLowerCase()) {
      case 'musik':
        return 'Musik';
      case 'olahraga':
        return 'Olahraga';
      case 'teater':
        return 'Teater';
      case 'seminar':
        return 'Seminar';
      case 'pameran':
        return 'Pameran';
      default:
        return category.isEmpty
            ? 'Acara'
            : '${category[0].toUpperCase()}${category.substring(1)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = overlay
        ? Colors.black.withValues(alpha: 0.65)
        : cs.primaryContainer;
    final fg = overlay ? Colors.white : cs.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        labelFor(category),
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
