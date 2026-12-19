import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'gradient_button.dart';

/// A large tile for a menu grid: the [label] in bold at the top-left and a
/// large [icon] at the bottom, on the app's primary gradient, with a thin
/// yellow stripe along the bottom edge. The whole tile is one button whose
/// screen-reader label is [label]; the icon and stripe are decoration.
///
/// It fills the width it is given and is at least [minHeight] tall, growing
/// when the label needs more lines (it is never cut off).
class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.minHeight = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final double minHeight;

  /// Corner radius, the same as the HubButton's.
  static const radius = 16.0;

  /// Size of the icon, in dp.
  static const iconSize = 60.0;

  static const _padding = 16.0;
  static const _iconGap = 12.0;

  static TextStyle? _titleStyle(BuildContext context) =>
      Theme.of(context).textTheme.titleMedium
          ?.copyWith(color: AppColors.onBlue);

  /// The height a tile [width] wide needs to show [label] in full, at the
  /// current text scale: for giving every tile in a grid the same height.
  static double heightFor(BuildContext context, String label, double width) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _titleStyle(context)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, width - 2 * _padding));
    final textHeight = painter.height;
    painter.dispose();
    return 2 * _padding + textHeight + _iconGap + iconSize;
  }

  @override
  Widget build(BuildContext context) {
    final title = _titleStyle(context);
    return CustomPaint(
      foregroundPainter: _BottomStripePainter(AppColors.yellow),
      child: GradientButton(
        minimumSize: Size.fromHeight(minHeight),
        padding: const EdgeInsets.all(_padding),
        borderRadius: radius,
        onPressed: onPressed,
        child: SizedBox(
          width: double.infinity,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, minHeight - 2 * _padding),
            ),
            // As tall as minHeight or the content, whichever is more; the
            // title at the top and the icon at the bottom.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: title),
                const SizedBox(height: _iconGap),
                ExcludeSemantics(child: Icon(icon, size: iconSize)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 4 dp band in [color] along the bottom of the tile, inside its rounded
/// corners.
class _BottomStripePainter extends CustomPainter {
  const _BottomStripePainter(this.color);

  final Color color;

  static const height = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(FeatureTile.radius),
        ),
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height - height, size.width, height),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BottomStripePainter oldDelegate) =>
      oldDelegate.color != color;
}
