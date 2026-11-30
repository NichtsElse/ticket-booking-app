import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/backend_mode_provider.dart';
import '../../features/events/domain/event_provider.dart';
import '../models/seat_map_model.dart';
import '../services/local_demo_store.dart';

/// StreamProvider real-time untuk memuat dan memantau peta kursi acara.
final seatMapProvider =
    StreamProvider.autoDispose.family<SeatMapModel, String>((ref, eventId) async* {
  final isDemo = ref.watch(isDemoModeProvider);

  if (isDemo) {
    final store = LocalDemoStore.instance;
    if (store.getSeatMap(eventId) == null) {
      final event = store.getEvent(eventId);
      if (event != null) {
        store.upsertSeatMap(
          LocalDemoStore.generateDefaultSeatMap(eventId, event.ticketTypes),
        );
      }
    }
    yield* store.watchSeatMap(eventId);
    return;
  }

  final stream = FirebaseFirestore.instance
      .collection('seat_maps')
      .doc(eventId)
      .snapshots();

  await for (final doc in stream) {
    if (doc.exists) {
      yield SeatMapModel.fromFirestore(doc);
    } else {
      final event = await ref.read(eventRepositoryProvider).getEventById(eventId);
      yield LocalDemoStore.generateDefaultSeatMap(eventId, event.ticketTypes);
    }
  }
});
