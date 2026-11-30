import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/backend_mode_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/domain/auth_provider.dart';
import 'firebase_options.dart';
import 'shared/services/fcm_service.dart';
import 'shared/services/local_demo_store.dart';
import 'shared/services/ticket_cache_service.dart';
import 'shared/widgets/offline_banner.dart';

const bool _useEmulator =
    bool.fromEnvironment('USE_EMULATOR', defaultValue: false);

String get _emulatorHost =>
    (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        ? '10.0.2.2'
        : 'localhost';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('id_ID', null);

  await Hive.initFlutter();
  await Future.wait([
    Hive.openBox<dynamic>(kAppSettingsBoxName),
    TicketCacheService.openBox(),
    LocalDemoStore.openBox(),
  ]);

  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      if (kDebugMode && _useEmulator) {
        await _connectToEmulators();
      } else {
        FirebaseFirestore.instance.settings = const Settings(
          persistenceEnabled: true,
        );
      }

      if (kIsWeb) {
        await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
      }
    } catch (e) {
      debugPrint('[Firebase] Gagal inisialisasi, beralih ke Mode Demo: $e');
    }
  } else {
    debugPrint(
      '[Backend] Kredensial Firebase belum diset — berjalan dalam Mode Demo Lokal (100% Gratis).',
    );
  }

  runApp(
    const ProviderScope(
      child: TicketBookingApp(),
    ),
  );
}

Future<void> _connectToEmulators() async {
  await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
  debugPrint('Terhubung ke Firebase Local Emulator di $_emulatorHost');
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
    final themeMode = ref.watch(themeModeProvider);
    final isDemoMode = ref.watch(isDemoModeProvider);

    ref.listen(authStateProvider, (previous, next) {
      if (isDemoMode) return;
      final user = next.valueOrNull;
      if (user != null && !_fcmInitialized) {
        _fcmInitialized = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            FcmService.instance.initialize(context, router);
          }
        });
      } else if (user == null) {
        _fcmInitialized = false;
      }
    });

    return MaterialApp.router(
      title: 'TiketKu — Pemesanan Tiket Acara',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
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
