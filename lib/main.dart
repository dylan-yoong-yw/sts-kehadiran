import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_check_debug_token.dart';
import 'core/theme.dart';
import 'firebase_options.dart';
import 'data/mock_attendance.dart';
import 'models/app_settings.dart';
import 'state/app_settings_controller.dart';
import 'widgets/app_settings_scope.dart';
import 'screens/auth/auth_gate.dart';
import 'services/admin_agenda_service.dart';
import 'services/ai_client.dart';
import 'services/attendance_service.dart';
import 'services/auth_service.dart';
import 'services/class_service.dart';
import 'services/gemini_ai_client.dart';
import 'services/my_classes_service.dart';
import 'services/profile_service.dart';
import 'services/local_reminder_service.dart';
import 'services/register_service.dart';
import 'services/reminder_service.dart';
import 'services/school_admin_service.dart';
import 'services/settings_service.dart';
import 'services/sign_up_service.dart';
import 'services/student_service.dart';
import 'services/summary_repository.dart';
import 'services/teacher_service.dart';

import 'data/mock_schedule.dart';
import 'services/timetable_service.dart';

/// Whether classes, students and attendance registers come from Firestore.
/// On by default; `--dart-define=USE_FIRESTORE=false` shows sample data
/// ([MockAttendance]) instead, where the teacher screens act as the sample
/// teacher Mr. Ali.
const useFirestore = bool.fromEnvironment('USE_FIRESTORE', defaultValue: true);

/// Whether AI summaries come from Gemini through Firebase AI Logic
/// (FR-AI-01). On by default; `--dart-define=USE_GEMINI=false` uses the
/// on-phone [FakeAiClient] instead, e.g. without an App Check debug token.
const useGemini = bool.fromEnvironment('USE_GEMINI', defaultValue: true);

/// reCAPTCHA v3 site key for App Check on the web. The web build is for
/// development only (SRS Table 1.1), where web/index.html turns on the
/// debug provider, so the key is not checked there.
const recaptchaSiteKey = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
  defaultValue: 'development-only',
);

