import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The backdrop of the login and sign-up screens: a light blue gradient,
/// blue and yellow waves, and (optionally) faint clipboard and calendar
/// icons. A screen whose content can be taller than the screen can leave
/// out the waves here and paint [AuthWavesPainter] behind its scrolling
/// content instead, so text never sits on a wave.
///
/// Everything here is decoration: it is hidden from screen readers and
/// ignores taps. Place it behind the [Scaffold] so it keeps its size when
/// the keyboard opens.
class AuthBackground extends StatelessWidget {
  const AuthBackground({
    super.key,
    this.backgroundKey,
    this.showIcons = true,
    this.showWaves = true,
    required this.child,
  });

  /// Key for the gradient box (used by tests).
  final Key? backgroundKey;

  /// Whether to show the faint clipboard and calendar icons.
  final bool showIcons;

  /// Whether to paint the waves, fixed to the screen edges.
  final bool showWaves;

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
          child: IgnorePointer(
            child: _Scenery(showIcons: showIcons, showWaves: showWaves),
          ),
        ),
        child,
      ],
    ),
  );
}

class _Scenery extends StatelessWidget {
  const _Scenery({required this.showIcons, required this.showWaves});

  final bool showIcons;
  final bool showWaves;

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
          if (showWaves)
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
  const AuthWavesPainter({this.screenHeight});

  /// Height the wave sizes are based on. Defaults to the painted height;
  /// pass the screen height when painting behind content taller than the
  /// screen, so the waves keep the same size as on other screens.
  final double? screenHeight;

  /// Width of the yellow rim around each blue wave.
  static const _rim = 6.0;

  /// How far the top-left wave, rim included, reaches down a screen
  /// [height] tall (at the left edge, its deepest point).
  static double topDepth(double height) => height * 0.15 + _rim * 1.6;

  /// How far the bottom wave, rim included, reaches up a screen [height]
  /// tall (at the right edge, its highest point).
  static double bottomDepth(double height) => height * 0.09 + _rim;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Sizes scale with [r]; positions are within the painted area [h].
    final r = screenHeight ?? h;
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
    Path corner(double grow) => Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.5 + grow * 1.6, 0)
      ..cubicTo(
        w * 0.32 + grow,
        r * 0.025 + grow,
        w * 0.12 + grow,
        r * 0.07 + grow,
        0,
        r * 0.15 + grow * 1.6,
      )
      ..close();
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
      ..drawPath(bottom(r * 0.1, r * 0.025), mist)
      ..drawPath(bottom(r * 0.03 + _rim, r * 0.06), yellow)
      ..drawPath(bottom(r * 0.03, r * 0.06), blue);
  }

  /// Decoration only: taps go to whatever is drawn on top.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(AuthWavesPainter oldDelegate) =>
      oldDelegate.screenHeight != screenHeight;
}
