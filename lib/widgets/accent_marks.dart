import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Three short yellow strokes fanning out from the bottom-left corner, the
/// accent beside a screen title. Decoration only: hidden from screen
/// readers.
class AccentMarks extends StatelessWidget {
  const AccentMarks({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: const _AccentMarksPainter(),
    ),
  );
}

class _AccentMarksPainter extends CustomPainter {
  const _AccentMarksPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final paint = Paint()
      ..color = AppColors.yellow
      ..strokeWidth = s * 0.14
      ..strokeCap = StrokeCap.round;
    final origin = Offset(0, s);
    // Near vertical, diagonal and near horizontal, like rays.
    for (final degrees in [-78.0, -45.0, -12.0]) {
      final angle = degrees * math.pi / 180;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        origin + direction * (s * 0.42),
        origin + direction * (s * 0.92),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_AccentMarksPainter oldDelegate) => false;
}
