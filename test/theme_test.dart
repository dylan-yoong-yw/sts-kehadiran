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

  group('school colours in the signed-in app', () {
    final scheme = theme.colorScheme;

    test('the scheme is built from the school colours', () {
      expect(scheme.primary, AppColors.blue);
      expect(scheme.onPrimary, AppColors.onBlue);
      expect(scheme.secondary, AppColors.navy);
      expect(scheme.tertiary, AppColors.yellow);
      expect(scheme.primaryContainer, AppColors.blueTint);
      expect(scheme.onSurfaceVariant, AppColors.navyMuted);
      expect(theme.scaffoldBackgroundColor, AppColors.sky);
      expect(theme.appBarTheme.titleTextStyle?.color, AppColors.navy);
      for (final heading in [
        text.displaySmall,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
      ]) {
        expect(heading?.color, AppColors.navy);
      }
    });

    test('the navigation bar is navy on light blue, grey otherwise', () {
      final bar = theme.navigationBarTheme;
      expect(bar.indicatorColor, AppColors.blueTint);
      const selected = {WidgetState.selected};
      expect(bar.iconTheme?.resolve(selected)?.color, AppColors.navy);
      expect(bar.labelTextStyle?.resolve(selected)?.color, AppColors.navy);
      expect(bar.iconTheme?.resolve({})?.color, AppColors.navUnselected);
      // Labels sit on the white bar.
      for (final label in [AppColors.navy, AppColors.navLabel]) {
        expect(contrast(label, AppColors.surface), greaterThanOrEqualTo(4.5));
      }
    });

    test('text reaches 4.5:1 on every surface it sits on', () {
      const surfaces = [
        AppColors.background,
        AppColors.surface,
        AppColors.cardTint,
        AppColors.scheduleCard,
        AppColors.blueTint,
        AppColors.dateChip,
      ];
      for (final surface in surfaces) {
        for (final colour in [
          AppColors.navy, // headings
          scheme.onSurface, // body text
          AppColors.navyMuted, // muted text
          AppColors.blue, // links, "Change date", "Now"
        ]) {
          expect(
            contrast(colour, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$colour on $surface',
          );
        }
      }
      // Class names on the schedule's chips.
      expect(
        contrast(scheme.onSurface, AppColors.classChip),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('status labels stay readable on the new surfaces', () {
      for (final surface in [
        AppColors.surface,
        AppColors.background,
        AppColors.cardTint,
      ]) {
        for (final mark in [
          AppColors.present,
          AppColors.absent,
          AppColors.late,
        ]) {
          expect(
            contrast(mark, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$mark on $surface',
          );
        }
      }
      // The "Submitted" chip's icon on its light blue chip (3:1 for icons).
      expect(
        contrast(AppColors.present, AppColors.blueTint),
        greaterThanOrEqualTo(3),
      );
    });

    test('the login form keeps its own colours whatever the app theme', () {
      final inApp = AppTheme.authForm(theme);
      final elsewhere = AppTheme.authForm(ThemeData());
      expect(inApp.colorScheme, elsewhere.colorScheme);
      expect(inApp.colorScheme.primary, isNot(AppColors.blue));
      expect(inApp.textSelectionTheme.cursorColor, inApp.colorScheme.primary);
      // Its snackbars use the same neutral dark grey as the app's.
      expect(
        theme.snackBarTheme.backgroundColor,
        inApp.colorScheme.inverseSurface,
      );
    });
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
