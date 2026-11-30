import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data untuk jenis tiket dalam suatu acara.
class TicketTypeModel {
  final String id;
  final String eventId;
  final String name;
  final double price;
  final int quota;
  final int sold;
  final int reserved;
  final String? description;

  const TicketTypeModel({
    required this.id,
    required this.eventId,
    required this.name,
    required this.price,
    required this.quota,
    this.sold = 0,
    this.reserved = 0,
    this.description,
  });

  /// Jumlah tiket yang masih tersedia: quota - sold - reserved.
  int get available => (quota - sold - reserved).clamp(0, quota);

  bool get isAvailable => available > 0;

  factory TicketTypeModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return TicketTypeModel.fromMap({...data, 'id': doc.id});
  }

  factory TicketTypeModel.fromMap(Map<String, dynamic> data) {
    return TicketTypeModel(
      id: (data['id'] as String?) ?? '',
      eventId: (data['eventId'] as String?) ?? '',
      name: (data['name'] as String?) ?? 'Tiket',
      price: (data['price'] as num?)?.toDouble() ?? 0.0,
      quota: (data['quota'] as num?)?.toInt() ?? 0,
      sold: (data['sold'] as num?)?.toInt() ?? 0,
      reserved: (data['reserved'] as num?)?.toInt() ?? 0,
      description: data['description'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'eventId': eventId,
      'name': name,
      'price': price,
      'quota': quota,
      'sold': sold,
      'reserved': reserved,
      'description': description,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'eventId': eventId,
      'name': name,
      'price': price,
      'quota': quota,
      'sold': sold,
      'reserved': reserved,
      'description': description,
    };
  }

  TicketTypeModel copyWith({
    String? id,
    String? eventId,
    String? name,
    double? price,
    int? quota,
    int? sold,
    int? reserved,
    String? description,
    bool clearDescription = false,
  }) {
    return TicketTypeModel(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      name: name ?? this.name,
      price: price ?? this.price,
      quota: quota ?? this.quota,
      sold: sold ?? this.sold,
      reserved: reserved ?? this.reserved,
      description:
          clearDescription ? null : (description ?? this.description),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TicketTypeModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          eventId == other.eventId &&
          name == other.name &&
          price == other.price &&
          quota == other.quota &&
          sold == other.sold &&
          reserved == other.reserved &&
          description == other.description;

  @override
  int get hashCode => Object.hash(
        id,
        eventId,
        name,
        price,
        quota,
        sold,
        reserved,
        description,
      );

  @override
  String toString() =>
      'TicketTypeModel(id: $id, name: $name, price: $price, available: $available/$quota)';
}