/// Starts Firebase App Check, which Firebase AI Logic enforces: only the
/// genuine app may call Gemini (NFR-AI-01). Debug builds use the debug
/// provider, whose token must be added in the Firebase console (Security →
/// App Check → Manage debug tokens); release builds use Play Integrity.
///
/// Debug builds use the team's registered token ([appCheckDebugToken];
/// docs/dev/app-check-setup.md) on every device and browser, so the AI
/// works without registering a new token each time.
Future<void> _startAppCheck() async {
  try {
    final token = appCheckDebugTokenOrNull;
    if (kDebugMode && kIsWeb && token != null) useWebDebugToken(token);
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider(debugToken: token)
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? AppleDebugProvider(debugToken: token)
          : const AppleDeviceCheckProvider(),
      providerWeb: ReCaptchaV3Provider(recaptchaSiteKey),
    );
  } catch (error) {
    // The rest of the app works without it; AI summaries fall back to the
    // app's own statistics (FR-AI-03).
    debugPrint('App Check did not start: $error');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _startAppCheck();
  runApp(
    MyApp(
      authService: FirebaseAuthService(),
      profileService: FirestoreProfileService(),
      attendanceService: useFirestore ? FirestoreAttendanceService() : null,
      classService: useFirestore ? FirestoreClassService() : null,
      teacherService: useFirestore ? FirestoreTeacherService() : null,
      timetableService: useFirestore ? FirestoreTimetableService() : null,
      myClassesService: useFirestore ? FirestoreMyClassesService() : null,
      registerService: useFirestore ? FirestoreRegisterService() : null,
      studentService: useFirestore ? FirestoreStudentService() : null,
      schoolAdminService: useFirestore ? FirestoreSchoolAdminService() : null,
      settingsService: useFirestore ? FirestoreSettingsService() : null,
      aiClient: useGemini ? GeminiAiClient() : null,
      summaryRepository: useFirestore ? FirestoreSummaryRepository() : null,
      // Real phone reminders with sample data too, so FR-07 can be tried.
      reminderService: LocalReminderService(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    required this.authService,
    required this.profileService,
    this.adminAgendaService,
    this.attendanceService,
    this.classService,
    this.teacherService,
    this.timetableService,
    this.myClassesService,
    this.registerService,
    this.studentService,
    this.schoolAdminService,
    this.settingsService,
    this.aiClient,
    this.summaryRepository,
    this.reminderService,
  });

  final AuthService authService;
  final ProfileService profileService;

  /// The admin's agenda; when null, counted live from [attendanceService]
  /// and [classService] (FR-05, FR-08).
  final AdminAgendaService? adminAgendaService;

  /// Attendance registers (FR-05, FR-08); sample data when null.
  final AttendanceService? attendanceService;

  /// Classes and students; sample data when null.
  final ClassService? classService;

  /// Teachers and class teacher assignment; sample teachers when null, who
  /// assign the classes of [classService].
  final TeacherService? teacherService;

  /// Teachers' weekly timetables; sample lessons when null.
  final TimetableService? timetableService;

  /// The signed-in teacher's classes (FR-02, FR-03); when null, the sample
  /// teacher's classes in [classService].
  final MyClassesService? myClassesService;

  /// Taking attendance (FR-03, FR-04); when null, the sample teacher
  /// submitting to [attendanceService], so the admin screens see it.
  final RegisterService? registerService;

  /// The teacher's students (FR-02); when null, the sample teacher's
  /// students in [classService].
  final StudentService? studentService;

  /// The admin's adding, renaming and deleting of classes and managing of any
  /// class's students (FR-02); when null, the sample admin changing the
  /// classes and students of [classService].
  final SchoolAdminService? schoolAdminService;

  /// Each user's app settings (Profile → Accessibility, Language); kept in
  /// memory while the app runs when null.
  final SettingsService? settingsService;

  /// The AI that writes monthly summaries (FR-AI-01); when null, a
  /// [FakeAiClient] that writes them on the phone, as in tests.
  final AiClient? aiClient;

  /// Saved AI summaries, the daily AI limit and ratings (FR-AI-01,
  /// NFR-AI-03); kept in memory while the app runs when null.
  final SummaryRepository? summaryRepository;

  /// Class reminders (FR-07); when null, kept in memory and never shown,
  /// as in tests.
  final ReminderService? reminderService;

  /// The sample [ClassService]; Firestore services must be given together.
  static InMemoryClassService _sampleClasses(ClassService classes, String of) =>
      switch (classes) {
        final InMemoryClassService classes => classes,
        _ => throw StateError(
          'Pass a $of together with a Firestore classService.',
        ),
      };

  /// The sample admin's changes, checked against the same registers and
  /// teachers the other screens show.
  static SchoolAdminService _sampleSchoolAdmin(
    ClassService classes,
    AttendanceService attendance,
    TeacherService teachers,
  ) => switch ((attendance, teachers)) {
    (
      final InMemoryAttendanceService attendance,
      final InMemoryTeacherService teachers,
    ) =>
      MockSchoolAdminService(
        classes: _sampleClasses(classes, 'schoolAdminService'),
        attendance: attendance,
        teachers: teachers,
      ),
    _ => throw StateError(
      'Pass a schoolAdminService together with a Firestore '
      'attendanceService or teacherService.',
    ),
  };

  static TeacherService _sampleTeachers(ClassService classes) =>
      MockTeacherService(classes: _sampleClasses(classes, 'teacherService'));

  static RegisterService _sampleRegisters(
    AttendanceService attendance,
    ClassService classes,
  ) => switch (attendance) {
    final InMemoryAttendanceService attendance => MockRegisterService(
      attendance: attendance,
      classes: _sampleClasses(classes, 'registerService'),
    ),
    _ => throw StateError(
      'Pass a registerService together with a Firestore attendanceService.',
    ),
  };

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      // Created once, so changes to the sample data last while the app runs.
      Provider<AttendanceService>(
        create: (_) => attendanceService ?? MockAttendanceService(),
      ),
      Provider<ClassService>(create: (_) => classService ?? MockClassService()),
      Provider<TeacherService>(
        create: (context) =>
            teacherService ?? _sampleTeachers(context.read<ClassService>()),
      ),
      // The teacher side shares the admin's sample data, so a sample
      // submission shows on the admin's screens and "Done" there locks it.
      Provider<MyClassesService>(
        create: (context) =>
            myClassesService ??
            MockMyClassesService(
              classes: _sampleClasses(
                context.read<ClassService>(),
                'myClassesService',
              ),
            ),
      ),
      Provider<RegisterService>(
        create: (context) =>
            registerService ??
            _sampleRegisters(
              context.read<AttendanceService>(),
              context.read<ClassService>(),
            ),
      ),
      Provider<StudentService>(
        create: (context) =>
            studentService ??
            MockStudentService(
              classes: _sampleClasses(
                context.read<ClassService>(),
                'studentService',
              ),
            ),
      ),
      Provider<SchoolAdminService>(
        create: (context) =>
            schoolAdminService ??
            _sampleSchoolAdmin(
              context.read<ClassService>(),
              context.read<AttendanceService>(),
              context.read<TeacherService>(),
            ),
      ),
      // Counts from the same services as the submissions screen, so "Done"
      // there updates the home screen too.
      Provider<AdminAgendaService>(
        create: (context) =>
            adminAgendaService ??
            LiveAdminAgendaService(
              attendance: context.read<AttendanceService>(),
              classes: context.read<ClassService>(),
            ),
      ),
      Provider<TimetableService>(
        create: (_) => timetableService ?? MockTimetableService(),
      ),
      Provider<AiClient>(create: (_) => aiClient ?? FakeAiClient()),
      Provider<SummaryRepository>(
        create: (_) => summaryRepository ?? InMemorySummaryRepository(),
      ),
      Provider<ReminderService>(
        create: (_) => reminderService ?? InMemoryReminderService(),
      ),
      Provider<SignUpService>(
        create: (_) =>
            SignUpService(auth: authService, profiles: profileService),
      ),
      // The signed-in user's settings, applied to the whole app below.
      ChangeNotifierProvider<AppSettingsController>(
        create: (_) => AppSettingsController(
          auth: authService,
          service: settingsService ?? InMemorySettingsService(),
        ),
      ),
    ],
    child: Consumer<AppSettingsController>(
      builder: (context, controller, _) {
        final settings = controller.settings;
        return MaterialApp(
          title: 'STS Kehadiran',
          debugShowCheckedModeBanner: false,
          // Light on login, sign-up and the account screens; the user's
          // choice inside the app. System mode follows the phone's light
          // or dark setting, and changes with it.
          theme: AppTheme.forMode(
            controller.themeMode,
            platformBrightness: MediaQuery.platformBrightnessOf(context),
          ),
          // AppColors switch at once, so the theme does too.
          themeAnimationDuration: Duration.zero,
          locale: Locale(settings.language.code),
          supportedLocales: [
            for (final language in AppLanguage.values) Locale(language.code),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) =>
              AppSettingsScope(settings: settings, child: child!),
          home: AuthGate(
            authService: authService,
            profileService: profileService,
          ),
        );
      },
    ),
  );
}
