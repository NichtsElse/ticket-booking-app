import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'firestore_parse_utils.dart';

/// Model data untuk pengguna aplikasi.
/// Koleksi Firestore: `users/{userId}`
class UserModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String? photoUrl;
  final UserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int failedLoginAttempts;
  final DateTime? lockedUntil;
  final String? fcmToken;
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

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return UserModel.fromMap(data, id: doc.id);
  }

  factory UserModel.fromMap(Map<String, dynamic> data, {String? id}) {
    return UserModel(
      id: id ?? (data['id'] as String? ?? ''),
      name: (data['name'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      phone: (data['phone'] as String?) ?? '',
      photoUrl: data['photoUrl'] as String?,
      role: UserRoleExtension.fromString(
        (data['role'] as String?) ?? 'pengguna',
      ),
      createdAt: parseDateTime(data['createdAt']),
      updatedAt: parseDateTime(data['updatedAt']),
      failedLoginAttempts: (data['failedLoginAttempts'] as num?)?.toInt() ?? 0,
      lockedUntil: parseNullableDateTime(data['lockedUntil']),
      fcmToken: data['fcmToken'] as String?,
      lastActiveAt: parseNullableDateTime(data['lastActiveAt']),
    );
  }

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

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'photoUrl': photoUrl,
      'role': role.value,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'failedLoginAttempts': failedLoginAttempts,
      'lockedUntil': lockedUntil?.toIso8601String(),
      'fcmToken': fcmToken,
      'lastActiveAt': lastActiveAt?.toIso8601String(),
    };
  }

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
          id == other.id &&
          name == other.name &&
          email == other.email &&
          phone == other.phone &&
          photoUrl == other.photoUrl &&
          role == other.role &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          failedLoginAttempts == other.failedLoginAttempts &&
          lockedUntil == other.lockedUntil &&
          fcmToken == other.fcmToken &&
          lastActiveAt == other.lastActiveAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        email,
        phone,
        photoUrl,
        role,
        createdAt,
        updatedAt,
        failedLoginAttempts,
        lockedUntil,
        fcmToken,
        lastActiveAt,
      );

  @override
  String toString() =>
      'UserModel(id: $id, name: $name, email: $email, role: ${role.value})';
}
