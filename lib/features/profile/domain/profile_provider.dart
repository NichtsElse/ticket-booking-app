import 'dart:io';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/models/user_model.dart';
import '../data/firebase_user_repository.dart';
import '../domain/user_repository.dart';

part 'profile_provider.g.dart';

// ---------------------------------------------------------------------------
// Repository provider
// ---------------------------------------------------------------------------

/// Menyediakan instance [FirebaseUserRepository].
@riverpod
UserRepository userRepository(UserRepositoryRef ref) {
  return FirebaseUserRepository();
}

// ---------------------------------------------------------------------------
// User profile provider
// ---------------------------------------------------------------------------

/// FutureProvider untuk mengambil data profil pengguna berdasarkan [userId].
///
/// Digunakan oleh [ProfilePage] untuk menampilkan data profil terkini.
@riverpod
Future<UserModel> userProfile(UserProfileRef ref, String userId) async {
  final repository = ref.watch(userRepositoryProvider);
  return repository.getUserById(userId);
}

// ---------------------------------------------------------------------------
// Profile notifier state
// ---------------------------------------------------------------------------

/// State untuk operasi update profil dan upload foto.
class ProfileNotifierState {
  const ProfileNotifierState({
    this.isLoading = false,
    this.isUploadingPhoto = false,
    this.error,
    this.user,
  });

  final bool isLoading;
  final bool isUploadingPhoto;
  final String? error;
  final UserModel? user;

  ProfileNotifierState copyWith({
    bool? isLoading,
    bool? isUploadingPhoto,
    String? error,
    UserModel? user,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return ProfileNotifierState(
      isLoading: isLoading ?? this.isLoading,
      isUploadingPhoto: isUploadingPhoto ?? this.isUploadingPhoto,
      error: clearError ? null : (error ?? this.error),
      user: clearUser ? null : (user ?? this.user),
    );
  }
}

// ---------------------------------------------------------------------------
// Profile notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola operasi update profil dan upload foto profil.
///
/// Setiap operasi menangkap [AppException] dan menyimpan pesan error ke state
/// sehingga UI dapat menampilkannya tanpa perlu try/catch di widget.
@riverpod
class ProfileNotifier extends _$ProfileNotifier {
  @override
  ProfileNotifierState build() => const ProfileNotifierState();

  UserRepository get _repository => ref.read(userRepositoryProvider);

  // ── Update profil ──────────────────────────────────────────────────────

  /// Memperbarui nama lengkap dan/atau nomor telepon pengguna.
  ///
  /// Setelah berhasil, invalidate [userProfileProvider] agar data terbaru
  /// dimuat ulang dari Firestore.
  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.updateProfile(userId, name: name, phone: phone);
      // Invalidate cache agar ProfilePage memuat ulang data terbaru
      ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  // ── Upload foto profil ─────────────────────────────────────────────────

  /// Mengunggah foto profil baru ke Firebase Storage dan memperbarui URL
  /// di Firestore.
  ///
  /// Validasi ukuran (maks 2MB) dan format (JPG/PNG) dilakukan di sisi klien
  /// sebelum memanggil repository.
  Future<void> uploadProfilePhoto(String userId, File photo) async {
    state = state.copyWith(isUploadingPhoto: true, clearError: true);
    try {
      final photoUrl = await _repository.uploadProfilePhoto(userId, photo);
      await _repository.updateProfile(userId, photoUrl: photoUrl);
      // Invalidate cache agar ProfilePage memuat ulang data terbaru
      ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(isUploadingPhoto: false);
    } catch (e) {
      state = state.copyWith(isUploadingPhoto: false, error: e.toString());
      rethrow;
    }
  }
}
