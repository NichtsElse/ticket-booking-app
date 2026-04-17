import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/models/enums.dart';
import '../../../shared/models/event_model.dart';
import '../data/firestore_event_repository.dart';
import 'event_repository.dart';

part 'event_provider.g.dart';

// ---------------------------------------------------------------------------
// Repository provider
// ---------------------------------------------------------------------------

/// Menyediakan instance [FirestoreEventRepository].
@riverpod
EventRepository eventRepository(EventRepositoryRef ref) {
  return FirestoreEventRepository();
}

// ---------------------------------------------------------------------------
// Event detail provider (real-time stream)
// ---------------------------------------------------------------------------

/// StreamProvider untuk memantau perubahan data acara secara real-time.
///
/// [eventId] — ID dokumen acara di Firestore.
///
/// Menggunakan [EventRepository.watchEvent] sehingga UI otomatis diperbarui
/// saat stok tiket atau status acara berubah.
///
/// Requirements: 4.1, 4.2, 4.3, 4.4, 13.5
@riverpod
Stream<EventModel> eventDetail(EventDetailRef ref, String eventId) {
  final repository = ref.watch(eventRepositoryProvider);
  return repository.watchEvent(eventId);
}

// ---------------------------------------------------------------------------
// Featured events provider
// ---------------------------------------------------------------------------

/// FutureProvider untuk mengambil acara unggulan.
///
/// Mengambil acara dengan status [EventStatus.berlangsung] atau
/// [EventStatus.akanDatang], dibatasi 5 acara.
///
/// Requirements: 3.1
@riverpod
Future<List<EventModel>> featuredEvents(FeaturedEventsRef ref) async {
  final repository = ref.watch(eventRepositoryProvider);

  // Ambil acara berlangsung
  final berlangsung = await repository.getEvents(
    filter: const EventFilter(
      // Filter status dilakukan di sisi klien karena Firestore tidak mendukung
      // query OR secara langsung
    ),
  );

  // Filter acara berlangsung atau akan datang, ambil 5 teratas
  final featured = berlangsung
      .where(
        (e) =>
            e.status == EventStatus.berlangsung ||
            e.status == EventStatus.akanDatang,
      )
      .take(5)
      .toList();

  return featured;
}

// ---------------------------------------------------------------------------
// Upcoming events provider
// ---------------------------------------------------------------------------

/// FutureProvider untuk mengambil acara yang akan datang.
///
/// Mengambil acara dengan status [EventStatus.akanDatang], diurutkan
/// berdasarkan tanggal mulai (ascending).
///
/// Requirements: 3.1
@riverpod
Future<List<EventModel>> upcomingEvents(UpcomingEventsRef ref) async {
  final repository = ref.watch(eventRepositoryProvider);

  final events = await repository.getEvents(
    filter: const EventFilter(),
  );

  // Filter hanya acara akan datang, sudah diurutkan berdasarkan startDate
  // oleh FirestoreEventRepository
  return events
      .where((e) => e.status == EventStatus.akanDatang)
      .toList();
}

// ---------------------------------------------------------------------------
// Events by category provider
// ---------------------------------------------------------------------------

/// FutureProvider untuk mengambil acara berdasarkan kategori.
///
/// [category] — kategori acara: musik | olahraga | teater | seminar | pameran
///
/// Requirements: 3.1
@riverpod
Future<List<EventModel>> eventsByCategory(
  EventsByCategoryRef ref,
  String category,
) async {
  final repository = ref.watch(eventRepositoryProvider);

  return repository.getEvents(
    filter: EventFilter(category: category),
  );
}

// ---------------------------------------------------------------------------
// Search filter state notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola state filter pencarian acara.
///
/// Menyimpan [EventFilter] aktif dan memicu pencarian ulang saat filter berubah.
///
/// Requirements: 3.2, 3.3, 3.4
class SearchFilterNotifier extends StateNotifier<EventFilter> {
  SearchFilterNotifier() : super(const EventFilter());

  /// Memperbarui kata kunci pencarian.
  void updateSearchQuery(String? query) {
    state = state.copyWith(
      searchQuery: query,
      clearSearchQuery: query == null || query.isEmpty,
    );
  }

  /// Memperbarui filter kategori.
  void updateCategory(String? category) {
    state = state.copyWith(
      category: category,
      clearCategory: category == null || category.isEmpty,
    );
  }

  /// Memperbarui filter rentang tanggal.
  void updateDateRange(DateTime? from, DateTime? to) {
    state = EventFilter(
      category: state.category,
      startDateFrom: from,
      startDateTo: to,
      minPrice: state.minPrice,
      maxPrice: state.maxPrice,
      city: state.city,
      searchQuery: state.searchQuery,
    );
  }

  /// Memperbarui filter rentang harga.
  void updatePriceRange(double? min, double? max) {
    state = EventFilter(
      category: state.category,
      startDateFrom: state.startDateFrom,
      startDateTo: state.startDateTo,
      minPrice: min,
      maxPrice: max,
      city: state.city,
      searchQuery: state.searchQuery,
    );
  }

  /// Memperbarui filter kota.
  void updateCity(String? city) {
    state = state.copyWith(
      city: city,
      clearCity: city == null || city.isEmpty,
    );
  }

  /// Mereset semua filter ke kondisi awal.
  void resetAll() {
    state = const EventFilter();
  }
}

/// Provider untuk [SearchFilterNotifier].
///
/// Requirements: 3.3, 3.4
final searchFilterProvider =
    StateNotifierProvider<SearchFilterNotifier, EventFilter>(
  (ref) => SearchFilterNotifier(),
);

// ---------------------------------------------------------------------------
// Search events provider
// ---------------------------------------------------------------------------

