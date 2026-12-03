import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';

void main() {
  final theme = AppTheme.light();
  final text = theme.textTheme;

  test('type scale matches the agreed sizes', () {
    expect(text.displaySmall?.fontSize, inInclusiveRange(28, 32));
    expect(text.displaySmall?.fontWeight, FontWeight.w800);
    expect(text.headlineSmall?.fontSize, 24);
    expect(text.titleLarge?.fontSize, 22);
    expect(text.titleMedium?.fontSize, inInclusiveRange(18, 20));
    expect(text.bodyLarge?.fontSize, 16);
    expect(text.bodyMedium?.fontSize, 16);
    expect(text.bodySmall?.fontSize, greaterThanOrEqualTo(13));
    expect(text.labelMedium?.fontSize, greaterThanOrEqualTo(13));
  });

  test('every themed text style keeps the app font', () {
    final styles = <String, TextStyle?>{
      'displaySmall': text.displaySmall,
      'headlineSmall': text.headlineSmall,
      'titleMedium': text.titleMedium,
      'bodyLarge': text.bodyLarge,
      'bodySmall': text.bodySmall,
      'labelLarge': text.labelLarge,
      'filled button': theme.filledButtonTheme.style?.textStyle?.resolve({}),
      'text button': theme.textButtonTheme.style?.textStyle?.resolve({}),
      'nav label': theme.navigationBarTheme.labelTextStyle?.resolve({}),
      'field label': theme.inputDecorationTheme.labelStyle,
    };
    for (final entry in styles.entries) {
      expect(entry.value?.fontFamily, isNotNull, reason: entry.key);
    }
    // The primary button inherits the themed label style instead of
    // replacing it with one that has no font.
    expect(AppTheme.primaryButton.textStyle?.resolve({}), isNull);
  });

  test('buttons meet the minimum tap target', () {
    final minimum = theme.filledButtonTheme.style?.minimumSize?.resolve({});
    expect(minimum?.height, greaterThanOrEqualTo(48));
    expect(
      AppTheme.primaryButton.minimumSize?.resolve({})?.height,
      greaterThanOrEqualTo(56),
    );
  });

  test('login gradient fades from white to a tint of the app green', () {
    expect(AppGradients.login.colors.first, Colors.white);
    expect(AppGradients.login.colors.last, AppColors.loginGreen);
    expect(
      AppColors.loginGreen,
      Color.lerp(Colors.white, AppColors.green, 0.55),
    );
  });

  test('login fields are white with a dark border', () {
    final login = AppTheme.loginForm(theme);
    final fields = login.inputDecorationTheme;
    expect(fields.fillColor, Colors.white);
    final border = fields.enabledBorder! as OutlineInputBorder;
    expect(border.borderSide.color, AppColors.darkGreen);
    // The button has the same corners as the fields.
    final buttonShape = login.filledButtonTheme.style?.shape?.resolve(
      {},
    ) as RoundedRectangleBorder?;
    expect(buttonShape?.borderRadius, border.borderRadius);
    expect(
      login.filledButtonTheme.style?.minimumSize?.resolve({})?.height,
      greaterThanOrEqualTo(48),
    );
    // The rest of the app keeps its own field style.
    expect(theme.inputDecorationTheme.fillColor, AppColors.background);
  });

  group('login redesign', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    test('text colours reach 4.5:1 on every login surface', () {
      // Headings and links on the background and the card.
      for (final surface in [
        AppColors.sky,
        AppColors.skyDeep,
        AppColors.loginCard,
        AppColors.loginField,
      ]) {
        expect(contrast(AppColors.navy, surface), greaterThanOrEqualTo(4.5));
        expect(contrast(AppColors.blue, surface), greaterThanOrEqualTo(4.5));
        expect(
          contrast(AppColors.navyMuted, surface),
          greaterThanOrEqualTo(4.5),
        );
      }
      // Button label on both ends of the button gradient.
      for (final colour in AppGradients.loginButton.colors) {
        expect(contrast(AppColors.onBlue, colour), greaterThanOrEqualTo(4.5));
      }
    });

    test('the photo wash keeps navy text readable over a black photo', () {
      // Worst case: every layer of the fade composited over pure black.
      for (final layer in AppGradients.loginPhotoFade.colors) {
        final over = Color.alphaBlend(layer, Colors.black);
        expect(contrast(AppColors.navy, over), greaterThanOrEqualTo(4.5));
      }
    });

    test('field outlines reach 3:1 against the card', () {
      expect(
        contrast(AppColors.loginFieldBorder, AppColors.loginCard),
        greaterThanOrEqualTo(3),
      );
    });

    test('login card fields are pill-shaped and at least 56 dp tall', () {
      final fields = AppTheme.loginCard(theme).inputDecorationTheme;
      final border = fields.enabledBorder! as OutlineInputBorder;
      expect(
        border.borderRadius,
        BorderRadius.circular(AppSizes.controlHeight / 2),
      );
      expect(fields.constraints?.minHeight, AppSizes.controlHeight);
      expect(fields.fillColor, AppColors.loginField);
    });
  });
}
