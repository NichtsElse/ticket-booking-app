import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/formatters.dart';
import '../models/booking_model.dart';

/// Layanan lintas platform untuk menghasilkan byte PDF e-tiket lengkap dengan
/// QR Code yang dapat dipindai serta font Poppins.
class TicketPdfService {
  Future<pw.ThemeData?> _loadPoppinsTheme() async {
    try {
      final regularData =
          await rootBundle.load('assets/fonts/Poppins-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Poppins-Bold.ttf');
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(regularData),
        bold: pw.Font.ttf(boldData),
      );
    } catch (_) {
      // Fallback aman pada unit test tanpa asset bundle lengkap
      return null;
    }
  }

  /// Menghasilkan nama file PDF yang aman untuk semua panjang [booking.id].
  String buildFileName(BookingModel booking) {
    final safeEventName = booking.eventName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final shortId = booking.id.length > 8
        ? booking.id.substring(0, 8)
        : (booking.id.isNotEmpty ? booking.id : 'tiket');
    return 'tiket_${safeEventName.isEmpty ? 'acara' : safeEventName}_$shortId.pdf';
  }

  /// Menghasilkan bytes dokumen PDF siap bagikan/unduh di Android, iOS, & Web.
  Future<Uint8List> generateTicketPdfBytes(BookingModel booking) async {
    final theme = await _loadPoppinsTheme();
    final doc = pw.Document(theme: theme);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (pw.Context context) {
          return [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                vertical: 16,
                horizontal: 20,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF4F46E5),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'E-TIKET RESMI',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFFE0E7FF),
                      letterSpacing: 1.5,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    booking.eventName,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'ID Pemesanan: ${booking.id}',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Detail Pemesanan',
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: 6),
                  _buildDetailRow('Nama Acara', booking.eventName),
                  if (booking.eventDate != null)
                    _buildDetailRow(
                      'Jadwal Acara',
                      AppFormatters.formatDate(booking.eventDate!),
                    ),
                  if (booking.eventLocation != null &&
                      booking.eventLocation!.isNotEmpty)
                    _buildDetailRow('Lokasi', booking.eventLocation!),
                  _buildDetailRow('Jenis Tiket', booking.ticketTypeName),
                  _buildDetailRow(
                    'Jumlah Tiket',
                    '${booking.quantity} tiket',
                  ),
                  if (booking.seatNumbers != null &&
                      booking.seatNumbers!.isNotEmpty)
                    _buildDetailRow(
                      'Nomor Kursi',
                      booking.seatNumbers!.join(', '),
                    ),
                  _buildDetailRow('Nama Pemesan', booking.ordererName),
                  _buildDetailRow('Email', booking.ordererEmail),
                  _buildDetailRow('Telepon', booking.ordererPhone),
                  if (booking.paymentMethod != null)
                    _buildDetailRow('Metode Bayar', booking.paymentMethod!),
                  _buildDetailRow(
                    'Tanggal Pesan',
                    AppFormatters.formatDate(booking.createdAt),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Divider(color: PdfColors.grey300),
                  _buildDetailRow(
                    'Total Pembayaran',
                    AppFormatters.formatCurrencyOrFree(booking.totalAmount),
                    bold: true,
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            if (booking.ticketCodes.isNotEmpty) ...[
              pw.Text(
                'Daftar QR Tiket Masuk',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              ...booking.ticketCodes.asMap().entries.map((entry) {
                final index = entry.key;
                final code = entry.value;
                final seat = (booking.seatNumbers != null &&
                        index < booking.seatNumbers!.length)
                    ? booking.seatNumbers![index]
                    : null;

                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 12),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: PdfColors.grey300),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.all(6),
                        color: PdfColors.white,
                        child: pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: code,
                          width: 76,
                          height: 76,
                        ),
                      ),
                      pw.SizedBox(width: 14),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'Tiket ${index + 1} dari ${booking.ticketCodes.length}'
                              '${seat != null ? '  •  Kursi $seat' : ''}',
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              booking.ticketTypeName,
                              style: const pw.TextStyle(
                                fontSize: 10,
                                color: PdfColors.grey700,
                              ),
                            ),
                            pw.SizedBox(height: 6),
                            pw.Text(
                              code,
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.amber50,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColors.amber200),
              ),
              child: pw.Text(
                'PENTING: Tunjukkan QR Code di atas kepada petugas di pintu masuk acara. '
                'Setiap kode tiket hanya berlaku untuk satu kali pemindaian.',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  pw.Widget _buildDetailRow(
    String label,
    String value, {
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 140,
            child: pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Text(': ', style: const pw.TextStyle(fontSize: 10)),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
