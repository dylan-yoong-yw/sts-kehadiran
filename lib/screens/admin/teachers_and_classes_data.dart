import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/teacher.dart';
import '../../services/class_service.dart';
import '../../services/teacher_service.dart';
import '../../widgets/attendance_widgets.dart';
import '../../widgets/search_picker.dart';

/// Teachers and classes followed live, for the admin screens that choose a
/// class (FR-01, FR-02): their loading and error states, how classes and
/// teachers are named, and the class picker.
mixin TeachersAndClassesData<T extends StatefulWidget> on State<T> {
  StreamSubscription<List<Teacher>>? _teachersSub;
  StreamSubscription<List<SchoolClass>>? _classesSub;

  /// The latest lists; null until loaded.
  List<Teacher>? teachers;
  List<SchoolClass>? classes;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    super.dispose();
  }

  void _onError(Object error) {
    debugPrint('Could not load teachers or classes: $error');
    if (mounted) setState(() => _error = error);
  }

  void _listen() {
    _teachersSub?.cancel();
    _classesSub?.cancel();
    teachers = null;
    classes = null;
    _error = null;
    _teachersSub = context.read<TeacherService>().watchTeachers().listen(
      (value) => setState(() => teachers = value),
      onError: _onError,
    );
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (value) => setState(() => classes = value),
      onError: _onError,
    );
  }

  /// The error or loading state while the lists are not ready; null once
  /// they are.
  Widget? loadingOrError() {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          LoadError(
            message: 'Couldn’t load teachers and classes.',
            onRetry: () => setState(_listen),
          ),
        ],
      );
    }
    if (teachers == null || classes == null) {
      return const LoadingIndicator(label: 'Loading teachers and classes');
    }
    return null;
  }

  Teacher? teacherById(String? uid) =>
      teachers?.where((t) => t.id == uid).firstOrNull;

  SchoolClass? classById(String? id) =>
      classes?.where((c) => c.id == id).firstOrNull;

  /// How a class's teacher is named; their uid is never shown.
  String teacherName(String uid) =>
      teacherById(uid)?.displayName ?? 'a teacher who is no longer listed';

  /// The names of the classes [uid] is class teacher of, leaving out
  /// [except].
  List<String> classNamesOf(String uid, {String? except}) => [
    for (final c in classes ?? const <SchoolClass>[])
      if (c.teacherId == uid && c.id != except) c.name,
  ];

  /// e.g. "4 Cemerlang, 5 Bijak", or "No classes".
  String classesOf(Teacher teacher) {
    final names = classNamesOf(teacher.id);
    return names.isEmpty ? 'No classes' : names.join(', ');
  }

  /// e.g. "Class teacher: Mr. Ali", or "No class teacher".
  String classTeacherOf(SchoolClass schoolClass) {
    final uid = schoolClass.teacherId;
    return uid == null
        ? 'No class teacher'
        : 'Class teacher: ${teacherName(uid)}';
  }

  /// Opens the full-page class picker: the classes [where] allows (all by
  /// default), by name as [ClassService.watchClasses] gives them, each with
  /// its class teacher. Returns the chosen class's ID, or null when the
  /// picker is closed. [selected] is marked in the list.
  Future<String?> pickClass({
    String? selected,
    bool Function(SchoolClass schoolClass)? where,
    String emptyMessage = 'No classes yet.',
  }) => SearchPickerPage.open<String>(
    Navigator.of(context),
    title: 'Choose a class',
    searchLabel: 'Search classes',
    emptyMessage: emptyMessage,
    selected: selected,
    options: [
      for (final schoolClass in classes ?? const <SchoolClass>[])
        if (where?.call(schoolClass) ?? true)
          PickerOption(
            value: schoolClass.id,
            title: schoolClass.name,
            subtitle: classTeacherOf(schoolClass),
          ),
    ],
  );
}
