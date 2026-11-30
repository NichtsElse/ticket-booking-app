import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../models/enums.dart';
import '../models/seat_map_model.dart';
import '../models/ticket_type_model.dart';
import 'app_state_views.dart';

/// Peta kursi interaktif dengan dukungan zoom/pan ([InteractiveViewer]),
/// pewarnaan per tingkat harga tiket, batas maksimal pemilihan kursi,
/// ikon non-warna untuk kursi terisi, dan kontras penuh Light & Dark Mode.
class SeatMapWidget extends StatefulWidget {
  final SeatMapModel seatMap;
  final List<TicketTypeModel> ticketTypes;
  final List<String> selectedSeatNumbers;
  final ValueChanged<List<String>> onSelectionChanged;
  final int maxSelection;

  const SeatMapWidget({
    super.key,
    required this.seatMap,
    required this.ticketTypes,
    required this.selectedSeatNumbers,
    required this.onSelectionChanged,
    this.maxSelection = 5,
  });

  @override
  State<SeatMapWidget> createState() => _SeatMapWidgetState();
}

class _SeatMapWidgetState extends State<SeatMapWidget> {
  static const double _cellSize = 44.0;
  static const double _cellSpacing = 6.0;

  static const List<Color> _tierColorsLight = [
    Color(0xFF7C3AED), // VVIP / Tertinggi
    Color(0xFF2563EB), // VIP
    Color(0xFF047857), // Reguler
  ];

  static const List<Color> _tierColorsDark = [
    Color(0xFFA78BFA),
    Color(0xFF60A5FA),
    Color(0xFF34D399),
  ];

  Map<String, Color> _buildTierColorMap(Brightness brightness) {
    final sorted = List<TicketTypeModel>.from(widget.ticketTypes)
      ..sort((a, b) => b.price.compareTo(a.price));
    final palette =
        brightness == Brightness.dark ? _tierColorsDark : _tierColorsLight;

    final map = <String, Color>{};
    for (var i = 0; i < sorted.length; i++) {
      map[sorted[i].id] = palette[i.clamp(0, palette.length - 1)];
    }
    return map;
  }

