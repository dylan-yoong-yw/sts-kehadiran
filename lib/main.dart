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
/// Off by default, showing sample data ([MockAttendance]) until teachers
/// submit real registers; turn on with `--dart-define=USE_FIRESTORE=true`.
/// With sample data the teacher screens act as the sample teacher Mr. Ali.
const useFirestore = bool.fromEnvironment('USE_FIRESTORE');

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

  /// The admin's adding and renaming of classes and managing of any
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
            MockSchoolAdminService(
              classes: _sampleClasses(
                context.read<ClassService>(),
                'schoolAdminService',
              ),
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
          // System mode follows the phone's light or dark setting, and
          // changes with it.
          theme: AppTheme.forMode(
            settings.themeMode,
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

class TeacherHome extends StatefulWidget {
  const TeacherHome({super.key});

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  String selectedClass = '1 Amanah';
  int selectedTab = 0;
  static const tabs = ['Home', 'Students', 'Attendance', 'Timetable', 'More'];

  void showPreview(String title, String message) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(message),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get dateLabel {
    final now = DateTime.now();
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  String get greeting {
    final hour = DateTime.now().hour;
    return hour < 12
        ? 'Good morning, Teacher'
        : hour < 18
        ? 'Good afternoon, Teacher'
        : 'Good evening, Teacher';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          selectedTab == 0
              ? 'STS Kehadiran'
              : selectedTab == 3
              ? 'My Timetable'
              : tabs[selectedTab],
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
        actions: [
          IconButton(
            tooltip: 'Teacher profile',
            onPressed: () => showPreview(
              'Teacher profile',
              'Your teacher profile will be available here in a later step.',
            ),
            icon: const Icon(Icons.account_circle_outlined, size: 30),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: selectedTab == 2
              ? 1
              : selectedTab == 3
              ? 2
              : 0,
          children: [
            selectedTab == 0
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    children: [
                      Text(
                        greeting,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dateLabel,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: AppColors.navyMuted,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'My class',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedClass,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: AppColors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: ['1 Amanah', '2 Bestari']
                            .map(
                              (name) => DropdownMenuItem(
                                value: name,
                                child: Text(name),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => selectedClass = value);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      _HomeCard(
                        children: [
                          Text(
                            'Today’s attendance',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Not submitted',
                            style: TextStyle(
                              fontSize: 16,
                              color: AppColors.late,
                            ),
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 18,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => showPreview(
                                'Take Attendance',
                                'The attendance form for $selectedClass will be built next. No attendance has been submitted.',
                              ),
                              icon: const Icon(Icons.fact_check_outlined),
                              label: const Text(
                                'Take Attendance',
                                style: TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _HomeCard(
                        children: [
                          Text(
                            'Next class',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Mathematics • 2 Bestari',
                            style: TextStyle(fontSize: 18),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '9:00 – 10:00 AM',
                            style: TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 18),
                          const Row(
                            children: [
                              Icon(Icons.notifications_none, size: 22),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text('Reminder: 10 minutes before'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Sample lesson • reminders are not enabled yet',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.navyMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            [
                              Icons.home_outlined,
                              Icons.people_outline,
                              Icons.fact_check_outlined,
                              Icons.calendar_month_outlined,
                              Icons.more_horiz,
                            ][selectedTab],
                            size: 56,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            tabs[selectedTab],
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'We’ll build this screen in the next steps.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
            const Center(child: Text('Attendance: Not implemented yet.')),
            const Center(child: Text('Timetable: Not implemented yet.')),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (index) => setState(() => selectedTab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Students',
          ),
          NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            selectedIcon: Icon(Icons.fact_check),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Timetable',
          ),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}
