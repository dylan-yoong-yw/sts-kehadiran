import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/attendance_register.dart';
import '../../models/attendance_status.dart';
import '../../models/student.dart';
import '../../services/register_service.dart';
import '../../services/student_service.dart';
import '../../widgets/section_app_bar.dart';

/// Student profile and monthly attendance history (FR-02, FR-04).
class StudentDetailsScreen extends StatefulWidget {
  const StudentDetailsScreen({
    super.key,
    required this.student,
    required this.className,
    this.canEdit = false,
  });

  final Student student;
  final String className;
  final bool canEdit;

  static const notRecorded = 'Not recorded';

  static Future<void> open(
    NavigatorState navigator, {
    required Student student,
    required String className,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) =>
          StudentDetailsScreen(student: student, className: className),
    ),
  );

  static String spokenDigits(String phone) =>
      phone.replaceAll(' ', '').split('').join(' ');

  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

class _StudentDetailsScreenState extends State<StudentDetailsScreen> {
  late Student _student;
  late int _month;
  late int _year;
  late Stream<List<AttendanceRegister>> _registers;

  @override
  void initState() {
    super.initState();
    _student = widget.student;
    final now = DateTime.now();
    _month = now.month;
    _year = now.year;
    _watch();
  }

  void _watch() {
    try {
      _registers = context.read<RegisterService>().watchRegisters(
        widget.student.classId,
        DateTime(_year, _month),
      );
    } on ProviderNotFoundException {
      _registers = Stream.value(const []);
    }
  }

  void _selectMonth(int? value) {
    if (value == null) return;
    setState(() {
      _month = value;
      _watch();
    });
  }

