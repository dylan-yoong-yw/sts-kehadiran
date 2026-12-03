import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The backdrop of the login and sign-up screens: a light blue gradient,
/// blue and yellow waves, and (optionally) faint clipboard and calendar
/// icons. The waves stay fixed to the screen edges; a screen keeps its
/// text off them with [AuthWavesPainter.topDepthAt] and
/// [AuthWavesPainter.bottomDepth].
///
/// Everything here is decoration: it is hidden from screen readers and
/// ignores taps. Place it behind the [Scaffold] so it keeps its size when
/// the keyboard opens.
class AuthBackground extends StatelessWidget {
  const AuthBackground({
    super.key,
    this.backgroundKey,
    this.showIcons = true,
    required this.child,
  });

  /// Key for the gradient box (used by tests).
  final Key? backgroundKey;

  /// Whether to show the faint clipboard and calendar icons.
  final bool showIcons;

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: backgroundKey,
    decoration: const BoxDecoration(gradient: AppGradients.authSky),
    child: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          key: const Key('auth-scenery'),
          child: IgnorePointer(child: _Scenery(showIcons: showIcons)),
        ),
        child,
      ],
    ),
  );
}

class _Scenery extends StatelessWidget {
  const _Scenery({required this.showIcons});

  final bool showIcons;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      // Faint icons scale with the screen but stay recognisable. They sit
      // under the waves, which overlap their lower edge.
      final iconSize = (size.shortestSide * 0.2).clamp(56.0, 96.0);
      final iconColor = AppColors.blue.withValues(alpha: 0.14);
      return Stack(
        children: [
          if (showIcons) ...[
            Positioned(
              left: AppSpacing.screen,
              bottom: size.height * 0.04,
              child: Transform.rotate(
                angle: -0.18,
                child: Icon(
                  Icons.assignment_turned_in_outlined,
                  size: iconSize,
                  color: iconColor,
                ),
              ),
            ),
            Positioned(
              right: AppSpacing.screen,
              bottom: size.height * 0.08,
              child: Transform.rotate(
                angle: 0.18,
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: iconSize,
                  color: iconColor,
                ),
              ),
            ),
          ],
          Positioned.fill(
            child: CustomPaint(
              key: const Key('auth-waves'),
              painter: const AuthWavesPainter(),
            ),
          ),
        ],
      );
    },
  );
}

/// Blue waves edged in yellow at the top-left corner and along the bottom.
class AuthWavesPainter extends CustomPainter {
  const AuthWavesPainter();

  /// Width of the yellow rim around each blue wave.
  static const _rim = 6.0;

  /// The top-left wave's curve on a screen of [size], from where it leaves
  /// the top edge to where it meets the left edge, grown by [grow] (the
  /// yellow rim).
  static List<Offset> _cornerCurve(Size size, double grow) {
    final w = size.width, h = size.height;
    return [
      Offset(w * 0.5 + grow * 1.6, 0),
      Offset(w * 0.32 + grow, h * 0.025 + grow),
      Offset(w * 0.12 + grow, h * 0.07 + grow),
      Offset(0, h * 0.15 + grow * 1.6),
    ];
  }

  /// How far the top-left wave, rim included, reaches down a screen of
  /// [size] at distance [x] from the left edge. The wave is deepest at the
  /// left edge and gone past about half the width.
  static double topDepthAt(double x, Size size) {
    final [p0, p1, p2, p3] = _cornerCurve(size, _rim);
    if (x >= p0.dx) return 0;
    if (x <= 0) return p3.dy;
    Offset at(double t) {
      final u = 1 - t;
      return p0 * (u * u * u) +
          p1 * (3 * u * u * t) +
          p2 * (3 * u * t * t) +
          p3 * (t * t * t);
    }

    // The curve runs right to left as t grows: find where it crosses x.
    var lo = 0.0, hi = 1.0;
    for (var i = 0; i < 30; i++) {
      final mid = (lo + hi) / 2;
      if (at(mid).dx > x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return at(hi).dy;
  }

  /// How far the bottom wave, rim included, reaches up a screen [height]
  /// tall (at the right edge, its highest point).
  static double bottomDepth(double height) => height * 0.09 + _rim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final blue = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.blue, AppColors.navy],
      ).createShader(rect);
    final yellow = Paint()..color = AppColors.yellow;
    final mist = Paint()..color = AppColors.blueLight.withValues(alpha: 0.12);

    // Top-left corner: a yellow rim just outside the blue wave.
    Path corner(double grow) {
      final [p0, p1, p2, p3] = _cornerCurve(size, grow);
      return Path()
        ..moveTo(0, 0)
        ..lineTo(p0.dx, p0.dy)
        ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy)
        ..close();
    }

    canvas
      ..drawPath(corner(_rim), yellow)
      ..drawPath(corner(0), blue);

    // Bottom: a soft light wave, then the yellow rim and the blue wave,
    // rising from left to right.
    Path bottom(double top, double rise) => Path()
      ..moveTo(0, h)
      ..lineTo(0, h - top)
      ..cubicTo(
        w * 0.3,
        h - top - rise * 0.2,
        w * 0.62,
        h - top + rise * 0.1,
        w,
        h - top - rise,
      )
      ..lineTo(w, h)
      ..close();
    canvas
      ..drawPath(bottom(h * 0.1, h * 0.025), mist)
      ..drawPath(bottom(h * 0.03 + _rim, h * 0.06), yellow)
      ..drawPath(bottom(h * 0.03, h * 0.06), blue);
  }

  /// Decoration only: taps go to whatever is drawn on top.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(AuthWavesPainter oldDelegate) => false;
}
