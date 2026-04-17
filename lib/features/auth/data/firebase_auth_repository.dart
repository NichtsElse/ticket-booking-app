import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../domain/auth_repository.dart';

/// Implementasi [AuthRepository] menggunakan Firebase Authentication dan Firestore.
///
/// Menangkap [FirebaseAuthException] dan melempar kembali sebagai [AppException]
/// yang sesuai agar UI dapat menampilkan pesan error yang tepat.
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn _googleSignIn;

  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              // clientId diperlukan untuk Google Sign-In di Web.
              // Dapatkan dari Google Cloud Console → APIs & Services → Credentials
              // → OAuth 2.0 Client IDs → Web client
              clientId: kIsWeb
                  ? '222352522047-ubfle43cgn8c2j7nekmtol4go57t8dpd.apps.googleusercontent.com'
                  : null,
            );

  // ─── Helpers ──────────────────────────────────────────────────────────────

  /// Mengambil data [UserModel] dari Firestore berdasarkan UID.
  Future<UserModel> _getUserFromFirestore(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) {
      throw const ServerException('Data pengguna tidak ditemukan.');
    }
    return UserModel.fromFirestore(doc);
  }

  /// Menyimpan data pengguna baru ke Firestore.
  Future<void> _createUserDocument(UserModel user) async {
    await _firestore
        .collection('users')
        .doc(user.id)
        .set(user.toFirestore());
  }

  /// Memperbarui waktu terakhir aktif pengguna di Firestore.
  Future<void> _updateLastActiveAt(String uid) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'lastActiveAt': Timestamp.fromDate(DateTime.now()),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    } catch (_) {
      // Abaikan error — tidak kritis
    }
  }

  /// Memeriksa apakah pengguna tidak aktif lebih dari 30 hari.
  ///
  /// Mengembalikan `true` jika [lastActiveAt] lebih dari 30 hari yang lalu.
  /// Jika [lastActiveAt] null (pengguna lama sebelum fitur ini), tidak dikunci.
  bool _isInactiveFor30Days(DateTime? lastActiveAt) {
    if (lastActiveAt == null) return false;
    final inactiveDuration = DateTime.now().difference(lastActiveAt);
    return inactiveDuration.inDays >= 30;
  }

  /// Memetakan kode error [FirebaseAuthException] ke [AppException] yang sesuai.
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
        return const AccountLockedException();
      case 'too-many-requests':
        return const AccountLockedException();
      case 'network-request-failed':
        return const NoInternetException();
      default:
        return ServerException(e.message ?? 'Terjadi kesalahan autentikasi.');
    }
  }

  // ─── AuthRepository implementation ───────────────────────────────────────

  @override
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final firebaseUser = credential.user!;

      // Kirim email verifikasi
      await firebaseUser.sendEmailVerification();

      final now = DateTime.now();
      final user = UserModel(
        id: firebaseUser.uid,
        name: name,
        email: email,
        phone: phone,
        role: UserRole.pengguna,
        createdAt: now,
        updatedAt: now,
        lastActiveAt: now,
      );

      await _createUserDocument(user);
      return user;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat mendaftar.');
    }
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final firebaseUser = credential.user!;

      // Akun dianggap terverifikasi secara otomatis
      // (pengecekan emailVerified dinonaktifkan)

      // Cek apakah dokumen user ada di Firestore, jika tidak buat baru
      final doc = await _firestore.collection('users').doc(firebaseUser.uid).get();
      
      UserModel user;
      if (!doc.exists) {
        // Auto-create dokumen user jika belum ada
        final now = DateTime.now();
        user = UserModel(
          id: firebaseUser.uid,
          name: firebaseUser.displayName ?? '',
          email: firebaseUser.email ?? email,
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

      // Periksa apakah akun dikunci
      if (user.lockedUntil != null &&
          DateTime.now().isBefore(user.lockedUntil!)) {
        await _auth.signOut();
        throw const AccountLockedException();
      }

      // Reset penghitung percobaan gagal jika berhasil masuk
      if (user.failedLoginAttempts > 0) {
        await _firestore.collection('users').doc(user.id).update({
          'failedLoginAttempts': 0,
          'lockedUntil': null,
          'lastActiveAt': Timestamp.fromDate(DateTime.now()),
          'updatedAt': Timestamp.fromDate(DateTime.now()),
        });
      } else {
        // Perbarui lastActiveAt meskipun tidak ada percobaan gagal
        await _updateLastActiveAt(user.id);
      }

      return user;
    } on FirebaseAuthException catch (e) {
      // Catat percobaan gagal jika kredensial tidak valid
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        await _incrementFailedLoginAttempts(email);
      }
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat masuk.');
    }
  }

  /// Menambah penghitung percobaan masuk gagal dan mengunci akun jika perlu.
  Future<void> _incrementFailedLoginAttempts(String email) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();

      if (query.docs.isEmpty) return;

      final doc = query.docs.first;
      final currentAttempts =
          (doc.data()['failedLoginAttempts'] as int?) ?? 0;
      final newAttempts = currentAttempts + 1;

      final Map<String, dynamic> updates = {
        'failedLoginAttempts': newAttempts,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };

      // Kunci akun selama 15 menit setelah 5 percobaan gagal
      if (newAttempts >= 5) {
        updates['lockedUntil'] = Timestamp.fromDate(
          DateTime.now().add(const Duration(minutes: 15)),
        );
      }

      await doc.reference.update(updates);
    } catch (_) {
      // Abaikan error saat mencatat percobaan gagal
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

      // Periksa apakah pengguna sudah ada di Firestore
      final doc =
          await _firestore.collection('users').doc(firebaseUser.uid).get();

      if (!doc.exists) {
        // Buat dokumen pengguna baru untuk Google Sign-In pertama kali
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

      // Perbarui lastActiveAt untuk pengguna Google yang sudah ada
      final existingUser = UserModel.fromFirestore(doc);
      await _updateLastActiveAt(existingUser.id);
      return existingUser;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat masuk dengan Google.');
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } catch (e) {
      throw ServerException(
          'Terjadi kesalahan saat mengirim email reset kata sandi.');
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
    } catch (e) {
      throw ServerException(
          'Terjadi kesalahan saat mengirim email verifikasi.');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await Future.wait([
        _auth.signOut(),
        _googleSignIn.signOut(),
      ]);
    } catch (e) {
      throw ServerException('Terjadi kesalahan saat keluar.');
    }
  }

  @override
  Stream<UserModel?> get authStateChanges {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) return null;
      try {
        final doc = await _firestore.collection('users').doc(firebaseUser.uid).get();

        UserModel user;
        if (!doc.exists) {
          // Auto-create dokumen jika belum ada (misal akun lama / seed)
          final now = DateTime.now();
          user = UserModel(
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
          await _createUserDocument(user);
          return user;
        }

        user = UserModel.fromFirestore(doc);

        // Req 11.3: Auto-logout setelah 30 hari tidak aktif
        if (_isInactiveFor30Days(user.lastActiveAt)) {
          await Future.wait([
            _auth.signOut(),
            _googleSignIn.signOut(),
          ]);
          return null;
        }

        return user;
      } catch (_) {
        return null;
      }
    });
  }
}
