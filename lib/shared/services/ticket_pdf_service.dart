import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/booking_model.dart';

/// Layanan untuk membuat file PDF tiket.
///
/// Requirements: 7.4
class TicketPdfService {
  /// Membuat PDF tiket dari [booking] dan menyimpannya ke direktori sementara.
  /// Mengembalikan [File] yang berisi PDF yang dihasilkan.
  Future<File> generateTicketPdf(BookingModel booking) async {
    final doc = pw.Document();

    final currencyFormatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormatter = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return [
            // ── Header ──────────────────────────────────────────────────
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                  vertical: 12, horizontal: 16),
              decoration: pw.BoxDecoration(
                color: PdfColors.blue800,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'TIKET - ${booking.eventName.toUpperCase()}',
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

            pw.SizedBox(height: 20),

            // ── Detail pemesanan ─────────────────────────────────────────
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Detail Pemesanan',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: 8),
                  _buildDetailRow('Nama Acara', booking.eventName),
                  _buildDetailRow('Jenis Tiket', booking.ticketTypeName),
                  _buildDetailRow(
                      'Jumlah Tiket', '${booking.quantity} tiket'),
                  _buildDetailRow('Nama Pemesan', booking.ordererName),
                  _buildDetailRow('Email', booking.ordererEmail),
                  _buildDetailRow('Telepon', booking.ordererPhone),
                  _buildDetailRow(
                    'Tanggal Pemesanan',
                    '${dateFormatter.format(booking.createdAt)} WIB',
                  ),
                  if (booking.seatNumbers != null &&
                      booking.seatNumbers!.isNotEmpty)
                    _buildDetailRow(
                        'Nomor Kursi', booking.seatNumbers!.join(', ')),
                  pw.SizedBox(height: 4),
                  pw.Divider(color: PdfColors.grey300),
                  _buildDetailRow(
                    'Total Pembayaran',
                    currencyFormatter.format(booking.totalAmount),
                    bold: true,
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 20),

            // ── Kode tiket ───────────────────────────────────────────────
            if (booking.ticketCodes.isNotEmpty) ...[
              pw.Text(
                'Kode Tiket',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              ...booking.ticketCodes.asMap().entries.map((entry) {
                final index = entry.key + 1;
                final code = entry.value;
                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 10),
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColors.grey300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (booking.ticketCodes.length > 1)
                        pw.Text(
                          'Tiket $index dari ${booking.ticketCodes.length}',
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey600,
                          ),
                        ),
                      if (booking.ticketCodes.length > 1)
                        pw.SizedBox(height: 4),
                      pw.Text(
                        code,
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],

            pw.SizedBox(height: 20),

            // ── Footer ───────────────────────────────────────────────────
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.amber50,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: PdfColors.amber200),
              ),
              child: pw.Row(
                children: [
                  pw.Text(
                    '⚠ ',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      'Tunjukkan kode ini saat memasuki acara. '
                      'Tiket hanya berlaku untuk satu kali masuk.',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    // Simpan ke direktori sementara
    final tempDir = await getTemporaryDirectory();
    final safeEventName = booking.eventName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(' ', '_');
    final fileName = 'tiket_${safeEventName}_${booking.id.substring(0, 8)}.pdf';
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  pw.Widget _buildDetailRow(String label, String value,
      {bool bold = false}) {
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
          pw.Text(
            ': ',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight:
                    bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
