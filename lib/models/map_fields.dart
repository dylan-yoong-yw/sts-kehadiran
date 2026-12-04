import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

/// Readers for Firestore document fields that tolerate bad data: documents
/// are typed by hand in the console, so a field may be missing, blank or of
/// the wrong type. Each returns null instead of throwing.
extension MapFields on Map<String, dynamic> {
  /// The trimmed text at [key]; null when missing, blank or not text.
  String? text(String key) {
    final value = this[key];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The time at [key], from a Firestore [Timestamp] or a [DateTime], in
  /// local time; null when missing or of another type (including a server
  /// timestamp still waiting for the server).
  DateTime? time(String key) => switch (this[key]) {
    final Timestamp value => value.toDate(),
    final DateTime value => value.toLocal(),
    _ => null,
  };
}
