import 'package:flutter/material.dart';

import '../core/theme.dart';

/// A section title with a line running to the right, as in the designs,
/// e.g. "Personal Information" or a student list's letter "A". Marked as a
/// heading for screen readers.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Stack(
      alignment: Alignment.centerLeft,
      children: [
        // The line runs the full width behind the title, whose background
        // hides it, so a title that wraps at large text sizes never
        // overflows.
        const Positioned.fill(
          child: Center(child: Divider(height: 1, color: AppColors.navy)),
        ),
        Container(
          color: AppColors.background,
          padding: const EdgeInsets.only(right: 12),
          // Its own node, so nothing next to it is read as part of it.
          child: Semantics(
            container: true,
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: AppColors.navy),
            ),
          ),
        ),
      ],
    ),
  );
}

/// "Label: value", wrapping onto more lines when long.
class InfoLine extends StatelessWidget {
  const InfoLine({
    super.key,
    required this.label,
    required this.value,
    this.valueSemantics,
  });

  final String label;
  final String value;

  /// How screen readers say [value] when it differs from the text, e.g. a
  /// phone number digit by digit.
  final String? valueSemantics;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: AppColors.navy);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value, semanticsLabel: valueSemantics),
          ],
        ),
        style: style,
      ),
    );
  }
}
