import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/services/fcm_service.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../domain/auth_repository.dart';

/// Implementasi [AuthRepository] menggunakan Firebase Authentication dan Firestore.
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  static const String _googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '222352522047-ubfle43cgn8c2j7nekmtol4go57t8dpd.apps.googleusercontent.com',
  );

  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(clientId: kIsWeb ? _googleWebClientId : null);

  Future<void> _createUserDocument(UserModel user) async {
    await _firestore
        .collection('users')
        .doc(user.id)
        .set(user.toFirestore());
  }

  Future<void> _updateLastActiveAt(String uid) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'lastActiveAt': Timestamp.fromDate(DateTime.now()),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (_) {
      // Abaikan error non-kritis
    }
  }

  bool _isInactiveFor30Days(DateTime? lastActiveAt) {
    if (lastActiveAt == null) return false;
    return DateTime.now().difference(lastActiveAt).inDays >= 30;
  }

  // ── Rate limiting lokal per email via Hive (aman tanpa query Firestore publik)
  String _lockKey(String email) => 'lock_${email.trim().toLowerCase()}';
  String _attemptsKey(String email) => 'attempts_${email.trim().toLowerCase()}';

  bool _isLocallyLocked(String email) {
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return false;
    final box = Hive.box<dynamic>(kAppSettingsBoxName);
    final raw = box.get(_lockKey(email)) as String?;
    if (raw == null) return false;
    final lockedUntil = DateTime.tryParse(raw);
    return lockedUntil != null && DateTime.now().isBefore(lockedUntil);
  }

  Future<void> _recordFailedAttempt(String email) async {
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return;
    final box = Hive.box<dynamic>(kAppSettingsBoxName);
    final attempts = ((box.get(_attemptsKey(email)) as int?) ?? 0) + 1;
    await box.put(_attemptsKey(email), attempts);
    if (attempts >= 5) {
      await box.put(
        _lockKey(email),
        DateTime.now().add(const Duration(minutes: 15)).toIso8601String(),
      );
    }
  }

  Future<void> _clearFailedAttempts(String email) async {
    if (!Hive.isBoxOpen(kAppSettingsBoxName)) return;
    final box = Hive.box<dynamic>(kAppSettingsBoxName);
    await box.delete(_attemptsKey(email));
    await box.delete(_lockKey(email));
  }

  AppException _mapFirebaseAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return const EmailAlreadyInUseException();
      case 'invalid-email':
        return const InvalidEmailException();
      case 'weak-password':
        return const WeakPasswordException();
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return const InvalidCredentialsException();
      case 'user-disabled':
      case 'too-many-requests':
        return const AccountLockedException();
      case 'network-request-failed':
        return const NoInternetException();
      default:
        return ServerException(e.message ?? 'Terjadi kesalahan autentikasi.');
    }
  }

  @override
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final firebaseUser = credential.user!;
      final now = DateTime.now();
      final user = UserModel(
        id: firebaseUser.uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        role: UserRole.pengguna,
        createdAt: now,
        updatedAt: now,
        lastActiveAt: now,
      );

      // Tulis dokumen user SEBELUM mengirim email verifikasi agar stream
      // authStateChanges tidak mengalami race condition.
      await _createUserDocument(user);

      try {
        await firebaseUser.sendEmailVerification();
      } catch (_) {
        // Kegagalan kirim email verifikasi tidak menggagalkan akun yang sudah dibuat
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat mendaftar.');
    }
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    final trimmedEmail = email.trim();
    if (_isLocallyLocked(trimmedEmail)) {
      throw const AccountLockedException();
    }

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );

      final firebaseUser = credential.user!;
      final doc =
          await _firestore.collection('users').doc(firebaseUser.uid).get();

      UserModel user;
      if (!doc.exists) {
        final now = DateTime.now();
        user = UserModel(
          id: firebaseUser.uid,
          name: firebaseUser.displayName ?? '',
          email: firebaseUser.email ?? trimmedEmail,
          phone: '',
          photoUrl: firebaseUser.photoURL,
          role: UserRole.pengguna,
          createdAt: now,
          updatedAt: now,
          lastActiveAt: now,
        );
        await _createUserDocument(user);
      } else {
        user = UserModel.fromFirestore(doc);
      }

      if (user.lockedUntil != null &&
          DateTime.now().isBefore(user.lockedUntil!)) {
        await _auth.signOut();
        throw const AccountLockedException();
      }

      await _clearFailedAttempts(trimmedEmail);
      await _updateLastActiveAt(user.id);
      return user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        await _recordFailedAttempt(trimmedEmail);
      }
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat masuk.');
    }
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        throw const AuthException(
          'Masuk dengan Google dibatalkan.',
          code: 'GOOGLE_SIGN_IN_CANCELLED',
        );
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final firebaseUser = userCredential.user!;
      final doc =
          await _firestore.collection('users').doc(firebaseUser.uid).get();

      if (!doc.exists) {
        final now = DateTime.now();
        final user = UserModel(
          id: firebaseUser.uid,
          name: firebaseUser.displayName ?? googleUser.displayName ?? '',
          email: firebaseUser.email ?? googleUser.email,
          phone: '',
          photoUrl: firebaseUser.photoURL,
          role: UserRole.pengguna,
          createdAt: now,
          updatedAt: now,
          lastActiveAt: now,
        );
        await _createUserDocument(user);
        return user;
      }

      final existingUser = UserModel.fromFirestore(doc);
      await _updateLastActiveAt(existingUser.id);
      return existingUser;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat masuk dengan Google.');
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat mengirim email reset kata sandi.',
      );
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const UnauthorizedException();
      }
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat mengirim email verifikasi.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await FcmService.instance.reset(clearTokenForUserId: _auth.currentUser?.uid);
      await TicketCacheService().clearAll();
      await Future.wait([
        _auth.signOut(),
        _googleSignIn.signOut(),
      ]);
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat keluar.');
    }
  }

  @override
  Stream<UserModel?> get authStateChanges {
    return _auth.authStateChanges().asyncExpand((firebaseUser) {
      if (firebaseUser == null) return Stream.value(null);

      return _firestore
          .collection('users')
          .doc(firebaseUser.uid)
          .snapshots()
          .asyncMap((doc) async {
        if (!doc.exists) {
          final now = DateTime.now();
          final fallback = UserModel(
            id: firebaseUser.uid,
            name: firebaseUser.displayName ?? '',
            email: firebaseUser.email ?? '',
            phone: '',
            photoUrl: firebaseUser.photoURL,
            role: UserRole.pengguna,
            createdAt: now,
            updatedAt: now,
            lastActiveAt: now,
          );
          await _createUserDocument(fallback);
          return fallback;
        }

        final user = UserModel.fromFirestore(doc);
        if (_isInactiveFor30Days(user.lastActiveAt)) {
          await Future.wait([
            _auth.signOut(),
            _googleSignIn.signOut(),
          ]);
          return null;
        }
        return user;
      });
    });
  }
}
