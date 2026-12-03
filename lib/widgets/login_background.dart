import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The login screen's backdrop: the school photo fading into a light blue
/// gradient, blue and yellow waves, and faint clipboard and calendar icons.
///
/// Everything here is decoration: it is hidden from screen readers and
/// ignores taps. Place it behind the [Scaffold] so it keeps its size when
/// the keyboard opens.
class LoginBackground extends StatelessWidget {
  const LoginBackground({super.key, required this.child});

  /// The school gate photo. A JPEG at quality 70 (the wash hides any
  /// compression); the full-size original is docs/designs/sts_background.png.
  /// If it ever fails to load, the gradient is shown on its own.
  static const photo = AssetImage('assets/images/sts_background.jpg');

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const Key('login-background'),
    decoration: const BoxDecoration(gradient: AppGradients.loginSky),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const ExcludeSemantics(
          key: Key('login-scenery'),
          child: IgnorePointer(child: _Scenery()),
        ),
        child,
      ],
    ),
  );
}

class _Scenery extends StatelessWidget {
  const _Scenery();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      // The photo covers the band where the background gradient is still
      // plain sky, so its fade lands on the same colour.
      final dpr = MediaQuery.devicePixelRatioOf(context);
      // Whole device pixels: a part-covered last row would let the photo
      // show through the fade as a thin dark line.
      final photoHeight =
          (size.height * AppGradients.loginSky.stops!.first * dpr)
              .floorToDouble() /
          dpr;
      // Faint icons scale with the screen but stay recognisable. They sit
      // under the waves, which overlap their lower edge.
      final iconSize = (size.shortestSide * 0.2).clamp(56.0, 96.0);
      final iconColor = AppColors.blue.withValues(alpha: 0.14);
      return Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: photoHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image(
                  // Decoded at screen width to keep memory use low.
                  image: ResizeImage(
                    LoginBackground.photo,
                    width: (size.width * dpr).round(),
                    policy: ResizeImagePolicy.fit,
                  ),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  excludeFromSemantics: true,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppGradients.loginPhotoFade,
                  ),
                ),
              ],
            ),
          ),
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
          Positioned.fill(
            child: CustomPaint(
              key: const Key('login-waves'),
              painter: const LoginWavesPainter(),
            ),
          ),
        ],
      );
    },
  );
}

/// Blue waves edged in yellow at the top-left corner and along the bottom.
class LoginWavesPainter extends CustomPainter {
  const LoginWavesPainter();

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
    Path corner(double grow) => Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.5 + grow * 1.6, 0)
      ..cubicTo(
        w * 0.32 + grow,
        h * 0.025 + grow,
        w * 0.12 + grow,
        h * 0.07 + grow,
        0,
        h * 0.15 + grow * 1.6,
      )
      ..close();
    canvas
      ..drawPath(corner(6), yellow)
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
      ..drawPath(bottom(h * 0.03 + 6, h * 0.06), yellow)
      ..drawPath(bottom(h * 0.03, h * 0.06), blue);
  }

  @override
  bool shouldRepaint(LoginWavesPainter oldDelegate) => false;
}
