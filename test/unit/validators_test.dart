import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_booking_app/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('validateEmail menerima email valid dan menolak yang tidak valid', () {
      expect(Validators.validateEmail('user@example.com'), isNull);
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('bukan-email'), isNotNull);
    });

    test('validatePassword mewajibkan minimal 8 karakter', () {
      expect(Validators.validatePassword('12345678'), isNull);
      expect(Validators.validatePassword('1234567'), isNotNull);
      expect(Validators.validatePassword(''), isNotNull);
    });

    test('validateConfirmPassword mencocokkan kata sandi', () {
      expect(
        Validators.validateConfirmPassword('password123', 'password123'),
        isNull,
      );
      expect(
        Validators.validateConfirmPassword('berbeda123', 'password123'),
        isNotNull,
      );
    });

    test('validatePhone menerima format 08xxxxxxxxxx (10-13 digit)', () {
      expect(Validators.validatePhone('0812345678'), isNull);
      expect(Validators.validatePhone('0812345678901'), isNull);
      expect(Validators.validatePhone('628123456789'), isNotNull);
      expect(Validators.validatePhone('0812345'), isNotNull);
      expect(Validators.validatePhone('08123456789012'), isNotNull);
    });

    test('validateFullName mewajibkan minimal 2 karakter', () {
      expect(Validators.validateFullName('Budi'), isNull);
      expect(Validators.validateFullName('A'), isNotNull);
      expect(Validators.validateFullName('   '), isNotNull);
    });

    test('validatePhotoSize membatasi maksimal 2MB', () {
      expect(Validators.validatePhotoSize(2 * 1024 * 1024), isNull);
      expect(Validators.validatePhotoSize(2 * 1024 * 1024 + 1), isNotNull);
    });

    test('validatePhotoFormat hanya mengizinkan JPG/JPEG/PNG', () {
      expect(Validators.validatePhotoFormat('jpg'), isNull);
      expect(Validators.validatePhotoFormat('.JPEG'), isNull);
      expect(Validators.validatePhotoFormat('png'), isNull);
      expect(Validators.validatePhotoFormat('webp'), isNotNull);
      expect(Validators.validatePhotoFormat('gif'), isNotNull);
    });

    test('validateTicketCount membatasi 1..5 tiket', () {
      expect(Validators.validateTicketCount(1), isNull);
      expect(Validators.validateTicketCount(5), isNull);
      expect(Validators.validateTicketCount(0), isNotNull);
      expect(Validators.validateTicketCount(6), isNotNull);
      expect(Validators.validateTicketCount(null), isNotNull);
    });

    test('validateTicketPrice dan validateTicketQuota', () {
      expect(Validators.validateTicketPrice(0), isNull);
      expect(Validators.validateTicketPrice(150000), isNull);
      expect(Validators.validateTicketPrice(-1), isNotNull);
      expect(Validators.validateTicketQuota(1), isNull);
      expect(Validators.validateTicketQuota(0), isNotNull);
    });
  });
}
