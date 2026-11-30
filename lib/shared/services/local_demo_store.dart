import 'dart:async';
import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/booking_model.dart';
import '../models/enums.dart';
import '../models/event_model.dart';
import '../models/notification_model.dart';
import '../models/payment_model.dart';
import '../models/seat_map_model.dart';
import '../models/ticket_model.dart';
import '../models/ticket_type_model.dart';
import '../models/user_model.dart';
import '../models/verification_log_model.dart';

/// Penyimpanan lokal reaktif berbasis memori + Hive untuk Mode Demo 100% Gratis.
///
/// Memungkinkan seluruh alur aplikasi (auth, daftar acara, filter, peta kursi,
/// keranjang, checkout, pembayaran virtual, QR Code tiket, scanner QR, dan
/// panel penyelenggara) berjalan mulus tanpa setup Firebase Console.
class LocalDemoStore {
  LocalDemoStore._() {
    _seedDefaults();
  }

  static final LocalDemoStore instance = LocalDemoStore._();

  static const String boxName = 'local_demo_store';
  static const String _stateKey = 'snapshot_v1';
  static const Uuid _uuid = Uuid();

  final Map<String, UserModel> _users = {};
  final Map<String, String> _passwords = {};
  final Map<String, EventModel> _events = {};
  final Map<String, SeatMapModel> _seatMaps = {};
  final Map<String, BookingModel> _bookings = {};
  final Map<String, TicketModel> _tickets = {};
  final Map<String, PaymentModel> _payments = {};
  final Map<String, NotificationModel> _notifications = {};
  final List<VerificationLogModel> _verificationLogs = [];

  String? _currentUserId;

