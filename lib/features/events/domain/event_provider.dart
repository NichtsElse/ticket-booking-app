import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../data/demo_event_repository.dart';
import '../data/firestore_event_repository.dart';
import 'event_repository.dart';

part 'event_provider.g.dart';

@riverpod
EventRepository eventRepository(EventRepositoryRef ref) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo ? DemoEventRepository() : FirestoreEventRepository();
}

@riverpod
Stream<EventModel> eventDetail(EventDetailRef ref, String eventId) {
  final repository = ref.watch(eventRepositoryProvider);
  return repository.watchEvent(eventId);
}

@riverpod
Future<List<EventModel>> featuredEvents(FeaturedEventsRef ref) async {
  final repository = ref.watch(eventRepositoryProvider);
  final events = await repository.getEvents();

  final featured = events
      .where(
        (e) =>
            e.status == EventStatus.berlangsung ||
            e.status == EventStatus.akanDatang,
      )
      .take(6)
      .toList();

  return featured;
}

@riverpod
Future<List<EventModel>> upcomingEvents(UpcomingEventsRef ref) async {
  final repository = ref.watch(eventRepositoryProvider);
  final events = await repository.getEvents();
  return events
      .where(
        (e) =>
            e.status == EventStatus.akanDatang ||
            e.status == EventStatus.berlangsung,
      )
      .toList();
}

@riverpod
Future<List<EventModel>> eventsByCategory(
  EventsByCategoryRef ref,
  String category,
) async {
  final repository = ref.watch(eventRepositoryProvider);
  return repository.getEvents(filter: EventFilter(category: category));
}

class SearchFilterNotifier extends StateNotifier<EventFilter> {
  SearchFilterNotifier() : super(const EventFilter());

  void updateSearchQuery(String? query) {
    state = state.copyWith(
      searchQuery: query,
      clearSearchQuery: query == null || query.isEmpty,
    );
  }

  void updateCategory(String? category) {
    state = state.copyWith(
      category: category,
      clearCategory: category == null || category.isEmpty,
    );
  }

  void updateDateRange(DateTime? from, DateTime? to) {
    state = state.copyWith(
      startDateFrom: from,
      startDateTo: to,
      clearDateRange: from == null && to == null,
    );
  }

  void updatePriceRange(double? min, double? max) {
    state = state.copyWith(
      minPrice: min,
      maxPrice: max,
      clearPriceRange: min == null && max == null,
    );
  }

  void updateCity(String? city) {
    state = state.copyWith(
      city: city,
      clearCity: city == null || city.isEmpty,
    );
  }

  void resetAll() {
    state = const EventFilter();
  }
}

final searchFilterProvider =
    StateNotifierProvider<SearchFilterNotifier, EventFilter>(
  (ref) => SearchFilterNotifier(),
);

@riverpod
Future<List<EventModel>> searchEvents(SearchEventsRef ref) async {
  final filter = ref.watch(searchFilterProvider);
  final repository = ref.watch(eventRepositoryProvider);
  return repository.getEvents(filter: filter);
}

class PaginatedEventsState {
  final List<EventModel> events;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isLoading;
  final String? errorMessage;
  final DocumentSnapshot? lastDocument;

  const PaginatedEventsState({
    this.events = const [],
    this.hasMore = true,
    this.isLoadingMore = false,
    this.isLoading = false,
    this.errorMessage,
    this.lastDocument,
  });

  PaginatedEventsState copyWith({
    List<EventModel>? events,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isLoading,
    String? errorMessage,
    DocumentSnapshot? lastDocument,
    bool clearError = false,
    bool clearLastDocument = false,
  }) {
    return PaginatedEventsState(
      events: events ?? this.events,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastDocument:
          clearLastDocument ? null : (lastDocument ?? this.lastDocument),
    );
  }
}

class PaginatedEventsNotifier extends StateNotifier<PaginatedEventsState> {
  final EventRepository _repository;
  final Ref _ref;

  PaginatedEventsNotifier(this._repository, this._ref)
      : super(const PaginatedEventsState());

  Future<void> refresh() async {
    state = const PaginatedEventsState(isLoading: true);
    try {
      final filter = _ref.read(searchFilterProvider);
      final page = await _repository.getEventsPage(filter: filter);
      state = PaginatedEventsState(
        events: page.events,
        hasMore: page.hasMore,
        isLoading: false,
        lastDocument: page.lastRawDocument,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: AppException.extractMessage(e),
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);

    try {
      final filter = _ref.read(searchFilterProvider);
      final page = await _repository.getEventsPage(
        filter: filter,
        startAfter: state.lastDocument,
      );
      state = state.copyWith(
        events: [...state.events, ...page.events],
        hasMore: page.hasMore,
        isLoadingMore: false,
        lastDocument: page.lastRawDocument ?? state.lastDocument,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: AppException.extractMessage(e),
      );
    }
  }
}

final paginatedEventsProvider =
    StateNotifierProvider<PaginatedEventsNotifier, PaginatedEventsState>(
  (ref) {
    final repository = ref.watch(eventRepositoryProvider);
    return PaginatedEventsNotifier(repository, ref);
  },
);

@riverpod
Future<List<EventModel>> organizerEvents(
  OrganizerEventsRef ref,
  String organizerId,
) async {
  final repository = ref.watch(eventRepositoryProvider);
  return repository.getOrganizerEvents(organizerId);
}
