import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_booking_app/features/booking/domain/cart_item.dart';
import 'package:ticket_booking_app/shared/models/booking_model.dart';
import 'package:ticket_booking_app/shared/models/enums.dart';
import 'package:ticket_booking_app/shared/models/event_model.dart';
import 'package:ticket_booking_app/shared/models/firestore_parse_utils.dart';
import 'package:ticket_booking_app/shared/models/ticket_type_model.dart';

void main() {
  group('Model Equality & Timestamp Parsing', () {
    test('BookingModel operator == mendeteksi perubahan status dan ticketCodes', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      final b1 = BookingModel(
        id: 'bkg-1',
        userId: 'u-1',
        eventId: 'e-1',
        eventName: 'Konser A',
        ticketTypeId: 'tt-1',
        ticketTypeName: 'VIP',
        quantity: 2,
        pricePerTicket: 100000,
        serviceFee: 5000,
        totalAmount: 205000,
        status: BookingStatus.menungguPembayaran,
        ordererName: 'Budi',
        ordererEmail: 'budi@example.com',
        ordererPhone: '081234567890',
        ordererName: 'Budi',
        ordererEmail: 'budi@example.com',
        ordererPhone: '081234567890',
        createdAt: now,
      );

      final b2 = b1.copyWith(
        status: BookingStatus.berhasil,
        ticketCodes: ['CODE-1', 'CODE-2'],
      );

      expect(b1 == b2, isFalse);
      expect(b1 == b1.copyWith(), isTrue);
      expect(b1.hashCode, equals(b1.copyWith().hashCode));
    });

    test('EventModel operator == mendeteksi perubahan stok ticketTypes', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      final tt1 = const TicketTypeModel(
        id: 'tt-1',
        eventId: 'e-1',
        name: 'Reguler',
        price: 50000,
        quota: 100,
        sold: 10,
        reserved: 2,
      );
      final ev1 = EventModel(
        id: 'e-1',
        organizerId: 'org-1',
        organizerName: 'Org',
        name: 'Acara',
        description: 'Desc',
        startDate: now,
        endDate: now.add(const Duration(hours: 3)),
        location: 'Venue',
        city: 'Jakarta',
        category: 'musik',
        status: EventStatus.akanDatang,
        ticketTypes: [tt1],
        createdAt: now,
        updatedAt: now,
      );

      final ev2 = ev1.copyWith(
        ticketTypes: [tt1.copyWith(sold: 11, reserved: 1)],
      );

      expect(ev1 == ev2, isFalse);
      expect(ev1 == ev1.copyWith(), isTrue);
    });

    test('CartItem operator == membandingkan quantity dan seatNumbers', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      final c1 = CartItem(
        eventId: 'e-1',
        eventName: 'Konser',
        ticketTypeId: 'tt-1',
        ticketTypeName: 'VIP',
        price: 200000,
        quantity: 1,
        eventDate: now,
        eventLocation: 'Jakarta',
        seatNumbers: const ['A1'],
      );

      final c2 = c1.copyWith(quantity: 2, seatNumbers: const ['A1', 'A2']);
      expect(c1 == c2, isFalse);
      expect(c1 == c1.copyWith(), isTrue);
    });

    test('parseDateTime aman terhadap null dan ISO string', () {
      final fallback = DateTime(2026, 1, 1);
      expect(parseDateTime(null, fallback: fallback), equals(fallback));
      expect(
        parseDateTime('2026-08-17T10:00:00.000'),
        equals(DateTime(2026, 8, 17, 10, 0)),
      );
      expect(parseNullableDateTime(null), isNull);
    });
  });
}
import 'package:flutter_test/flutter_test.dart';
import 'package:ticket_booking_app/features/booking/domain/cart_item.dart';
import 'package:ticket_booking_app/shared/models/booking_model.dart';
import 'package:ticket_booking_app/shared/models/enums.dart';
import 'package:ticket_booking_app/shared/models/event_model.dart';
import 'package:ticket_booking_app/shared/models/firestore_parse_utils.dart';
import 'package:ticket_booking_app/shared/models/ticket_type_model.dart';

void main() {
  group('Model Equality & Timestamp Parsing', () {
    test('BookingModel operator == mendeteksi perubahan status dan ticketCodes', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      final b1 = BookingModel(
        id: 'bkg-1',
        userId: 'u-1',
        eventId: 'e-1',
        eventName: 'Konser A',
        ticketTypeId: 'tt-1',
        ticketTypeName: 'VIP',
        quantity: 2,
        pricePerTicket: 100000,
        serviceFee: 5000,
        totalAmount: 205000,
        status: BookingStatus.menungguPembayaran,
        ordererName: 'Budi',
        ordererEmail: 'budi@example.com',
        ordererPhone: '081234567890',
        createdAt: now,
      );

      final b2 = b1.copyWith(
        status: BookingStatus.berhasil,
        ticketCodes: ['CODE-1', 'CODE-2'],
      );

      expect(b1 == b2, isFalse);
      expect(b1 == b1.copyWith(), isTrue);
      expect(b1.hashCode, equals(b1.copyWith().hashCode));
    });

    test('EventModel operator == mendeteksi perubahan stok ticketTypes', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      const tt1 = TicketTypeModel(
        id: 'tt-1',
        eventId: 'e-1',
        name: 'Reguler',
        price: 50000,
        quota: 100,
        sold: 10,
        reserved: 2,
      );
      final ev1 = EventModel(
        id: 'e-1',
        organizerId: 'org-1',
        organizerName: 'Org',
        name: 'Acara',
        description: 'Desc',
        startDate: now,
        endDate: now.add(const Duration(hours: 3)),
        location: 'Venue',
        city: 'Jakarta',
        category: 'musik',
        status: EventStatus.akanDatang,
        ticketTypes: [tt1],
        createdAt: now,
        updatedAt: now,
      );

      final ev2 = ev1.copyWith(
        ticketTypes: [tt1.copyWith(sold: 11, reserved: 1)],
      );

      expect(ev1 == ev2, isFalse);
      expect(ev1 == ev1.copyWith(), isTrue);
    });

    test('CartItem operator == membandingkan quantity dan seatNumbers', () {
      final now = DateTime(2026, 6, 1, 10, 0);
      final c1 = CartItem(
        eventId: 'e-1',
        eventName: 'Konser',
        ticketTypeId: 'tt-1',
        ticketTypeName: 'VIP',
        price: 200000,
        quantity: 1,
        eventDate: now,
        eventLocation: 'Jakarta',
        seatNumbers: const ['A1'],
      );

      final c2 = c1.copyWith(quantity: 2, seatNumbers: const ['A1', 'A2']);
      expect(c1 == c2, isFalse);
      expect(c1 == c1.copyWith(), isTrue);
    });

    test('parseDateTime aman terhadap null dan ISO string', () {
      final fallback = DateTime(2026, 1, 1);
      expect(parseDateTime(null, fallback: fallback), equals(fallback));
      expect(
        parseDateTime('2026-08-17T10:00:00.000'),
        equals(DateTime(2026, 8, 17, 10, 0)),
      );
      expect(parseNullableDateTime(null), isNull);
    });
  });
}

