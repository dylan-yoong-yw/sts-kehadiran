import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/data/help_content.dart';
import 'package:sts_kehadiran/models/app_settings.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/student.dart';
import 'package:sts_kehadiran/models/user_profile.dart';
import 'package:sts_kehadiran/screens/shared/settings/accessibility_screen.dart';
import 'package:sts_kehadiran/screens/shared/settings/faq_screen.dart';
import 'package:sts_kehadiran/screens/shared/settings/language_screen.dart';
import 'package:sts_kehadiran/screens/shared/settings/personal_information_screen.dart';
import 'package:sts_kehadiran/screens/teacher/homeroom_class_screen.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/settings_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/state/app_settings_controller.dart';
import 'package:sts_kehadiran/state/user_profile_controller.dart';
import 'package:sts_kehadiran/widgets/app_settings_scope.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';
import 'fakes/fake_profile_service.dart';
import 'fakes/fake_student_service.dart';
import 'helpers/test_app.dart';

const _uid = 'teacher-1';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [page] with everything the settings pages read, for the signed-in
/// teacher [_uid].
Widget _settingsApp(
  Widget page, {
  required InMemorySettingsService settings,
  FakeProfileService? profiles,
  InMemoryClassService? classes,
  AuthService? auth,
  // MyApp's AppSettingsScope (rebuilds on a palette change; also applies
  // the text size).
  bool scope = false,
}) => MultiProvider(
  providers: [
    // Teacher pages read only the teacher's own classes and students.
    Provider<MyClassesService>(
      create: (_) => FakeMyClassesService(
        classes: classes ?? FakeClassService(),
        currentUid: () => _uid,
      ),
    ),
    Provider<StudentService>(
      create: (_) => FakeStudentService(
        classes: classes ?? FakeClassService(),
        currentUid: () => _uid,
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => UserProfileController(
        service: profiles ?? FakeProfileService(),
        uid: _uid,
      ),
    ),
    ChangeNotifierProvider(
      create: (_) => AppSettingsController(
        auth: auth ?? FakeAuthService.signedIn(),
        service: settings,
      ),
    ),
  ],
  child: AuthScope(
    service: auth ?? FakeAuthService.signedIn(),
    child: Consumer<AppSettingsController>(
      // As in MyApp: System mode follows the phone.
      builder: (context, controller, _) => MaterialApp(
        theme: AppTheme.forMode(
          controller.settings.themeMode,
          platformBrightness: MediaQuery.platformBrightnessOf(context),
        ),
        builder: scope
            ? (context, child) =>
                  AppSettingsScope(settings: controller.settings, child: child!)
            : null,
        home: page,
      ),
    ),
  ),
);

/// Opens Personal Information once the profile has loaded, as the
/// profile screen does.
Future<UserProfileController> _openPersonalInformation(
  WidgetTester tester,
  FakeProfileService profiles,
) async {
  await tester.pumpWidget(
    _settingsApp(
      const Scaffold(body: Text('profile')),
      settings: InMemorySettingsService(),
      profiles: profiles,
    ),
  );
  final context = tester.element(find.text('profile'));
  final controller = context.read<UserProfileController>();
  await tester.pump();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(
        value: controller,
        child: const PersonalInformationScreen(role: UserRole.teacher),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  tearDown(() => AppPalette.current = AppPalette.light);

  group('AppSettings', () {
    test('reads stored fields and falls back to defaults', () {
      expect(AppSettings.fromMap(null), AppSettings.defaults);
      expect(
        AppSettings.fromMap({
          'themeMode': 'dark',
          'textScale': 1.3,
          'language': 'ms',
          'classReminders': false,
        }),
        const AppSettings(
          themeMode: AppThemeMode.dark,
          textScale: 1.3,
          language: AppLanguage.malay,
          classReminders: false,
        ),
      );
      expect(
        AppSettings.fromMap({
          'themeMode': 'neon',
          'textScale': 'big',
          'language': 'fr',
        }),
        AppSettings.defaults,
      );
    });

    test('keeps the text size within the slider and on its steps', () {
      expect(AppSettings.fromMap({'textScale': 9}).textScale, 2.0);
      // The old reading mode falls back to light.
      expect(
        AppSettings.fromMap({'themeMode': 'read'}).themeMode,
        AppThemeMode.light,
      );
      expect(AppThemeMode.values, [
        AppThemeMode.system,
        AppThemeMode.light,
        AppThemeMode.dark,
      ]);
      expect(AppSettings.fromMap({'textScale': 0.1}).textScale, 0.8);
      expect(AppSettings.defaults.copyWith(textScale: 1.234).textScale, 1.2);
    });

    test('System is the default, and is stored as "system"', () {
      expect(AppSettings.defaults.themeMode, AppThemeMode.system);
      expect(AppSettings.fromMap({}).themeMode, AppThemeMode.system);
      expect(
        AppSettings.fromMap({'themeMode': 'system'}).themeMode,
        AppThemeMode.system,
      );
      expect(
        AppSettings.fromMap({'themeMode': 'light'}).themeMode,
        AppThemeMode.light,
      );
      expect(AppSettings.defaults.toMap()['themeMode'], 'system');
      expect(AppThemeMode.system.resolve(Brightness.dark), AppThemeMode.dark);
      expect(AppThemeMode.system.resolve(Brightness.light), AppThemeMode.light);
      expect(AppThemeMode.light.resolve(Brightness.dark), AppThemeMode.light);
      expect(AppThemeMode.dark.resolve(Brightness.light), AppThemeMode.dark);
    });

    test('writes exactly the fields firestore.rules accepts', () {
      expect(
        const AppSettings(themeMode: AppThemeMode.dark).toMap().keys,
        unorderedEquals([
          'themeMode',
          'textScale',
          'language',
          'classReminders',
        ]),
      );
      expect(
        const AppSettings(themeMode: AppThemeMode.dark).toMap()['themeMode'],
        'dark',
      );
    });
  });

  group('palettes', () {
    for (final mode in AppThemeMode.values) {
      test('${mode.name}: text reaches 4.5:1 where it is shown', () {
        AppTheme.forMode(mode);
        final p = AppPalette.of(mode);
        expect(AppPalette.current, same(p));
        final body = AppTheme.forMode(mode).textTheme.bodyLarge!.color!;
        for (final surface in [
          p.background,
          p.surface,
          p.cardTint,
          p.scheduleCard,
          p.blueTint,
          p.dateChip,
        ]) {
          for (final textColor in [p.navy, p.navyMuted, body]) {
            expect(
              _contrast(textColor, surface),
              greaterThanOrEqualTo(4.5),
              reason: '$textColor on $surface',
            );
          }
        }
        for (final surface in [p.background, p.surface]) {
          for (final mark in [p.present, p.error, p.late, p.blue]) {
            expect(
              _contrast(mark, surface),
              greaterThanOrEqualTo(4.5),
              reason: '$mark on $surface',
            );
          }
        }
        expect(_contrast(p.onBlue, p.blue), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.onBlue, p.blueLight), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.onBlue, p.navy), greaterThanOrEqualTo(4.5));
        expect(
          _contrast(p.errorText, p.errorBackground),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(p.processedText, p.processedSurface),
          greaterThanOrEqualTo(4.5),
        );
      });
    }

    test('the dark mode theme is dark', () {
      expect(AppTheme.forMode(AppThemeMode.dark).brightness, Brightness.dark);
      expect(AppColors.background, AppPalette.dark.background);
    });
  });

  group('AppSettingsController', () {
    test(
      'loads the signed-in user’s settings and resets on sign-out',
      () async {
        final auth = FakeAuthService.signedIn();
        final service = InMemorySettingsService(
          initial: {_uid: const AppSettings(themeMode: AppThemeMode.dark)},
        );
        final controller = AppSettingsController(auth: auth, service: service);
        await pumpEventQueue();
        expect(controller.settings.themeMode, AppThemeMode.dark);

        await auth.signOut();
        await pumpEventQueue();
        expect(controller.settings, AppSettings.defaults);

        controller.dispose();
      },
    );

    test('light outside the app, the user’s choice inside it', () async {
      final auth = FakeAuthService.signedIn();
      final service = InMemorySettingsService(
        initial: {_uid: const AppSettings(themeMode: AppThemeMode.dark)},
      );
      final controller = AppSettingsController(auth: auth, service: service);
      await pumpEventQueue();
      // Signed in, but not yet in the app (e.g. an account screen).
      expect(controller.settings.themeMode, AppThemeMode.dark);
      expect(controller.themeMode, AppThemeMode.light);

      controller.enterApp();
      expect(controller.themeMode, AppThemeMode.dark);
      controller.leaveApp();
      expect(controller.themeMode, AppThemeMode.light);

      // Signing out goes back to light even while a shell is still shown.
      controller.enterApp();
      await auth.signOut();
      await pumpEventQueue();
      expect(controller.themeMode, AppThemeMode.light);
      controller.leaveApp();
      // An extra leave never makes a later enter count for less.
      controller.leaveApp();

      await auth.signIn(email: testEmail, password: testPassword);
      await pumpEventQueue();
      expect(controller.themeMode, AppThemeMode.light);
      controller.enterApp();
      expect(controller.themeMode, AppThemeMode.dark);
      controller.dispose();
    });

    test('System outside the app is still light on a dark phone', () async {
      final controller = AppSettingsController(
        auth: FakeAuthService(),
        service: InMemorySettingsService(),
      );
      expect(controller.settings.themeMode, AppThemeMode.system);
      expect(controller.themeMode, AppThemeMode.light);
      expect(
        AppTheme.forMode(
          controller.themeMode,
          platformBrightness: Brightness.dark,
        ).brightness,
        Brightness.light,
      );
      controller.dispose();
    });

    test('saves, and goes back when a save fails', () async {
      final service = InMemorySettingsService();
      final controller = AppSettingsController(
        auth: FakeAuthService.signedIn(),
        service: service,
      );
      await pumpEventQueue();

      expect(await controller.save(const AppSettings(textScale: 1.4)), isTrue);
      expect(service.settingsOf(_uid).textScale, 1.4);

      service.saveError = Exception('offline');
      expect(await controller.save(const AppSettings(textScale: 0.8)), isFalse);
      expect(controller.settings.textScale, 1.4);
      controller.dispose();
    });
  });

  group('Accessibility', () {
    testWidgets('picking Dark recolours the app and saves it', (tester) async {
      final settings = InMemorySettingsService();
      await tester.pumpWidget(
        _settingsApp(const AccessibilityScreen(), settings: settings),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('mode-dark')));
      await tester.pumpAndSettle();

      expect(settings.settingsOf(_uid).themeMode, AppThemeMode.dark);
      expect(AppColors.background, AppPalette.dark.background);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppPalette.dark.background);

      expect(find.byKey(const Key('mode-read')), findsNothing);
      await tester.tap(find.byKey(const Key('mode-light')));
      await tester.pumpAndSettle();
      expect(settings.settingsOf(_uid).themeMode, AppThemeMode.light);
    });

    testWidgets('System follows the phone as it switches between light and '
        'dark', (tester) async {
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      final settings = InMemorySettingsService();
      await tester.pumpWidget(
        _settingsApp(
          const AccessibilityScreen(),
          settings: settings,
          scope: true,
        ),
      );
      await tester.pump();
      // A user who has never picked a mode is on System.
      expect(
        tester
            .widget<Semantics>(
              find
                  .ancestor(
                    of: find.byKey(const Key('mode-system')),
                    matching: find.byType(Semantics),
                  )
                  .first,
            )
            .properties
            .selected,
        isTrue,
      );
      expect(AppColors.background, AppPalette.light.background);

      dispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(AppColors.background, AppPalette.dark.background);
      // Widgets reading AppColors directly are rebuilt too.
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.dark.background,
      );

      dispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppPalette.light.background,
      );

      // Picking Light keeps light on a dark phone; picking System again
      // saves "system".
      await tester.tap(find.byKey(const Key('mode-light')));
      await tester.pumpAndSettle();
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(AppColors.background, AppPalette.light.background);
      await tester.tap(find.byKey(const Key('mode-system')));
      await tester.pumpAndSettle();
      expect(settings.settingsOf(_uid).themeMode, AppThemeMode.system);
      expect(AppColors.background, AppPalette.dark.background);
    });

    testWidgets('the slider changes and saves the text size', (tester) async {
      final settings = InMemorySettingsService();
      await tester.pumpWidget(
        _settingsApp(const AccessibilityScreen(), settings: settings),
      );
      await tester.pump();

      final slider = find.byKey(const Key('text-size-slider'));
      // Far right: the largest size.
      await tester.drag(slider, const Offset(600, 0));
      await tester.pumpAndSettle();

      expect(settings.settingsOf(_uid).textScale, AppSettings.maxTextScale);
      expect(find.text('200%'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('text-size-reset')));

      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('text-size-reset')));
      await tester.pumpAndSettle();
      expect(settings.settingsOf(_uid).textScale, 1.0);
    });
  });

  testWidgets('Language saves the chosen language', (tester) async {
    final settings = InMemorySettingsService();
    await tester.pumpWidget(
      _settingsApp(const LanguageScreen(), settings: settings),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('language-ms')));
    await tester.pumpAndSettle();
    expect(settings.settingsOf(_uid).language, AppLanguage.malay);
  });

  group('Personal Information', () {
    testWidgets('saves a new title and name', (tester) async {
      final profiles = FakeProfileService();
      final controller = await _openPersonalInformation(tester, profiles);

      expect(find.text('Leong'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('personal-name')),
        '  Leong Wei Ming ',
      );
      await tester.tap(find.byKey(const Key('personal-title')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dr.').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('personal-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-save')));
      await tester.pumpAndSettle();

      expect(controller.profile?.name, 'Leong Wei Ming');
      expect(controller.profile?.title, 'Dr.');
      expect(find.text('profile'), findsOneWidget);
      expect(find.text('Your details are saved.'), findsOneWidget);
    });

    testWidgets('does not save an empty name', (tester) async {
      final profiles = FakeProfileService();
      await _openPersonalInformation(tester, profiles);
      await tester.enterText(find.byKey(const Key('personal-name')), ' ');
      await tester.ensureVisible(find.byKey(const Key('personal-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-save')));
      await tester.pump();

      expect(find.text('Please enter your full name.'), findsOneWidget);
      expect(profiles.profiles, isEmpty);
    });

    testWidgets('shows an error when the save fails', (tester) async {
      final profiles = FakeProfileService()..updateError = Exception('x');
      await _openPersonalInformation(tester, profiles);
      await tester.ensureVisible(find.byKey(const Key('personal-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-save')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Couldn’t save your details'), findsOneWidget);
    });
  });

  testWidgets('Homeroom Class lists the teacher’s classes and students', (
    tester,
  ) async {
    final classes = FakeClassService(
      classes: const [
        SchoolClass(id: '1-amanah', name: '1 Amanah', teacherId: _uid),
        SchoolClass(id: '3-bestari', name: '3 Bestari', teacherId: _uid),
      ],
      students: const [
        Student(
          id: 's1',
          name: 'Aina',
          classId: '1-amanah',
          guardianName: 'Ali',
          guardianPhone: '+60123456789',
        ),
        Student(
          id: 's2',
          name: 'Badrul',
          classId: '1-amanah',
          guardianName: 'Siti',
          guardianPhone: '+60123456780',
        ),
      ],
    );
    await tester.pumpWidget(
      _settingsApp(
        const HomeroomClassScreen(),
        settings: InMemorySettingsService(),
        classes: classes,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 Amanah'), findsOneWidget);
    expect(find.text('3 Bestari'), findsOneWidget);
    expect(find.text('2 students'), findsOneWidget);
    expect(find.text('0 students'), findsOneWidget);
  });

  testWidgets('FAQs differ for teachers and admins', (tester) async {
    for (final role in UserRole.values) {
      await tester.pumpWidget(
        _settingsApp(
          FaqScreen(role: role),
          settings: InMemorySettingsService(),
        ),
      );
      await tester.pump();
      for (final faq in HelpContent.faqsFor(role)) {
        expect(find.text(faq.question), findsOneWidget);
      }
    }
    expect(
      HelpContent.faqsFor(UserRole.teacher).first,
      isNot(HelpContent.faqsFor(UserRole.admin).first),
    );
  });

  testWidgets('dark mode reaches the whole app, behind open pages too', (
    tester,
  ) async {
    final auth = FakeAuthService.signedIn();
    await pumpApp(tester, auth);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('setting-Accessibility'));
    await tester.scrollUntilVisible(row, 200);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mode-dark')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // No widget anywhere, including the tabs that are not showing, keeps
    // a colour of the light palette. Some read AppColors without the
    // theme, so they only change because every widget is rebuilt.
    final light = {AppPalette.light.navy, AppPalette.light.blue};
    final stale = [
      for (final icon in tester.widgetList<Icon>(
        find.byType(Icon, skipOffstage: false),
      ))
        if (light.contains(icon.color)) icon.icon,
    ];
    expect(stale, isEmpty);
    final staleLines = tester
        .widgetList<Divider>(find.byType(Divider, skipOffstage: false))
        .where((line) => line.color == AppPalette.light.divider);
    expect(staleLines, isEmpty);

    // Signing out goes back to the designed light login screen.
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(AppColors.background, AppPalette.light.background);
  });
}
