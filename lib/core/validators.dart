/// Form validators shared by the login and sign-up screens (FR-01), the
/// student forms (FR-02) and the admin's class form (FR-02).
///
/// Each returns a message to show under the field, or null when the value
/// is valid.
library;

/// How a teacher can be addressed. Firestore rules accept only these.
const teacherTitles = ['Mr.', 'Ms.', 'Mdm.', 'Dr.'];

/// Shortest password accepted at sign-up.
const minPasswordLength = 8;

/// Longest name accepted at sign-up (also enforced by Firestore rules).
const maxNameLength = 100;

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Please enter your email.';
  if (!_emailPattern.hasMatch(email)) {
    return 'Please enter a valid email address.';
  }
  return null;
}

String? validateTitle(String? value) =>
    teacherTitles.contains(value) ? null : 'Please choose your title.';

String? validateName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Please enter your full name.';
  if (name.length > maxNameLength) {
    return 'Name must be $maxNameLength characters or fewer.';
  }
  return null;
}

String? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Please enter a password.';
  if (password.length < minPasswordLength) {
    return 'Password must be at least $minPasswordLength characters.';
  }
  return null;
}

String? validateConfirmPassword(String? value, String password) {
  final confirm = value ?? '';
  if (confirm.isEmpty) return 'Please confirm your password.';
  if (confirm != password) return 'Passwords do not match.';
  return null;
}

/// Shortest and longest class name accepted (also enforced by Firestore
/// rules), e.g. "6A" to "5 Bestari".
const minClassNameLength = 2;
const maxClassNameLength = 30;

/// A class name's length, after trimming (Manage Classes, FR-02). That the
/// name is not already taken is checked against the class list.
String? validateClassName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Please enter the class name.';
  if (name.length < minClassNameLength) {
    return 'Class name must be at least $minClassNameLength characters.';
  }
  if (name.length > maxClassNameLength) {
    return 'Class name must be $maxClassNameLength characters or fewer.';
  }
  return null;
}

String? validateStudentName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Please enter the student’s name.';
  if (name.length > maxNameLength) {
    return 'Name must be $maxNameLength characters or fewer.';
  }
  return null;
}

String? validateGuardianName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return 'Please enter the parent or guardian’s name.';
  if (name.length > maxNameLength) {
    return 'Name must be $maxNameLength characters or fewer.';
  }
  return null;
}

/// A Malaysian phone number in the one stored form: `+60` and the number
/// without its leading 0, e.g. `+60123456789`. Mobiles (`1x`) have 9 or 10
/// digits after `+60`, landlines (`3`, `82`, ...) 8 or 9. Firestore rules
/// accept only this form.
final malaysianPhonePattern = RegExp(r'^\+60(1\d{8,9}|[2-9]\d{7,8})$');

/// [value] as stored (see [malaysianPhonePattern]), or null when it is not
/// a Malaysian number.
///
/// Spaces, dashes, dots and brackets are ignored. The number may start
/// with `0` (e.g. `012-345 6789`), `60` or `+60`; only that prefix and the
/// single trunk `0` are replaced, so every other digit is kept.
String? normaliseMalaysianPhone(String? value) {
  var digits = (value ?? '').replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.startsWith('+60')) {
    digits = digits.substring(3);
  } else if (digits.startsWith('60')) {
    digits = digits.substring(2);
  } else if (!digits.startsWith('0')) {
    return null;
  }
  // The trunk 0 of a local number, also when typed after 60 by mistake.
  if (digits.startsWith('0')) digits = digits.substring(1);
  final phone = '+60$digits';
  return malaysianPhonePattern.hasMatch(phone) ? phone : null;
}

/// A stored phone number spaced for reading, e.g. `+60123456789` as
/// "+60 12-345 6789" and `+6082123456` as "+60 82-123 456". For display
/// only. A number not in the stored form is returned unchanged.
String displayMalaysianPhone(String phone) {
  if (!malaysianPhonePattern.hasMatch(phone)) return phone;
  final digits = phone.substring(3);
  // Mobiles (1x) and East Malaysia (8x) have two-digit prefixes.
  final prefix = digits.startsWith(RegExp('[18]')) ? 2 : 1;
  final number = digits.substring(prefix);
  final split = number.length == 6 ? 3 : number.length - 4;
  return '+60 ${digits.substring(0, prefix)}-'
      '${number.substring(0, split)} ${number.substring(split)}';
}

String? validateGuardianPhone(String? value) {
  if ((value ?? '').trim().isEmpty) {
    return 'Please enter the parent or guardian’s phone number.';
  }
  if (normaliseMalaysianPhone(value) == null) {
    return 'Please enter a Malaysian phone number, e.g. 012-345 6789.';
  }
  return null;
}
