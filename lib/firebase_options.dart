import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Konfigurasi Firebase berbasis `--dart-define` (tanpa rahasia hardcoded).
///
/// Jika tidak ada kredensial Firebase yang dikonfigurasi (dan `USE_EMULATOR`
/// tidak aktif), [isConfigured] mengembalikan `false` dan aplikasi otomatis
/// berjalan menggunakan Mode Demo Lokal secara 100% gratis.
class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static const String _apiKey =
      String.fromEnvironment('FIREBASE_API_KEY', defaultValue: '');
  static const String _appId =
      String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '');
  static const String _messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID', defaultValue: '');
  static const String _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'ticket-booking-app-flutter',
  );
  static const String _authDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN', defaultValue: '');
  static const String _storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET', defaultValue: '');
  static const bool _useEmulator =
      bool.fromEnvironment('USE_EMULATOR', defaultValue: false);

  /// Bernilai `true` apabila kredensial Firebase disuplai atau emulator aktif.
  static bool get isConfigured => _useEmulator || _apiKey.isNotEmpty;

  static FirebaseOptions get currentPlatform {
    if (!isConfigured) {
      throw StateError(
        'Firebase belum dikonfigurasi. Aplikasi berjalan dalam Mode Demo Lokal.',
      );
    }

    final resolvedApiKey =
        _apiKey.isNotEmpty ? _apiKey : 'demo-emulator-api-key';
    final resolvedAppId =
        _appId.isNotEmpty ? _appId : '1:000000000000:web:demo000000000000';
    final resolvedSenderId =
        _messagingSenderId.isNotEmpty ? _messagingSenderId : '000000000000';

    if (kIsWeb) {
      return FirebaseOptions(
        apiKey: resolvedApiKey,
        appId: resolvedAppId,
        messagingSenderId: resolvedSenderId,
        projectId: _projectId,
        authDomain: _authDomain.isNotEmpty
            ? _authDomain
            : '$_projectId.firebaseapp.com',
        storageBucket: _storageBucket.isNotEmpty
            ? _storageBucket
            : '$_projectId.appspot.com',
      );
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return FirebaseOptions(
          apiKey: resolvedApiKey,
          appId: resolvedAppId,
          messagingSenderId: resolvedSenderId,
          projectId: _projectId,
          authDomain: _authDomain.isNotEmpty
              ? _authDomain
              : '$_projectId.firebaseapp.com',
          storageBucket: _storageBucket.isNotEmpty
              ? _storageBucket
              : '$_projectId.appspot.com',
        );
      case TargetPlatform.fuchsia:
        throw UnsupportedError(
          'DefaultFirebaseOptions tidak didukung pada platform Fuchsia.',
        );
    }
  }
}
