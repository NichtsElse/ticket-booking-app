import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data untuk jenis tiket dalam suatu acara.
/// Sub-koleksi Firestore: `events/{eventId}/ticketTypes/{ticketTypeId}`
class TicketTypeModel {
  final String id;
  final String eventId;

  /// Nama jenis tiket, mis. Reguler | VIP | VVIP
  final String name;

  /// Harga tiket (>= 0)
  final double price;

  /// Total kuota tiket (>= 1)
  final int quota;

  /// Jumlah tiket yang sudah terjual
  final int sold;

  /// Jumlah tiket yang dikunci sementara (menunggu pembayaran)
  final int reserved;

  /// Deskripsi tambahan (opsional)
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
  /// Tidak pernah negatif.
  int get available => (quota - sold - reserved).clamp(0, quota);

  /// Apakah tiket masih tersedia
  bool get isAvailable => available > 0;

  /// Membuat [TicketTypeModel] dari dokumen Firestore.
  factory TicketTypeModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TicketTypeModel(
      id: doc.id,
      eventId: data['eventId'] as String,
      name: data['name'] as String,
      price: (data['price'] as num).toDouble(),
      quota: data['quota'] as int,
      sold: (data['sold'] as int?) ?? 0,
      reserved: (data['reserved'] as int?) ?? 0,
      description: data['description'] as String?,
    );
  }

  /// Membuat [TicketTypeModel] dari Map (digunakan saat embedded dalam EventModel).
  factory TicketTypeModel.fromMap(Map<String, dynamic> data) {
    return TicketTypeModel(
      id: data['id'] as String,
      eventId: data['eventId'] as String,
      name: data['name'] as String,
      price: (data['price'] as num).toDouble(),
      quota: data['quota'] as int,
      sold: (data['sold'] as int?) ?? 0,
      reserved: (data['reserved'] as int?) ?? 0,
      description: data['description'] as String?,
    );
  }

  /// Mengonversi model ke Map untuk disimpan ke Firestore.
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

  /// Mengonversi model ke Map (digunakan saat embedded dalam EventModel).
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

  /// Membuat salinan model dengan nilai yang diperbarui.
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
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'TicketTypeModel(id: $id, name: $name, price: $price, available: $available/$quota)';
}
