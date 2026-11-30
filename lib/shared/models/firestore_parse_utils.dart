import 'package:cloud_firestore/cloud_firestore.dart';

/// Utilitas parsing tanggal aman dari Firestore [Timestamp], [DateTime],
/// ISO-8601 [String], atau epoch milliseconds [int].
DateTime parseDateTime(dynamic value, {DateTime? fallback}) {
  return parseNullableDateTime(value) ?? fallback ?? DateTime.now();
}

/// Mengurai nilai tanggal opsional; mengembalikan `null` jika [value] kosong/tidak valid.
DateTime? parseNullableDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
