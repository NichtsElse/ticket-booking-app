import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

import '../models/enums.dart';
import '../models/seat_map_model.dart';
import '../models/ticket_type_model.dart';
import '../providers/seat_map_provider.dart';

/// Widget peta kursi interaktif.
///
/// Menampilkan grid kursi dari data Firestore dengan kode warna:
/// - Tersedia (hijau): kursi dapat dipilih
/// - Dipilih (biru): kursi yang sedang dipilih pengguna
/// - Terisi (abu-abu): kursi yang sudah terisi, tidak dapat dipilih
///
/// Memanggil [onSeatsSelected] setiap kali pilihan kursi berubah.
///
/// Requirements: 4.8, 4.9
class SeatMapWidget extends ConsumerStatefulWidget {
  const SeatMapWidget({
    super.key,
    required this.eventId,
    required this.ticketTypes,
    required this.onSeatsSelected,
  });

  /// ID acara — digunakan untuk memuat peta kursi dari Firestore.
  final String eventId;

  /// Daftar jenis tiket acara — digunakan untuk menghitung harga kursi.
  final List<TicketTypeModel> ticketTypes;

  /// Callback yang dipanggil saat pilihan kursi berubah.
  /// Menerima daftar [SeatModel] yang sedang dipilih.
  final void Function(List<SeatModel> selectedSeats) onSeatsSelected;

  @override
  ConsumerState<SeatMapWidget> createState() => _SeatMapWidgetState();
}

class _SeatMapWidgetState extends ConsumerState<SeatMapWidget> {
  /// Set nomor kursi yang sedang dipilih oleh pengguna.
  final Set<String> _selectedSeatNumbers = {};

  /// Ukuran setiap sel kursi dalam piksel.
  static const double _cellSize = 40.0;

  /// Jarak antar kursi.
  static const double _cellSpacing = 6.0;

  /// Menangani ketukan pada kursi.
  void _onSeatTap(SeatModel seat, SeatMapModel seatMap) {
    // Kursi terisi tidak dapat dipilih
    if (seat.status == SeatStatus.terisi) return;

    setState(() {
      if (_selectedSeatNumbers.contains(seat.seatNumber)) {
        _selectedSeatNumbers.remove(seat.seatNumber);
      } else {
        _selectedSeatNumbers.add(seat.seatNumber);
      }
    });

    // Bangun daftar SeatModel yang dipilih dan panggil callback
    final selectedSeats = seatMap.seats
        .where((s) => _selectedSeatNumbers.contains(s.seatNumber))
        .toList();

    widget.onSeatsSelected(selectedSeats);
  }

  /// Menentukan status efektif kursi (mempertimbangkan pilihan lokal).
  SeatStatus _effectiveStatus(SeatModel seat) {
    if (seat.status == SeatStatus.terisi) return SeatStatus.terisi;
    if (_selectedSeatNumbers.contains(seat.seatNumber)) {
      return SeatStatus.dipilih;
    }
    return SeatStatus.tersedia;
  }

  /// Warna latar belakang kursi berdasarkan status.
  Color _seatColor(SeatStatus status) {
    switch (status) {
      case SeatStatus.tersedia:
        return const Color(0xFF057A55); // Hijau
      case SeatStatus.dipilih:
        return const Color(0xFF1A56DB); // Biru
      case SeatStatus.terisi:
        return const Color(0xFF9CA3AF); // Abu-abu
    }
  }

