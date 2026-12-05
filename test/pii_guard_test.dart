import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/services/pii_guard.dart';

const _student = Student(
  id: 'student-1',
  name: 'Aisyah binti Kamal',
  classId: '5-bijak',
  guardianName: 'Kamal bin Hassan',
  guardianPhone: '+60 12-345 6789',
);

void main() {
  group('PiiGuard (FR-AI-02)', () {
    test('allows codes, counts and dates', () {
      expect(
        () => PiiGuard.check(
          {
            'class': '5 Bijak',
            'students': [
              {'code': 'S01', 'present': 18, 'absent': 2, 'rate': 90.0},
            ],
            'absencesByDate': {'2026-10-21': 3},
          },
          [_student],
        ),
        returnsNormally,
      );
    });

    test('blocks a student name, ignoring case', () {
      expect(
        () => PiiGuard.check(
          {'note': 'AISYAH BINTI KAMAL was absent'},
          [_student],
        ),
        throwsA(isA<PiiFoundException>()),
      );
    });

    test('blocks a guardian name', () {
      expect(
        () => PiiGuard.check({'note': 'Call Kamal bin Hassan'}, [_student]),
        throwsA(isA<PiiFoundException>()),
      );
    });

    test('blocks the guardian phone however it is written', () {
      expect(
        () => PiiGuard.check({'note': '012-345 6789'}, [_student]),
        throwsA(isA<PiiFoundException>()),
      );
      expect(
        () => PiiGuard.check({'note': '+60123456789'}, [_student]),
        throwsA(isA<PiiFoundException>()),
      );
    });

    test('blocks any other phone-like number', () {
      expect(
        () => PiiGuard.check({'note': '0198765432'}, const []),
        throwsA(isA<PiiFoundException>()),
      );
    });

    test('does not put the personal data in the error', () {
      try {
        PiiGuard.check({'note': 'Aisyah binti Kamal'}, [_student]);
        fail('expected a PiiFoundException');
      } on PiiFoundException catch (error) {
        expect(error.toString(), isNot(contains('Aisyah')));
        expect(error.reason, contains('student-1'));
      }
    });
  });
}