/// FutureProvider yang mengambil hasil pencarian acara berdasarkan filter aktif.
///
/// Bergantung pada [searchFilterProvider] — otomatis di-rebuild saat filter berubah.
///
/// Requirements: 3.2, 3.3, 3.4, 3.5
@riverpod
Future<List<EventModel>> searchEvents(SearchEventsRef ref) async {
  final filter = ref.watch(searchFilterProvider);
  final repository = ref.watch(eventRepositoryProvider);

  return repository.getEvents(filter: filter);
}

// ---------------------------------------------------------------------------
// Paginated events state
// ---------------------------------------------------------------------------

/// State untuk pagination daftar acara.
///
/// Requirements: 3.8, 12.5
class PaginatedEventsState {
  /// Daftar acara yang sudah dimuat (akumulasi dari semua halaman).
  final List<EventModel> events;

  /// Apakah masih ada halaman berikutnya yang bisa dimuat.
  final bool hasMore;

  /// Apakah sedang memuat halaman berikutnya.
  final bool isLoadingMore;

  /// Apakah sedang memuat halaman pertama (refresh).
  final bool isLoading;

  /// Pesan error jika terjadi kesalahan, null jika tidak ada error.
  final String? errorMessage;

  /// Dokumen terakhir dari halaman sebelumnya (untuk cursor pagination Firestore).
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
      lastDocument: clearLastDocument
          ? null
          : (lastDocument ?? this.lastDocument),
    );
  }
}

// ---------------------------------------------------------------------------
// Paginated events notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola pagination daftar acara dari Firestore.
///
/// Menggunakan `startAfterDocument` untuk cursor-based pagination dengan
/// page size 20 item per halaman (dikonfigurasi di [FirestoreEventRepository]).
///
/// Mendukung filter dari [searchFilterProvider] — panggil [refresh()] setelah
/// filter berubah untuk memuat ulang dari awal.
///
/// Requirements: 3.8, 12.5
class PaginatedEventsNotifier extends StateNotifier<PaginatedEventsState> {
  final EventRepository _repository;
  final Ref _ref;

  PaginatedEventsNotifier(this._repository, this._ref)
      : super(const PaginatedEventsState());

  /// Memuat halaman pertama acara (atau memuat ulang dari awal).
  ///
  /// Mereset semua state pagination dan mengambil halaman pertama
  /// menggunakan filter aktif dari [searchFilterProvider].
  Future<void> refresh() async {
    state = const PaginatedEventsState(isLoading: true);

    try {
      final filter = _ref.read(searchFilterProvider);
      final events = await _repository.getEvents(filter: filter);

      // Ambil snapshot dokumen terakhir untuk cursor pagination
      DocumentSnapshot? lastDoc;
      if (events.isNotEmpty) {
        lastDoc = await _getLastDocumentSnapshot(events.last.id);
      }

      state = PaginatedEventsState(
        events: events,
        hasMore: events.length >= 20,
        isLoading: false,
        lastDocument: lastDoc,
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat daftar acara. Silakan coba lagi.',
      );
    }
  }

  /// Memuat halaman berikutnya menggunakan cursor dari dokumen terakhir.
  ///
  /// Tidak melakukan apa-apa jika:
  /// - Tidak ada halaman berikutnya ([hasMore] == false)
  /// - Sedang memuat halaman berikutnya ([isLoadingMore] == true)
  /// - Sedang memuat halaman pertama ([isLoading] == true)
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;

    state = state.copyWith(isLoadingMore: true, clearError: true);

    try {
      final filter = _ref.read(searchFilterProvider);
      final newEvents = await _repository.getEvents(
        filter: filter,
        startAfter: state.lastDocument,
      );

      // Ambil snapshot dokumen terakhir dari halaman baru
      DocumentSnapshot? lastDoc;
      if (newEvents.isNotEmpty) {
        lastDoc = await _getLastDocumentSnapshot(newEvents.last.id);
      }

      state = state.copyWith(
        events: [...state.events, ...newEvents],
        hasMore: newEvents.length >= 20,
        isLoadingMore: false,
        lastDocument: lastDoc ?? state.lastDocument,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage: 'Gagal memuat lebih banyak acara. Silakan coba lagi.',
      );
    }
  }

  /// Mengambil [DocumentSnapshot] dari Firestore berdasarkan ID acara.
  ///
  /// Digunakan untuk mendapatkan cursor pagination yang valid.
  Future<DocumentSnapshot?> _getLastDocumentSnapshot(String eventId) async {
    try {
      // Akses Firestore langsung untuk mendapatkan snapshot dokumen
      // yang diperlukan sebagai cursor oleh startAfterDocument
      final repo = _repository;
      if (repo is FirestoreEventRepository) {
        return await repo.getDocumentSnapshot(eventId);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

/// Provider untuk [PaginatedEventsNotifier].
///
/// Requirements: 3.8, 12.5
final paginatedEventsProvider =
    StateNotifierProvider<PaginatedEventsNotifier, PaginatedEventsState>(
  (ref) {
    final repository = ref.watch(eventRepositoryProvider);
    return PaginatedEventsNotifier(repository, ref);
  },
);

// ---------------------------------------------------------------------------
// Organizer events provider
// ---------------------------------------------------------------------------

/// FutureProvider.family untuk mengambil semua acara milik penyelenggara.
///
/// [organizerId] — UID penyelenggara yang acaranya ingin diambil.
///
/// Digunakan oleh [OrganizerDashboardPage] untuk menampilkan statistik
/// dan daftar acara milik penyelenggara yang sedang masuk.
///
/// Requirements: 9.1, 9.7
@riverpod
Future<List<EventModel>> organizerEvents(
  OrganizerEventsRef ref,
  String organizerId,
) async {
  final repository = ref.watch(eventRepositoryProvider);
  return repository.getOrganizerEvents(organizerId);
}
