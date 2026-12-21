import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The looks a user can pick under Profile → Accessibility.
enum AppThemeMode {
  /// Follows the phone's light or dark setting, like most apps. The
  /// default for a user who has never picked a mode.
  system,

  /// White cards on light grey, with the school blue for actions.
  light,

  /// Light text on near-black and dark grey surfaces, for low light.
  dark;

  /// Reads a stored value: "read", the reading mode the app no longer
  /// offers, is [AppThemeMode.light], as before; nothing stored or an
  /// unknown value is the default, [AppThemeMode.system].
  static AppThemeMode parse(Object? value) => switch (value) {
    'light' || 'read' => AppThemeMode.light,
    'dark' => AppThemeMode.dark,
    _ => AppThemeMode.system,
  };

  /// The name shown in the app, e.g. "Dark".
  String get label => switch (this) {
    AppThemeMode.system => 'System',
    AppThemeMode.light => 'Light',
    AppThemeMode.dark => 'Dark',
  };

  /// [AppThemeMode.light] or [AppThemeMode.dark]: [system] turned into the
  /// phone's own setting, [platformBrightness].
  AppThemeMode resolve(Brightness platformBrightness) => switch (this) {
    AppThemeMode.system =>
      platformBrightness == Brightness.dark
          ? AppThemeMode.dark
          : AppThemeMode.light,
    _ => this,
  };
}

