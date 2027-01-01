import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../services/class_service.dart';
import '../../services/monthly_report.dart';
import '../../services/register_service.dart';
import '../../services/report_saver.dart';
import '../../services/xlsx_writer.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/section_app_bar.dart';

/// Saves a generated file: [saveReportFile] in the app; a fake in tests.
typedef ReportSaver = Future<void> Function(
  Uint8List bytes,
  String fileName,
  String mimeType,
);

/// Classes → Generate Monthly Report (admin, FR-05): an Excel file of the
/// chosen month with a tab for each class, listing each
/// student's mark on each school day and their attendance %. Downloaded in
/// the browser; on a phone, the share sheet saves or sends it.
///
/// Plain statistics only: the AI summary is for class teachers (FR-AI-01).
class MonthlyReportScreen extends StatefulWidget {
  const MonthlyReportScreen({
    super.key,
    this.now = DateTime.now,
    this.save = saveReportFile,
  });

  static const title = 'Monthly Report';

  /// The current time, for the default month and the report's date.
  final DateTime Function() now;

  final ReportSaver save;

  /// Opens the page on [navigator], with a back button.
  static Future<void> open(NavigatorState navigator) => navigator.push(
    MaterialPageRoute<void>(builder: (_) => const MonthlyReportScreen()),
  );

  @override
  State<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends State<MonthlyReportScreen> {
  late DateTime _month;
  bool _busy = false;
  String? _done;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = widget.now();
    _month = DateTime(now.year, now.month);
  }

  bool get _canGoForward {
    final now = widget.now();
    return _month.isBefore(DateTime(now.year, now.month));
  }

  void _moveMonth(int by) => setState(() {
    _month = DateTime(_month.year, _month.month + by);
    _done = null;
    _error = null;
  });

  Future<void> _generate() async {
    final service = MonthlyReportService(
      classes: context.read<ClassService>(),
      registers: context.read<RegisterService>(),
    );
    final month = _month;
    setState(() {
      _busy = true;
      _done = null;
      _error = null;
    });
    try {
      final reports = await service
          .load(month)
          .timeout(const Duration(seconds: 30));
      final bytes = MonthlyReportWorkbook.build(
        reports,
        month: month,
        generatedAt: widget.now(),
      );
      final fileName = MonthlyReportWorkbook.fileName(month);
      await widget.save(bytes, fileName, xlsxMimeType);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = kIsWeb
            ? 'Downloaded $fileName.'
            : 'Created $fileName. Choose where to save or send it.';
      });
    } catch (error) {
      debugPrint('Could not create the monthly report: $error');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            'Couldn’t create the report. Check your connection and try '
            'again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const SectionAppBar(title: MonthlyReportScreen.title),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.section + 8,
              AppSpacing.screen,
              AppSpacing.section,
            ),
            children: [
              Text(
                'Creates an Excel file with a tab for each class: each '
                'student’s attendance on each school day of the month, and '
                'their attendance %.',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.section),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    color: AppColors.navy,
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: _busy ? null : () => _moveMonth(-1),
                  ),
                  Expanded(
                    child: Text(
                      MonthlyReportWorkbook.monthLabel(_month),
                      key: const Key('report-month'),
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    color: AppColors.navy,
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: _busy || !_canGoForward
                        ? null
                        : () => _moveMonth(1),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.section),
              GradientButton(
                buttonKey: const Key('generate-report'),
                label: 'Generate Excel Report',
                icon: Icons.table_view_rounded,
                busy: _busy,
                busyLabel: 'Creating report',
                onPressed: _generate,
              ),
              if (_done case final done?) ...[
                const SizedBox(height: AppSpacing.section),
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.green),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        done,
                        key: const Key('report-done'),
                        style: textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ],
              if (_error case final error?) ...[
                const SizedBox(height: AppSpacing.section),
                FormErrorBanner(message: error),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
