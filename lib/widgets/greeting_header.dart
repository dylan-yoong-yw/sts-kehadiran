import 'package:flutter/material.dart';

import '../core/date_format.dart';
import '../core/theme.dart';

/// The app title row at the top of each home screen, centred over a thin
/// line like the Timetable heading.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.school, size: 28, color: AppColors.navy),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              'STS Kehadiran',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.navy),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      // The home screens pad their content from the screen edges; the line
      // reaches past that padding to run edge to edge, as under "Timetable".
      const Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(height: 1),
          Positioned(
            left: -AppSpacing.screen,
            right: -AppSpacing.screen,
            top: 0,
            child: Divider(),
          ),
        ],
      ),
    ],
  );
}

/// "Hello, `name`" with today's date and a date chip.
class GreetingHeader extends StatelessWidget {
  const GreetingHeader({super.key, required this.name, required this.now});

  /// How the user is addressed, e.g. "Mr. Adam".
  final String name;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Hello, $name', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                DateFormats.long(now),
                style: text.bodyMedium?.copyWith(color: AppColors.navyMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.dateChip,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(Icons.calendar_month_outlined, color: AppColors.navyMuted),
              Text(
                DateFormats.dayMonth(now),
                style: text.labelMedium?.copyWith(color: AppColors.navyMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
