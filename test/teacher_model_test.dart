import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/teacher.dart';

void main() {
  test('reads a teacher profile', () {
    final teacher = Teacher.fromMap('uid-1', {
      'title': 'Ms.',
      'name': 'Tan Contoh',
      'email': 'tan@example.com',
      'role': 'teacher',
      'classIds': ['4-cemerlang', ' 5-bijak '],
    });
    expect(teacher.id, 'uid-1');
    expect(teacher.displayName, 'Ms. Tan Contoh');
    expect(teacher.classIds, ['4-cemerlang', '5-bijak']);
  });

  test('tolerates missing and malformed fields', () {
    final teacher = Teacher.fromMap('uid-2', {
      'email': 'ali@example.com',
      'classIds': ['', 7, '1-amanah'],
    });
    expect(teacher.displayName, 'ali@example.com');
    expect(teacher.classIds, ['1-amanah']);
    expect(Teacher.fromMap('uid-3', {}).displayName, 'Unnamed teacher');
    expect(Teacher.fromMap('uid-4', {'classIds': 'x'}).classIds, isEmpty);
  });

  test('matches a search by title or name, ignoring case', () {
    const teacher = Teacher(id: 'u', title: 'Mr.', name: 'Ali Contoh');
    for (final query in ['', 'ali', 'CONTOH', ' mr. ali ', 'li co']) {
      expect(teacher.matches(query), isTrue, reason: query);
    }
    expect(teacher.matches('tan'), isFalse);
  });

  test('withClassIds changes only the classes', () {
    const teacher = Teacher(id: 'u', title: 'Mr.', name: 'Ali Contoh');
    final updated = teacher.withClassIds(['5-bijak']);
    expect(updated.classIds, ['5-bijak']);
    expect(updated.displayName, teacher.displayName);
    expect(updated, isNot(teacher));
  });
}
