import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/auth_provider.dart';
import 'firebase_options.dart';
import 'shared/services/fcm_service.dart';
import 'shared/services/ticket_cache_service.dart';
import 'shared/widgets/offline_banner.dart';

/// Set ke `true` untuk menghubungkan ke Firebase Local Emulator Suite.
/// Hanya aktif saat kDebugMode == true.
const bool _useEmulator = bool.fromEnvironment('USE_EMULATOR', defaultValue: false);

/// Host emulator — gunakan 10.0.2.2 untuk Android emulator (loopback ke host),
/// localhost untuk Web dan iOS simulator.
const String _emulatorHost = kIsWeb ? 'localhost' : '10.0.2.2';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi data locale id_ID untuk format tanggal Bahasa Indonesia.
  await initializeDateFormatting('id_ID', null);

  // Inisialisasi Hive untuk penyimpanan tiket offline.
  await Hive.initFlutter();
  await TicketCacheService.openBox();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Hubungkan ke Firebase Local Emulator Suite jika flag USE_EMULATOR aktif.
  // Jalankan dengan: flutter run --dart-define=USE_EMULATOR=true
  if (kDebugMode && _useEmulator) {
    await _connectToEmulators();
  }

  // Aktifkan Firestore offline persistence agar data yang sudah dimuat
  // tetap tersedia saat perangkat tidak memiliki koneksi internet.
  // Pada Web, persistensi menggunakan IndexedDB secara otomatis.
  // Nonaktifkan saat menggunakan emulator untuk menghindari konflik cache.
  if (!_useEmulator) {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
  }

  // Konfigurasi persistensi sesi Firebase Auth.
  // - Web: gunakan SESSION persistence agar sesi hanya berlaku selama browser session
  // - Android/iOS: Firebase Auth sudah persistent secara default (token disimpan
  //   di Keychain/Keystore), tidak perlu konfigurasi tambahan.
  if (kIsWeb) {
    await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
  }

  runApp(
    const ProviderScope(
      child: TicketBookingApp(),
    ),
  );
}

/// Menghubungkan semua Firebase service ke emulator lokal.
Future<void> _connectToEmulators() async {
  // Auth emulator
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);

  // Firestore emulator
  FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);

  // Storage emulator
  await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);

  // Functions emulator
  FirebaseFunctions.instance.useFunctionsEmulator(_emulatorHost, 5001);

  debugPrint('🔧 Terhubung ke Firebase Local Emulator Suite di $_emulatorHost');
}

class TicketBookingApp extends ConsumerStatefulWidget {
  const TicketBookingApp({super.key});

  @override
  ConsumerState<TicketBookingApp> createState() => _TicketBookingAppState();
}

class _TicketBookingAppState extends ConsumerState<TicketBookingApp> {
  bool _fcmInitialized = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    // Inisialisasi FCM hanya saat pengguna sudah masuk.
    // ref.listen memastikan kita bereaksi terhadap perubahan status autentikasi.
    ref.listen(authStateProvider, (previous, next) {
      final user = next.valueOrNull;
      if (user != null && !_fcmInitialized) {
        _fcmInitialized = true;
        // Tunda inisialisasi hingga frame pertama selesai agar context valid.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            FcmService.instance.initialize(context, router);
          }
        });
      } else if (user == null) {
        // Reset flag saat pengguna keluar agar FCM diinisialisasi ulang
        // saat pengguna masuk kembali.
        _fcmInitialized = false;
      }
    });

    return MaterialApp.router(
      title: 'Aplikasi Pemesanan Tiket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      builder: (context, child) {
        // Tampilkan OfflineBanner di atas semua halaman saat tidak ada koneksi.
        return Column(
          children: [
            const OfflineBanner(),
            Expanded(child: child ?? const SizedBox.shrink()),
          ],
        );
      },
    );
  }
}
