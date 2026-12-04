import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The blue gradient button of the login and sign-up screens, also used for
/// each signed-in screen's primary action. By default it is full width,
/// pill-shaped and as tall as the fields. While [busy] it shows a spinner
/// and ignores taps; when [onPressed] is null (and not busy) it shows the
/// theme's disabled grey instead of the gradient.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    this.label,
    required this.onPressed,
    this.icon,
    this.child,
    this.busy = false,
    this.busyLabel,
    this.buttonKey,
    this.progressKey,
    this.borderRadius,
    this.minimumSize,
    this.padding,
  }) : assert(label != null || child != null, 'Give a label or a child.');

  /// The button's text; ignored when [child] is given.
  final String? label;
  final VoidCallback? onPressed;

  /// Optional icon before [label].
  final IconData? icon;

  /// Content in place of [label] and [icon], e.g. a label with an arrow.
  final Widget? child;
  final bool busy;

  /// Read by screen readers for the spinner while [busy], e.g. "Saving".
  final String? busyLabel;

  /// Key for the inner [FilledButton] (used by tests).
  final Key? buttonKey;

  /// Key for the spinner shown while [busy].
  final Key? progressKey;

  /// Corner radius; null for fully rounded (pill) ends.
  final double? borderRadius;

  /// Defaults to full width and [AppSizes.controlHeight] tall.
  final Size? minimumSize;

  /// Defaults to the login button's padding.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius;
    final enabled = busy || onPressed != null;
    final scheme = Theme.of(context).colorScheme;

    var style = AppTheme.gradientButton;
    var decoration = AppTheme.gradientButtonDecoration;
    if (radius != null) {
      final corners = BorderRadius.circular(radius);
      style = style.copyWith(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: corners),
        ),
      );
      decoration = decoration.copyWith(borderRadius: corners);
    }
    if (minimumSize != null || padding != null) {
      style = style.copyWith(
        minimumSize: minimumSize == null
            ? null
            : WidgetStatePropertyAll(minimumSize),
        padding: padding == null ? null : WidgetStatePropertyAll(padding),
      );
    }
    if (!enabled) {
      // Disabled, not busy: the theme's standard disabled look.
      style = style.copyWith(
        foregroundColor: WidgetStatePropertyAll(
          scheme.onSurface.withValues(alpha: 0.38),
        ),
      );
      decoration = BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.12),
        borderRadius: decoration.borderRadius,
      );
    }

    final text = Text(label ?? '');
    final icon = this.icon;
    return DecoratedBox(
      decoration: decoration,
      child: FilledButton(
        key: buttonKey,
        style: style,
        onPressed: busy ? null : onPressed,
        child: busy
            ? SizedBox.square(
                key: progressKey,
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.onBlue,
                  semanticsLabel: busyLabel,
                ),
              )
            : child ??
                  (icon == null
                      ? text
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon),
                            const SizedBox(width: 12),
                            Flexible(child: text),
                          ],
                        )),
      ),
    );
  }
}
