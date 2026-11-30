import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/models/event_model.dart';

/// Filter untuk pencarian dan penyaringan acara.
class EventFilter {
  final String? category;
  final DateTime? startDateFrom;
  final DateTime? startDateTo;
  final double? minPrice;
  final double? maxPrice;
  final String? city;
  final String? searchQuery;

  const EventFilter({
    this.category,
    this.startDateFrom,
    this.startDateTo,
    this.minPrice,
    this.maxPrice,
    this.city,
    this.searchQuery,
  });

  bool get isEmpty =>
      category == null &&
      startDateFrom == null &&
      startDateTo == null &&
      minPrice == null &&
      maxPrice == null &&
      city == null &&
      (searchQuery == null || searchQuery!.isEmpty);

  EventFilter copyWith({
    String? category,
    DateTime? startDateFrom,
    DateTime? startDateTo,
    double? minPrice,
    double? maxPrice,
    String? city,
    String? searchQuery,
    bool clearCategory = false,
    bool clearCity = false,
    bool clearSearchQuery = false,
    bool clearDateRange = false,
    bool clearPriceRange = false,
  }) {
    return EventFilter(
      category: clearCategory ? null : (category ?? this.category),
      startDateFrom:
          clearDateRange ? null : (startDateFrom ?? this.startDateFrom),
      startDateTo: clearDateRange ? null : (startDateTo ?? this.startDateTo),
      minPrice: clearPriceRange ? null : (minPrice ?? this.minPrice),
      maxPrice: clearPriceRange ? null : (maxPrice ?? this.maxPrice),
      city: clearCity ? null : (city ?? this.city),
      searchQuery:
          clearSearchQuery ? null : (searchQuery ?? this.searchQuery),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventFilter &&
          runtimeType == other.runtimeType &&
          category == other.category &&
          startDateFrom == other.startDateFrom &&
          startDateTo == other.startDateTo &&
          minPrice == other.minPrice &&
          maxPrice == other.maxPrice &&
          city == other.city &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => Object.hash(
        category,
        startDateFrom,
        startDateTo,
        minPrice,
        maxPrice,
        city,
        searchQuery,
      );

  @override
  String toString() =>
      'EventFilter(category: $category, city: $city, query: $searchQuery)';
}

/// Hasil satu halaman kueri acara beserta metadata cursor.
class EventPageResult {
  final List<EventModel> events;
  final DocumentSnapshot? lastRawDocument;
  final bool hasMore;

  const EventPageResult({
    required this.events,
    this.lastRawDocument,
    required this.hasMore,
  });
}

/// Interface abstrak untuk operasi data acara.
abstract class EventRepository {
  Future<List<EventModel>> getEvents({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
  });

  Future<EventPageResult> getEventsPage({
    EventFilter? filter,
    DocumentSnapshot? startAfter,
    int pageSize = 20,
  });

  Future<EventModel> getEventById(String eventId);

  Stream<EventModel> watchEvent(String eventId);

  Future<String> createEvent(EventModel event);

  Future<void> updateEvent(String eventId, EventModel event);

  Future<void> cancelEvent(String eventId);

  Future<List<EventModel>> getOrganizerEvents(String organizerId);
}
