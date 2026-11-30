import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_parse_utils.dart';

/// Model data untuk notifikasi pengguna.
/// Koleksi Firestore: `notifications/{notificationId}`
class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String type;
  final String? targetRoute;
  final String? targetId;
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

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return NotificationModel.fromMap(data, id: doc.id);
  }

  factory NotificationModel.fromMap(Map<String, dynamic> data, {String? id}) {
    return NotificationModel(
      id: id ?? (data['id'] as String? ?? ''),
      userId: (data['userId'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      type: (data['type'] as String?) ?? 'booking_success',
      targetRoute: data['targetRoute'] as String?,
      targetId: data['targetId'] as String?,
      isRead: (data['isRead'] as bool?) ?? false,
      createdAt: parseDateTime(data['createdAt']),
    );
  }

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

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'body': body,
      'type': type,
      'targetRoute': targetRoute,
      'targetId': targetId,
      'isRead': isRead,
      'createdAt': createdAt.toIso8601String(),
    };
  }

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
      targetRoute: clearTargetRoute ? null : (targetRoute ?? this.targetRoute),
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
          id == other.id &&
          userId == other.userId &&
          title == other.title &&
          body == other.body &&
          type == other.type &&
          targetRoute == other.targetRoute &&
          targetId == other.targetId &&
          isRead == other.isRead &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
        id,
        userId,
        title,
        body,
        type,
        targetRoute,
        targetId,
        isRead,
        createdAt,
      );

  @override
  String toString() =>
      'NotificationModel(id: $id, type: $type, isRead: $isRead)';
}