  void _onSeatTap(SeatModel seat) {
    if (seat.status == SeatStatus.terisi) return;

    final updated = List<String>.from(widget.selectedSeatNumbers);
    if (updated.contains(seat.seatNumber)) {
      updated.remove(seat.seatNumber);
    } else {
      if (updated.length >= widget.maxSelection) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Maksimal ${widget.maxSelection} kursi per pemesanan.',
            ),
          ),
        );
        return;
      }
      updated.add(seat.seatNumber);
    }
    widget.onSelectionChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;
    final tierColorMap = _buildTierColorMap(theme.brightness);

    // Kelompokkan kursi berdasarkan huruf baris
    final seatsByRow = <String, List<SeatModel>>{};
    for (final seat in widget.seatMap.seats) {
      final match = RegExp(r'^([A-Za-z]+)').firstMatch(seat.seatNumber);
      final rowLabel = match?.group(1) ?? '#';
      seatsByRow.putIfAbsent(rowLabel, () => []).add(seat);
    }
    for (final rowSeats in seatsByRow.values) {
      rowSeats.sort((a, b) {
        final na = int.tryParse(a.seatNumber.replaceAll(RegExp(r'\D'), '')) ?? 0;
        final nb = int.tryParse(b.seatNumber.replaceAll(RegExp(r'\D'), '')) ?? 0;
        return na.compareTo(nb);
      });
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Indikator Panggung ────────────────────────────────────────
            Container(
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: c.heroGradient),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                  bottom: Radius.circular(8),
                ),
              ),
              alignment: Alignment.center,
              child: const Text(
                'PANGGUNG / LAYAR UTAMA',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Cubit atau geser peta untuk memperbesar • Maks. ${widget.maxSelection} kursi',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),

            // ── Grid Kursi dengan InteractiveViewer ───────────────────────
            Container(
              height: 290,
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.subtleBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: InteractiveViewer(
                constrained: false,
                boundaryMargin: const EdgeInsets.all(24),
                minScale: 0.7,
                maxScale: 2.2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: seatsByRow.entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: _cellSpacing),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(
                                entry.key,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: c.mutedText,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ...entry.value.map((seat) {
                              final isSelected = widget.selectedSeatNumbers
                                  .contains(seat.seatNumber);
                              final isOccupied =
                                  seat.status == SeatStatus.terisi;
                              final tierColor =
                                  tierColorMap[seat.ticketTypeId] ?? cs.primary;

                              return Padding(
                                padding: const EdgeInsets.only(
                                  right: _cellSpacing,
                                ),
                                child: _SeatCell(
                                  seat: seat,
                                  size: _cellSize,
                                  tierColor: tierColor,
                                  isSelected: isSelected,
                                  isOccupied: isOccupied,
                                  onTap: () => _onSeatTap(seat),
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Legenda Status & Tier Harga ───────────────────────────────
            Wrap(
              spacing: 14,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _LegendItem(
                  color: cs.primary,
                  isFilled: true,
                  label: 'Dipilih (${widget.selectedSeatNumbers.length})',
                ),
                _LegendItem(
                  color: cs.surfaceContainerHighest,
                  isFilled: true,
                  icon: Icons.close_rounded,
                  label: 'Terisi',
                ),
                ...widget.ticketTypes.map((tt) {
                  final color = tierColorMap[tt.id] ?? cs.primary;
                  return _LegendItem(
                    color: color,
                    isFilled: false,
                    label:
                        '${tt.name} (${AppFormatters.formatCurrencyOrFree(tt.price)})',
                  );
                }),
              ],
            ),

            if (widget.selectedSeatNumbers.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Kursi dipilih: ${widget.selectedSeatNumbers.join(', ')}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SeatCell extends StatelessWidget {
  final SeatModel seat;
  final double size;
  final Color tierColor;
  final bool isSelected;
  final bool isOccupied;
  final VoidCallback onTap;

  const _SeatCell({
    required this.seat,
    required this.size,
    required this.tierColor,
    required this.isSelected,
    required this.isOccupied,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = isOccupied
        ? cs.surfaceContainerHighest
        : isSelected
            ? tierColor
            : tierColor.withValues(alpha: 0.14);
    final borderColor =
        isOccupied ? cs.outlineVariant : tierColor;
    final fgColor = isOccupied
        ? cs.onSurfaceVariant
        : isSelected
            ? Colors.white
            : tierColor;

    return Semantics(
      label:
          'Kursi ${seat.seatNumber}, ${isOccupied ? 'sudah terisi' : (isSelected ? 'dipilih' : 'tersedia')}',
      button: !isOccupied,
      selected: isSelected,
      enabled: !isOccupied,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: isOccupied ? null : onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 2 : 1.2,
              ),
            ),
            alignment: Alignment.center,
            child: isOccupied
                ? Icon(Icons.close_rounded, size: 16, color: fgColor)
                : Text(
                    seat.seatNumber,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final bool isFilled;
  final IconData? icon;
  final String label;

  const _LegendItem({
    required this.color,
    required this.isFilled,
    required this.label,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: isFilled ? color : color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color, width: 1.5),
          ),
          child: icon != null
              ? Icon(icon, size: 11, color: theme.colorScheme.onSurfaceVariant)
              : null,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// Skeleton peta kursi adaptif Light & Dark Mode tanpa risiko overflow.
class SeatMapSkeleton extends StatelessWidget {
  const SeatMapSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const AppShimmer(
              width: double.infinity,
              height: 40,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            const SizedBox(height: 16),
            for (var r = 0; r < 4; r++) ...[
              const AppShimmer(width: double.infinity, height: 36),
              if (r < 3) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}
