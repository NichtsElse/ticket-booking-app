// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'event_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$eventRepositoryHash() => r'd902dad365b5c054e3233ae06b312914da7f6776';

/// See also [eventRepository].
@ProviderFor(eventRepository)
final eventRepositoryProvider = AutoDisposeProvider<EventRepository>.internal(
  eventRepository,
  name: r'eventRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$eventRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef EventRepositoryRef = AutoDisposeProviderRef<EventRepository>;
String _$eventDetailHash() => r'8bee6ba34b50cd8ad2e14c86a5ba547bde2f4116';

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

/// See also [eventDetail].
@ProviderFor(eventDetail)
const eventDetailProvider = EventDetailFamily();

/// See also [eventDetail].
class EventDetailFamily extends Family<AsyncValue<EventModel>> {
  /// See also [eventDetail].
  const EventDetailFamily();

  /// See also [eventDetail].
  EventDetailProvider call(
    String eventId,
  ) {
    return EventDetailProvider(
      eventId,
    );
  }

  @override
  EventDetailProvider getProviderOverride(
    covariant EventDetailProvider provider,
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
  String? get name => r'eventDetailProvider';
}

/// See also [eventDetail].
class EventDetailProvider extends AutoDisposeStreamProvider<EventModel> {
  /// See also [eventDetail].
  EventDetailProvider(
    String eventId,
  ) : this._internal(
          (ref) => eventDetail(
            ref as EventDetailRef,
            eventId,
          ),
          from: eventDetailProvider,
          name: r'eventDetailProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$eventDetailHash,
          dependencies: EventDetailFamily._dependencies,
          allTransitiveDependencies:
              EventDetailFamily._allTransitiveDependencies,
          eventId: eventId,
        );

  EventDetailProvider._internal(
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
    Stream<EventModel> Function(EventDetailRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: EventDetailProvider._internal(
        (ref) => create(ref as EventDetailRef),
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
  AutoDisposeStreamProviderElement<EventModel> createElement() {
    return _EventDetailProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is EventDetailProvider && other.eventId == eventId;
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
mixin EventDetailRef on AutoDisposeStreamProviderRef<EventModel> {
  /// The parameter `eventId` of this provider.
  String get eventId;
}

class _EventDetailProviderElement
    extends AutoDisposeStreamProviderElement<EventModel> with EventDetailRef {
  _EventDetailProviderElement(super.provider);

  @override
  String get eventId => (origin as EventDetailProvider).eventId;
}

String _$featuredEventsHash() => r'2d70975d7ddcd4f47b56eeeb95622a106d579f0b';

/// See also [featuredEvents].
@ProviderFor(featuredEvents)
final featuredEventsProvider =
    AutoDisposeFutureProvider<List<EventModel>>.internal(
  featuredEvents,
  name: r'featuredEventsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$featuredEventsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef FeaturedEventsRef = AutoDisposeFutureProviderRef<List<EventModel>>;
String _$upcomingEventsHash() => r'a0bdc13e9bfe1e83596c5cb97b16aaf244c9baef';

/// See also [upcomingEvents].
@ProviderFor(upcomingEvents)
final upcomingEventsProvider =
    AutoDisposeFutureProvider<List<EventModel>>.internal(
  upcomingEvents,
  name: r'upcomingEventsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$upcomingEventsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef UpcomingEventsRef = AutoDisposeFutureProviderRef<List<EventModel>>;
String _$eventsByCategoryHash() => r'dd0a095c672bdb1572528c7fe30aa0689cd837f2';

/// See also [eventsByCategory].
@ProviderFor(eventsByCategory)
const eventsByCategoryProvider = EventsByCategoryFamily();

/// See also [eventsByCategory].
class EventsByCategoryFamily extends Family<AsyncValue<List<EventModel>>> {
  /// See also [eventsByCategory].
  const EventsByCategoryFamily();

  /// See also [eventsByCategory].
  EventsByCategoryProvider call(
    String category,
  ) {
    return EventsByCategoryProvider(
      category,
    );
  }

  @override
  EventsByCategoryProvider getProviderOverride(
    covariant EventsByCategoryProvider provider,
  ) {
    return call(
      provider.category,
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
  String? get name => r'eventsByCategoryProvider';
}

/// See also [eventsByCategory].
class EventsByCategoryProvider
    extends AutoDisposeFutureProvider<List<EventModel>> {
  /// See also [eventsByCategory].
  EventsByCategoryProvider(
    String category,
  ) : this._internal(
          (ref) => eventsByCategory(
            ref as EventsByCategoryRef,
            category,
          ),
          from: eventsByCategoryProvider,
          name: r'eventsByCategoryProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$eventsByCategoryHash,
          dependencies: EventsByCategoryFamily._dependencies,
          allTransitiveDependencies:
              EventsByCategoryFamily._allTransitiveDependencies,
          category: category,
        );

  EventsByCategoryProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.category,
  }) : super.internal();

  final String category;

  @override
  Override overrideWith(
    FutureOr<List<EventModel>> Function(EventsByCategoryRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: EventsByCategoryProvider._internal(
        (ref) => create(ref as EventsByCategoryRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        category: category,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<EventModel>> createElement() {
    return _EventsByCategoryProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is EventsByCategoryProvider && other.category == category;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, category.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin EventsByCategoryRef on AutoDisposeFutureProviderRef<List<EventModel>> {
  /// The parameter `category` of this provider.
  String get category;
}

class _EventsByCategoryProviderElement
    extends AutoDisposeFutureProviderElement<List<EventModel>>
    with EventsByCategoryRef {
  _EventsByCategoryProviderElement(super.provider);

  @override
  String get category => (origin as EventsByCategoryProvider).category;
}

String _$searchEventsHash() => r'439c4374b3ef91d110e61de1337f8ceca414dad2';

/// See also [searchEvents].
@ProviderFor(searchEvents)
final searchEventsProvider =
    AutoDisposeFutureProvider<List<EventModel>>.internal(
  searchEvents,
  name: r'searchEventsProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$searchEventsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef SearchEventsRef = AutoDisposeFutureProviderRef<List<EventModel>>;
String _$organizerEventsHash() => r'a2653c274f7a27f91b15230bb2257c6f64bfd41a';

/// See also [organizerEvents].
@ProviderFor(organizerEvents)
const organizerEventsProvider = OrganizerEventsFamily();

/// See also [organizerEvents].
class OrganizerEventsFamily extends Family<AsyncValue<List<EventModel>>> {
  /// See also [organizerEvents].
  const OrganizerEventsFamily();

  /// See also [organizerEvents].
  OrganizerEventsProvider call(
    String organizerId,
  ) {
    return OrganizerEventsProvider(
      organizerId,
    );
  }

  @override
  OrganizerEventsProvider getProviderOverride(
    covariant OrganizerEventsProvider provider,
  ) {
    return call(
      provider.organizerId,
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
  String? get name => r'organizerEventsProvider';
}

/// See also [organizerEvents].
class OrganizerEventsProvider
    extends AutoDisposeFutureProvider<List<EventModel>> {
  /// See also [organizerEvents].
  OrganizerEventsProvider(
    String organizerId,
  ) : this._internal(
          (ref) => organizerEvents(
            ref as OrganizerEventsRef,
            organizerId,
          ),
          from: organizerEventsProvider,
          name: r'organizerEventsProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$organizerEventsHash,
          dependencies: OrganizerEventsFamily._dependencies,
          allTransitiveDependencies:
              OrganizerEventsFamily._allTransitiveDependencies,
          organizerId: organizerId,
        );

  OrganizerEventsProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.organizerId,
  }) : super.internal();

  final String organizerId;

  @override
  Override overrideWith(
    FutureOr<List<EventModel>> Function(OrganizerEventsRef provider) create,
  ) {
    return ProviderOverride(
      origin: this,
      override: OrganizerEventsProvider._internal(
        (ref) => create(ref as OrganizerEventsRef),
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        organizerId: organizerId,
      ),
    );
  }

  @override
  AutoDisposeFutureProviderElement<List<EventModel>> createElement() {
    return _OrganizerEventsProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OrganizerEventsProvider && other.organizerId == organizerId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, organizerId.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OrganizerEventsRef on AutoDisposeFutureProviderRef<List<EventModel>> {
  /// The parameter `organizerId` of this provider.
  String get organizerId;
}

class _OrganizerEventsProviderElement
    extends AutoDisposeFutureProviderElement<List<EventModel>>
    with OrganizerEventsRef {
  _OrganizerEventsProviderElement(super.provider);

  @override
  String get organizerId => (origin as OrganizerEventsProvider).organizerId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
