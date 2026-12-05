import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'section_app_bar.dart';

/// A full page, opened on top of the current screen, for a feature that is
/// not built yet. The app bar's back button returns to where it was opened.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title, this.message});

  final String title;

  /// The text in the middle of the page; "`title` is under development."
  /// when null.
  final String? message;

  /// Opens a [PlaceholderPage] titled [title], showing [message] if given.
  static Future<void> open(
    BuildContext context,
    String title, {
    String? message,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlaceholderPage(title: title, message: message),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: SectionAppBar(title: title),
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Text(
            message ?? '$title is under development.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ),
    ),
  );
}