  void _selectYear(int? value) {
    if (value == null) return;
    setState(() {
      _year = value;
      _watch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final student = _student;
    final phone = student.guardianPhone.trim();
    final months = const [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final now = DateTime.now();
    final years = [for (var y = now.year; y >= now.year - 5; y--) y];
    return Scaffold(
      appBar: const SectionAppBar(title: 'Student details'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            key: const Key('student-details-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Icon(
                      Icons.person_outline,
                      size: 54,
                      color: AppColors.navyMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          container: true,
                          header: true,
                          child: Text(
                            student.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.className,
                          semanticsLabel: 'Class ${widget.className}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const _RuleHeading(
                'Additional Information',
                semanticHeader: true,
              ),
              const SizedBox(height: 4),
              const SizedBox(height: 6),
              const _RuleHeading('Emergency contact', semanticHeader: true),
              const SizedBox(height: 4),
              _InfoText(
                label: 'Guardian',
                value: student.guardianName.trim().isEmpty
                    ? StudentDetailsScreen.notRecorded
                    : student.guardianName.trim(),
              ),
              const SizedBox(height: 4),
              _InfoText(
                label: 'Phone',
                value: phone.isEmpty ? StudentDetailsScreen.notRecorded : phone,
                onValueTap: phone.isEmpty
                    ? null
                    : () => _copyPhone(context, phone),
                semanticsValue: phone.isEmpty
                    ? null
                    : StudentDetailsScreen.spokenDigits(phone),
              ),
              if (widget.canEdit) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const Key('edit-student-information'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.present,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(3),
                          side: BorderSide(color: AppColors.present),
                        ),
                      ),
                      onPressed: _editStudent,
                      child: const Text('Edit'),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const _RuleHeading('Attendance Record'),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final monthPicker = _picker<int>(
                    value: _month,
                    options: [for (var m = 1; m <= 12; m++) m],
                    label: (m) => months[m - 1],
                    onChanged: _selectMonth,
                  );
                  final yearPicker = _picker<int>(
                    value: _year,
                    options: years,
                    label: (y) => '$y',
                    onChanged: _selectYear,
                  );
                  if (constraints.maxWidth < 400) {
                    return Column(
                      children: [
                        monthPicker,
                        const SizedBox(height: 8),
                        yearPicker,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: monthPicker),
                      const SizedBox(width: 8),
                      SizedBox(width: 112, child: yearPicker),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              StreamBuilder<List<AttendanceRegister>>(
                stream: _registers,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Attendance history is unavailable.'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final rows = [
                    for (final register in snapshot.data!)
                      if (register.entries.containsKey(student.id)) register,
                  ]..sort((a, b) => b.date.compareTo(a.date));
                  final present = rows
                      .where(
                        (r) => r.entries[student.id] != AttendanceStatus.absent,
                      )
                      .length;
                  final absent = rows
                      .where(
                        (r) => r.entries[student.id] == AttendanceStatus.absent,
                      )
                      .length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final presentCard = _CountCard(
                            label: 'Days Present',
                            count: present,
                            color: AppColors.present,
                          );
                          final absentCard = _CountCard(
                            label: 'Days Absent',
                            count: absent,
                            color: AppColors.absent,
                          );
                          if (constraints.maxWidth < 400) {
                            return Column(
                              children: [
                                presentCard,
                                const SizedBox(height: 8),
                                absentCard,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: presentCard),
                              const SizedBox(width: 12),
                              Expanded(child: absentCard),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Recent Attendance Log',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text('No attendance records for this month.'),
                        ),
                      for (final register in rows.take(10))
                        _AttendanceRow(student: student, register: register),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editStudent() async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: _student.name);
    final guardian = TextEditingController(text: _student.guardianName);
    final phone = TextEditingController(text: _student.guardianPhone);
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit student'),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Student name',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the student name.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: guardian,
                    decoration: const InputDecoration(
                      labelText: 'Parent / guardian',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a parent or guardian.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Emergency phone',
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a phone number.'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                try {
                  await context.read<StudentService>().updateStudent(
                    _student.id,
                    name: name.text,
                    guardianName: guardian.text,
                    guardianPhone: phone.text,
                  );
                  if (!dialogContext.mounted) return;
                  setState(() {
                    _student = Student(
                      id: _student.id,
                      classId: _student.classId,
                      name: name.text.trim(),
                      guardianName: guardian.text.trim(),
                      guardianPhone: phone.text.trim(),
                      status: _student.status,
                    );
                  });
                  final messenger = ScaffoldMessenger.of(dialogContext);
                  Navigator.pop(dialogContext);
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Student information saved.')),
                  );
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text('Could not save student: $error')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      name.dispose();
      guardian.dispose();
      phone.dispose();
    }
  }

  Future<void> _copyPhone(BuildContext context, String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Emergency phone copied.')));
  }

  Widget _picker<T>({
    required T value,
    required List<T> options,
    required String Function(T) label,
    required ValueChanged<T?> onChanged,
  }) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      border: OutlineInputBorder(),
    ),
    items: [
      for (final option in options)
        DropdownMenuItem(
          value: option,
          child: Text(label(option), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );
}

class _RuleHeading extends StatelessWidget {
  const _RuleHeading(this.title, {this.semanticHeader = false});
  final String title;
  final bool semanticHeader;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Semantics(
          header: semanticHeader,
          child: Text(title, style: Theme.of(context).textTheme.labelLarge),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: Divider(color: AppColors.divider, height: 1)),
    ],
  );
}

class _InfoText extends StatefulWidget {
  const _InfoText({
    required this.label,
    required this.value,
    this.semanticsValue,
    this.onValueTap,
  });
  final String label;
  final String value;
  final String? semanticsValue;
  final VoidCallback? onValueTap;

  @override
  State<_InfoText> createState() => _InfoTextState();
}

class _InfoTextState extends State<_InfoText> {
  TapGestureRecognizer? _tapRecognizer;

  @override
  void initState() {
    super.initState();
    _syncRecognizer();
  }

  @override
  void didUpdateWidget(covariant _InfoText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRecognizer();
  }

  void _syncRecognizer() {
    if (widget.onValueTap == null) {
      _tapRecognizer?.dispose();
      _tapRecognizer = null;
    } else {
      _tapRecognizer ??= TapGestureRecognizer();
      _tapRecognizer!.onTap = widget.onValueTap;
    }
  }

  @override
  void dispose() {
    _tapRecognizer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = Text.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyMedium,
        children: [
          TextSpan(
            text: '${widget.label}: ',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          TextSpan(
            text: widget.value,
            recognizer: _tapRecognizer,
            style: widget.onValueTap == null
                ? null
                : TextStyle(
                    color: AppColors.blue,
                    decoration: TextDecoration.underline,
                  ),
          ),
        ],
      ),
    );
    return widget.semanticsValue == null
        ? shown
        : Semantics(
            label: '${widget.label}: ${widget.semanticsValue}',
            onTap: widget.onValueTap,
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Align(alignment: Alignment.centerLeft, child: shown),
              ),
            ),
          );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.label,
    required this.count,
    required this.color,
  });
  final String label;
  final int count;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.divider),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Column(
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
        Text('$count', style: Theme.of(context).textTheme.titleMedium),
      ],
    ),
  );
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({required this.student, required this.register});
  final Student student;
  final AttendanceRegister register;
  @override
  Widget build(BuildContext context) {
    final status = register.entries[student.id]!;
    final color = status == AttendanceStatus.absent
        ? AppColors.absent
        : status == AttendanceStatus.late
        ? AppColors.late
        : AppColors.present;
    const monthNames = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final dateLabel =
        '${register.date.day} ${monthNames[register.date.month - 1]} ${register.date.year}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(dateLabel, style: Theme.of(context).textTheme.bodySmall),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                status == AttendanceStatus.absent
                    ? Icons.cancel
                    : status == AttendanceStatus.late
                    ? Icons.schedule
                    : Icons.check_circle,
                color: color,
                size: 18,
              ),
              const SizedBox(width: 4),
              Text(
                status.label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
