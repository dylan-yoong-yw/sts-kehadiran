import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/student.dart';
import 'info_section.dart';

/// The students whose names start with [letter], e.g. "A".
typedef StudentGroup = ({String letter, List<Student> students});

final _letter = RegExp(r'^[A-Z]$');

/// The letter [name] is listed under: its first letter in upper case, or
/// "#" when it does not start with a letter A-Z.
String initialOf(String name) {
  final trimmed = name.trimLeft();
  if (trimmed.isEmpty) return '#';
  final first = trimmed[0].toUpperCase();
  return _letter.hasMatch(first) ? first : '#';
}

/// [students] sorted A-Z by name, ignoring case, and grouped under the
/// first letter of their names, as in the designs' student lists. Names
/// that do not start with a letter come last, under "#".
List<StudentGroup> groupStudentsByInitial(Iterable<Student> students) {
  String key(Student s) => s.name.trim().toLowerCase();
  final sorted = students.toList()
    ..sort((a, b) {
      final byName = key(a).compareTo(key(b));
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });
  final groups = <String, List<Student>>{};
  for (final student in sorted) {
    groups.putIfAbsent(initialOf(student.name), () => []).add(student);
  }
  final letters = groups.keys.toList()
    ..sort(
      (a, b) => a == '#'
          ? 1
          : b == '#'
          ? -1
          : a.compareTo(b),
    );
  return [
    for (final letter in letters) (letter: letter, students: groups[letter]!),
  ];
}

/// e.g. "32 students", or "1 student".
String studentCount(int count) => count == 1 ? '1 student' : '$count students';

/// A student's row: the name and a chevron, at least 48 dp tall. Read by
/// screen readers as one button, e.g. "Aisyah binti Kamal, open details".
class StudentRow extends StatelessWidget {
  const StudentRow({super.key, required this.student, required this.onTap});

  final Student student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${student.name}, open details',
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  student.name,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.navyMuted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A letter above the students whose names start with it, with a line to
/// the right, as in the designs. A heading for screen readers.
class LetterHeading extends StatelessWidget {
  const LetterHeading(this.letter, {super.key});

  final String letter;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: SectionHeading(letter),
  );
}
