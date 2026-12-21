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
    // The gradient button inherits the themed label style instead of
    // replacing it with one that has no font.
    expect(AppTheme.gradientButton.textStyle?.resolve({}), isNull);
  });

  test('buttons meet the minimum tap target', () {
    final minimum = theme.filledButtonTheme.style?.minimumSize?.resolve({});
    expect(minimum?.height, greaterThanOrEqualTo(48));
    expect(
      AppTheme.gradientButton.minimumSize?.resolve({})?.height,
      greaterThanOrEqualTo(56),
    );
  });

  double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  test('System mode follows the phone, light or dark', () {
    addTearDown(() => AppTheme.forMode(AppThemeMode.light));
    final dark = AppTheme.forMode(
      AppThemeMode.system,
      platformBrightness: Brightness.dark,
    );
    expect(dark.brightness, Brightness.dark);
    expect(AppPalette.current, same(AppPalette.dark));
    final light = AppTheme.forMode(
      AppThemeMode.system,
      platformBrightness: Brightness.light,
    );
    expect(light.brightness, Brightness.light);
    expect(AppPalette.current, same(AppPalette.light));
    // A picked mode ignores the phone.
    expect(
      AppTheme.forMode(
        AppThemeMode.light,
        platformBrightness: Brightness.dark,
      ).brightness,
      Brightness.light,
    );
  });

  test('the light login and sign-up screens keep their approved colours', () {
    const p = AppPalette.light;
    expect(p.sky, const Color(0xFFEAF5FC));
    expect(p.skyDeep, const Color(0xFFCFE8F6));
    expect(p.loginField, const Color(0xFFF7FAFD));
    expect(p.loginFieldBorder, const Color(0xFF8794A6));
    expect(p.loginCard, Colors.white);
    expect(p.brandNavy, const Color(0xFF0D1B5E));
    expect(p.loginMuted, const Color(0xFF4A5578));
    expect(p.blue, const Color(0xFF0B4FA3));
    expect(p.blueLight, const Color(0xFF1679B8));
    expect(p.yellow, const Color(0xFFF6C23E));
    expect(p.error, const Color(0xFFB3261E));
    expect(p.shadow, const Color(0x260D1B5E));
    expect(p.onBlue, Colors.white);
    // Headings in the signed-in app: near-black with a hint of navy.
    expect(p.navy, const Color(0xFF161B2E));
  });

  for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
    group('${mode.label} palette:', () {
      late ThemeData theme;
      setUp(() => theme = AppTheme.forMode(mode));
      tearDown(() => AppTheme.forMode(AppThemeMode.light));

      test('attendance mark colours reach 4.5:1 on cards and the '
          'background', () {
        for (final surface in [AppColors.surface, AppColors.background]) {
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
        // Flat filled buttons (dialogs) use the school blue with
        // [AppColors.onBlue] text; primary buttons use the gradient,
        // checked under "login and sign-up".
        final flat = theme.filledButtonTheme.style!;
        final background = flat.backgroundColor!.resolve({})!;
        expect(background, AppColors.blue);
        expect(
          contrast(flat.foregroundColor!.resolve({})!, background),
          greaterThanOrEqualTo(4.5),
        );
        // The destructive "Remove" button.
        expect(
          contrast(theme.colorScheme.onError, theme.colorScheme.error),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(AppColors.errorText, AppColors.errorBackground),
          greaterThanOrEqualTo(4.5),
        );
        // Snackbar text.
        expect(
          contrast(
            theme.snackBarTheme.contentTextStyle!.color!,
            theme.snackBarTheme.backgroundColor!,
          ),
          greaterThanOrEqualTo(4.5),
        );
      });

      group('the signed-in app', () {
        late ColorScheme scheme;
        late TextTheme text;
        setUp(() {
          scheme = theme.colorScheme;
          text = theme.textTheme;
        });

        test('the scheme is built from the palette', () {
          expect(theme.brightness, AppPalette.of(mode).brightness);
          expect(scheme.primary, AppColors.blue);
          expect(scheme.onPrimary, AppColors.onBlue);
          expect(scheme.secondary, AppColors.navy);
          expect(scheme.tertiary, AppColors.yellow);
          expect(scheme.primaryContainer, AppColors.blueTint);
          expect(scheme.onSurfaceVariant, AppColors.navyMuted);
          expect(theme.scaffoldBackgroundColor, AppColors.background);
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
          // Labels sit on the bar.
          for (final label in [AppColors.navy, AppColors.navLabel]) {
            expect(
              contrast(label, AppColors.surface),
              greaterThanOrEqualTo(4.5),
            );
          }
          // Icons: 3:1, the selected one also on its indicator.
          expect(
            contrast(AppColors.navUnselected, AppColors.surface),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrast(AppColors.navy, AppColors.blueTint),
            greaterThanOrEqualTo(3),
          );
        });

        test('text reaches 4.5:1 on every surface it sits on', () {
          final surfaces = [
            AppColors.background,
            AppColors.surface,
            AppColors.cardTint,
            AppColors.scheduleCard,
            AppColors.blueTint,
            AppColors.dateChip,
            // Class chips and timetable blocks.
            AppColors.classChip,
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
        });

        test('icons reach 3:1 on every surface they sit on', () {
          for (final surface in [
            AppColors.background,
            AppColors.surface,
            AppColors.cardTint,
            AppColors.blueTint,
            AppColors.classChip,
          ]) {
            for (final icon in [
              AppColors.blue, // field icons, tile icons
              AppColors.navyMuted, // chevrons, edit icons
              AppColors.navy,
            ]) {
              expect(
                contrast(icon, surface),
                greaterThanOrEqualTo(3),
                reason: '$icon on $surface',
              );
            }
          }
        });

        test('text field and dropdown borders reach 3:1, and are not the '
            'divider colour', () {
          final fields = theme.inputDecorationTheme;
          final enabled = fields.enabledBorder! as OutlineInputBorder;
          expect(enabled.borderSide.color, AppColors.fieldBorder);
          expect(AppColors.fieldBorder, isNot(AppColors.divider));
          expect(AppColors.fieldBorder, isNot(AppColors.cardBorder));
          final focused = fields.focusedBorder! as OutlineInputBorder;
          expect(focused.borderSide.color, AppColors.blue);
          // Against the fills fields use and the cards they sit on.
          for (final surface in [
            AppColors.background,
            AppColors.surface,
            AppColors.cardTint,
            AppColors.blueTint,
          ]) {
            for (final border in [AppColors.fieldBorder, AppColors.blue]) {
              expect(
                contrast(border, surface),
                greaterThanOrEqualTo(3),
                reason: '$border on $surface',
              );
            }
          }
          // Material's own outlines (e.g. menus) use the same colour.
          expect(scheme.outline, AppColors.fieldBorder);
        });

        test('cards have a hairline border; a shadow only in the light', () {
          final card = theme.cardTheme;
          final shape = card.shape! as RoundedRectangleBorder;
          expect(shape.side.color, AppColors.cardBorder);
          expect(shape.side.width, greaterThan(0));
          expect(AppColors.cardBorder, isNot(AppColors.surface));
          expect(AppColors.cardBorder, isNot(AppColors.background));
          if (mode == AppThemeMode.light) {
            expect(card.elevation, greaterThan(0));
            expect(card.shadowColor?.a, greaterThan(0));
          } else {
            expect(card.elevation, 0);
            expect(theme.navigationBarTheme.elevation, 0);
          }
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
          // The "Submitted" chip's icon on its light blue chip (3:1 for
          // icons).
          expect(
            contrast(AppColors.present, AppColors.blueTint),
            greaterThanOrEqualTo(3),
          );
        });

        test('the phone bars follow the palette', () {
          final style = AppTheme.systemOverlayStyle;
          final icons = mode == AppThemeMode.dark
              ? Brightness.light
              : Brightness.dark;
          expect(style.statusBarIconBrightness, icons);
          expect(style.systemNavigationBarIconBrightness, icons);
          expect(style.systemNavigationBarColor, AppColors.surface);
          expect(theme.appBarTheme.systemOverlayStyle, style);
        });
      });

      group('login and sign-up', () {
        test('text colours reach 4.5:1 on every login and sign-up '
            'surface', () {
          // Headings, links, helper text and field errors on the
          // background (sign-up has no card), the login card and the
          // fields.
          for (final surface in [
            AppColors.sky,
            AppColors.skyDeep,
            AppColors.loginCard,
            AppColors.loginField,
          ]) {
            for (final colour in [
              AppColors.brandNavy,
              AppColors.blue,
              AppColors.loginMuted,
              AppColors.error,
              AppTheme.authForm(theme).colorScheme.onSurface, // typed text
            ]) {
              expect(
                contrast(colour, surface),
                greaterThanOrEqualTo(4.5),
                reason: '$colour on $surface',
              );
            }
          }
          // Button label on both ends of the button gradient.
          for (final colour in AppGradients.gradientButton.colors) {
            expect(
              contrast(AppColors.onBlue, colour),
              greaterThanOrEqualTo(4.5),
            );
          }
        });

        test('field outlines reach 3:1 against the card', () {
          expect(
            contrast(AppColors.loginFieldBorder, AppColors.loginCard),
            greaterThanOrEqualTo(3),
          );
          // The new dark palette also against the field's own fill. The
          // light palette keeps its approved outline (2.94:1 on the fill).
          if (mode == AppThemeMode.dark) {
            expect(
              contrast(AppColors.loginFieldBorder, AppColors.loginField),
              greaterThanOrEqualTo(3),
            );
          }
        });

        test('auth form fields are pill-shaped and at least 56 dp tall', () {
          final fields = AppTheme.authForm(theme).inputDecorationTheme;
          final border = fields.enabledBorder! as OutlineInputBorder;
          expect(
            border.borderRadius,
            BorderRadius.circular(AppSizes.controlHeight / 2),
          );
          expect(border.borderSide.color, AppColors.loginFieldBorder);
          expect(fields.constraints?.minHeight, AppSizes.controlHeight);
          expect(fields.fillColor, AppColors.loginField);
          expect(fields.labelStyle?.color, AppColors.loginMuted);
          // The rest of the app keeps its own field style.
          expect(theme.inputDecorationTheme.fillColor, AppColors.background);
        });
      });
    });
  }

  group('login form colour scheme', () {
    test('in the light, the login form keeps its own colours whatever the '
        'app theme', () {
      final theme = AppTheme.light();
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

    test('in the dark, the login form uses the app\'s neutral dark '
        'scheme', () {
      addTearDown(() => AppTheme.forMode(AppThemeMode.light));
      final theme = AppTheme.forMode(AppThemeMode.dark);
      final form = AppTheme.authForm(theme);
      expect(form.colorScheme.brightness, Brightness.dark);
      expect(form.colorScheme.primary, AppColors.blue);
      expect(form.colorScheme.onSurface, theme.colorScheme.onSurface);
      expect(AppColors.sky, AppColors.background);
      expect(AppColors.loginCard, AppColors.surface);
    });
  });
}
