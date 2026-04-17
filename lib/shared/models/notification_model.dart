import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data untuk notifikasi pengguna.
/// Koleksi Firestore: `notifications/{notificationId}`
class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;

  /// Tipe notifikasi: booking_success | event_reminder | event_cancelled | event_updated
  final String type;

  /// Rute deep link saat notifikasi diklik (opsional)
  final String? targetRoute;

  /// bookingId atau eventId yang terkait (opsional)
  final String? targetId;

  /// Apakah notifikasi sudah dibaca
  final bool isRead;

  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.targetRoute,
    this.targetId,
    this.isRead = false,
    required this.createdAt,
  });

  /// Membuat [NotificationModel] dari dokumen Firestore.
  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      userId: data['userId'] as String,
      title: data['title'] as String,
      body: data['body'] as String,
      type: data['type'] as String,
      targetRoute: data['targetRoute'] as String?,
      targetId: data['targetId'] as String?,
      isRead: (data['isRead'] as bool?) ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'title': title,
      'body': body,
      'type': type,
      'targetRoute': targetRoute,
      'targetId': targetId,
      'isRead': isRead,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Membuat salinan model dengan nilai yang diperbarui.
  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    String? type,
    String? targetRoute,
    String? targetId,
    bool? isRead,
    DateTime? createdAt,
    bool clearTargetRoute = false,
    bool clearTargetId = false,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      targetRoute:
          clearTargetRoute ? null : (targetRoute ?? this.targetRoute),
      targetId: clearTargetId ? null : (targetId ?? this.targetId),
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NotificationModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'NotificationModel(id: $id, type: $type, isRead: $isRead)';
}
