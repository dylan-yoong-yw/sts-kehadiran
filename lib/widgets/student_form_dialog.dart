import 'package:flutter/material.dart';

import '../models/student.dart';

/// A student's details as typed in [StudentFormDialog], not yet tidied:
/// the service trims them and stores the phone as `+60…`.
typedef StudentFormValues = ({
  String name,
  String guardianName,
  String guardianPhone,
});

/// Adds or edits a student (FR-02): name, parent or guardian, and
/// emergency phone. Shared by the teacher's Student Management and the
/// admin's class screen; each passes [onSave], which writes through its
/// own service.
///
/// The fields only have to be filled in; [onSave] checks them properly
/// (e.g. that the phone is Malaysian). If it throws, the dialog stays open
/// and says why in a snackbar.
class StudentFormDialog extends StatefulWidget {
  const StudentFormDialog({super.key, this.student, required this.onSave});

  /// The student to edit; null to add one.
  final Student? student;

  final Future<void> Function(StudentFormValues values) onSave;

  /// Shows the dialog over [context]; true once [onSave] has succeeded,
  /// false when cancelled.
  static Future<bool> show(
    BuildContext context, {
    Student? student,
    required Future<void> Function(StudentFormValues values) onSave,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => StudentFormDialog(student: student, onSave: onSave),
      ) ==
      true;

  @override
  State<StudentFormDialog> createState() => _StudentFormDialogState();
}

class _StudentFormDialogState extends State<StudentFormDialog> {
  final _form = GlobalKey<FormState>();
  late var _name = widget.student?.name ?? '';
  late var _guardian = widget.student?.guardianName ?? '';
  late var _phone = widget.student?.guardianPhone ?? '';

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await widget.onSave((
        name: _name,
        guardianName: _guardian,
        guardianPhone: _phone,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save student: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.student == null ? 'Add student' : 'Edit student'),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        // Room for the first field's label, which sits on its outline.
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('student-form-name'),
              initialValue: _name,
              onChanged: (value) => _name = value,
              decoration: const InputDecoration(labelText: 'Student name'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter the student name.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('student-form-guardian'),
              initialValue: _guardian,
              onChanged: (value) => _guardian = value,
              decoration: const InputDecoration(labelText: 'Parent / guardian'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter a parent or guardian.'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('student-form-phone'),
              initialValue: _phone,
              onChanged: (value) => _phone = value,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Emergency phone',
                hintText: '012-345 6789',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter a phone number.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('student-form-save'),
        onPressed: _save,
        child: const Text('Save'),
      ),
    ],
  );
}
