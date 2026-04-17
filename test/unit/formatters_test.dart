import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ticket_booking_app/core/utils/formatters.dart';

void main() {
  setUpAll(() async {
    // Inisialisasi data locale id_ID untuk intl
    await initializeDateFormatting('id_ID', null);
  });

  // ---------------------------------------------------------------------------
  // Unit tests — formatDate
  // ---------------------------------------------------------------------------

  group('AppFormatters.formatDate', () {
    test('memformat tanggal dengan nama bulan Bahasa Indonesia', () {
      final date = DateTime(2024, 8, 17, 20, 0);
      expect(AppFormatters.formatDate(date), equals('17 Agustus 2024, 20:00 WIB'));
    });

    test('memformat tanggal Januari dengan benar', () {
      final date = DateTime(2024, 1, 1, 0, 0);
      expect(AppFormatters.formatDate(date), equals('01 Januari 2024, 00:00 WIB'));
    });

    test('memformat tanggal Desember dengan benar', () {
      final date = DateTime(2024, 12, 31, 23, 59);
      expect(AppFormatters.formatDate(date), equals('31 Desember 2024, 23:59 WIB'));
    });

    test('memformat tanggal dengan padding nol pada hari dan jam', () {
      final date = DateTime(2024, 3, 5, 9, 5);
      expect(AppFormatters.formatDate(date), equals('05 Maret 2024, 09:05 WIB'));
    });

    test('hasil selalu diakhiri dengan " WIB"', () {
      final date = DateTime(2024, 6, 15, 14, 30);
      final result = AppFormatters.formatDate(date);
      expect(result, endsWith(' WIB'));
    });

    test('hasil mengandung pola format yang benar', () {
      final date = DateTime(2024, 8, 17, 20, 0);
      final result = AppFormatters.formatDate(date);
      // Pola: "dd MMMM yyyy, HH:mm WIB"
      final pattern = RegExp(
        r'^\d{2} [A-Za-z]+ \d{4}, \d{2}:\d{2} WIB$',
      );
      expect(pattern.hasMatch(result), isTrue,
          reason: 'Format tidak sesuai pola "dd MMMM yyyy, HH:mm WIB": $result');
    });

    // Semua 12 nama bulan dalam Bahasa Indonesia
    test('memformat semua bulan dengan nama Bahasa Indonesia yang benar', () {
      final bulanIndonesia = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
      ];

      for (int i = 1; i <= 12; i++) {
        final date = DateTime(2024, i, 1, 12, 0);
        final result = AppFormatters.formatDate(date);
        expect(
          result,
          contains(bulanIndonesia[i - 1]),
          reason: 'Bulan ke-$i harus "${bulanIndonesia[i - 1]}" tapi hasil: $result',
        );
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Unit tests — formatDateWithTimezone
  // ---------------------------------------------------------------------------

  group('AppFormatters.formatDateWithTimezone', () {
    test('default timezone adalah WIB', () {
      final date = DateTime(2024, 8, 17, 20, 0);
      expect(
        AppFormatters.formatDateWithTimezone(date),
        equals('17 Agustus 2024, 20:00 WIB'),
      );
    });

    test('mendukung timezone WITA', () {
      final date = DateTime(2024, 8, 17, 20, 0);
      expect(
        AppFormatters.formatDateWithTimezone(date, timezone: 'WITA'),
        equals('17 Agustus 2024, 20:00 WITA'),
      );
    });

    test('mendukung timezone WIT', () {
      final date = DateTime(2024, 8, 17, 20, 0);
      expect(
        AppFormatters.formatDateWithTimezone(date, timezone: 'WIT'),
        equals('17 Agustus 2024, 20:00 WIT'),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Unit tests — formatCurrency
  // ---------------------------------------------------------------------------

  group('AppFormatters.formatCurrency', () {
    test('memformat nilai nol', () {
      expect(AppFormatters.formatCurrency(0), equals('Rp 0'));
    });

    test('memformat nilai ribuan dengan pemisah titik', () {
      expect(AppFormatters.formatCurrency(1000), equals('Rp 1.000'));
    });

    test('memformat nilai jutaan', () {
      expect(AppFormatters.formatCurrency(1500000), equals('Rp 1.500.000'));
    });

    test('memformat nilai ratusan ribu', () {
      expect(AppFormatters.formatCurrency(250000), equals('Rp 250.000'));
    });

    test('memformat nilai miliaran', () {
      expect(AppFormatters.formatCurrency(1000000000), equals('Rp 1.000.000.000'));
    });

    test('hasil selalu dimulai dengan "Rp "', () {
      expect(AppFormatters.formatCurrency(50000), startsWith('Rp '));
      expect(AppFormatters.formatCurrency(0), startsWith('Rp '));
      expect(AppFormatters.formatCurrency(999999), startsWith('Rp '));
    });

    test('tidak mengandung desimal (decimalDigits: 0)', () {
      expect(AppFormatters.formatCurrency(1500000), isNot(contains(',')));
      expect(AppFormatters.formatCurrency(75000.5), isNot(contains(',')));
    });

    test('menggunakan titik sebagai pemisah ribuan (konvensi Indonesia)', () {
      // Rp 1.500.000 — titik sebagai pemisah ribuan
      final result = AppFormatters.formatCurrency(1500000);
      expect(result, contains('.'));
    });
  });

  // ---------------------------------------------------------------------------
  // Unit tests — formatCurrencyOrFree
  // ---------------------------------------------------------------------------

  group('AppFormatters.formatCurrencyOrFree', () {
    test('mengembalikan "Gratis" untuk nilai 0', () {
      expect(AppFormatters.formatCurrencyOrFree(0), equals('Gratis'));
    });

    test('mengembalikan format Rupiah untuk nilai positif', () {
      expect(AppFormatters.formatCurrencyOrFree(50000), equals('Rp 50.000'));
    });

    test('mengembalikan format Rupiah untuk nilai besar', () {
      expect(
        AppFormatters.formatCurrencyOrFree(1500000),
        equals('Rp 1.500.000'),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Property 20: Format Tanggal Indonesia
  // Validates: Requirements 13.5
  //
  // For any DateTime value, formatDate() must return a string matching the
  // pattern "DD MMMM YYYY, HH:mm WIB" with Indonesian month names.
  // ---------------------------------------------------------------------------

  group('Property 20: Format Tanggal Indonesia', () {
    // Feature: ticket-booking-app, Property 20: Format tanggal Indonesia
    test(
      'untuk setiap DateTime, formatDate() mengembalikan pola "dd MMMM yyyy, HH:mm WIB" '
      'dengan nama bulan Bahasa Indonesia',
      () {
        // Daftar tanggal representatif yang mencakup semua bulan dan berbagai waktu
        final testDates = [
          DateTime(2024, 1, 15, 8, 30),
          DateTime(2024, 2, 29, 12, 0),  // Tahun kabisat
          DateTime(2024, 3, 1, 0, 0),
          DateTime(2024, 4, 30, 23, 59),
          DateTime(2024, 5, 10, 6, 5),
          DateTime(2024, 6, 21, 18, 45),
          DateTime(2024, 7, 4, 9, 0),
          DateTime(2024, 8, 17, 20, 0),  // Hari Kemerdekaan Indonesia
          DateTime(2024, 9, 9, 9, 9),
          DateTime(2024, 10, 28, 7, 30),
          DateTime(2024, 11, 10, 11, 0),
          DateTime(2024, 12, 25, 0, 0),
          DateTime(2000, 1, 1, 0, 0),   // Tahun 2000
          DateTime(2099, 12, 31, 23, 59), // Masa depan jauh
        ];

        final pattern = RegExp(
          r'^\d{2} [A-Za-z]+ \d{4}, \d{2}:\d{2} WIB$',
        );

        final bulanIndonesia = {
          1: 'Januari', 2: 'Februari', 3: 'Maret', 4: 'April',
          5: 'Mei', 6: 'Juni', 7: 'Juli', 8: 'Agustus',
          9: 'September', 10: 'Oktober', 11: 'November', 12: 'Desember',
        };

        for (final date in testDates) {
          final result = AppFormatters.formatDate(date);

          // 1. Harus cocok dengan pola format
          expect(
            pattern.hasMatch(result),
            isTrue,
            reason: 'Tanggal $date menghasilkan "$result" yang tidak cocok pola',
          );

          // 2. Harus mengandung nama bulan Bahasa Indonesia yang benar
          expect(
            result,
            contains(bulanIndonesia[date.month]!),
            reason: 'Bulan ${date.month} harus "${bulanIndonesia[date.month]}" '
                'tapi hasil: $result',
          );

          // 3. Harus diakhiri dengan " WIB"
          expect(
            result,
            endsWith(' WIB'),
            reason: 'Hasil harus diakhiri " WIB" tapi: $result',
          );

          // 4. Harus mengandung tahun yang benar
          expect(
            result,
            contains('${date.year}'),
            reason: 'Tahun ${date.year} tidak ditemukan dalam: $result',
          );
        }
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Property 21: Format Mata Uang Rupiah
  // Validates: Requirements 13.6
  //
  // For any non-negative numeric value, formatCurrency() must return a string
  // starting with "Rp " followed by numbers formatted with dot thousands separator.
  // ---------------------------------------------------------------------------

  group('Property 21: Format Mata Uang Rupiah', () {
    // Feature: ticket-booking-app, Property 21: Format mata uang Rupiah
    test(
      'untuk setiap nilai numerik non-negatif, formatCurrency() mengembalikan '
      'string yang dimulai dengan "Rp " diikuti angka dengan pemisah ribuan titik',
      () {
        // Nilai representatif yang mencakup berbagai rentang
        final testAmounts = [
          0.0,
          1.0,
          100.0,
          999.0,
          1000.0,
          9999.0,
          10000.0,
          50000.0,
          100000.0,
          250000.0,
          500000.0,
          750000.0,
          1000000.0,
          1500000.0,
          2500000.0,
          5000000.0,
          10000000.0,
          100000000.0,
          1000000000.0,
          // Nilai dengan desimal (harus dibulatkan)
          75000.5,
          150000.99,
        ];

        for (final amount in testAmounts) {
          final result = AppFormatters.formatCurrency(amount);

          // 1. Harus dimulai dengan "Rp "
          expect(
            result,
            startsWith('Rp '),
            reason: 'Nilai $amount menghasilkan "$result" yang tidak dimulai "Rp "',
          );

          // 2. Tidak boleh mengandung koma desimal
          expect(
            result,
            isNot(contains(',')),
            reason: 'Nilai $amount menghasilkan "$result" yang mengandung koma',
          );

          // 3. Untuk nilai >= 1000, harus mengandung titik sebagai pemisah ribuan
          if (amount >= 1000) {
            expect(
              result,
              contains('.'),
              reason: 'Nilai $amount harus mengandung titik pemisah ribuan: $result',
            );
          }

          // 4. Panjang hasil harus lebih dari 3 karakter ("Rp " + minimal 1 digit)
          expect(
            result.length,
            greaterThan(3),
            reason: 'Hasil terlalu pendek untuk nilai $amount: $result',
          );
        }
      },
    );

    test('nilai 1.500.000 diformat dengan benar sebagai "Rp 1.500.000"', () {
      expect(AppFormatters.formatCurrency(1500000), equals('Rp 1.500.000'));
    });

    test('nilai 0 diformat sebagai "Rp 0"', () {
      expect(AppFormatters.formatCurrency(0), equals('Rp 0'));
    });
  });
}
