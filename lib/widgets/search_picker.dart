import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'attendance_widgets.dart';

/// A form field that shows the chosen value and opens a picker when tapped,
/// e.g. "Teacher: Ms. Tan". Announced as one button with its label
/// and value.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.hint,
    required this.value,
    required this.onTap,
    this.detail,
  });

  final String label;

  /// Shown while nothing is chosen, e.g. "Type in a teacher's name or
  /// choose…".
  final String hint;

  /// The chosen value; null while nothing is chosen.
  final String? value;

  /// A second line under [value], e.g. the teacher's classes.
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final value = this.value;
    final detail = this.detail;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      value: value == null ? 'Not chosen' : [value, ?detail].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            // Only while empty: a hidden hint still takes its height, which
            // left a gap under the value with large text.
            hintText: value == null ? hint : null,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
            constraints: const BoxConstraints(minHeight: 56),
          ),
          child: value == null
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: text.bodyLarge),
                    if (detail != null)
                      Text(
                        detail,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.navyMuted,
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// One choice in a [SearchPickerPage].
class PickerOption<T> {
  const PickerOption({
    required this.value,
    required this.title,
    required this.subtitle,
  });

  final T value;

  /// Shown and searched, e.g. "Ms. Tan".
  final String title;

  /// e.g. "4 Cemerlang, 5 Bijak".
  final String subtitle;
}

/// A full page with a search box above a list of [options]: type to narrow
/// the list, or tap any option. Pops with the chosen value, or null when
/// closed.
///
/// A page rather than a drop-down menu, so the list keeps its room with
/// large text and the keyboard open.
class SearchPickerPage<T> extends StatefulWidget {
  const SearchPickerPage({
    super.key,
    required this.title,
    required this.searchLabel,
    required this.options,
    required this.emptyMessage,
    this.selected,
  });

  /// e.g. "Choose a teacher".
  final String title;

  /// Label of the search box, e.g. "Search teachers".
  final String searchLabel;
  final List<PickerOption<T>> options;

  /// Shown when there are no options at all.
  final String emptyMessage;

  /// The value chosen before, marked in the list.
  final T? selected;

  /// Opens the picker on [navigator] and returns the chosen value.
  static Future<T?> open<T>(
    NavigatorState navigator, {
    required String title,
    required String searchLabel,
    required List<PickerOption<T>> options,
    required String emptyMessage,
    T? selected,
  }) => navigator.push<T>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SearchPickerPage<T>(
        title: title,
        searchLabel: searchLabel,
        options: options,
        emptyMessage: emptyMessage,
        selected: selected,
      ),
    ),
  );

  @override
  State<SearchPickerPage<T>> createState() => _SearchPickerPageState<T>();
}

class _SearchPickerPageState<T> extends State<SearchPickerPage<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final matches = [
      for (final option in widget.options)
        if (option.title.toLowerCase().contains(query)) option,
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.navy),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              8,
              AppSpacing.screen,
              8,
            ),
            child: TextField(
              key: const Key('picker-search'),
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: widget.searchLabel,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: widget.options.isEmpty
                ? _message(widget.emptyMessage)
                : matches.isEmpty
                ? _message('No match for “${_query.trim()}”.')
                : ListView.separated(
                    key: const Key('picker-list'),
                    itemCount: matches.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) {
                      final option = matches[i];
                      final selected = option.value == widget.selected;
                      return ListTile(
                        minTileHeight: 56,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screen,
                        ),
                        selected: selected,
                        selectedColor: AppColors.navy,
                        title: Text(option.title),
                        subtitle: Text(
                          option.subtitle,
                          style: const TextStyle(color: AppColors.navyMuted),
                        ),
                        trailing: selected
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => Navigator.pop(context, option.value),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _message(String message) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
    children: [
      EmptyMessage(icon: Icons.info_outline_rounded, message: message),
    ],
  );
}
