import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'enums.dart';
import 'firestore_parse_utils.dart';
import 'ticket_type_model.dart';

/// Model data untuk acara.
/// Koleksi Firestore: `events/{eventId}`
class EventModel {
  final String id;
  final String organizerId;
  final String organizerName;
  final String name;
  final String description;
  final DateTime startDate;
  final DateTime endDate;
  final String location;
  final String city;
  final String category;
  final String? bannerUrl;
  final EventStatus status;
  final bool hasSeatMap;
  final List<TicketTypeModel> ticketTypes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const EventModel({
    required this.id,
    required this.organizerId,
    required this.organizerName,
    required this.name,
    required this.description,
    required this.startDate,
    required this.endDate,
    required this.location,
    required this.city,
    required this.category,
    this.bannerUrl,
    required this.status,
    this.hasSeatMap = false,
    this.ticketTypes = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  double? get lowestPrice {
    if (ticketTypes.isEmpty) return null;
    return ticketTypes.map((t) => t.price).reduce((a, b) => a < b ? a : b);
  }

  bool get hasAvailableTickets => ticketTypes.any((t) => t.isAvailable);

  int get totalAvailableTickets =>
      ticketTypes.fold<int>(0, (sum, t) => sum + t.available);

  factory EventModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return EventModel.fromMap(data, id: doc.id);
  }

  factory EventModel.fromMap(Map<String, dynamic> data, {String? id}) {
    final resolvedId = id ?? (data['id'] as String? ?? '');
    final ticketTypesData = (data['ticketTypes'] as List<dynamic>?) ?? [];

    return EventModel(
      id: resolvedId,
      organizerId: (data['organizerId'] as String?) ?? '',
      organizerName: (data['organizerName'] as String?) ?? '',
      name: (data['name'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      startDate: parseDateTime(data['startDate']),
      endDate: parseDateTime(data['endDate']),
      location: (data['location'] as String?) ?? '',
      city: (data['city'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'musik',
      bannerUrl: data['bannerUrl'] as String?,
      status: EventStatusExtension.fromString(
        (data['status'] as String?) ?? 'akan_datang',
      ),
      hasSeatMap: (data['hasSeatMap'] as bool?) ?? false,
      ticketTypes: ticketTypesData
          .map((e) => TicketTypeModel.fromMap(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList(),
      createdAt: parseDateTime(data['createdAt']),
      updatedAt: parseDateTime(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'organizerId': organizerId,
      'organizerName': organizerName,
      'name': name,
      'description': description,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'location': location,
      'city': city,
      'category': category,
      'bannerUrl': bannerUrl,
      'status': status.value,
      'hasSeatMap': hasSeatMap,
      'ticketTypes': ticketTypes.map((t) => t.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'organizerId': organizerId,
      'organizerName': organizerName,
      'name': name,
      'description': description,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'location': location,
      'city': city,
      'category': category,
      'bannerUrl': bannerUrl,
      'status': status.value,
      'hasSeatMap': hasSeatMap,
      'ticketTypes': ticketTypes.map((t) => t.toMap()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  EventModel copyWith({
    String? id,
    String? organizerId,
    String? organizerName,
    String? name,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    String? location,
    String? city,
    String? category,
    String? bannerUrl,
    EventStatus? status,
    bool? hasSeatMap,
    List<TicketTypeModel>? ticketTypes,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearBannerUrl = false,
  }) {
    return EventModel(
      id: id ?? this.id,
      organizerId: organizerId ?? this.organizerId,
      organizerName: organizerName ?? this.organizerName,
      name: name ?? this.name,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      location: location ?? this.location,
      city: city ?? this.city,
      category: category ?? this.category,
      bannerUrl: clearBannerUrl ? null : (bannerUrl ?? this.bannerUrl),
      status: status ?? this.status,
      hasSeatMap: hasSeatMap ?? this.hasSeatMap,
      ticketTypes: ticketTypes ?? this.ticketTypes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          organizerId == other.organizerId &&
          organizerName == other.organizerName &&
          name == other.name &&
          description == other.description &&
          startDate == other.startDate &&
          endDate == other.endDate &&
          location == other.location &&
          city == other.city &&
          category == other.category &&
          bannerUrl == other.bannerUrl &&
          status == other.status &&
          hasSeatMap == other.hasSeatMap &&
          listEquals(ticketTypes, other.ticketTypes) &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        organizerId,
        organizerName,
        name,
        description,
        startDate,
        endDate,
        location,
        city,
        category,
        bannerUrl,
        status,
        hasSeatMap,
        Object.hashAll(ticketTypes),
        createdAt,
        updatedAt,
      );

  @override
  String toString() =>
      'EventModel(id: $id, name: $name, status: ${status.value})';
}
