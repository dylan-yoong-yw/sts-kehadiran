import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/year_end_promotion_service.dart';
import '../../widgets/confirmation_dialog.dart';
import 'year_end_promotion_flow.dart';
import '../../../core/theme.dart';
import '../../../core/transfer_hours.dart';
import '../../../models/school_class.dart';
import '../../../models/student.dart';
import '../../../services/class_service.dart';
import '../../../services/record_write_service.dart';
import '../../../widgets/attendance_widgets.dart';
import '../../../widgets/form_error_banner.dart';
import '../../../widgets/gradient_button.dart';
import '../../../widgets/search_picker.dart';
import '../../../widgets/section_app_bar.dart';

/// Transfers a student from one class to another (FR-09), following the
/// Teacher Assignment form pattern. Only outside school hours
/// ([isTransferAllowedAt]); marks already taken stay in the old class's
/// registers.
class TransferStudentScreen extends StatefulWidget {
  const TransferStudentScreen({
    super.key,
    this.initialClassId,
    this.initialStudentId,
    this.now = DateTime.now,
  });

  final String? initialClassId;
  final String? initialStudentId;

  /// Clock for the school hours check; overridable in tests.
  final DateTime Function() now;

  /// Opens the screen on [navigator].
  static Future<void> open(
    NavigatorState navigator, {
    String? initialClassId,
    String? initialStudentId,
  }) => navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => TransferStudentScreen(
        initialClassId: initialClassId,
        initialStudentId: initialStudentId,
      ),
    ),
  );

  @override
  State<TransferStudentScreen> createState() => _TransferStudentScreenState();
}

class _TransferStudentScreenState extends State<TransferStudentScreen> {
  StreamSubscription<List<SchoolClass>>? _classesSub;
  StreamSubscription<List<Student>>? _studentsSub;

  List<SchoolClass>? _classes;
  Object? _classesError;

  String? _fromClassId;
  String? _studentId;
  String? _toClassId;

  List<Student>? _students;
  Object? _studentsError;

  /// Whether transfers are allowed now; kept up to date by [_clock], so the
  /// button turns on (or off) while the screen is open.
  late bool _allowedNow;
  Timer? _clock;

  bool _saving = false;
  String? _error;

  bool _yearEndBusy = false;
  String? _latestCompletedBatchId;
  int? _latestCompletedBatchYear;
  int? _latestCompletedBatchCount;

  /// In Jan–Feb, closing year is the previous calendar year (e.g. Jan 2027 -> 2026).
  int get _closingYear {
    final now = widget.now();
    return now.month <= 2 ? now.year - 1 : now.year;
  }

