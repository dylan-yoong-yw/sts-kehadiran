import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/validators.dart';

void main() {
  group('validateEmail', () {
    test('requires an email', () {
      expect(validateEmail(null), 'Please enter your email.');
      expect(validateEmail('   '), 'Please enter your email.');
    });

    test('rejects malformed addresses', () {
      for (final value in ['teacher', 'a@b', '@school.edu', 'a b@c.com']) {
        expect(
          validateEmail(value),
          'Please enter a valid email address.',
          reason: value,
        );
      }
    });

    test('accepts a valid address, ignoring surrounding spaces', () {
      expect(validateEmail('teacher@school.edu.my'), isNull);
      expect(validateEmail('  teacher@school.edu.my  '), isNull);
    });
  });

  group('validateTitle', () {
    test('accepts only the listed titles', () {
      for (final title in teacherTitles) {
        expect(validateTitle(title), isNull, reason: title);
      }
      expect(teacherTitles, ['Mr.', 'Ms.', 'Mdm.', 'Dr.']);
    });

    test('requires a title', () {
      for (final value in [null, '', 'Prof.', 'mr.']) {
        expect(
          validateTitle(value),
          'Please choose your title.',
          reason: '$value',
        );
      }
    });
  });

  group('validateName', () {
    test('requires a name', () {
      expect(validateName(null), 'Please enter your full name.');
      expect(validateName('  '), 'Please enter your full name.');
    });

    test('accepts a name up to the maximum length', () {
      expect(validateName('Dylan Yoong'), isNull);
      expect(validateName('a' * maxNameLength), isNull);
      expect(
        validateName('a' * (maxNameLength + 1)),
        'Name must be 100 characters or fewer.',
      );
    });
  });

  group('validateNewPassword', () {
    test('requires a password', () {
      expect(validateNewPassword(null), 'Please enter a password.');
      expect(validateNewPassword(''), 'Please enter a password.');
    });

    test('needs at least 8 characters', () {
      expect(
        validateNewPassword('1234567'),
        'Password must be at least 8 characters.',
      );
      expect(validateNewPassword('12345678'), isNull);
    });
  });

  group('validateConfirmPassword', () {
    test('requires confirmation', () {
      expect(
        validateConfirmPassword('', 'secret123'),
        'Please confirm your password.',
      );
    });

    test('must match the password exactly', () {
      expect(
        validateConfirmPassword('secret124', 'secret123'),
        'Passwords do not match.',
      );
      expect(
        validateConfirmPassword('Secret123', 'secret123'),
        'Passwords do not match.',
      );
      expect(validateConfirmPassword('secret123', 'secret123'), isNull);
    });
  });

  group('student forms (FR-02)', () {
    test('student and guardian names are required, up to 100 chars', () {
      expect(validateStudentName(' '), 'Please enter the student’s name.');
      expect(
        validateGuardianName(null),
        'Please enter the parent or guardian’s name.',
      );
      expect(validateStudentName('a' * 100), isNull);
      expect(
        validateGuardianName('a' * 101),
        'Name must be 100 characters or fewer.',
      );
    });

    test('Malaysian numbers are stored as +60 and every other digit', () {
      const cases = {
        '012-345 6789': '+60123456789',
        '0123456789': '+60123456789',
        '011-2345 6789': '+601123456789',
        '+60 12-345 6789': '+60123456789',
        '60123456789': '+60123456789',
        '+60 012 345 6789': '+60123456789',
        '(03) 2161 2345': '+60321612345',
        '082-123456': '+6082123456',
        '04.123.4567': '+6041234567',
      };
      cases.forEach((input, stored) {
        expect(normaliseMalaysianPhone(input), stored, reason: input);
        expect(validateGuardianPhone(input), isNull, reason: input);
      });
    });

    test('stored numbers are spaced for display, others left alone', () {
      const cases = {
        '+60123456789': '+60 12-345 6789',
        '+601123456789': '+60 11-2345 6789',
        '+60321612345': '+60 3-2161 2345',
        '+6041234567': '+60 4-123 4567',
        '+6082123456': '+60 82-123 456',
        // Not in the stored form, e.g. typed in the console.
        '012-345 6789': '012-345 6789',
        '+6591234567': '+6591234567',
        '': '',
      };
      cases.forEach((stored, shown) {
        expect(displayMalaysianPhone(stored), shown, reason: stored);
      });
    });

    test('other numbers are refused', () {
      for (final input in [
        '12345',
        '123456789',
        '+65 9123 4567',
        '012-345',
        '012-3456-78901',
        '0012345678',
        'phone',
      ]) {
        expect(normaliseMalaysianPhone(input), isNull, reason: input);
        expect(
          validateGuardianPhone(input),
          'Please enter a Malaysian phone number, e.g. 012-345 6789.',
          reason: input,
        );
      }
      expect(
        validateGuardianPhone('  '),
        'Please enter the parent or guardian’s phone number.',
      );
    });

    test('the stored form matches the pattern the rules use', () {
      expect(malaysianPhonePattern.hasMatch('+60123456789'), isTrue);
      expect(malaysianPhonePattern.hasMatch('0123456789'), isFalse);
    });
  });
}
