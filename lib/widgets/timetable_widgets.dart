import 'package:flutter/material.dart';

import '../core/theme.dart';

/// School days, indexed by [DateTime.weekday] - 1.
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

/// Monday to Friday as a row of buttons, e.g. above the navigation bar.
class WeekdaySelector extends StatelessWidget {
  const WeekdaySelector({
    super.key,
    required this.selected,
    this.today,
    required this.onSelected,
  });

  /// The selected [DateTime.weekday].
  final int selected;

  /// Today's [DateTime.weekday], marked with a dot; null for no dot.
  final int? today;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            for (var day = DateTime.monday; day <= DateTime.friday; day++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _DayButton(
                    day: day,
                    selected: day == selected,
                    isToday: day == today,
                    style: text.labelLarge,
                    onTap: () => onSelected(day),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.style,
    required this.onTap,
  });

  final int day;
  final bool selected;
  final bool isToday;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: weekdayNames[day - 1],
    excludeSemantics: true,
    child: Material(
      color: selected ? AppColors.blueTint : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.blue : Colors.transparent,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('timetable-day-$day'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  weekdayShort[day - 1],
                  style: style?.copyWith(
                    color: selected ? AppColors.navy : AppColors.navLabel,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              if (isToday)
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: AppColors.blue,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
