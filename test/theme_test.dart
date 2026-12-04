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

  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  test('attendance mark colours reach 4.5:1 on cards and the background', () {
    for (final surface in [Colors.white, AppColors.background]) {
      for (final mark in [
        AppColors.present,
        AppColors.absent,
        AppColors.late,
      ]) {
        expect(contrast(mark, surface), greaterThanOrEqualTo(4.5));
      }
    }
    // Greyed, processed registers stay readable.
    expect(
      contrast(AppColors.processedText, AppColors.processedSurface),
      greaterThanOrEqualTo(4.5),
    );
    // Filled buttons, including the primary button, use the login
    // screen's blue with white text.
    for (final style in [
      theme.filledButtonTheme.style!,
      AppTheme.primaryButton,
    ]) {
      final background = style.backgroundColor!.resolve({})!;
      final foreground = style.foregroundColor!.resolve({})!;
      expect(background, AppColors.blue);
      expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
    }
    // The destructive "Remove" button.
    expect(
      contrast(theme.colorScheme.onError, theme.colorScheme.error),
      greaterThanOrEqualTo(4.5),
    );
  });

  group('login and sign-up', () {
    test('text colours reach 4.5:1 on every login and sign-up surface', () {
      // Headings, links, helper text and field errors on the background
      // (sign-up has no card), the login card and the fields.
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
        expect(contrast(AppColors.error, surface), greaterThanOrEqualTo(4.5));
      }
      // Button label on both ends of the button gradient.
      for (final colour in AppGradients.gradientButton.colors) {
        expect(contrast(AppColors.onBlue, colour), greaterThanOrEqualTo(4.5));
      }
    });

    test('field outlines reach 3:1 against the card', () {
      expect(
        contrast(AppColors.loginFieldBorder, AppColors.loginCard),
        greaterThanOrEqualTo(3),
      );
    });

    test('auth form fields are pill-shaped and at least 56 dp tall', () {
      final fields = AppTheme.authForm(theme).inputDecorationTheme;
      final border = fields.enabledBorder! as OutlineInputBorder;
      expect(
        border.borderRadius,
        BorderRadius.circular(AppSizes.controlHeight / 2),
      );
      expect(fields.constraints?.minHeight, AppSizes.controlHeight);
      expect(fields.fillColor, AppColors.loginField);
      // The rest of the app keeps its own field style.
      expect(theme.inputDecorationTheme.fillColor, AppColors.background);
    });
  });
}
