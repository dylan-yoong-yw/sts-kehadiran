import 'package:flutter/material.dart';

/// The app's colours: the school's navy, blue and yellow, as on the login
/// screen, plus colours that carry a meaning (errors, attendance marks).
/// Screens use these names or the theme's [ColorScheme], never colour
/// values of their own. Text pairs are checked for at least 4.5:1 contrast
/// in theme_test.dart.
abstract final class AppColors {
  /// Page background: the light blue at the top of the login screen.
  static const background = sky;

  /// Cards, the navigation bar and other white surfaces.
  static const surface = Colors.white;

  // Tinted surfaces.
  /// Highlighted cards, e.g. "Today's agenda" and "Today's Attendance".
  static const cardTint = skyDeep;

  /// The "Today's Schedule" card, set apart from [cardTint].
  static const scheduleCard = Color(0xFFE4E9F7);

  /// Class names on the schedule.
  static const classChip = Color(0xFFD3DCF2);

  /// Icon circles, chips and the selected navigation tab.
  static const blueTint = Color(0xFFDAE7F8);

  /// Lines between rows and around footers.
  static const divider = Color(0xFFC6D3E6);

  /// Today's date chip on the home screens.
  static const dateChip = Color(0xFFDFE7F3);

  // Navigation.
  static const navUnselected = Color(0xFF9BA6B5);
  static const navLabel = Color(0xFF647082);

  // Forms and errors.
  static const fieldBorder = Color(0xFFC6D6EB);
  static const error = Color(0xFFB3261E);
  static const errorBackground = Color(0xFFFDECEA);
  static const errorText = Color(0xFF8C1D18);

  // Meaning colours, unchanged by the school colours. Always shown with an
  // icon and a word, never by colour alone.
  /// "Present", and a submitted register.
  static const present = Color(0xFF00694C);
  static const absent = error;
  static const late = Color(0xFF8A5300);

  /// "Not taken" yet.
  static const amber = Color(0xFFDCAB4D);

  /// Greyed surface and text of a register that has been processed.
  static const processedSurface = Color(0xFFE9EDF3);
  static const processedText = Color(0xFF4B5568);

  // Shadows.
  static const shadow = Color(0x260D1B5E);

  // School colours, from the login screen.
  /// Headings, app bar titles and the app name.
  static const navy = Color(0xFF0D1B5E);

  /// The primary colour: links, icons, the dark end of the gradient
  /// buttons and the login waves.
  static const blue = Color(0xFF0B4FA3);

  /// Light end of the "Log In" button; still 4.5:1 against white text.
  static const blueLight = Color(0xFF1679B8);

  /// Accent wave.
  static const yellow = Color(0xFFF6C23E);

  /// Secondary (muted) text, and field icons on the login card.
  static const navyMuted = Color(0xFF4A5578);

  /// Login background, top and bottom.
  static const sky = Color(0xFFEAF5FC);
  static const skyDeep = Color(0xFFCFE8F6);

  /// Login field fill and outline (3:1 against the card, for non-text UI).
  static const loginField = Color(0xFFF7FAFD);
  static const loginFieldBorder = Color(0xFF8794A6);

  /// Login card surface, and text and icons on the "Log In" button.
  static const loginCard = Colors.white;
  static const onBlue = Colors.white;
  static const loginCardShadow = Color(0x260D1B5E);
}

abstract final class AppGradients {
  /// Background of the login and sign-up screens.
  static const authSky = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.sky, AppColors.skyDeep],
  );

  /// The main button on the login and sign-up screens.
  static const gradientButton = LinearGradient(
    colors: [AppColors.blueLight, AppColors.blue],
  );
}

/// Fixed component sizes in logical pixels (dp).
abstract final class AppSizes {
  /// Height of text fields and the primary button, so they line up.
  static const controlHeight = 56.0;

  /// School crest on the login screen.
  static const crest = 120.0;
}

/// Spacing in logical pixels (dp).
abstract final class AppSpacing {
  /// Left and right margin of every screen.
  static const screen = 20.0;

  /// Gap between cards and sections.
  static const section = 16.0;

  /// Inner padding of cards.
  static const card = 20.0;
}

