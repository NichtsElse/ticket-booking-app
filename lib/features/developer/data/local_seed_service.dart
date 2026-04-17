import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Service untuk seed data demo langsung dari Flutter (tanpa Cloud Function).
///
/// Membuat akun Auth demo dan mengisi Firestore dengan data dummy.
class LocalSeedService {
  LocalSeedService._();
  static final LocalSeedService instance = LocalSeedService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String _demoUserId = 'demo-user-pengguna-001';
  static const String _demoOrgId = 'demo-user-penyelenggara-001';

  static const String _demoUserEmail = 'pengguna@demo.com';
  static const String _demoOrgEmail = 'penyelenggara@demo.com';
  static const String _demoPassword = 'Demo1234';

  // ---------------------------------------------------------------------------
  // Cek apakah data sudah ada
  // ---------------------------------------------------------------------------

  Future<bool> dataExists() async {
    final snap = await _db.collection('events').limit(1).get();
    return snap.docs.isNotEmpty;
  }

  // ---------------------------------------------------------------------------
  // Seed utama
  // ---------------------------------------------------------------------------

  Future<void> seed({bool force = false}) async {
    if (!force && await dataExists()) {
      throw Exception('Data demo sudah ada. Gunakan force=true untuk menimpa.');
    }

    debugPrint('[LocalSeed] Memulai seed data demo...');

    // Simpan UID user yang sedang login sebelum proses seed
    final currentUserId = _auth.currentUser?.uid;

    // 1. Buat akun Auth demo
    await _createDemoAccounts();

    // 2. Seed Firestore (gunakan currentUserId agar booking muncul di akun yang login)
    await _seedFirestore(currentUserId: currentUserId);

    debugPrint('[LocalSeed] Seed selesai!');
  }

  // ---------------------------------------------------------------------------
  // Buat akun Auth demo
  // ---------------------------------------------------------------------------

  Future<void> _createDemoAccounts() async {
    // Simpan user yang sedang login
    final currentUser = _auth.currentUser;

    for (final account in [
      {'email': _demoUserEmail, 'name': 'Budi Santoso'},
      {'email': _demoOrgEmail, 'name': 'Sari Dewi'},
    ]) {
      try {
        await _auth.createUserWithEmailAndPassword(
          email: account['email']!,
          password: _demoPassword,
        );
        await _auth.currentUser?.updateDisplayName(account['name']);
        debugPrint('[LocalSeed] Akun dibuat: ${account['email']}');
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          debugPrint('[LocalSeed] Akun sudah ada: ${account['email']}');
        } else {
          debugPrint('[LocalSeed] Error buat akun ${account['email']}: ${e.message}');
        }
      }
    }

