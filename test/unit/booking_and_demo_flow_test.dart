import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ticket_booking_app/features/booking/data/demo_booking_repository.dart';
import 'package:ticket_booking_app/features/booking/domain/cart_item.dart';
import 'package:ticket_booking_app/features/booking/domain/cart_provider.dart';
import 'package:ticket_booking_app/features/booking/domain/checkout_provider.dart';
import 'package:ticket_booking_app/shared/models/booking_model.dart';
import 'package:ticket_booking_app/shared/models/enums.dart';
import 'package:ticket_booking_app/shared/services/local_demo_store.dart';
import 'package:ticket_booking_app/shared/services/ticket_verification_service.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    await LocalDemoStore.instance.resetAndReseed();
  });

  group('CheckoutNotifier.hitungBiayaLayanan', () {
    test('tiket gratis (Rp 0) menghasilkan biaya layanan Rp 0', () {
      expect(CheckoutNotifier.hitungBiayaLayanan(0), equals(0.0));
      expect(CheckoutNotifier.hitungBiayaLayanan(-100), equals(0.0));
    });

    test('menerapkan minimum Rp 2.500, persentase 2.5%, dan maksimum Rp 50.000', () {
      expect(CheckoutNotifier.hitungBiayaLayanan(50000), equals(2500.0));
      expect(CheckoutNotifier.hitungBiayaLayanan(1000000), equals(25000.0));
      expect(CheckoutNotifier.hitungBiayaLayanan(5000000), equals(50000.0));
    });
  });

  group('CartNotifier', () {
    test('mempertahankan seatNumbers dan membatasi maksimal 5 tiket', () {
      final notifier = CartNotifier();
      final now = DateTime(2026, 8, 17);

      final ok1 = notifier.addOrUpdateItem(
        CartItem(
          eventId: 'e1',
          eventName: 'Acara 1',
          ticketTypeId: 'tt1',
          ticketTypeName: 'VIP',
          price: 100000,
          quantity: 3,
          eventDate: now,
          eventLocation: 'Jakarta',
          seatNumbers: const ['A1', 'A2', 'A3'],
        ),
      );
      expect(ok1, isTrue);
      expect(notifier.state.items.first.seatNumbers, equals(['A1', 'A2', 'A3']));

      final rejected = notifier.addOrUpdateItem(
        CartItem(
          eventId: 'e1',
          eventName: 'Acara 1',
          ticketTypeId: 'tt2',
          ticketTypeName: 'Reguler',
          price: 50000,
          quantity: 3,
          eventDate: now,
          eventLocation: 'Jakarta',
        ),
      );
      expect(rejected, isFalse);
      expect(notifier.state.errorMessage, isNotNull);
    });
  });

  group('Alur DemoBookingRepository & TicketVerificationService', () {
    test('tiket gratis langsung terbit dengan status berhasil tanpa biaya layanan', () async {
      final store = LocalDemoStore.instance;
      final repo = DemoBookingRepository(store: store);

      final event = store.getEvent('evt-flutter-summit')!;
      final freeType = event.ticketTypes.firstWhere((t) => t.price == 0);

      final created = await repo.createBooking(
        BookingModel(
          id: '',
          userId: 'demo-user-pengguna-001',
          eventId: event.id,
          eventName: event.name,
          ticketTypeId: freeType.id,
          ticketTypeName: freeType.name,
          quantity: 2,
          pricePerTicket: 0,
          serviceFee: 0,
          totalAmount: 0,
          status: BookingStatus.menungguPembayaran,
          ordererName: 'Rizki',
          ordererEmail: 'pengguna@demo.com',
          ordererPhone: '081234567890',
          createdAt: DateTime.now(),
        ),
      );

      expect(created.status, equals(BookingStatus.berhasil));
      expect(created.ticketCodes.length, equals(2));
      expect(created.serviceFee, equals(0.0));
      expect(store.getTicket(created.ticketCodes.first)?.status, equals(TicketStatus.aktif));
    });

    test('create -> confirmPayment -> verifyTicket -> cancelBooking menjaga stok dan kursi', () async {
      final store = LocalDemoStore.instance;
      final repo = DemoBookingRepository(store: store);
      final verifier = TicketVerificationService(demoStore: store);

      final eventBefore = store.getEvent('evt-soundwave-2026')!;
      final ttBefore = eventBefore.ticketTypes.firstWhere((t) => t.id == 'tt-sw-vip');

      // 1. Buat booking berbayar dengan pilihan kursi
      final pending = await repo.createBooking(
        BookingModel(
          id: '',
          userId: 'demo-user-pengguna-001',
          eventId: eventBefore.id,
          eventName: eventBefore.name,
          ticketTypeId: ttBefore.id,
          ticketTypeName: ttBefore.name,
          quantity: 2,
          pricePerTicket: ttBefore.price,
          serviceFee: 37500,
          totalAmount: 1537500,
          status: BookingStatus.menungguPembayaran,
          seatNumbers: const ['B6', 'B7'],
          ordererName: 'Rizki',
          ordererEmail: 'pengguna@demo.com',
          ordererPhone: '081234567890',
          createdAt: DateTime.now(),
        ),
      );

      expect(pending.status, equals(BookingStatus.menungguPembayaran));
      final afterCreateTt = store
          .getEvent(eventBefore.id)!
          .ticketTypes
          .firstWhere((t) => t.id == ttBefore.id);
      expect(afterCreateTt.reserved, equals(ttBefore.reserved + 2));
      expect(
        store.getSeatMap(eventBefore.id)!.findSeat('B6')!.status,
        equals(SeatStatus.terisi),
      );

      // 2. Konfirmasi pembayaran gratis via QRIS
      final paid = await repo.confirmPayment(pending.id, paymentMethod: 'QRIS');
      expect(paid.status, equals(BookingStatus.berhasil));
      expect(paid.ticketCodes.length, equals(2));

      final afterPayTt = store
          .getEvent(eventBefore.id)!
          .ticketTypes
          .firstWhere((t) => t.id == ttBefore.id);
      expect(afterPayTt.reserved, equals(ttBefore.reserved));
      expect(afterPayTt.sold, equals(ttBefore.sold + 2));

      // 3. Scan QR tiket pertama kali -> TicketValid, kedua kali -> TicketAlreadyUsed
      final code1 = paid.ticketCodes.first;
      final scan1 = await verifier.verifyTicket(
        ticketCode: code1,
        scannerId: 'demo-user-penyelenggara-001',
      );
      expect(scan1, isA<TicketValid>());

      final scan2 = await verifier.verifyTicket(
        ticketCode: code1,
        scannerId: 'demo-user-penyelenggara-001',
      );
      expect(scan2, isA<TicketAlreadyUsed>());

      // 4. Penyelenggara lain tidak boleh memindai tiket acara ini
      final wrongOrgScan = await verifier.verifyTicket(
        ticketCode: paid.ticketCodes[1],
        scannerId: 'other-organizer-id',
      );
      expect(wrongOrgScan, isA<VerificationError>());

      // 5. Batalkan booking -> stok sold kembali, kursi B6/B7 tersedia lagi, tiket kedua dibatalkan
      await repo.cancelBooking(paid.id);
      final afterCancelTt = store
          .getEvent(eventBefore.id)!
          .ticketTypes
          .firstWhere((t) => t.id == ttBefore.id);
      expect(afterCancelTt.sold, equals(ttBefore.sold));
      expect(
        store.getSeatMap(eventBefore.id)!.findSeat('B6')!.status,
        equals(SeatStatus.tersedia),
      );
      final scanCancelled = await verifier.verifyTicket(
        ticketCode: paid.ticketCodes[1],
        scannerId: 'demo-user-penyelenggara-001',
      );
      expect(scanCancelled, isA<TicketCancelled>());
    });
  });
}
