import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The app bar of a page opened from a tab, e.g. "Attendance". Shows a
/// back button when the page can be closed. The title is centred in the
/// Timetable heading's style, so every screen's title matches.
class SectionAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SectionAppBar({super.key, required this.title, this.actions});

  final String title;

  /// Buttons at the right of the bar, e.g. Attendance → Monthly AI summary.
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    backgroundColor: AppColors.background,
    surfaceTintColor: Colors.transparent,
    centerTitle: true,
    title: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(color: AppColors.navy),
    ),
    actions: actions,
    // The thin line under the title, as under "Timetable". A border rather
    // than `bottom`, as some screens place this bar in a Column.
    shape: Border(
      bottom: BorderSide(
        color: DividerTheme.of(context).color ?? AppColors.divider,
      ),
    ),
  );
}
