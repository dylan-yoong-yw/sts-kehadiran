import '../core/theme.dart';

/// The languages offered under Profile → Language.
enum AppLanguage {
  english('en', 'English'),
  malay('ms', 'Bahasa Melayu');

  const AppLanguage(this.code, this.label);

  /// Stored in Firestore and used as the app's locale, e.g. "ms".
  final String code;

  /// The language's own name, as shown in the list.
  final String label;

  /// Reads a stored code; [AppLanguage.english] when unknown.
  static AppLanguage parse(Object? value) => AppLanguage.values.firstWhere(
    (language) => language.code == value,
    orElse: () => AppLanguage.english,
  );
}

/// A user's app settings, stored at `users/{uid}/settings/app`
/// (docs/data-model.md). Each user has their own, on every device they
/// sign in on.
class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.textScale = 1.0,
    this.language = AppLanguage.english,
    this.classReminders = true,
  });

  /// System, light or dark mode (Accessibility). System, the phone's own
  /// setting, by default.
  final AppThemeMode themeMode;

  /// Text size on top of the phone's own setting: 1.0 is the default,
  /// between [minTextScale] and [maxTextScale].
  final double textScale;

  final AppLanguage language;

  /// Whether a teacher gets class reminders (Profile → Class Reminders):
  /// one minute before each lesson, and for unsubmitted morning attendance.
  /// On by default; admins have no reminders, so it does not affect them.
  final bool classReminders;

  /// The text size slider's range and step. firestore.rules checks the
  /// same range.
  static const minTextScale = 0.8;
  static const maxTextScale = 2.0;
  static const textScaleStep = 0.1;

  /// The settings of a user who has never changed any.
  static const defaults = AppSettings();

  /// Reads `users/{uid}/settings/app`; anything missing or invalid keeps
  /// its default.
  factory AppSettings.fromMap(Map<String, dynamic>? data) {
    if (data == null) return defaults;
    final scale = data['textScale'];
    return AppSettings(
      themeMode: AppThemeMode.parse(data['themeMode']),
      textScale: scale is num
          ? clampScale(scale.toDouble())
          : defaults.textScale,
      language: AppLanguage.parse(data['language']),
      classReminders: data['classReminders'] != false,
    );
  }

  /// The fields written to Firestore, without `updatedAt`.
  Map<String, Object> toMap() => {
    'themeMode': themeMode.name,
    'textScale': textScale,
    'language': language.code,
    'classReminders': classReminders,
  };

  /// [value] kept within the slider's range and rounded to its step.
  static double clampScale(double value) {
    final clamped = value.clamp(minTextScale, maxTextScale).toDouble();
    final stepped = (clamped / textScaleStep).round() * textScaleStep;
    return double.parse(stepped.toStringAsFixed(2));
  }

  AppSettings copyWith({
    AppThemeMode? themeMode,
    double? textScale,
    AppLanguage? language,
    bool? classReminders,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    textScale: textScale == null ? this.textScale : clampScale(textScale),
    language: language ?? this.language,
    classReminders: classReminders ?? this.classReminders,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.themeMode == themeMode &&
      (other.textScale - textScale).abs() < 0.001 &&
      other.language == language &&
      other.classReminders == classReminders;

  @override
  int get hashCode => Object.hash(
    themeMode,
    (textScale * 100).round(),
    language,
    classReminders,
  );
}