/// One full set of the app's colours. [AppColors] reads from
/// [AppPalette.current], which [AppTheme.forMode] sets, so every screen
/// follows the mode picked in Accessibility without changes of its own.
///
/// The names keep their meaning in every palette: [navy] is always the
/// heading colour, [blue] the primary colour, and [onBlue] text on [blue].
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.cardTint,
    required this.scheduleCard,
    required this.classChip,
    required this.blueTint,
    required this.divider,
    required this.cardBorder,
    required this.dateChip,
    required this.navUnselected,
    required this.navLabel,
    required this.fieldBorder,
    required this.error,
    required this.errorBackground,
    required this.errorText,
    required this.present,
    required this.late,
    required this.amber,
    required this.processedSurface,
    required this.processedText,
    required this.shadow,
    required this.navy,
    required this.blue,
    required this.blueLight,
    required this.yellow,
    required this.navyMuted,
    required this.sky,
    required this.skyDeep,
    required this.loginField,
    required this.loginFieldBorder,
    required this.loginCard,
    required this.brandNavy,
    required this.loginMuted,
    required this.onBlue,
    this.bodyText,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color cardTint;
  final Color scheduleCard;
  final Color classChip;
  final Color blueTint;
  final Color divider;
  final Color cardBorder;
  final Color dateChip;
  final Color navUnselected;
  final Color navLabel;
  final Color fieldBorder;
  final Color error;
  final Color errorBackground;
  final Color errorText;
  final Color present;
  final Color late;
  final Color amber;
  final Color processedSurface;
  final Color processedText;
  final Color shadow;
  final Color navy;
  final Color blue;
  final Color blueLight;
  final Color yellow;
  final Color navyMuted;
  final Color sky;
  final Color skyDeep;
  final Color loginField;
  final Color loginFieldBorder;
  final Color loginCard;
  final Color brandNavy;
  final Color loginMuted;
  final Color onBlue;

  /// Body text; null keeps Material's near-black (the light palette, as
  /// approved on the login screen).
  final Color? bodyText;

  /// The palette in use. Set by [AppTheme.forMode]; light until then.
  static AppPalette current = light;

  /// [mode]'s palette; [AppThemeMode.system] follows [platformBrightness].
  static AppPalette of(
    AppThemeMode mode, [
    Brightness platformBrightness = Brightness.light,
  ]) => switch (mode.resolve(platformBrightness)) {
    AppThemeMode.dark => dark,
    _ => light,
  };

  /// Neutral, like most apps: white cards (with a hairline border and a
  /// soft shadow) on light grey, near-black headings with a hint of navy,
  /// and the school blue for actions and selection. The login and sign-up
  /// screens keep the school's sky blue and navy, as designed.
  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF5F6F8),
    surface: Colors.white,
    cardTint: Color(0xFFE6EEFA),
    scheduleCard: Colors.white,
    classChip: Color(0xFFE4E8EF),
    blueTint: Color(0xFFDCE6F7),
    divider: Color(0xFFE3E6EB),
    cardBorder: Color(0xFFE1E4E9),
    dateChip: Color(0xFFDCE6F7),
    navUnselected: Color(0xFF7D848F),
    navLabel: Color(0xFF5F6672),
    fieldBorder: Color(0xFF7A818C),
    error: Color(0xFFB3261E),
    errorBackground: Color(0xFFFDECEA),
    errorText: Color(0xFF8C1D18),
    present: Color(0xFF00694C),
    late: Color(0xFF8A5300),
    amber: Color(0xFFDCAB4D),
    processedSurface: Color(0xFFECEEF1),
    processedText: Color(0xFF4E535D),
    // Also the login card's shadow, so unchanged.
    shadow: Color(0x260D1B5E),
    navy: Color(0xFF161B2E),
    blue: Color(0xFF0B4FA3),
    blueLight: Color(0xFF1679B8),
    yellow: Color(0xFFF6C23E),
    navyMuted: Color(0xFF5B6170),
    // The login and sign-up screens, unchanged.
    sky: Color(0xFFEAF5FC),
    skyDeep: Color(0xFFCFE8F6),
    loginField: Color(0xFFF7FAFD),
    loginFieldBorder: Color(0xFF8794A6),
    loginCard: Colors.white,
    brandNavy: Color(0xFF0D1B5E),
    loginMuted: Color(0xFF4A5578),
    onBlue: Colors.white,
  );

  /// Neutral dark, like most apps: near-black page, dark grey cards that
  /// are lighter the higher they sit (no shadows), off-white headings and
  /// a light school blue with navy text on it. The login and sign-up
  /// screens use the same neutral colours.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF111315),
    surface: Color(0xFF1C1E22),
    cardTint: Color(0xFF1F2733),
    scheduleCard: Color(0xFF1C1E22),
    classChip: Color(0xFF2A2F37),
    blueTint: Color(0xFF24324A),
    divider: Color(0xFF2E3238),
    cardBorder: Color(0xFF2A2D33),
    dateChip: Color(0xFF24324A),
    navUnselected: Color(0xFF8B9099),
    navLabel: Color(0xFFB0B5BD),
    fieldBorder: Color(0xFF80868F),
    error: Color(0xFFFFB4AB),
    errorBackground: Color(0xFF4A1C18),
    errorText: Color(0xFFFFDAD6),
    present: Color(0xFF6FD9AC),
    late: Color(0xFFF3BB6A),
    amber: Color(0xFFDCAB4D),
    processedSurface: Color(0xFF24272C),
    processedText: Color(0xFFB4B9C2),
    shadow: Color(0x00000000),
    navy: Color(0xFFECEEF2),
    blue: Color(0xFF8AB4F8),
    blueLight: Color(0xFFBBD7FA),
    yellow: Color(0xFFF6C23E),
    navyMuted: Color(0xFFA4A9B2),
    sky: Color(0xFF111315),
    skyDeep: Color(0xFF181A1E),
    loginField: Color(0xFF23262B),
    loginFieldBorder: Color(0xFF80868F),
    loginCard: Color(0xFF1C1E22),
    brandNavy: Color(0xFFECEEF2),
    loginMuted: Color(0xFFA4A9B2),
    onBlue: Color(0xFF0D1B5E),
    bodyText: Color(0xFFE3E5E8),
  );
}

/// The app's colours: neutral surfaces, the school blue for actions, and
/// colours that carry a meaning (errors, attendance marks).
/// Screens use these names or the theme's [ColorScheme], never colour
/// values of their own. Text pairs are checked for at least 4.5:1 contrast
/// in theme_test.dart.
///
/// Each name reads the [AppPalette.current] palette, so it changes with the
/// Accessibility setting. They are not constants: write `AppColors.navy`
/// outside `const` widgets.
abstract final class AppColors {
  static AppPalette get _p => AppPalette.current;

  /// Page background: light grey, or near-black in the dark.
  static Color get background => _p.background;

  /// Cards, the navigation bar and other white surfaces.
  static Color get surface => _p.surface;

  /// Hairline around cards, so white cards stand out from the light grey
  /// [background]. Not for text fields: they use [fieldBorder] (3:1).
  static Color get cardBorder => _p.cardBorder;

  // Tinted surfaces.
  /// Highlighted cards, e.g. "Today's agenda" and "Today's Attendance".
  static Color get cardTint => _p.cardTint;

  /// The "Today's Schedule" card: a plain card, set apart from [cardTint].
  static Color get scheduleCard => _p.scheduleCard;

  /// Class names on the schedule, and a third timetable block colour.
  static Color get classChip => _p.classChip;

