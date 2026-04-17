import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';

/// Model data untuk pengguna aplikasi.
/// Koleksi Firestore: `users/{userId}`
class UserModel {
  /// Firebase Auth UID
  final String id;

  /// Nama lengkap pengguna
  final String name;

  final String email;

  /// Format: 08xxxxxxxxxx
  final String phone;

  /// URL foto profil di Firebase Storage (opsional)
  final String? photoUrl;

  /// Peran pengguna: pengguna | penyelenggara | admin
  final UserRole role;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// Jumlah percobaan masuk gagal (untuk rate limiting)
  final int failedLoginAttempts;

  /// Waktu kunci akun; null jika tidak dikunci
  final DateTime? lockedUntil;

  /// Token FCM terkini untuk notifikasi push
  final String? fcmToken;

  /// Waktu terakhir pengguna aktif (masuk); digunakan untuk auto-logout 30 hari
  final DateTime? lastActiveAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    this.photoUrl,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
    this.failedLoginAttempts = 0,
    this.lockedUntil,
    this.fcmToken,
    this.lastActiveAt,
  });

  /// Membuat [UserModel] dari dokumen Firestore.
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      id: doc.id,
      name: data['name'] as String,
      email: data['email'] as String,
      phone: data['phone'] as String,
      photoUrl: data['photoUrl'] as String?,
      role: UserRoleExtension.fromString(data['role'] as String? ?? 'pengguna'),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      failedLoginAttempts: (data['failedLoginAttempts'] as int?) ?? 0,
      lockedUntil: data['lockedUntil'] != null
          ? (data['lockedUntil'] as Timestamp).toDate()
          : null,
      fcmToken: data['fcmToken'] as String?,
      lastActiveAt: data['lastActiveAt'] != null
          ? (data['lastActiveAt'] as Timestamp).toDate()
          : null,
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'role': role.value,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'failedLoginAttempts': failedLoginAttempts,
      'lockedUntil':
          lockedUntil != null ? Timestamp.fromDate(lockedUntil!) : null,
      'fcmToken': fcmToken,
      'lastActiveAt':
          lastActiveAt != null ? Timestamp.fromDate(lastActiveAt!) : null,
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? photoUrl,
    UserRole? role,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? failedLoginAttempts,
    DateTime? lockedUntil,
    String? fcmToken,
    DateTime? lastActiveAt,
    bool clearLockedUntil = false,
    bool clearPhotoUrl = false,
    bool clearFcmToken = false,
    bool clearLastActiveAt = false,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      failedLoginAttempts: failedLoginAttempts ?? this.failedLoginAttempts,
      lockedUntil:
          clearLockedUntil ? null : (lockedUntil ?? this.lockedUntil),
      fcmToken: clearFcmToken ? null : (fcmToken ?? this.fcmToken),
      lastActiveAt:
          clearLastActiveAt ? null : (lastActiveAt ?? this.lastActiveAt),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'UserModel(id: $id, name: $name, email: $email, role: ${role.value})';
}
