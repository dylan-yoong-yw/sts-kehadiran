import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/widgets/student_list.dart';

Student _s(String id, String name) => Student(id: id, name: name, classId: 'c');

/// e.g. ["A: Aisyah, Amirul", "C: Chong"].
List<String> _shape(List<StudentGroup> groups) => [
  for (final g in groups)
    '${g.letter}: ${[for (final s in g.students) s.name].join(', ')}',
];

void main() {
  group('groupStudentsByInitial', () {
    test('sorts A-Z ignoring case and groups by first letter', () {
      final groups = groupStudentsByInitial([
        _s('1', 'Dewi Anggraini'),
        _s('2', 'chong Jia Hao'),
        _s('3', 'Amirul Hakim'),
        _s('4', 'ahmad Faiz'),
        _s('5', 'Daniel Anak Jugah'),
        _s('6', 'Fong Mei Yee'),
      ]);
      expect(_shape(groups), [
        'A: ahmad Faiz, Amirul Hakim',
        'C: chong Jia Hao',
        'D: Daniel Anak Jugah, Dewi Anggraini',
        'F: Fong Mei Yee',
      ]);
    });

    test('ignores leading spaces', () {
      expect(
        _shape(groupStudentsByInitial([_s('1', '  Zara'), _s('2', 'Ben')])),
        ['B: Ben', 'Z:   Zara'],
      );
    });

    test('puts names that do not start with a letter last, under #', () {
      final groups = groupStudentsByInitial([
        _s('1', "'Aini"),
        _s('2', 'Bella'),
        _s('3', 'Élise'),
        _s('4', 'Aaron'),
      ]);
      expect(groups.map((g) => g.letter), ['A', 'B', '#']);
      expect(groups.last.students.map((s) => s.name), ["'Aini", 'Élise']);
    });

    test('keeps students with the same name, in a fixed order', () {
      final groups = groupStudentsByInitial([_s('b', 'Ali'), _s('a', 'ali')]);
      expect(groups.single.students.map((s) => s.id), ['a', 'b']);
    });

    test('is empty for no students', () {
      expect(groupStudentsByInitial(const []), isEmpty);
    });
  });

  test('initialOf', () {
    expect(initialOf('aisyah'), 'A');
    expect(initialOf(' Ben'), 'B');
    expect(initialOf('7 Lives'), '#');
    expect(initialOf(''), '#');
  });

  test('studentCount', () {
    expect(studentCount(0), '0 students');
    expect(studentCount(1), '1 student');
    expect(studentCount(32), '32 students');
  });
}
