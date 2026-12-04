import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/attendance_status.dart';

/// How each mark is drawn: an icon and a colour, always next to its label
/// so the mark never depends on colour alone.
extension AttendanceStatusStyle on AttendanceStatus {
  IconData get icon => switch (this) {
    AttendanceStatus.present => Icons.check_circle_rounded,
    AttendanceStatus.absent => Icons.cancel_rounded,
    AttendanceStatus.late => Icons.schedule_rounded,
  };

  Color get color => switch (this) {
    AttendanceStatus.present => AppColors.present,
    AttendanceStatus.absent => AppColors.absent,
    AttendanceStatus.late => AppColors.late,
  };
}

/// A mark as an icon and its word, e.g. "✕ Absent".
class AttendanceStatusLabel extends StatelessWidget {
  const AttendanceStatusLabel({super.key, required this.status});

  final AttendanceStatus status;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(status.icon, size: 20, color: status.color),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          status.label,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: status.color),
        ),
      ),
    ],
  );
}

/// A centred spinner with a spoken label.
class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key, required this.label});

  /// Read by screen readers, e.g. "Loading submissions".
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Center(child: CircularProgressIndicator(semanticsLabel: label)),
  );
}

/// A message that something could not be loaded, with a "Try again"
/// button.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 32,
          color: AppColors.error,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try again'),
        ),
      ],
    ),
  );
}

/// A short message in place of an empty list, e.g. "No absent students."
class EmptyMessage extends StatelessWidget {
  const EmptyMessage({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Icon(icon, color: AppColors.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Text(message, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}