  /// Icon circles, chips and the selected navigation tab.
  static Color get blueTint => _p.blueTint;

  /// Lines between rows and around footers.
  static Color get divider => _p.divider;

  /// Today's date chip on the home screens.
  static Color get dateChip => _p.dateChip;

  // Navigation.
  static Color get navUnselected => _p.navUnselected;
  static Color get navLabel => _p.navLabel;

  // Forms and errors.
  /// Text field and dropdown outlines: 3:1 against every surface they sit
  /// on.
  static Color get fieldBorder => _p.fieldBorder;
  static Color get error => _p.error;
  static Color get errorBackground => _p.errorBackground;
  static Color get errorText => _p.errorText;

  // Meaning colours. Always shown with an icon and a word, never by colour
  // alone.
  /// "Present", and a submitted register.
  static Color get present => _p.present;
  static Color get absent => _p.error;
  static Color get late => _p.late;

  /// "Not taken" yet.
  static Color get amber => _p.amber;

  /// Greyed surface and text of a register that has been processed.
  static Color get processedSurface => _p.processedSurface;
  static Color get processedText => _p.processedText;

  // Shadows.
  static Color get shadow => _p.shadow;

  // School colours.
  /// Headings, app bar titles and the app name: near-black with a hint of
  /// navy (off-white in the dark).
  static Color get navy => _p.navy;

  /// The primary colour: links, icons, the dark end of the gradient
  /// buttons and the login waves.
  static Color get blue => _p.blue;

  /// Light end of the "Log In" button; still 4.5:1 against [onBlue] text.
  static Color get blueLight => _p.blueLight;

  /// Accent wave.
  static Color get yellow => _p.yellow;

  /// Secondary (muted) text.
  static Color get navyMuted => _p.navyMuted;

  /// Login background, top and bottom.
  static Color get sky => _p.sky;
  static Color get skyDeep => _p.skyDeep;

  /// Login field fill and outline (3:1 against the card, for non-text UI).
  static Color get loginField => _p.loginField;
  static Color get loginFieldBorder => _p.loginFieldBorder;

  /// The login and sign-up title and the dark end of the login waves: the
  /// school's navy in the light palette, as designed.
  static Color get brandNavy => _p.brandNavy;

  /// Muted text and field icons on the login and sign-up screens.
  static Color get loginMuted => _p.loginMuted;

  /// Login card surface, and text and icons on the "Log In" button.
  static Color get loginCard => _p.loginCard;
  static Color get onBlue => _p.onBlue;
  static Color get loginCardShadow => _p.shadow;
}