  /// Warna teks kursi berdasarkan status.
  Color _seatTextColor(SeatStatus status) {
    switch (status) {
      case SeatStatus.tersedia:
      case SeatStatus.dipilih:
        return Colors.white;
      case SeatStatus.terisi:
        return const Color(0xFF6B7280);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seatMapAsync = ref.watch(seatMapProvider(widget.eventId));

    return seatMapAsync.when(
      loading: () => const _SeatMapSkeleton(),
      error: (error, _) => _SeatMapError(
        onRetry: () => ref.invalidate(seatMapProvider(widget.eventId)),
      ),
      data: (seatMap) => _buildSeatMap(context, seatMap),
    );
  }

  Widget _buildSeatMap(BuildContext context, SeatMapModel seatMap) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Label panggung / layar ──────────────────────────────────────────
        Center(
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'PANGGUNG / LAYAR',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),

        // ── Grid kursi (scrollable horizontal + vertical) ──────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: _buildGrid(context, seatMap),
          ),
        ),

        const SizedBox(height: 20),

        // ── Legenda ────────────────────────────────────────────────────────
        _SeatLegend(selectedCount: _selectedSeatNumbers.length),
      ],
    );
  }

  Widget _buildGrid(BuildContext context, SeatMapModel seatMap) {
    // Buat map dari seatNumber → SeatModel untuk akses O(1)
    final seatByNumber = {
      for (final s in seatMap.seats) s.seatNumber: s,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(seatMap.rows, (rowIndex) {
        // Label baris: A, B, C, ...
        final rowLabel = String.fromCharCode(65 + rowIndex);

        return Padding(
          padding: const EdgeInsets.only(bottom: _cellSpacing),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Label baris di kiri
              SizedBox(
                width: 24,
                child: Text(
                  rowLabel,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6B7280),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 4),

              // Kursi dalam baris ini
              ...List.generate(seatMap.columns, (colIndex) {
                final seatNumber = '$rowLabel${colIndex + 1}';
                final seat = seatByNumber[seatNumber];

                if (seat == null) {
                  // Slot kosong (kursi tidak terdefinisi)
                  return SizedBox(
                    width: _cellSize + _cellSpacing,
                    height: _cellSize,
                  );
                }

                final effectiveStatus = _effectiveStatus(seat);
                final isOccupied = effectiveStatus == SeatStatus.terisi;

                return Padding(
                  padding: const EdgeInsets.only(right: _cellSpacing),
                  child: Semantics(
                    label: _semanticLabel(seatNumber, effectiveStatus),
                    button: !isOccupied,
                    enabled: !isOccupied,
                    child: _SeatCell(
                      seatNumber: seatNumber,
                      status: effectiveStatus,
                      color: _seatColor(effectiveStatus),
                      textColor: _seatTextColor(effectiveStatus),
                      cellSize: _cellSize,
                      onTap: isOccupied
                          ? null
                          : () => _onSeatTap(seat, seatMap),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      }),
    );
  }

  String _semanticLabel(String seatNumber, SeatStatus status) {
    final statusLabel = switch (status) {
      SeatStatus.tersedia => 'tersedia',
      SeatStatus.dipilih => 'dipilih',
      SeatStatus.terisi => 'terisi, tidak dapat dipilih',
    };
    return 'Kursi $seatNumber, $statusLabel';
  }
}

// ---------------------------------------------------------------------------
// Seat cell widget
// ---------------------------------------------------------------------------

class _SeatCell extends StatelessWidget {
  const _SeatCell({
    required this.seatNumber,
    required this.status,
    required this.color,
    required this.textColor,
    required this.cellSize,
    required this.onTap,
  });

  final String seatNumber;
  final SeatStatus status;
  final Color color;
  final Color textColor;
  final double cellSize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Tampilkan hanya nomor kolom (angka) agar tidak terlalu padat
    final label = seatNumber.replaceAll(RegExp(r'[A-Z]'), '');

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: cellSize,
        height: cellSize,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
          border: status == SeatStatus.dipilih
              ? Border.all(color: Colors.white, width: 2)
              : null,
          boxShadow: status == SeatStatus.dipilih
              ? [
                  BoxShadow(
                    color: const Color(0xFF1A56DB).withValues(alpha: 0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Seat legend
// ---------------------------------------------------------------------------

class _SeatLegend extends StatelessWidget {
  const _SeatLegend({required this.selectedCount});

  final int selectedCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Keterangan',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: const [
            _LegendItem(
              color: Color(0xFF057A55),
              label: 'Tersedia',
            ),
            _LegendItem(
              color: Color(0xFF1A56DB),
              label: 'Dipilih',
            ),
            _LegendItem(
              color: Color(0xFF9CA3AF),
              label: 'Terisi',
            ),
          ],
        ),
        if (selectedCount > 0) ...[
          const SizedBox(height: 8),
          Text(
            '$selectedCount kursi dipilih',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF374151),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Skeleton loading
// ---------------------------------------------------------------------------

class _SeatMapSkeleton extends StatelessWidget {
  const _SeatMapSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Panggung placeholder
          Center(
            child: Container(
              height: 32,
              width: 200,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Grid placeholder (5 baris × 8 kolom)
          ...List.generate(5, (_) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: List.generate(9, (i) {
                  return Container(
                    margin: const EdgeInsets.only(right: 6),
                    width: i == 0 ? 24 : 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  );
                }),
              ),
            );
          }),
          const SizedBox(height: 16),
          // Legenda placeholder
          Container(height: 14, width: 80, color: Colors.white),
          const SizedBox(height: 8),
          Row(
            children: List.generate(3, (i) {
              return Container(
                margin: const EdgeInsets.only(right: 16),
                height: 14,
                width: 70,
                color: Colors.white,
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Error state
// ---------------------------------------------------------------------------

class _SeatMapError extends StatelessWidget {
  const _SeatMapError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_seat_outlined,
              size: 48,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              'Gagal memuat peta kursi.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
