import 'dart:convert';

import '../models/student.dart';

/// Thrown when data about to be sent to the AI still holds personal
/// information (FR-AI-02). The request must not be sent.
class PiiFoundException implements Exception {
  const PiiFoundException(this.reason);

  /// What was found, without the personal data itself, so it is safe to
  /// log.
  final String reason;

  @override
  String toString() => 'PiiFoundException: $reason';
}

/// The last check before data leaves the phone for the AI (FR-AI-02,
/// NFR-AI-04): no student or guardian names and no phone numbers.
abstract final class PiiGuard {
  /// Nine or more digits in a row, as in a phone number. Dates such as
  /// "2026-10-21" never match, because of their dashes.
  static final _phoneNumber = RegExp(r'\d{9,}');

  static final _notDigit = RegExp(r'\D');
  static final _spaceOrDash = RegExp(r'[\s-]');

  /// Throws [PiiFoundException] if [payload] contains the name or guardian
  /// details of any of [students], or anything that looks like a phone
  /// number. Names are matched whole and ignoring case.
  static void check(Map<String, Object?> payload, Iterable<Student> students) {
    final text = jsonEncode(payload);
    final lower = text.toLowerCase();
    final compact = text.replaceAll(_spaceOrDash, '');
    for (final student in students) {
      for (final name in [student.name, student.guardianName]) {
        final key = name.trim().toLowerCase();
        if (key.length >= 3 && lower.contains(key)) {
          throw PiiFoundException('a name linked to student ${student.id}');
        }
      }
      // The last 8 digits match however the number is written:
      // "+60 12-345 6789", "60123456789" and "012-345 6789" all end in
      // "23456789".
      final digits = student.guardianPhone.replaceAll(_notDigit, '');
      final tail = digits.length > 8
          ? digits.substring(digits.length - 8)
          : digits;
      if (tail.length >= 7 && compact.contains(tail)) {
        throw PiiFoundException('the guardian phone of student ${student.id}');
      }
    }
    if (_phoneNumber.hasMatch(text)) {
      throw const PiiFoundException('a phone number');
    }
  }
}