abstract final class AppGradients {
  /// Background of the login and sign-up screens.
  static LinearGradient get authSky => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.sky, AppColors.skyDeep],
  );

  /// The main button on the login and sign-up screens.
  static LinearGradient get gradientButton =>
      LinearGradient(colors: [AppColors.blueLight, AppColors.blue]);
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

  /// Flat filled buttons' colours (dialog buttons; each screen's primary
  /// action uses the gradient `GradientButton`): the solid dark end of the
  /// login gradient, with white text (about 7.9:1; checked in
  /// theme_test.dart).
  static ({Color background, Color foreground}) get filledButtonColors =>
      (background: AppColors.blue, foreground: AppColors.onBlue);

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
  static ButtonStyle get gradientButton => FilledButton.styleFrom(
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
  static BoxDecoration get gradientButtonDecoration => BoxDecoration(
    gradient: AppGradients.gradientButton,
    borderRadius: const BorderRadius.all(Radius.circular(loginPillRadius)),
    boxShadow: [
      BoxShadow(
        color: AppColors.loginCardShadow,
        blurRadius: 12,
        offset: Offset(0, 6),
      ),
    ],
  );

  /// The white login card.
  static BoxDecoration get loginCardDecoration => BoxDecoration(
    color: AppColors.loginCard,
    borderRadius: const BorderRadius.all(Radius.circular(loginCardRadius)),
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
  /// text), and blue links. In the light palette they keep their own,
  /// approved colour scheme ([_authColorScheme]); in the dark they use the
  /// app's neutral dark scheme.
  static ThemeData authForm(ThemeData theme) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        _border(color, width: width, radius: loginPillRadius);
    final dark = AppPalette.current.brightness == Brightness.dark;
    final scheme = dark ? colorScheme : _authColorScheme;
    final own = ThemeData(colorScheme: scheme, useMaterial3: true);
    final text = own.textTheme.merge(textTheme);
    return theme.copyWith(
      colorScheme: scheme,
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
        cursorColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.4),
        selectionHandleColor: scheme.primary,
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        fillColor: AppColors.loginField,
        constraints: const BoxConstraints(minHeight: AppSizes.controlHeight),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
        labelStyle: text.bodyLarge?.copyWith(color: AppColors.loginMuted),
        floatingLabelStyle: text.bodyLarge?.copyWith(color: AppColors.blue),
        prefixIconColor: AppColors.loginMuted,
        suffixIconColor: AppColors.loginMuted,
        enabledBorder: border(AppColors.loginFieldBorder),
        focusedBorder: border(AppColors.blue, 2),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 2),
        disabledBorder: border(
          dark ? AppColors.cardBorder : _authDisabledBorder,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: theme.textButtonTheme.style?.copyWith(
          foregroundColor: WidgetStatePropertyAll(AppColors.blue),
        ),
      ),
      dividerTheme: theme.dividerTheme.copyWith(
        color: AppColors.loginFieldBorder.withValues(alpha: 0.4),
      ),
    );
  }

  /// The signed-in app's colours: school blue as the primary colour,
  /// near-black headings, neutral surfaces with light blue tints, and
  /// yellow as the (rarely used) tertiary accent. Built from
  /// [AppPalette.current].
  static ColorScheme get colorScheme {
    final palette = AppPalette.current;
    return ColorScheme.fromSeed(
      seedColor: palette.blue,
      brightness: palette.brightness,
    ).copyWith(
      primary: AppColors.blue,
      onPrimary: AppColors.onBlue,
      primaryContainer: AppColors.blueTint,
      onPrimaryContainer: AppColors.navy,
      secondary: AppColors.navy,
      onSecondary: AppColors.onBlue,
      tertiary: AppColors.yellow,
      onTertiary: AppColors.navy,
      // Body text keeps its near-black in the light palette, which the
      // login and sign-up screens also use; headings are navy (see
      // [forMode]).
      onSurface: palette.bodyText ?? _authColorScheme.onSurface,
      onSurfaceVariant: AppColors.navyMuted,
      surface: AppColors.surface,
      outline: AppColors.fieldBorder,
      outlineVariant: AppColors.divider,
      error: AppColors.error,
    );
  }

  /// The theme in the light palette, as designed.
  static ThemeData light() => forMode(AppThemeMode.light);

  /// The signed-in app's theme in [mode]'s palette ([AppThemeMode.system]
  /// follows [platformBrightness], the phone's setting). Also makes that
  /// palette [AppPalette.current], so [AppColors] follows it.
  static ThemeData forMode(
    AppThemeMode mode, {
    Brightness platformBrightness = Brightness.light,
  }) {
    AppPalette.current = AppPalette.of(mode, platformBrightness);
    final dark = AppPalette.current.brightness == Brightness.dark;
    final base = ThemeData(colorScheme: colorScheme, useMaterial3: true);
    // Sizes from [textTheme] on top of the platform font (family, colour),
    // so every style below renders in the app's font. Headings are
    // near-black with a hint of navy (off-white in the dark).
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
      // A hairline border and, in the light, a soft shadow, so white cards
      // stand out from the light grey background. In the dark, cards stand
      // out by being lighter, without shadows.
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: dark ? 0 : 1,
        shadowColor: AppColors.shadow,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: AppColors.cardBorder),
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
        centerTitle: true,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: systemOverlayStyle,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: dark ? 0 : 3,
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
        // In the light, a neutral dark grey, unchanged by the recolour, so
        // snackbars on the login screen (outside its form theme) look as
        // they did. In the dark, a light grey, as in other apps.
        backgroundColor: dark
            ? base.colorScheme.inverseSurface
            : _authColorScheme.inverseSurface,
        contentTextStyle: text.bodyLarge?.copyWith(
          color: dark ? base.colorScheme.onInverseSurface : Colors.white,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.divider,
        space: 1,
        thickness: 1,
      ),
    );
  }

  /// The phone's status bar and navigation bar in the current palette:
  /// transparent status bar with dark icons in the light and light icons in
  /// the dark, and a navigation bar the colour of the app's own.
  static SystemUiOverlayStyle get systemOverlayStyle {
    final dark = AppPalette.current.brightness == Brightness.dark;
    final icons = dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      // iOS names the bar's background instead of its icons.
      statusBarBrightness: AppPalette.current.brightness,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }
}