    // Kembalikan ke user semula jika ada
    if (currentUser != null) {
      try {
        await _auth.signInWithEmailAndPassword(
          email: currentUser.email!,
          password: _demoPassword,
        );
      } catch (_) {
        // Abaikan error — tidak kritis
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Seed Firestore
  // ---------------------------------------------------------------------------

  Future<void> _seedFirestore({String? currentUserId}) async {
    final now = DateTime.now();
    Timestamp ts(DateTime d) => Timestamp.fromDate(d);
    DateTime ago(int days) => now.subtract(Duration(days: days));
    DateTime from(int days) => now.add(Duration(days: days));

    final batch1 = _db.batch();

    // ── Users ──────────────────────────────────────────────────────────
    batch1.set(_db.collection('users').doc(_demoUserId), {
      'name': 'Budi Santoso',
      'email': _demoUserEmail,
      'phone': '081234567890',
      'photoUrl': 'https://picsum.photos/seed/user-pengguna/200/200',
      'role': 'pengguna',
      'createdAt': ts(ago(30)),
      'updatedAt': ts(ago(1)),
      'failedLoginAttempts': 0,
      'lockedUntil': null,
      'fcmToken': null,
    });

    batch1.set(_db.collection('users').doc(_demoOrgId), {
      'name': 'Sari Dewi',
      'email': _demoOrgEmail,
      'phone': '082345678901',
      'photoUrl': 'https://picsum.photos/seed/user-penyelenggara/200/200',
      'role': 'penyelenggara',
      'createdAt': ts(ago(60)),
      'updatedAt': ts(ago(2)),
      'failedLoginAttempts': 0,
      'lockedUntil': null,
      'fcmToken': null,
    });

    // ── Events ─────────────────────────────────────────────────────────
    final events = _buildEvents(ts, ago, from);
    for (final event in events) {
      final id = event['id'] as String;
      final ticketTypes = event['ticketTypes'] as List<Map<String, dynamic>>;

      // Simpan ticketTypes sebagai embedded array (sesuai EventModel.fromFirestore)
      final ticketTypesEmbedded = ticketTypes.map((tt) {
        final data = Map<String, dynamic>.from(tt);
        // embedded format menggunakan 'id' field
        return data;
      }).toList();

      final eventData = Map<String, dynamic>.from(event)
        ..remove('id')
        ..['ticketTypes'] = ticketTypesEmbedded;

      batch1.set(_db.collection('events').doc(id), eventData);

      // Juga simpan ke subcollection untuk kompatibilitas booking transaction
      for (final tt in ticketTypes) {
        final ttId = tt['id'] as String;
        final ttData = Map<String, dynamic>.from(tt)..remove('id');
        batch1.set(
          _db.collection('events').doc(id).collection('ticketTypes').doc(ttId),
          ttData,
        );
      }
    }

    await batch1.commit();
    debugPrint('[LocalSeed] Events & users selesai.');

    // ── Bookings (batch terpisah) ───────────────────────────────────────
    final batch2 = _db.batch();
    final bookings = _buildBookings(ts, ago, from, currentUserId: currentUserId);
    for (final booking in bookings) {
      final id = booking['id'] as String;
      final data = Map<String, dynamic>.from(booking)..remove('id');
      batch2.set(_db.collection('bookings').doc(id), data);
    }
    await batch2.commit();
    debugPrint('[LocalSeed] Bookings selesai.');
  }

  // ---------------------------------------------------------------------------
  // Data events
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _buildEvents(
    Timestamp Function(DateTime) ts,
    DateTime Function(int) ago,
    DateTime Function(int) from,
  ) {
    Map<String, dynamic> tt(String id, String eventId, String name, int price,
            int quota, int sold, int reserved, String desc) =>
        {
          'id': id,
          'eventId': eventId,
          'name': name,
          'price': price,
          'quota': quota,
          'sold': sold,
          'reserved': reserved,
          'description': desc,
        };

    return [
      {
        'id': 'event-konser-harmoni-2025',
        'organizerId': _demoOrgId,
        'organizerName': 'Soundwave Entertainment',
        'name': 'Konser Harmoni 2025',
        'description':
            'Konser musik spektakuler menampilkan artis-artis ternama Indonesia dan mancanegara.',
        'startDate': ts(from(30)),
        'endDate': ts(from(30).add(const Duration(hours: 4))),
        'location': 'Gelora Bung Karno, Jakarta',
        'city': 'Jakarta',
        'category': 'musik',
        'bannerUrl': 'https://picsum.photos/seed/event1/800/400',
        'status': 'akan_datang',
        'hasSeatMap': false,
        'createdAt': ts(ago(20)),
        'updatedAt': ts(ago(1)),
        'ticketTypes': [
          tt('tt-harmoni-reguler', 'event-konser-harmoni-2025', 'Reguler',
              250000, 500, 120, 30, 'Akses area penonton umum'),
          tt('tt-harmoni-vip', 'event-konser-harmoni-2025', 'VIP', 750000, 100,
              45, 10, 'Kursi VIP dengan akses backstage pass'),
        ],
      },
      {
        'id': 'event-liga-futsal-jakarta',
        'organizerId': _demoOrgId,
        'organizerName': 'Sport Arena Indonesia',
        'name': 'Liga Futsal Jakarta Open 2025',
        'description':
            'Turnamen futsal bergengsi tingkat nasional yang mempertemukan 32 tim terbaik.',
        'startDate': ts(ago(2)),
        'endDate': ts(from(5)),
        'location': 'GOR Soemantri Brodjonegoro, Jakarta',
        'city': 'Jakarta',
        'category': 'olahraga',
        'bannerUrl': 'https://picsum.photos/seed/event2/800/400',
        'status': 'berlangsung',
        'hasSeatMap': false,
        'createdAt': ts(ago(45)),
        'updatedAt': ts(ago(2)),
        'ticketTypes': [
          tt('tt-futsal-reguler', 'event-liga-futsal-jakarta', 'Reguler', 75000,
              800, 650, 50, 'Tribun umum'),
          tt('tt-futsal-vip', 'event-liga-futsal-jakarta', 'VIP', 200000, 150,
              130, 10, 'Tribun VIP dengan kursi nyaman'),
        ],
      },
      {
        'id': 'event-pertunjukan-wayang',
        'organizerId': _demoOrgId,
        'organizerName': 'Budaya Nusantara',
        'name': 'Pertunjukan Wayang Kulit: Mahabharata',
        'description':
            'Pertunjukan wayang kulit semalam suntuk dengan iringan gamelan Jawa klasik.',
        'startDate': ts(from(14)),
        'endDate': ts(from(14).add(const Duration(hours: 8))),
        'location': 'Pendopo Agung Keraton Yogyakarta',
        'city': 'Yogyakarta',
        'category': 'teater',
        'bannerUrl': 'https://picsum.photos/seed/event3/800/400',
        'status': 'akan_datang',
        'hasSeatMap': false,
        'createdAt': ts(ago(30)),
        'updatedAt': ts(ago(3)),
        'ticketTypes': [
          tt('tt-wayang-reguler', 'event-pertunjukan-wayang', 'Reguler', 100000,
              300, 180, 20, 'Tempat duduk lesehan'),
          tt('tt-wayang-vip', 'event-pertunjukan-wayang', 'VIP', 350000, 50, 35,
              5, 'Kursi VIP dengan hidangan tradisional'),
        ],
      },
      {
        'id': 'event-seminar-teknologi-ai',
        'organizerId': _demoOrgId,
        'organizerName': 'Soundwave Entertainment',
        'name': 'Seminar Teknologi AI & Machine Learning 2025',
        'description':
            'Seminar nasional membahas perkembangan terkini kecerdasan buatan dan machine learning.',
        'startDate': ts(from(21)),
        'endDate': ts(from(21).add(const Duration(hours: 8))),
        'location': 'Jakarta Convention Center, Jakarta',
        'city': 'Jakarta',
        'category': 'seminar',
        'bannerUrl': 'https://picsum.photos/seed/event4/800/400',
        'status': 'akan_datang',
        'hasSeatMap': false,
        'createdAt': ts(ago(25)),
        'updatedAt': ts(ago(2)),
        'ticketTypes': [
          tt('tt-seminar-ai-reguler', 'event-seminar-teknologi-ai', 'Reguler',
              500000, 400, 250, 30, 'Akses seminar + materi digital'),
          tt('tt-seminar-ai-vip', 'event-seminar-teknologi-ai', 'VIP', 1200000,
              50, 30, 5, 'Akses seminar + workshop eksklusif'),
        ],
      },
      {
        'id': 'event-pameran-seni-kontemporer',
        'organizerId': _demoOrgId,
        'organizerName': 'Budaya Nusantara',
        'name': 'Pameran Seni Kontemporer Nusantara',
        'description':
            'Pameran seni rupa kontemporer menampilkan karya 50 seniman Indonesia terpilih.',
        'startDate': ts(ago(5)),
        'endDate': ts(from(10)),
        'location': 'Galeri Nasional Indonesia, Jakarta',
        'city': 'Jakarta',
        'category': 'pameran',
        'bannerUrl': 'https://picsum.photos/seed/event5/800/400',
        'status': 'berlangsung',
        'hasSeatMap': false,
        'createdAt': ts(ago(40)),
        'updatedAt': ts(ago(5)),
        'ticketTypes': [
          tt('tt-pameran-seni-umum', 'event-pameran-seni-kontemporer',
              'Tiket Umum', 50000, 1000, 750, 0, 'Akses pameran sepanjang hari'),
          tt('tt-pameran-seni-guided', 'event-pameran-seni-kontemporer',
              'Guided Tour', 150000, 100, 80, 5, 'Tur berpemandu oleh kurator'),
        ],
      },
    ];
  }

  // ---------------------------------------------------------------------------
  // Data bookings
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _buildBookings(
    Timestamp Function(DateTime) ts,
    DateTime Function(int) ago,
    DateTime Function(int) from, {
    String? currentUserId,
  }) {
    // Gunakan UID user yang login, fallback ke demo user ID
    final userId = currentUserId ?? _demoUserId;
    return [
      {
        'id': 'booking-demo-001',
        'userId': userId,
        'eventId': 'event-konser-harmoni-2025',
        'eventName': 'Konser Harmoni 2025',
        'ticketTypeId': 'tt-harmoni-reguler',
        'ticketTypeName': 'Reguler',
        'quantity': 2,
        'pricePerTicket': 250000.0,
        'serviceFee': 12500.0,
        'totalAmount': 512500.0,
        'status': 'berhasil',
        'ticketCodes': ['DEMO-TICKET-001-A', 'DEMO-TICKET-001-B'],
        'seatNumbers': null,
        'ordererName': 'Budi Santoso',
        'ordererEmail': _demoUserEmail,
        'ordererPhone': '081234567890',
        'createdAt': ts(ago(10)),
        'expiresAt': ts(ago(10).add(const Duration(minutes: 15))),
        'paidAt': ts(ago(10).add(const Duration(minutes: 5))),
        'cancelledAt': null,
      },
      {
        'id': 'booking-demo-002',
        'userId': userId,
        'eventId': 'event-liga-futsal-jakarta',
        'eventName': 'Liga Futsal Jakarta Open 2025',
        'ticketTypeId': 'tt-futsal-vip',
        'ticketTypeName': 'VIP',
        'quantity': 1,
        'pricePerTicket': 200000.0,
        'serviceFee': 5000.0,
        'totalAmount': 205000.0,
        'status': 'berhasil',
        'ticketCodes': ['DEMO-TICKET-002-A'],
        'seatNumbers': null,
        'ordererName': 'Budi Santoso',
        'ordererEmail': _demoUserEmail,
        'ordererPhone': '081234567890',
        'createdAt': ts(ago(3)),
        'expiresAt': ts(ago(3).add(const Duration(minutes: 15))),
        'paidAt': ts(ago(3).add(const Duration(minutes: 3))),
        'cancelledAt': null,
      },
      {
        'id': 'booking-demo-003',
        'userId': userId,
        'eventId': 'event-seminar-teknologi-ai',
        'eventName': 'Seminar Teknologi AI & Machine Learning 2025',
        'ticketTypeId': 'tt-seminar-ai-reguler',
        'ticketTypeName': 'Reguler',
        'quantity': 1,
        'pricePerTicket': 500000.0,
        'serviceFee': 12500.0,
        'totalAmount': 512500.0,
        'status': 'menunggu_pembayaran',
        'ticketCodes': [],
        'seatNumbers': null,
        'ordererName': 'Budi Santoso',
        'ordererEmail': _demoUserEmail,
        'ordererPhone': '081234567890',
        'createdAt': ts(ago(0)),
        'expiresAt': ts(from(0).add(const Duration(minutes: 15))),
        'paidAt': null,
        'cancelledAt': null,
      },
    ];
  }
}