abstract final class AppTheme {
  /// Text sizes in sp. Screens use these through [ThemeData.textTheme]
  /// instead of hard-coded font sizes.
  static const textTheme = TextTheme(
    // Login title, "STS KEHADIRAN".
    displaySmall: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.5,
      height: 1.2,
    ),
    // Greeting, e.g. "Hello, Mr. Dylan" and "Welcome back, Teacher!".
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      height: 1.2,
    ),
    // App title.
    titleLarge: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    ),
    // Section and card headings.
    titleMedium: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
    // Emphasised body text, e.g. a lesson subject.
    titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: 16, height: 1.35),
    bodyMedium: TextStyle(fontSize: 16, height: 1.35),
    // Captions: never smaller than 13 sp.
    bodySmall: TextStyle(fontSize: 13, height: 1.3),
    // Buttons.
    labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    // Chips.
    labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    // Bottom navigation labels (Material's standard 12 sp).
    labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
  );

  /// The large primary action on a screen, e.g. "Go to Attendance
  /// Submission": the login screen's blue (see [filledButtonColors]), as
  /// tall as a field. Disabled, it uses the theme's standard disabled look.
  static final primaryButton = FilledButton.styleFrom(
    backgroundColor: AppColors.blue,
    foregroundColor: AppColors.onBlue,
    minimumSize: const Size.fromHeight(AppSizes.controlHeight),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    elevation: 1,
    shadowColor: AppColors.loginCardShadow,
  );

  /// Every filled button's colours: the solid dark end of the login
  /// screen's gradient button, with white text (about 7.9:1; checked in
  /// theme_test.dart).
  static const filledButtonColors = (
    background: AppColors.blue,
    foreground: AppColors.onBlue,
  );

  static OutlineInputBorder _border(
    Color color, {
    double width = 1,
    required double radius,
  }) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color, width: width),
  );

  /// Corner radius of the login card.
  static const loginCardRadius = 28.0;

  /// Fully rounded ends for the login and sign-up fields and buttons.
  static const loginPillRadius = AppSizes.controlHeight / 2;

  /// The main login and sign-up button: transparent so the
  /// [AppGradients.gradientButton] painted behind it shows through, as tall
  /// as the fields.
  static final gradientButton = FilledButton.styleFrom(
    backgroundColor: Colors.transparent,
    disabledBackgroundColor: Colors.transparent,
    foregroundColor: AppColors.onBlue,
    disabledForegroundColor: AppColors.onBlue,
    shadowColor: Colors.transparent,
    elevation: 0,
    minimumSize: const Size.fromHeight(AppSizes.controlHeight),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    shape: const StadiumBorder(),
  );

  /// Background painted behind [gradientButton].
  static const gradientButtonDecoration = BoxDecoration(
    gradient: AppGradients.gradientButton,
    borderRadius: BorderRadius.all(Radius.circular(loginPillRadius)),
    boxShadow: [
      BoxShadow(
        color: AppColors.loginCardShadow,
        blurRadius: 12,
        offset: Offset(0, 6),
      ),
    ],
  );

  /// The white login card.
  static const loginCardDecoration = BoxDecoration(
    color: AppColors.loginCard,
    borderRadius: BorderRadius.all(Radius.circular(loginCardRadius)),
    boxShadow: [
      BoxShadow(
        color: AppColors.loginCardShadow,
        blurRadius: 24,
        offset: Offset(0, 8),
      ),
    ],
  );

  /// The colour scheme the login and sign-up screens were designed and
  /// approved with. They keep it, so recolouring the signed-in app leaves
  /// them pixel for pixel as they were: cursor, body text, the title menu
  /// and disabled fields all derive from it.
  static final _authColorScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF27665B),
  );

  /// Outline of a disabled login or sign-up field (while signing in).
  static const _authDisabledBorder = Color(0xFFE2ECE8);

  /// [theme] for the login and sign-up forms: pill-shaped fields with navy
  /// icons, at least [AppSizes.controlHeight] tall (taller with large system
  /// text), and blue links, in the forms' own colour scheme
  /// ([_authColorScheme]).
  static ThemeData authForm(ThemeData theme) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        _border(color, width: width, radius: loginPillRadius);
    final own = ThemeData(colorScheme: _authColorScheme, useMaterial3: true);
    final text = own.textTheme.merge(textTheme);
    return theme.copyWith(
      colorScheme: _authColorScheme,
      textTheme: text,
      canvasColor: own.canvasColor,
      disabledColor: own.disabledColor,
      hintColor: own.hintColor,
      focusColor: own.focusColor,
      hoverColor: own.hoverColor,
      highlightColor: own.highlightColor,
      splashColor: own.splashColor,
      // The cursor and selection otherwise follow the app's primary colour.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: _authColorScheme.primary,
        selectionColor: _authColorScheme.primary.withValues(alpha: 0.4),
        selectionHandleColor: _authColorScheme.primary,
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        fillColor: AppColors.loginField,
        constraints: const BoxConstraints(minHeight: AppSizes.controlHeight),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        labelStyle: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
        floatingLabelStyle: text.bodyLarge?.copyWith(color: AppColors.blue),
        prefixIconColor: AppColors.navyMuted,
        suffixIconColor: AppColors.navyMuted,
        enabledBorder: border(AppColors.loginFieldBorder),
        focusedBorder: border(AppColors.blue, 2),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 2),
        disabledBorder: border(_authDisabledBorder),
      ),
      textButtonTheme: TextButtonThemeData(
        style: theme.textButtonTheme.style?.copyWith(
          foregroundColor: const WidgetStatePropertyAll(AppColors.blue),
        ),
      ),
      dividerTheme: theme.dividerTheme.copyWith(
        color: AppColors.loginFieldBorder.withValues(alpha: 0.4),
      ),
    );
  }

  /// The signed-in app's colours: school blue as the primary colour, navy
  /// for headings, light blue tints, and yellow as the (rarely used)
  /// tertiary accent.
  static final colorScheme = ColorScheme.fromSeed(seedColor: AppColors.blue)
      .copyWith(
        primary: AppColors.blue,
        onPrimary: AppColors.onBlue,
        primaryContainer: AppColors.blueTint,
        onPrimaryContainer: AppColors.navy,
        secondary: AppColors.navy,
        onSecondary: AppColors.onBlue,
        tertiary: AppColors.yellow,
        onTertiary: AppColors.navy,
        // Body text keeps its near-black, which the login and sign-up
        // screens also use; headings are navy (see [light]).
        onSurface: _authColorScheme.onSurface,
        onSurfaceVariant: AppColors.navyMuted,
        outlineVariant: AppColors.divider,
        error: AppColors.error,
      );

  static ThemeData light() {
    final base = ThemeData(colorScheme: colorScheme, useMaterial3: true);
    // Sizes from [textTheme] on top of the platform font (family, colour),
    // so every style below renders in the app's font. Headings are navy,
    // like "STS Kehadiran" on the login screen.
    final merged = base.textTheme.merge(textTheme);
    TextStyle? heading(TextStyle? style) =>
        style?.copyWith(color: AppColors.navy);
    final text = merged.copyWith(
      displaySmall: heading(merged.displaySmall),
      headlineSmall: heading(merged.headlineSmall),
      titleLarge: heading(merged.titleLarge),
      titleMedium: heading(merged.titleMedium),
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        _border(color, width: width, radius: 16);
    const minTap = Size(48, 48);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: text,
      iconTheme: const IconThemeData(size: 24),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 1,
        shadowColor: AppColors.shadow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: filledButtonColors.background,
          foregroundColor: filledButtonColors.foreground,
          minimumSize: minTap,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minTap,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: minTap,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: minTap, iconSize: 24),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        labelStyle: text.bodyLarge,
        prefixIconColor: AppColors.blue,
        enabledBorder: border(AppColors.fieldBorder),
        focusedBorder: border(AppColors.blue, 2),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 2),
        disabledBorder: border(AppColors.dateChip),
        errorStyle: text.bodySmall?.copyWith(color: AppColors.error),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.navy,
        titleTextStyle: text.titleMedium,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: AppColors.shadow,
        height: 72,
        indicatorColor: AppColors.blueTint,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected)
                ? AppColors.navy
                : AppColors.navUnselected,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? text.labelSmall!.copyWith(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                )
              : text.labelSmall!.copyWith(color: AppColors.navLabel),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        // A neutral dark grey, unchanged by the recolour, so snackbars on
        // the login screen (outside its form theme) look as they did.
        backgroundColor: _authColorScheme.inverseSurface,
        contentTextStyle: text.bodyLarge?.copyWith(color: Colors.white),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