  final _authController = StreamController<UserModel?>.broadcast();
  final _eventsController = StreamController<void>.broadcast();
  final _seatMapsController = StreamController<String>.broadcast();
  final _bookingsController = StreamController<String>.broadcast();
  final _notificationsController = StreamController<String>.broadcast();

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<String>(boxName);
    }
    instance._restoreFromHive();
  }

  // ── Reactive Getters & Streams ───────────────────────────────────────────

  UserModel? get currentUser =>
      _currentUserId != null ? _users[_currentUserId] : null;

  Stream<UserModel?> watchAuthState() async* {
    yield currentUser;
    yield* _authController.stream;
  }

  List<EventModel> get allEvents {
    final list = _events.values.toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));
    return list;
  }

  EventModel? getEvent(String eventId) => _events[eventId];

  Stream<EventModel> watchEvent(String eventId) async* {
    final current = _events[eventId];
    if (current != null) yield current;
    await for (final _ in _eventsController.stream) {
      final updated = _events[eventId];
      if (updated != null) yield updated;
    }
  }

  SeatMapModel? getSeatMap(String eventId) => _seatMaps[eventId];

  Stream<SeatMapModel> watchSeatMap(String eventId) async* {
    final current = _seatMaps[eventId];
    if (current != null) yield current;
    await for (final updatedId in _seatMapsController.stream) {
      if (updatedId == eventId && _seatMaps[eventId] != null) {
        yield _seatMaps[eventId]!;
      }
    }
  }

  List<BookingModel> getUserBookings(String userId) {
    _expireStaleBookings(userId: userId);
    final list = _bookings.values.where((b) => b.userId == userId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<BookingModel> getEventBookings(String eventId) {
    _expireStaleBookings();
    final list = _bookings.values.where((b) => b.eventId == eventId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  BookingModel? getBooking(String bookingId) {
    _expireStaleBookings();
    return _bookings[bookingId];
  }

  Stream<BookingModel> watchBooking(String bookingId) async* {
    final current = getBooking(bookingId);
    if (current != null) yield current;
    await for (final updatedId in _bookingsController.stream) {
      if (updatedId == bookingId) {
        final next = getBooking(bookingId);
        if (next != null) yield next;
      }
    }
  }

  TicketModel? getTicket(String code) => _tickets[code];

  List<TicketModel> getTicketsForBooking(String bookingId) {
    return _tickets.values.where((t) => t.bookingId == bookingId).toList();
  }

  List<NotificationModel> getUserNotifications(String userId) {
    final list = _notifications.values.where((n) => n.userId == userId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Stream<List<NotificationModel>> watchUserNotifications(String userId) async* {
    yield getUserNotifications(userId);
    await for (final targetUserId in _notificationsController.stream) {
      if (targetUserId == userId || targetUserId == '*') {
        yield getUserNotifications(userId);
      }
    }
  }

  // ── Mutations ────────────────────────────────────────────────────────────

  UserModel? findUserByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final u in _users.values) {
      if (u.email.toLowerCase() == normalized) return u;
    }
    return null;
  }

  UserModel? getUserById(String userId) => _users[userId];

  String? getPasswordForUser(String userId) => _passwords[userId];

  void setCurrentUser(String? userId) {
    _currentUserId = userId;
    _authController.add(currentUser);
    _persistToHive();
  }

  void upsertUser(UserModel user, {String? password}) {
    _users[user.id] = user;
    if (password != null) {
      _passwords[user.id] = password;
    }
    if (_currentUserId == user.id) {
      _authController.add(user);
    }
    _persistToHive();
  }

  void upsertEvent(EventModel event) {
    _events[event.id] = event;
    if (event.hasSeatMap && !_seatMaps.containsKey(event.id)) {
      _seatMaps[event.id] =
          generateDefaultSeatMap(event.id, event.ticketTypes);
      _seatMapsController.add(event.id);
    }
    _eventsController.add(null);
    _persistToHive();
  }

  void upsertSeatMap(SeatMapModel seatMap) {
    _seatMaps[seatMap.eventId] = seatMap;
    _seatMapsController.add(seatMap.eventId);
    _persistToHive();
  }

  void upsertBooking(BookingModel booking) {
    _bookings[booking.id] = booking;
    _bookingsController.add(booking.id);
    _persistToHive();
  }

  void upsertTicket(TicketModel ticket) {
    _tickets[ticket.code] = ticket;
    _persistToHive();
  }

  void upsertPayment(PaymentModel payment) {
    _payments[payment.id] = payment;
    _persistToHive();
  }

  void addNotification(NotificationModel notification) {
    _notifications[notification.id] = notification;
    _notificationsController.add(notification.userId);
    _persistToHive();
  }

  void markNotificationRead(String notificationId) {
    final existing = _notifications[notificationId];
    if (existing == null || existing.isRead) return;
    _notifications[notificationId] = existing.copyWith(isRead: true);
    _notificationsController.add(existing.userId);
    _persistToHive();
  }

  void markAllNotificationsRead(String userId) {
    bool changed = false;
    for (final entry in _notifications.entries.toList()) {
      if (entry.value.userId == userId && !entry.value.isRead) {
        _notifications[entry.key] = entry.value.copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) {
      _notificationsController.add(userId);
      _persistToHive();
    }
  }

  void addVerificationLog(VerificationLogModel log) {
    _verificationLogs.add(log);
    _persistToHive();
  }

  List<VerificationLogModel> get verificationLogs =>
      List.unmodifiable(_verificationLogs);

  String newId() => _uuid.v4();

  /// Memastikan acara dengan `hasSeatMap == true` memiliki peta kursi default.
  static SeatMapModel generateDefaultSeatMap(
    String eventId,
    List<TicketTypeModel> ticketTypes,
  ) {
    final rows = ['A', 'B', 'C', 'D', 'E', 'F'];
    const cols = 8;
    final seats = <SeatModel>[];

    // Urutkan jenis tiket termahal di baris depan
    final sorted = List<TicketTypeModel>.from(ticketTypes)
      ..sort((a, b) => b.price.compareTo(a.price));

    String pickTypeId(int rowIndex) {
      if (sorted.isEmpty) return 'default';
      if (sorted.length == 1) return sorted.first.id;
      if (sorted.length == 2) {
        return rowIndex < 2 ? sorted[0].id : sorted[1].id;
      }
      if (rowIndex == 0) return sorted[0].id;
      if (rowIndex <= 2) return sorted[1].id;
      return sorted[2].id;
    }

    for (var r = 0; r < rows.length; r++) {
      final typeId = pickTypeId(r);
      for (var c = 1; c <= cols; c++) {
        seats.add(
          SeatModel(
            seatNumber: '${rows[r]}$c',
            ticketTypeId: typeId,
            status: SeatStatus.tersedia,
          ),
        );
      }
    }

    return SeatMapModel(
      eventId: eventId,
      rows: rows.length,
      columns: cols,
      seats: seats,
    );
  }

  void _expireStaleBookings({String? userId}) {
    final now = DateTime.now();
    bool changed = false;
    for (final b in _bookings.values.toList()) {
      if (userId != null && b.userId != userId) continue;
      if (b.status == BookingStatus.menungguPembayaran &&
          b.expiresAt != null &&
          now.isAfter(b.expiresAt!)) {
        _bookings[b.id] = b.copyWith(
          status: BookingStatus.kadaluarsa,
          cancelledAt: now,
        );
        // Kembalikan reserved pada event
        final ev = _events[b.eventId];
        if (ev != null) {
          final updatedTypes = ev.ticketTypes.map((tt) {
            if (tt.id != b.ticketTypeId) return tt;
            return tt.copyWith(
              reserved: (tt.reserved - b.quantity).clamp(0, tt.quota),
            );
          }).toList();
          _events[ev.id] = ev.copyWith(ticketTypes: updatedTypes);
        }
        // Bebaskan kursi jika ada
        if (b.seatNumbers != null && b.seatNumbers!.isNotEmpty) {
          final sm = _seatMaps[b.eventId];
          if (sm != null) {
            final released = sm.seats.map((s) {
              if (b.seatNumbers!.contains(s.seatNumber)) {
                return s.copyWith(status: SeatStatus.tersedia);
              }
              return s;
            }).toList();
            _seatMaps[b.eventId] = sm.copyWith(seats: released);
            _seatMapsController.add(b.eventId);
          }
        }
        changed = true;
      }
    }
    if (changed) {
      _eventsController.add(null);
      _persistToHive();
    }
  }

  /// Reset semua data ke kondisi awal yang bersih.
  Future<void> resetAndReseed() async {
    _users.clear();
    _passwords.clear();
    _events.clear();
    _seatMaps.clear();
    _bookings.clear();
    _tickets.clear();
    _payments.clear();
    _notifications.clear();
    _verificationLogs.clear();

    _seedDefaults();
    _authController.add(currentUser);
    _eventsController.add(null);
    for (final id in _seatMaps.keys) {
      _seatMapsController.add(id);
    }
    _notificationsController.add('*');
    await _persistToHive();
  }

  // ── Seed Initial Demo Data ───────────────────────────────────────────────

  void _seedDefaults() {
    final now = DateTime.now();

    const userId = 'demo-user-pengguna-001';
    const orgId = 'demo-user-penyelenggara-001';

    _users[userId] = UserModel(
      id: userId,
      name: 'Rizki Pratama',
      email: 'pengguna@demo.com',
      phone: '081234567890',
      role: UserRole.pengguna,
      createdAt: now.subtract(const Duration(days: 30)),
      updatedAt: now,
      lastActiveAt: now,
    );
    _passwords[userId] = 'Demo1234';

    _users[orgId] = UserModel(
      id: orgId,
      name: 'Nusantara Live Organizer',
      email: 'penyelenggara@demo.com',
      phone: '081298765432',
      role: UserRole.penyelenggara,
      createdAt: now.subtract(const Duration(days: 60)),
      updatedAt: now,
      lastActiveAt: now,
    );
    _passwords[orgId] = 'Demo1234';

    // 8 realistic Indonesian events owned by orgId
    final events = <EventModel>[
      EventModel(
        id: 'evt-soundwave-2026',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Soundwave Nusantara Festival 2026',
        description:
            'Festival musik tahunan terbesar yang menghadirkan musisi indie, pop, dan elektronik papan atas Indonesia dalam tiga panggung spektakuler. Dilengkapi area kuliner lokal, instalasi seni cahaya, dan zona VIP eksklusif.',
        startDate: now.add(const Duration(days: 14, hours: 16)),
        endDate: now.add(const Duration(days: 14, hours: 23)),
        location: 'Gelora Bung Karno (GBK) Senayan',
        city: 'Jakarta',
        category: 'musik',
        status: EventStatus.akanDatang,
        hasSeatMap: true,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-sw-reg',
            eventId: 'evt-soundwave-2026',
            name: 'Reguler Tribune',
            price: 350000,
            quota: 300,
            sold: 145,
            reserved: 2,
            description: 'Akses area tribun & festival utama',
          ),
          TicketTypeModel(
            id: 'tt-sw-vip',
            eventId: 'evt-soundwave-2026',
            name: 'VIP Lounge',
            price: 750000,
            quota: 120,
            sold: 68,
            reserved: 0,
            description: 'Kursi pandang strategis + jalur masuk cepat',
          ),
          TicketTypeModel(
            id: 'tt-sw-vvip',
            eventId: 'evt-soundwave-2026',
            name: 'VVIP Front Row',
            price: 1500000,
            quota: 40,
            sold: 26,
            reserved: 0,
            description: 'Baris terdepan panggung + merchandise resmi',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 20)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-flutter-summit',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Indonesia Mobile & AI Tech Summit',
        description:
            'Konferensi teknologi gratis bagi pengembang aplikasi mobile, AI engineer, dan desainer UI/UX. Dapatkan sesi hands-on arsitektur Flutter modern, Firebase gratis, serta networking langsung bersama praktisi industri.',
        startDate: now.add(const Duration(days: 5, hours: 9)),
        endDate: now.add(const Duration(days: 5, hours: 17)),
        location: 'Sabuga Convention Hall ITB',
        city: 'Bandung',
        category: 'seminar',
        status: EventStatus.akanDatang,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-tech-free',
            eventId: 'evt-flutter-summit',
            name: 'Tiket Komunitas (Gratis)',
            price: 0,
            quota: 400,
            sold: 280,
            reserved: 0,
            description: 'Akses penuh seluruh sesi keynote & e-sertifikat',
          ),
          TicketTypeModel(
            id: 'tt-tech-pro',
            eventId: 'evt-flutter-summit',
            name: 'Workshop Pass + Lunch',
            price: 150000,
            quota: 80,
            sold: 42,
            reserved: 0,
            description: 'Termasuk makan siang, kopi, dan modul workshop',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 15)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-teater-koma',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Opera Panji: Malam di Keraton',
        description:
            'Pertunjukan teater musikal kontemporer memadukan orkestra gamelan modern, tata panggung proyeksi 3D, dan koreografi tari klasik Jawa.',
        startDate: now.add(const Duration(days: 9, hours: 19)),
        endDate: now.add(const Duration(days: 9, hours: 22)),
        location: 'Taman Budaya Yogyakarta',
        city: 'Yogyakarta',
        category: 'teater',
        status: EventStatus.akanDatang,
        hasSeatMap: true,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-tk-balkon',
            eventId: 'evt-teater-koma',
            name: 'Balkon',
            price: 200000,
            quota: 150,
            sold: 92,
            reserved: 0,
          ),
          TicketTypeModel(
            id: 'tt-tk-vip',
            eventId: 'evt-teater-koma',
            name: 'Orkestra VIP',
            price: 450000,
            quota: 80,
            sold: 55,
            reserved: 0,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 12)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-bali-marathon',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Bali Sunrise Half Marathon 21K',
        description:
            'Ajang lari pesisir pantai Sanur saat matahari terbit. Tersedia kategori 5K Fun Run, 10K Challenge, dan 21K Half Marathon dengan race pack eksklusif serta medali finisher.',
        startDate: now.add(const Duration(days: 22, hours: 5)),
        endDate: now.add(const Duration(days: 22, hours: 11)),
        location: 'Pantai Mertasari, Sanur',
        city: 'Bali',
        category: 'olahraga',
        status: EventStatus.akanDatang,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-bm-5k',
            eventId: 'evt-bali-marathon',
            name: 'Kategori 5K',
            price: 250000,
            quota: 500,
            sold: 310,
            reserved: 0,
          ),
          TicketTypeModel(
            id: 'tt-bm-21k',
            eventId: 'evt-bali-marathon',
            name: 'Half Marathon 21K',
            price: 490000,
            quota: 250,
            sold: 198,
            reserved: 0,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 18)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-art-surabaya',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Pameran Seni Digital: Cahaya Khatulistiwa',
        description:
            'Pameran seni imersif 360 derajat yang merayakan kekayaan flora dan arsitektur Nusantara melalui instalasi proyektor interaktif dan seni suara.',
        startDate: now.subtract(const Duration(hours: 2)),
        endDate: now.add(const Duration(days: 3)),
        location: 'Balai Pemuda Surabaya',
        city: 'Surabaya',
        category: 'pameran',
        status: EventStatus.berlangsung,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-art-weekday',
            eventId: 'evt-art-surabaya',
            name: 'Tiket Masuk Harian',
            price: 85000,
            quota: 350,
            sold: 215,
            reserved: 0,
          ),
          TicketTypeModel(
            id: 'tt-art-all',
            eventId: 'evt-art-surabaya',
            name: 'All-Day Photo Pass',
            price: 145000,
            quota: 100,
            sold: 76,
            reserved: 0,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-jazz-kemang',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Midnight Jazz & Soul Session',
        description:
            'Malam intim bersama kuartet jazz terkemuka ibu kota, lengkap dengan sajian kopi spesialti dan suasana akustik hangat.',
        startDate: now.add(const Duration(days: 3, hours: 20)),
        endDate: now.add(const Duration(days: 3, hours: 23)),
        location: 'Lippo Mall Kemang Atrium',
        city: 'Jakarta',
        category: 'musik',
        status: EventStatus.akanDatang,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-jk-std',
            eventId: 'evt-jazz-kemang',
            name: 'Standing / Festival',
            price: 175000,
            quota: 120,
            sold: 108,
            reserved: 0,
            description: 'Sisa kuota terbatas!',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 8)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-badminton-open',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Indonesia Masters Exhibition Match',
        description:
            'Pertandingan eksibisi bulu tangkis antara legenda juara dunia melawan bintang muda pelatnas di Istora.',
        startDate: now.add(const Duration(days: 18, hours: 14)),
        endDate: now.add(const Duration(days: 18, hours: 21)),
        location: 'Istora Senayan',
        city: 'Jakarta',
        category: 'olahraga',
        status: EventStatus.akanDatang,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-bd-cat2',
            eventId: 'evt-badminton-open',
            name: 'Tribun Kategori 2',
            price: 180000,
            quota: 400,
            sold: 260,
            reserved: 0,
          ),
          TicketTypeModel(
            id: 'tt-bd-vip',
            eventId: 'evt-badminton-open',
            name: 'Courtside VIP',
            price: 550000,
            quota: 60,
            sold: 48,
            reserved: 0,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 7)),
        updatedAt: now,
      ),
      EventModel(
        id: 'evt-startup-clinic',
        organizerId: orgId,
        organizerName: 'Nusantara Live Organizer',
        name: 'Product Design & Startup Pitch Night',
        description:
            'Sesi bedah produk dan pitching startup bersama mentor berpengalaman di Bandung Creative Hub.',
        startDate: now.add(const Duration(days: 12, hours: 18)),
        endDate: now.add(const Duration(days: 12, hours: 21)),
        location: 'Bandung Creative Hub',
        city: 'Bandung',
        category: 'seminar',
        status: EventStatus.akanDatang,
        hasSeatMap: false,
        ticketTypes: const [
          TicketTypeModel(
            id: 'tt-sc-reg',
            eventId: 'evt-startup-clinic',
            name: 'Peserta Umum',
            price: 75000,
            quota: 150,
            sold: 95,
            reserved: 0,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now,
      ),
    ];

    for (final ev in events) {
      _events[ev.id] = ev;
      if (ev.hasSeatMap) {
        final sm = generateDefaultSeatMap(ev.id, ev.ticketTypes);
        // Tandai beberapa kursi terisi agar visual peta kursi realistis
        final preOccupied = {'A3', 'A4', 'B5', 'D2', 'D3'};
        final seats = sm.seats.map((s) {
          if (preOccupied.contains(s.seatNumber)) {
            return s.copyWith(status: SeatStatus.terisi);
          }
          return s;
        }).toList();
        _seatMaps[ev.id] = sm.copyWith(seats: seats);
      }
    }

    // Seed 1 active paid booking with 2 real TicketModel records (scannable!)
    const activeBookingId = 'demo-booking-aktif-001';
    final ticketCode1 = 'TIX-SW2026-A101';
    final ticketCode2 = 'TIX-SW2026-A102';
    final paidAt = now.subtract(const Duration(days: 1));
    final swEvent = _events['evt-soundwave-2026']!;

    _bookings[activeBookingId] = BookingModel(
      id: activeBookingId,
      userId: userId,
      eventId: swEvent.id,
      eventName: swEvent.name,
      eventDate: swEvent.startDate,
      eventLocation: '${swEvent.location}, ${swEvent.city}',
      ticketTypeId: 'tt-sw-vip',
      ticketTypeName: 'VIP Lounge',
      quantity: 2,
      pricePerTicket: 750000,
      serviceFee: 37500,
      totalAmount: 1537500,
      status: BookingStatus.berhasil,
      ticketCodes: [ticketCode1, ticketCode2],
      seatNumbers: const ['B2', 'B3'],
      ordererName: 'Rizki Pratama',
      ordererEmail: 'pengguna@demo.com',
      ordererPhone: '081234567890',
      paymentMethod: 'QRIS',
      createdAt: paidAt,
      paidAt: paidAt,
    );

    _tickets[ticketCode1] = TicketModel(
      code: ticketCode1,
      bookingId: activeBookingId,
      userId: userId,
      eventId: swEvent.id,
      eventName: swEvent.name,
      eventDate: swEvent.startDate,
      eventLocation: '${swEvent.location}, ${swEvent.city}',
      ticketTypeName: 'VIP Lounge',
      seatNumber: 'B2',
      status: TicketStatus.aktif,
      issuedAt: paidAt,
    );
    _tickets[ticketCode2] = TicketModel(
      code: ticketCode2,
      bookingId: activeBookingId,
      userId: userId,
      eventId: swEvent.id,
      eventName: swEvent.name,
      eventDate: swEvent.startDate,
      eventLocation: '${swEvent.location}, ${swEvent.city}',
      ticketTypeName: 'VIP Lounge',
      seatNumber: 'B3',
      status: TicketStatus.aktif,
      issuedAt: paidAt,
    );

    // Mark B2 & B3 occupied on Soundwave seat map
    final swMap = _seatMaps[swEvent.id]!;
    _seatMaps[swEvent.id] = swMap.copyWith(
      seats: swMap.seats.map((s) {
        if (s.seatNumber == 'B2' || s.seatNumber == 'B3') {
          return s.copyWith(status: SeatStatus.terisi);
        }
        return s;
      }).toList(),
    );

    // Seed 1 pending payment booking
    const pendingBookingId = 'demo-booking-pending-002';
    final jazzEvent = _events['evt-jazz-kemang']!;
    _bookings[pendingBookingId] = BookingModel(
      id: pendingBookingId,
      userId: userId,
      eventId: jazzEvent.id,
      eventName: jazzEvent.name,
      eventDate: jazzEvent.startDate,
      eventLocation: '${jazzEvent.location}, ${jazzEvent.city}',
      ticketTypeId: 'tt-jk-std',
      ticketTypeName: 'Standing / Festival',
      quantity: 2,
      pricePerTicket: 175000,
      serviceFee: 8750,
      totalAmount: 358750,
      status: BookingStatus.menungguPembayaran,
      ordererName: 'Rizki Pratama',
      ordererEmail: 'pengguna@demo.com',
      ordererPhone: '081234567890',
      createdAt: now.subtract(const Duration(minutes: 1)),
      expiresAt: now.add(const Duration(minutes: 14)),
    );

    // Seed 3 sample notifications
    _notifications['notif-demo-1'] = NotificationModel(
      id: 'notif-demo-1',
      userId: userId,
      title: 'Pembayaran Berhasil!',
      body: '2 tiket VIP Lounge untuk Soundwave Nusantara Festival 2026 siap digunakan.',
      type: 'booking_success',
      targetRoute: '/tiket/$activeBookingId',
      targetId: activeBookingId,
      isRead: false,
      createdAt: paidAt,
    );
    _notifications['notif-demo-2'] = NotificationModel(
      id: 'notif-demo-2',
      userId: userId,
      title: 'Menunggu Pembayaran',
      body: 'Selesaikan pembayaran untuk Midnight Jazz & Soul Session sebelum batas waktu habis.',
      type: 'event_reminder',
      targetRoute: '/pembayaran/$pendingBookingId',
      targetId: pendingBookingId,
      isRead: false,
      createdAt: now.subtract(const Duration(minutes: 1)),
    );
    _notifications['notif-demo-3'] = NotificationModel(
      id: 'notif-demo-3',
      userId: orgId,
      title: 'Penjualan Tiket Baru',
      body: '2 tiket VIP Lounge Soundwave Nusantara Festival 2026 berhasil terjual.',
      type: 'booking_success',
      targetRoute: '/penyelenggara',
      targetId: swEvent.id,
      isRead: false,
      createdAt: paidAt,
    );
  }

  // ── Hive JSON Persistence ────────────────────────────────────────────────

  Future<void> _persistToHive() async {
    if (!Hive.isBoxOpen(boxName)) return;
    try {
      final payload = {
        'currentUserId': _currentUserId,
        'users': _users.values.map((u) => u.toMap()).toList(),
        'passwords': _passwords,
        'events': _events.values.map((e) => e.toMap()).toList(),
        'seatMaps': _seatMaps.values.map((s) => s.toMap()).toList(),
        'bookings': _bookings.values.map((b) => b.toMap()).toList(),
        'tickets': _tickets.values.map((t) => t.toMap()).toList(),
        'payments': _payments.values.map((p) => p.toMap()).toList(),
        'notifications': _notifications.values.map((n) => n.toMap()).toList(),
        'verificationLogs':
            _verificationLogs.map((v) => v.toMap()).toList(),
      };
      await Hive.box<String>(boxName).put(_stateKey, jsonEncode(payload));
    } catch (_) {
      // Abaikan error serialisasi sementara agar tidak mengganggu UX
    }
  }

  void _restoreFromHive() {
    if (!Hive.isBoxOpen(boxName)) return;
    final raw = Hive.box<String>(boxName).get(_stateKey);
    if (raw == null || raw.isEmpty) {
      _persistToHive();
      return;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _users.clear();
      _passwords.clear();
      _events.clear();
      _seatMaps.clear();
      _bookings.clear();
      _tickets.clear();
      _payments.clear();
      _notifications.clear();
      _verificationLogs.clear();

      _currentUserId = map['currentUserId'] as String?;

      for (final u in (map['users'] as List<dynamic>? ?? [])) {
        final model = UserModel.fromMap(Map<String, dynamic>.from(u as Map));
        _users[model.id] = model;
      }
      final pw = map['passwords'] as Map<String, dynamic>? ?? {};
      for (final e in pw.entries) {
        _passwords[e.key] = e.value as String;
      }
      for (final ev in (map['events'] as List<dynamic>? ?? [])) {
        final model = EventModel.fromMap(Map<String, dynamic>.from(ev as Map));
        _events[model.id] = model;
      }
      for (final sm in (map['seatMaps'] as List<dynamic>? ?? [])) {
        final model =
            SeatMapModel.fromMap(Map<String, dynamic>.from(sm as Map));
        _seatMaps[model.eventId] = model;
      }
      for (final b in (map['bookings'] as List<dynamic>? ?? [])) {
        final model =
            BookingModel.fromMap(Map<String, dynamic>.from(b as Map));
        _bookings[model.id] = model;
      }
      for (final t in (map['tickets'] as List<dynamic>? ?? [])) {
        final model =
            TicketModel.fromMap(Map<String, dynamic>.from(t as Map));
        _tickets[model.code] = model;
      }
      for (final p in (map['payments'] as List<dynamic>? ?? [])) {
        final model =
            PaymentModel.fromMap(Map<String, dynamic>.from(p as Map));
        _payments[model.id] = model;
      }
      for (final n in (map['notifications'] as List<dynamic>? ?? [])) {
        final model =
            NotificationModel.fromMap(Map<String, dynamic>.from(n as Map));
        _notifications[model.id] = model;
      }
      for (final v in (map['verificationLogs'] as List<dynamic>? ?? [])) {
        _verificationLogs.add(
          VerificationLogModel.fromMap(Map<String, dynamic>.from(v as Map)),
        );
      }
    } catch (_) {
      _seedDefaults();
    }
  }
}