  @override
  void initState() {
    super.initState();
    _fromClassId = widget.initialClassId;
    _studentId = widget.initialStudentId;
    _allowedNow = isTransferAllowedAt(widget.now());
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      final allowed = isTransferAllowedAt(widget.now());
      if (allowed != _allowedNow) setState(() => _allowedNow = allowed);
    });
    _watchClasses();
    if (_fromClassId != null) _watchStudents(_fromClassId!);
    _loadLatestPromotionBatch();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _classesSub?.cancel();
    _studentsSub?.cancel();
    super.dispose();
  }

  void _watchClasses() {
    _classesSub?.cancel();
    _classesError = null;
    _classesSub = context.read<ClassService>().watchClasses().listen(
      (list) {
        if (mounted) setState(() => _classes = list);
      },
      onError: (Object error) {
        debugPrint('Could not load classes: $error');
        if (mounted) setState(() => _classesError = error);
      },
    );
  }

  void _watchStudents(String classId) {
    _studentsSub?.cancel();
    _students = null;
    _studentsError = null;
    _studentsSub = context
        .read<ClassService>()
        .watchStudents(classId)
        .listen(
          (list) {
            if (mounted) setState(() => _students = list);
          },
          onError: (Object error) {
            debugPrint('Could not load students: $error');
            if (mounted) setState(() => _studentsError = error);
          },
        );
  }

  int _timestampMillis(Object? value) =>
      value is Timestamp ? value.millisecondsSinceEpoch : 0;

  Future<void> _loadLatestPromotionBatch() async {
    try {
      if (FirebaseAuth.instance.currentUser == null) return;

      // Single-field filter avoids needing a composite Firestore index.
      final snap = await FirebaseFirestore.instance
          .collection('promotion_batches')
          .where('status', isEqualTo: 'completed')
          .get();

      if (!mounted) return;
      if (snap.docs.isEmpty) {
        setState(() {
          _latestCompletedBatchId = null;
          _latestCompletedBatchYear = null;
          _latestCompletedBatchCount = null;
        });
        return;
      }

      var latest = snap.docs.first;
      var latestMillis = _timestampMillis(latest.data()['completedAt']);
      for (final doc in snap.docs.skip(1)) {
        final millis = _timestampMillis(doc.data()['completedAt']);
        if (millis >= latestMillis) {
          latest = doc;
          latestMillis = millis;
        }
      }

      final data = latest.data();
      setState(() {
        _latestCompletedBatchId = latest.id;
        _latestCompletedBatchYear = data['academicYear'] as int?;
        _latestCompletedBatchCount = data['totalStudents'] as int?;
      });
    } on Object catch (error) {
      // Prevents widget tests without Firebase initialized from crashing.
      debugPrint('Could not load promotion batches: $error');
    }
  }

  Future<void> _runYearEndPromotion() async {
    setState(() => _yearEndBusy = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in as an admin first.')),
        );
        return;
      }

      final service = YearEndPromotionService(FirebaseFirestore.instance, uid);
      await runYearEndPromotionFlow(
        context: context,
        service: service,
        isAdmin: true,
        closingYear: _closingYear,
      );
      if (mounted) await _loadLatestPromotionBatch();
    } catch (error) {
      debugPrint('Year-end transfer failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Year-end transfer failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _yearEndBusy = false);
    }
  }

  Future<void> _undoYearEndPromotion() async {
    final batchId = _latestCompletedBatchId;
    final batchYear = _latestCompletedBatchYear;
    if (batchId == null) return;

    final yearLabel = batchYear != null ? 'Year $batchYear' : 'the last';

    final step1 = await showConfirmationDialog(
      context: context,
      title: 'Step 1 of 2: Undo $yearLabel Transfer?',
      message:
          'This will restore all moved students back to their previous classes '
          'and unarchive the Form 5 past students from $yearLabel.\n\n'
          'Proceed to the final Undo confirmation?',
      yesLabel: 'Yes, Continue',
      noLabel: 'No, Keep Transfer',
    );
    if (!step1 || !mounted) return;

    final step2 = await showConfirmationDialog(
      context: context,
      title: 'Step 2 of 2: Confirm Undo',
      message:
          'Undo the entire $yearLabel transfer now? This only works if no new '
          'Form 1 students have been enrolled yet.',
      yesLabel: 'Yes, Undo',
      noLabel: 'No, Cancel',
    );
    if (!step2 || !mounted) return;

    setState(() => _yearEndBusy = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in as an admin first.')),
        );
        return;
      }

      final service = YearEndPromotionService(FirebaseFirestore.instance, uid);
      await service.undoPromotion(batchId);
      if (!mounted) return;
      await _loadLatestPromotionBatch();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$yearLabel transfer undone. All students have been restored.',
          ),
        ),
      );
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      debugPrint('Could not undo year-end transfer: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not undo transfer: $error')),
      );
    } finally {
      if (mounted) setState(() => _yearEndBusy = false);
    }
  }

  SchoolClass? _classById(String? id) {
    final classes = _classes;
    if (id == null || classes == null) return null;
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  Student? get _student {
    final students = _students;
    if (_studentId == null || students == null) return null;
    for (final s in students) {
      if (s.id == _studentId && s.status == StudentStatus.active) return s;
    }
    return null;
  }

  String? get _validationNote {
    final from = _classById(_fromClassId);
    final to = _classById(_toClassId);
    if (from != null && to != null && from.id == to.id) {
      return '${to.name} is already the student’s current class.';
    }
    return null;
  }

  bool get _canTransfer =>
      !_saving &&
      !_yearEndBusy &&
      _allowedNow &&
      _classById(_fromClassId) != null &&
      _student != null &&
      _classById(_toClassId) != null &&
      _fromClassId != _toClassId;

  Future<void> _pickFromClass() async {
    final list = _classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose current class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _fromClassId,
      options: [
        for (final c in list)
          PickerOption(
            value: c.id,
            title: c.name,
            subtitle: c.isAssigned ? 'Assigned' : 'No class teacher',
          ),
      ],
    );
    if (id == null || id == _fromClassId || !mounted) return;
    setState(() {
      _fromClassId = id;
      _studentId = null;
      _error = null;
      _watchStudents(id);
    });
  }

  Future<void> _pickStudent() async {
    final active = [
      for (final s in _students ?? const <Student>[])
        if (s.status == StudentStatus.active) s,
    ];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose a student',
      searchLabel: 'Search students',
      emptyMessage: 'No active students in this class.',
      selected: _studentId,
      options: [
        for (final s in active)
          PickerOption(
            value: s.id,
            title: s.name,
            subtitle: s.guardianName.isEmpty
                ? 'Active student'
                : 'Guardian: ${s.guardianName}',
          ),
      ],
    );
    if (id != null && mounted) {
      setState(() {
        _studentId = id;
        _error = null;
      });
    }
  }

  Future<void> _pickToClass() async {
    final list = _classes ?? const <SchoolClass>[];
    final id = await SearchPickerPage.open<String>(
      Navigator.of(context),
      title: 'Choose destination class',
      searchLabel: 'Search classes',
      emptyMessage: 'No classes yet.',
      selected: _toClassId,
      options: [
        for (final c in list)
          PickerOption(
            value: c.id,
            title: c.name,
            subtitle: c.id == _fromClassId
                ? 'Current class'
                : 'Transfer target',
          ),
      ],
    );
    if (id != null && mounted) {
      setState(() {
        _toClassId = id;
        _error = null;
      });
    }
  }

  /// Extracts the year number from a class name (e.g. "4 Cerdik" -> 4).
  int? _yearOf(SchoolClass schoolClass) {
    final match = RegExp(r'\d+').firstMatch(schoolClass.name);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  Future<void> _transfer() async {
    final fromClass = _classById(_fromClassId);
    final toClass = _classById(_toClassId);
    final student = _student;
    if (fromClass == null || toClass == null || student == null) return;

    final fromYear = _yearOf(fromClass);
    final toYear = _yearOf(toClass);
    final isDifferentYear =
        fromYear != null && toYear != null && fromYear != toYear;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Transfer student to this class?'),
        content: Text(
          'Transfer ${student.name} from ${fromClass.name} to ${toClass.name}?',
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.onBlue,
            ),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.blue),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Transfer'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

    if (isDifferentYear) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('It’s a different year, confirm transfer?'),
          content: Text(
            '${student.name} is moving from Year $fromYear (${fromClass.name}) to Year $toYear (${toClass.name}).',
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.onBlue,
              ),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.blue),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await RecordWriteService.transferStudent(
        classService: context.read<ClassService>(),
        student: student,
        toClass: toClass,
        now: widget.now(),
      );

      if (!mounted) return;
      setState(() {
        _saving = false;
        _studentId = null;
        _toClassId = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${student.name} transferred to ${toClass.name}.'),
        ),
      );
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (error) {
      debugPrint('Could not transfer student: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t transfer student. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const SectionAppBar(title: 'Transfer Student'),
    body: _classesError != null
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: LoadError(
              message: 'Couldn’t load classes.',
              onRetry: () => setState(_watchClasses),
            ),
          )
        : _classes == null
        ? const LoadingIndicator(label: 'Loading classes')
        : _form(),
  );

  Widget _yearEndSection(TextTheme text) {
    final closingYear = _closingYear;
    final nextYear = closingYear + 1;
    final batchId = _latestCompletedBatchId;
    final batchYear = _latestCompletedBatchYear;
    final batchCount = _latestCompletedBatchCount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Year-End Transfer (All Students)',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Promotes all active Form 1–4 students up one year (e.g. 2A → 3A), '
            'archives Form 5 as Past Students (Year $closingYear), and leaves '
            'Form 1 classes empty for $nextYear.',
            style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('year-end-transfer-button'),
            style: FilledButton.styleFrom(
              backgroundColor: kYesBlue,
              foregroundColor: Colors.white,
            ),
            onPressed: _saving || _yearEndBusy ? null : _runYearEndPromotion,
            icon: _yearEndBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.upgrade_rounded),
            label: Text(
              _yearEndBusy
                  ? 'Processing…'
                  : 'Transfer All Students ($closingYear → $nextYear)',
            ),
          ),
          if (batchId != null) ...[
            const SizedBox(height: 12),
            Text(
              'Last completed transfer: Year ${batchYear ?? closingYear}'
              '${batchCount != null ? ' ($batchCount students)' : ''}',
              style: text.bodySmall?.copyWith(color: AppColors.navyMuted),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('year-end-undo-button'),
              style: OutlinedButton.styleFrom(
                foregroundColor: kNoRed,
                side: const BorderSide(color: kNoRed),
              ),
              onPressed: _saving || _yearEndBusy ? null : _undoYearEndPromotion,
              icon: const Icon(Icons.undo_rounded),
              label: Text('Undo Year ${batchYear ?? closingYear} Transfer'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _form() {
    final text = Theme.of(context).textTheme;
    final fromClass = _classById(_fromClassId);
    final student = _student;
    final toClass = _classById(_toClassId);
    final note = _validationNote;
    const gap = SizedBox(height: AppSpacing.section);

    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('transfer-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              24,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              PickerField(
                key: const Key('transfer-from-class'),
                label: 'From Class',
                hint: 'Type in a class name or choose…',
                value: fromClass?.name,
                onTap: _saving ? null : _pickFromClass,
              ),
              gap,
              if (_studentsError != null)
                LoadError(
                  message: 'Couldn’t load students.',
                  onRetry: () {
                    if (_fromClassId != null) {
                      setState(() => _watchStudents(_fromClassId!));
                    }
                  },
                )
              else
                PickerField(
                  key: const Key('transfer-student'),
                  label: 'Student',
                  hint: fromClass == null
                      ? 'Choose a current class first…'
                      : _students == null
                      ? 'Loading students…'
                      : 'Type in a student’s name or choose…',
                  value: student?.name,
                  detail: student != null && student.guardianName.isNotEmpty
                      ? 'Guardian: ${student.guardianName}'
                      : null,
                  onTap: _saving || fromClass == null || _students == null
                      ? null
                      : _pickStudent,
                ),
              gap,
              PickerField(
                key: const Key('transfer-to-class'),
                label: 'To Class',
                hint: 'Type in a class name or choose…',
                value: toClass?.name,
                onTap: _saving ? null : _pickToClass,
              ),
              if (note != null) ...[
                gap,
                EmptyMessage(
                  key: const Key('transfer-note'),
                  icon: Icons.info_outline_rounded,
                  message: note,
                ),
              ],
              if (_error != null) ...[gap, FormErrorBanner(message: _error!)],
              gap,
              const Divider(),
              gap,
              _yearEndSection(text),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            12,
            AppSpacing.screen,
            16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _allowedNow
                        ? Icons.history_edu_rounded
                        : Icons.schedule_rounded,
                    size: 20,
                    color: AppColors.navyMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _allowedNow
                          ? 'Attendance already taken, including today’s, stays in the original class’s registers.'
                          : transferHoursMessage,
                      key: const Key('transfer-footer-note'),
                      style: text.bodySmall?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GradientButton(
                buttonKey: const Key('transfer-submit'),
                label: 'Transfer',
                busy: _saving,
                busyLabel: 'Transferring student',
                onPressed: _canTransfer ? _transfer : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
