import 'package:cloud_firestore/cloud_firestore.dart';
import 'enums.dart';
import 'ticket_type_model.dart';

/// Model data untuk acara.
/// Koleksi Firestore: `events/{eventId}`
class EventModel {
  final String id;

  /// userId penyelenggara
  final String organizerId;

  final String organizerName;
  final String name;
  final String description;
  final DateTime startDate;
  final DateTime endDate;

  /// Nama venue
  final String location;

  final String city;

  /// Kategori: musik | olahraga | teater | seminar | pameran
  final String category;

  /// URL banner di Firebase Storage (opsional)
  final String? bannerUrl;

  final EventStatus status;

  /// Apakah acara memiliki peta kursi
  final bool hasSeatMap;

  /// Daftar jenis tiket yang tersedia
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

  /// Harga tiket terendah dari semua jenis tiket yang tersedia.
  /// Mengembalikan null jika tidak ada jenis tiket.
  double? get lowestPrice {
    if (ticketTypes.isEmpty) return null;
    return ticketTypes
        .map((t) => t.price)
        .reduce((a, b) => a < b ? a : b);
  }

  /// Apakah masih ada tiket yang tersedia
  bool get hasAvailableTickets =>
      ticketTypes.any((t) => t.isAvailable);

  /// Membuat [EventModel] dari dokumen Firestore.
  factory EventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final ticketTypesData =
        (data['ticketTypes'] as List<dynamic>?) ?? [];

    return EventModel(
      id: doc.id,
      organizerId: data['organizerId'] as String,
      organizerName: data['organizerName'] as String,
      name: data['name'] as String,
      description: data['description'] as String,
      startDate: (data['startDate'] as Timestamp).toDate(),
      endDate: (data['endDate'] as Timestamp).toDate(),
      location: data['location'] as String,
      city: data['city'] as String,
      category: data['category'] as String,
      bannerUrl: data['bannerUrl'] as String?,
      status: EventStatusExtension.fromString(
          data['status'] as String? ?? 'akan_datang'),
      hasSeatMap: (data['hasSeatMap'] as bool?) ?? false,
      ticketTypes: ticketTypesData
          .map((e) => TicketTypeModel.fromMap(e as Map<String, dynamic>))
          .toList(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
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

  /// Membuat salinan model dengan nilai yang diperbarui.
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
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'EventModel(id: $id, name: $name, status: ${status.value})';
}
