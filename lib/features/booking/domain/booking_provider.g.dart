// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$bookingRepositoryHash() => r'62acde42fcb5276bc324ba75df6c9e47738e7279';

/// See also [bookingRepository].
@ProviderFor(bookingRepository)
final bookingRepositoryProvider =
    AutoDisposeProvider<BookingRepository>.internal(
  bookingRepository,
  name: r'bookingRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$bookingRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef BookingRepositoryRef = AutoDisposeProviderRef<BookingRepository>;
String _$userBookingsHash() => r'b9739105333a2eba266a34502274a68b13539617';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

/// See also [userBookings].
@ProviderFor(userBookings)
const userBookingsProvider = UserBookingsFamily();

/// See also [userBookings].
class UserBookingsFamily extends Family<AsyncValue<List<BookingModel>>> {
  /// See also [userBookings].
  const UserBookingsFamily();

  /// See also [userBookings].
  UserBookingsProvider call(
    String userId,
  ) {
    return UserBookingsProvider(
      userId,
    );
  }

  @override
  UserBookingsProvider getProviderOverride(
    covariant UserBookingsProvider provider,
  ) {
    return call(
      provider.userId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'userBookingsProvider';
}

/// See also [userBookings].
class UserBookingsProvider
    extends AutoDisposeFutureProvider<List<BookingModel>> {
  /// See also [userBookings].
  UserBookingsProvider(
    String userId,
  ) : this._internal(
          (ref) => userBookings(
            ref as UserBookingsRef,
            userId,
          ),
          from: userBookingsProvider,
          name: r'userBookingsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$userBookingsHash,
          dependencies: UserBookingsFamily._dependencies,
          allTransitiveDependencies:
              UserBookingsFamily._allTransitiveDependencies,
          userId: userId,
        );

  UserBookingsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.userId,
  }) : super.internal();

  final String userId;

  @override
  Override overrideWith(
    FutureOr<List<BookingModel>> Function(UserBookingsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: UserBookingsProvider._internal(
        (ref) => create(ref as UserBookingsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        userId: userId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<BookingModel>> createElement() {
    return _UserBookingsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is UserBookingsProvider && other.userId == userId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, userId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin UserBookingsRef on AutoDisposeFutureProviderRef<List<BookingModel>> {
  /// The parameter `userId` of this provider.
  String get userId;
}

class _UserBookingsProviderElement
    extends AutoDisposeFutureProviderElement<List<BookingModel>>
    with UserBookingsRef {
  _UserBookingsProviderElement(super.provider);

  @override
  String get userId => (origin as UserBookingsProvider).userId;
}

String _$eventBookingsHash() => r'380ed515f65710fa4d2b341928b2ae59f8567c4a';

/// See also [eventBookings].
@ProviderFor(eventBookings)
const eventBookingsProvider = EventBookingsFamily();

/// See also [eventBookings].
class EventBookingsFamily extends Family<AsyncValue<List<BookingModel>>> {
  /// See also [eventBookings].
  const EventBookingsFamily();

  /// See also [eventBookings].
  EventBookingsProvider call(
    String eventId,
  ) {
    return EventBookingsProvider(
      eventId,
    );
  }

  @override
  EventBookingsProvider getProviderOverride(
    covariant EventBookingsProvider provider,
  ) {
    return call(
      provider.eventId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'eventBookingsProvider';
}

/// See also [eventBookings].
class EventBookingsProvider
    extends AutoDisposeFutureProvider<List<BookingModel>> {
  /// See also [eventBookings].
  EventBookingsProvider(
    String eventId,
  ) : this._internal(
          (ref) => eventBookings(
            ref as EventBookingsRef,
            eventId,
          ),
          from: eventBookingsProvider,
          name: r'eventBookingsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$eventBookingsHash,
          dependencies: EventBookingsFamily._dependencies,
          allTransitiveDependencies:
              EventBookingsFamily._allTransitiveDependencies,
          eventId: eventId,
        );

  EventBookingsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.eventId,
  }) : super.internal();

  final String eventId;

  @override
  Override overrideWith(
    FutureOr<List<BookingModel>> Function(EventBookingsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: EventBookingsProvider._internal(
        (ref) => create(ref as EventBookingsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        eventId: eventId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<BookingModel>> createElement() {
    return _EventBookingsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is EventBookingsProvider && other.eventId == eventId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, eventId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin EventBookingsRef on AutoDisposeFutureProviderRef<List<BookingModel>> {
  /// The parameter `eventId` of this provider.
  String get eventId;
}

class _EventBookingsProviderElement
    extends AutoDisposeFutureProviderElement<List<BookingModel>>
    with EventBookingsRef {
  _EventBookingsProviderElement(super.provider);

  @override
  String get eventId => (origin as EventBookingsProvider).eventId;
}

String _$bookingTicketsHash() => r'899cbabc6d4c11e97531637738e5258c876654dd';

/// See also [bookingTickets].
@ProviderFor(bookingTickets)
const bookingTicketsProvider = BookingTicketsFamily();

/// See also [bookingTickets].
class BookingTicketsFamily extends Family<AsyncValue<List<TicketModel>>> {
  /// See also [bookingTickets].
  const BookingTicketsFamily();

  /// See also [bookingTickets].
  BookingTicketsProvider call(
    String bookingId,
  ) {
    return BookingTicketsProvider(
      bookingId,
    );
  }

  @override
  BookingTicketsProvider getProviderOverride(
    covariant BookingTicketsProvider provider,
  ) {
    return call(
      provider.bookingId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'bookingTicketsProvider';
}

/// See also [bookingTickets].
class BookingTicketsProvider
    extends AutoDisposeFutureProvider<List<TicketModel>> {
  /// See also [bookingTickets].
  BookingTicketsProvider(
    String bookingId,
  ) : this._internal(
          (ref) => bookingTickets(
            ref as BookingTicketsRef,
            bookingId,
          ),
          from: bookingTicketsProvider,
          name: r'bookingTicketsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$bookingTicketsHash,
          dependencies: BookingTicketsFamily._dependencies,
          allTransitiveDependencies:
              BookingTicketsFamily._allTransitiveDependencies,
          bookingId: bookingId,
        );

  BookingTicketsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.bookingId,
  }) : super.internal();

  final String bookingId;

  @override
  Override overrideWith(
    FutureOr<List<TicketModel>> Function(BookingTicketsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: BookingTicketsProvider._internal(
        (ref) => create(ref as BookingTicketsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        bookingId: bookingId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<TicketModel>> createElement() {
    return _BookingTicketsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is BookingTicketsProvider && other.bookingId == bookingId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, bookingId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin BookingTicketsRef on AutoDisposeFutureProviderRef<List<TicketModel>> {
  /// The parameter `bookingId` of this provider.
  String get bookingId;
}

class _BookingTicketsProviderElement
    extends AutoDisposeFutureProviderElement<List<TicketModel>>
    with BookingTicketsRef {
  _BookingTicketsProviderElement(super.provider);

  @override
  String get bookingId => (origin as BookingTicketsProvider).bookingId;
}

String _$watchBookingHash() => r'a1fc0cf7e2bc525459c7d6ff2668bbc3b764d89c';

/// See also [watchBooking].
@ProviderFor(watchBooking)
const watchBookingProvider = WatchBookingFamily();

/// See also [watchBooking].
class WatchBookingFamily extends Family<AsyncValue<BookingModel>> {
  /// See also [watchBooking].
  const WatchBookingFamily();

  /// See also [watchBooking].
  WatchBookingProvider call(
    String bookingId,
  ) {
    return WatchBookingProvider(
      bookingId,
    );
  }

  @override
  WatchBookingProvider getProviderOverride(
    covariant WatchBookingProvider provider,
  ) {
    return call(
      provider.bookingId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'watchBookingProvider';
}

/// See also [watchBooking].
class WatchBookingProvider extends AutoDisposeStreamProvider<BookingModel> {
  /// See also [watchBooking].
  WatchBookingProvider(
    String bookingId,
  ) : this._internal(
          (ref) => watchBooking(
            ref as WatchBookingRef,
            bookingId,
          ),
          from: watchBookingProvider,
          name: r'watchBookingProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$watchBookingHash,
          dependencies: WatchBookingFamily._dependencies,
          allTransitiveDependencies:
              WatchBookingFamily._allTransitiveDependencies,
          bookingId: bookingId,
        );

  WatchBookingProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.bookingId,
  }) : super.internal();

  final String bookingId;

  @override
  Override overrideWith(
    Stream<BookingModel> Function(WatchBookingRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: WatchBookingProvider._internal(
        (ref) => create(ref as WatchBookingRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        bookingId: bookingId,
      ),
    );
  }

  @override
  AutoDisposeStreamProviderElement<BookingModel> createElement() {
    return _WatchBookingProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is WatchBookingProvider && other.bookingId == bookingId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, bookingId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin WatchBookingRef on AutoDisposeStreamProviderRef<BookingModel> {
  /// The parameter `bookingId` of this provider.
  String get bookingId;
}

class _WatchBookingProviderElement
    extends AutoDisposeStreamProviderElement<BookingModel>
    with WatchBookingRef {
  _WatchBookingProviderElement(super.provider);

  @override
  String get bookingId => (origin as WatchBookingProvider).bookingId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
