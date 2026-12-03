import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The full-width gradient button of the login and sign-up screens, as tall
/// as the fields. While [busy] it shows a spinner and ignores taps.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.buttonKey,
    this.progressKey,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Optional icon before [label].
  final IconData? icon;
  final bool busy;

  /// Key for the inner [FilledButton] (used by tests).
  final Key? buttonKey;

  /// Key for the spinner shown while [busy].
  final Key? progressKey;

  @override
  Widget build(BuildContext context) {
    final text = Text(label);
    return DecoratedBox(
      decoration: AppTheme.gradientButtonDecoration,
      child: FilledButton(
        key: buttonKey,
        style: AppTheme.gradientButton,
        onPressed: busy ? null : onPressed,
        child: busy
            ? SizedBox.square(
                key: progressKey,
                dimension: 24,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.onBlue,
                ),
              )
            : icon == null
            ? text
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon),
                  const SizedBox(width: 12),
                  Flexible(child: text),
                ],
              ),
      ),
    );
  }
}
