import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/app_user.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/user_profile.dart';
import 'package:sts_kehadiran/screens/shared/profile_screen.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/settings_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';
import 'package:sts_kehadiran/state/app_settings_controller.dart';
import 'package:sts_kehadiran/state/user_profile_controller.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_my_classes_service.dart';
import 'fakes/fake_profile_service.dart';
import 'fakes/fake_student_service.dart';
import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _uid = 'teacher-1';

/// The teacher in design 7_myprofile.
const _ali = UserProfile(
  title: 'Encik',
  name: 'Ali bin Abu',
  email: 'alilabu@school.edu.my',
  role: UserRole.teacher,
  classIds: ['4-cemerlang', '3-bestari'],
);

/// The admin in design 11_myprofileAdmin.
const _adam = UserProfile(
  title: 'Mr.',
  name: 'Adam Manny',
  email: 'mannyadam@school.edu.my',
  role: UserRole.admin,
);

const _classes = [
  SchoolClass(id: '3-bestari', name: '3 Bestari', teacherId: _uid),
  SchoolClass(id: '4-cemerlang', name: '4 Cemerlang', teacherId: _uid),
  SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't2'),
];

const _teacherSettings = [
  'Personal Information',
  'Homeroom Class',
  'Class Reminders',
  'Accessibility',
  'Language',
  'Help',
  'FAQs',
];
const _adminSettings = [
  'Personal Information',
  'Accessibility',
  'Language',
  'Help',
  'FAQs',
];

const _groups = ['Account', 'Settings', 'Support'];

/// [ProfileScreen] inside a tab-like scaffold, as the shells show it.
/// A teacher reads only their own classes ([MyClassesService]), as
/// firestore.rules requires.
Widget _profileApp({
  required UserRole role,
  required FakeProfileService profiles,
  FakeClassService? classes,
  AuthService? auth,
}) {
  final all = classes ?? FakeClassService(classes: _classes);
  return MultiProvider(
    providers: [
      Provider<MyClassesService>(
        create: (_) =>
            FakeMyClassesService(classes: all, currentUid: () => _uid),
      ),
      Provider<StudentService>(
        create: (_) => FakeStudentService(classes: all, currentUid: () => _uid),
      ),
      ChangeNotifierProvider(
        create: (_) => UserProfileController(service: profiles, uid: _uid),
      ),
      // The Accessibility and Language pages read and save settings.
      ChangeNotifierProvider(
        create: (_) => AppSettingsController(
          auth: auth ?? FakeAuthService.signedIn(),
          service: InMemorySettingsService(),
        ),
      ),
    ],
    child: AuthScope(
      service: auth ?? FakeAuthService.signedIn(),
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SafeArea(child: ProfileScreen(role: role)),
        ),
      ),
    ),
  );
}

Future<void> _pumpProfile(
  WidgetTester tester, {
  UserRole role = UserRole.teacher,
  UserProfile? profile = _ali,
  FakeProfileService? profiles,
  FakeClassService? classes,
  AuthService? auth,
}) async {
  await tester.pumpWidget(
    _profileApp(
      role: role,
      profiles: profiles ?? FakeProfileService(profiles: {_uid: profile}),
      classes: classes,
      auth: auth,
    ),
  );
  // The profile, then the class names.
  await tester.pump();
  await tester.pump();
}

Finder get _scrollable => find.descendant(
  of: find.byKey(const Key('profile-scroll')),
  matching: find.byType(Scrollable),
);

/// Scrolls until [finder] is fully on screen, so a tap lands on it.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 100, scrollable: _scrollable);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Each group as one list, its heading then its rows: records holding
/// lists compare by identity, lists of strings by content.
List<List<String>> _asLists(List<(String, List<String>)> sections) => [
  for (final (heading, settings) in sections) [heading, ...settings],
];

/// The group heading [title] on the profile (not a page's title bar).
Finder _heading(String title) => find.descendant(
  of: find.byKey(const Key('profile-scroll')),
  matching: find.text(title),
);

/// Opens the Personal Information page from its row.
Future<void> _openPersonalInformation(WidgetTester tester) async {
  final row = find.byKey(const Key('setting-Personal Information'));
  await _scrollTo(tester, row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadTestFont);

  group('Teacher', () {
    testWidgets('shows the header and homeroom classes, no details list', (
      tester,
    ) async {
      await _pumpProfile(tester);

      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Encik Ali bin Abu'), findsOneWidget);
      expect(find.text('Teacher'), findsOneWidget);
      expect(find.text('AA'), findsOneWidget);
      expect(find.text('Homeroom teacher of:'), findsOneWidget);
      // Only the teacher's classes, by name.
      expect(find.text('3 Bestari'), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsOneWidget);
      expect(find.text('5 Bijak'), findsNothing);
      expect(
        tester.getTopLeft(find.text('3 Bestari')).dy,
        lessThan(tester.getTopLeft(find.text('4 Cemerlang')).dy),
      );

      // Name, email and role are on the Personal Information page, not
      // listed here, and there is no single "App Settings" group.
      expect(find.textContaining('Name:'), findsNothing);
      expect(find.textContaining('Email:'), findsNothing);
      expect(find.textContaining('Role:'), findsNothing);
      expect(find.text('App Settings'), findsNothing);
      // Not in the data model (PDPA data minimisation).
      expect(find.textContaining('Address'), findsNothing);
      expect(find.textContaining('Contact'), findsNothing);
      expect(find.textContaining('Phone'), findsNothing);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('lists the settings, including Homeroom Class', (tester) async {
      await _pumpProfile(tester);
      expect(ProfileScreen.settingsFor(UserRole.teacher), _teacherSettings);
      for (final item in _teacherSettings) {
        await _scrollTo(tester, find.byKey(Key('setting-$item')));
        expect(find.byKey(Key('setting-$item')), findsOneWidget);
      }
    });

    testWidgets('groups the settings under Account, Settings and Support', (
      tester,
    ) async {
      expect(_asLists(ProfileScreen.sectionsFor(UserRole.teacher)), [
        [
          'Account',
          'Personal Information',
          'Homeroom Class',
          'Class Reminders',
        ],
        ['Settings', 'Accessibility', 'Language'],
        ['Support', 'Help', 'FAQs'],
      ]);
      // Tall enough to show the whole list without scrolling.
      setScreen(tester, const Size(412, 1600));
      await _pumpProfile(tester);
      // Top to bottom: each heading, then its rows, then the next heading.
      final order = [
        for (final (heading, settings) in ProfileScreen.sectionsFor(
          UserRole.teacher,
        )) ...[
          _heading(heading),
          for (final item in settings) find.byKey(Key('setting-$item')),
        ],
      ];
      final tops = [for (final f in order) tester.getTopLeft(f).dy];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: '${order[i]}');
      }
    });

    testWidgets('every row has its icon and a ">"', (tester) async {
      await _pumpProfile(tester);
      for (final item in _teacherSettings) {
        final row = find.byKey(Key('setting-$item'));
        await _scrollTo(tester, row);
        expect(
          find.descendant(
            of: row,
            matching: find.byIcon(ProfileScreen.iconFor(item)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: row,
            matching: find.byIcon(Icons.chevron_right_rounded),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('leaves a gap between the title bar and the header', (
      tester,
    ) async {
      await _pumpProfile(tester);
      final bar = tester.getBottomLeft(find.byType(AppBar)).dy;
      final avatar = tester
          .getTopLeft(find.byKey(const Key('profile-avatar')))
          .dy;
      expect(avatar - bar, 24);
    });

    testWidgets('with no classes says none are assigned yet', (tester) async {
      await _pumpProfile(
        tester,
        profile: const UserProfile(
          title: 'Cik',
          name: 'Siti',
          role: UserRole.teacher,
        ),
        // No class has this teacher as its class teacher.
        classes: FakeClassService(
          classes: const [
            SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't2'),
          ],
        ),
      );
      expect(find.text('Homeroom teacher of:'), findsOneWidget);
      expect(find.text('No classes assigned yet'), findsOneWidget);
      expect(find.text('5 Bijak'), findsNothing);
    });

    testWidgets('lists the classes whose teacherId is the teacher, even '
        'when the profile has no classIds', (tester) async {
      await _pumpProfile(
        tester,
        profile: const UserProfile(name: 'Siti', role: UserRole.teacher),
      );
      expect(find.text('No classes assigned yet'), findsNothing);
      expect(find.text('3 Bestari'), findsOneWidget);
      expect(find.text('4 Cemerlang'), findsOneWidget);
      expect(find.text('5 Bijak'), findsNothing);
    });

    testWidgets('shows a teacher’s newly assigned class straight away', (
      tester,
    ) async {
      final classes = FakeClassService(
        classes: const [
          SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: 't2'),
        ],
      );
      await _pumpProfile(tester, classes: classes);
      expect(find.text('No classes assigned yet'), findsOneWidget);

      // An admin assigns the class to this teacher.
      classes.putClass(
        const SchoolClass(id: '5-bijak', name: '5 Bijak', teacherId: _uid),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('No classes assigned yet'), findsNothing);
      expect(find.text('5 Bijak'), findsOneWidget);
    });
    testWidgets('says while the class names load', (tester) async {
      await _pumpProfile(
        tester,
        classes: FakeClassService(classes: _classes)..loading = true,
      );
      expect(find.text('Loading classes…'), findsOneWidget);
    });

    testWidgets('can retry loading the class names', (tester) async {
      final classes = FakeClassService(classes: _classes)
        ..watchError = Exception('offline');
      await _pumpProfile(tester, classes: classes);
      expect(find.text('Couldn’t load your classes.'), findsOneWidget);
      expect(find.text('3 Bestari'), findsNothing);
      final retry = find.byKey(const Key('classes-retry'));
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

      classes.watchError = null;
      await tester.tap(retry);
      await tester.pump();
      await tester.pump();
      expect(find.text('Couldn’t load your classes.'), findsNothing);
      expect(find.text('3 Bestari'), findsOneWidget);
    });
  });

  group('Admin', () {
    testWidgets('has no homeroom line or Homeroom Class row', (tester) async {
      await _pumpProfile(tester, role: UserRole.admin, profile: _adam);

      expect(find.text('Mr. Adam Manny'), findsOneWidget);
      expect(find.text('Administrator'), findsOneWidget);
      expect(find.text('AM'), findsOneWidget);
      expect(find.text('Homeroom teacher of:'), findsNothing);
      expect(find.text('No classes assigned yet'), findsNothing);

      expect(ProfileScreen.settingsFor(UserRole.admin), _adminSettings);
      expect(_asLists(ProfileScreen.sectionsFor(UserRole.admin)).first, [
        'Account',
        'Personal Information',
      ]);
      await _scrollTo(tester, find.byKey(const Key('setting-FAQs')));
      expect(find.byKey(const Key('setting-Homeroom Class')), findsNothing);
      expect(find.text('Homeroom Class'), findsNothing);
    });
  });

  for (final (role, profile, settings) in [
    (UserRole.teacher, _ali, _teacherSettings),
    (UserRole.admin, _adam, _adminSettings),
  ]) {
    for (final item in settings) {
      testWidgets('${role.name}: "$item" opens its page', (tester) async {
        await _pumpProfile(tester, role: role, profile: profile);
        final row = find.byKey(Key('setting-$item'));
        await _scrollTo(tester, row);
        await tester.tap(row);
        await tester.pumpAndSettle();

        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(item)),
          findsOneWidget,
        );
        expect(find.text('$item is coming soon'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byType(ProfileScreen), findsOneWidget);
      });
    }
  }

  group('Email, on the Personal Information page', () {
    testWidgets('shows the profile’s email', (tester) async {
      await _pumpProfile(tester);
      await _openPersonalInformation(tester);
      expect(find.text('Email: alilabu@school.edu.my'), findsOneWidget);
      expect(find.text('Role: Teacher'), findsOneWidget);
    });

    testWidgets('falls back to the signed-in account’s email', (tester) async {
      await _pumpProfile(
        tester,
        profile: const UserProfile(name: 'Siti', role: UserRole.teacher),
      );
      await _openPersonalInformation(tester);
      expect(find.text('Email: $testEmail'), findsOneWidget);
    });

    testWidgets('says "Not provided" when neither has one', (tester) async {
      await _pumpProfile(
        tester,
        profile: const UserProfile(name: 'Siti', role: UserRole.teacher),
        auth: FakeAuthService(user: const AppUser(uid: _uid)),
      );
      await _openPersonalInformation(tester);
      expect(find.text('Email: Not provided'), findsOneWidget);
    });
  });

  group('Sign Out', () {
    Future<FakeAuthService> openDialog(WidgetTester tester) async {
      final auth = FakeAuthService.signedIn();
      await _pumpProfile(tester, auth: auth);
      final button = find.byKey(const Key('sign-out'));
      await _scrollTo(tester, button);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
      return auth;
    }

    testWidgets('Cancel keeps the user signed in', (tester) async {
      final auth = await openDialog(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Sign out?'), findsNothing);
      expect(auth.signOutCalls, 0);
      expect(auth.currentUser, isNotNull);
    });

    testWidgets('confirming signs the user out', (tester) async {
      final auth = await openDialog(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
      await tester.pumpAndSettle();
      expect(auth.signOutCalls, 1);
      expect(auth.currentUser, isNull);
    });
  });

  group('States', () {
    testWidgets('shows a spinner while the profile loads', (tester) async {
      final profiles = FakeProfileService(profiles: {_uid: _ali})
        ..gate = Completer<void>();
      await _pumpProfile(tester, profiles: profiles);
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading your profile'), findsOneWidget);
      expect(find.text('Encik Ali bin Abu'), findsNothing);

      profiles.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Encik Ali bin Abu'), findsOneWidget);
    });

    testWidgets('can retry after an error', (tester) async {
      final profiles = FakeProfileService(profiles: {_uid: _ali})
        ..error = Exception('offline');
      await _pumpProfile(tester, profiles: profiles);
      expect(find.text('Couldn’t load your profile'), findsOneWidget);
      expect(find.text('Encik Ali bin Abu'), findsNothing);

      profiles.error = null;
      await tester.tap(find.byKey(const Key('profile-retry')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.text('Couldn’t load your profile'), findsNothing);
      expect(find.text('Encik Ali bin Abu'), findsOneWidget);
      expect(profiles.reads, 2);
    });

    testWidgets('explains a missing profile and offers Sign Out', (
      tester,
    ) async {
      await _pumpProfile(tester, profile: null);
      expect(find.text('Profile not found'), findsOneWidget);
      expect(find.byKey(const Key('sign-out')), findsOneWidget);
      expect(find.text('Personal Information'), findsNothing);
      expect(find.text('Account'), findsNothing);
    });
  });

  group('Accessibility', () {
    testWidgets('the avatar names the user and headings are headers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpProfile(tester);

      expect(find.bySemanticsLabel('Profile of Ali bin Abu'), findsOneWidget);
      // The initials are not read out separately.
      expect(find.bySemanticsLabel('AA'), findsNothing);
      for (final heading in _groups) {
        await _scrollTo(tester, _heading(heading));
        expect(
          tester.getSemantics(_heading(heading)),
          isSemantics(label: heading, isHeader: true),
        );
      }
      semantics.dispose();
    });

    testWidgets('every settings row is at least 48 dp tall', (tester) async {
      await _pumpProfile(tester);
      for (final item in _teacherSettings) {
        final row = find.byKey(Key('setting-$item'));
        await _scrollTo(tester, row);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      }
    });

    for (final role in UserRole.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('${role.name} meets the contrast and tap target guidelines '
            'at text x$scale', (tester) async {
          final semantics = tester.ensureSemantics();
          setScreen(tester, const Size(390, 844), textScale: scale);
          await _pumpProfile(
            tester,
            role: role,
            profile: role == UserRole.teacher ? _ali : _adam,
          );
          for (var screenful = 0; screenful < 6; screenful++) {
            await expectLater(tester, meetsGuideline(textContrastGuideline));
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await tester.drag(_scrollable, const Offset(0, -500));
            await tester.pumpAndSettle();
          }
          semantics.dispose();
        });
      }
    }
  });

  group('Layout', () {
    for (final role in UserRole.values) {
      for (final size in phoneSizes) {
        for (final scale in textScales) {
          testWidgets('${role.name} has no overflow at $size, text x$scale', (
            tester,
          ) async {
            setScreen(tester, size, textScale: scale);
            await _pumpProfile(
              tester,
              role: role,
              profile: role == UserRole.teacher ? _ali : _adam,
            );
            expect(tester.takeException(), isNull);
            await tester.drag(_scrollable, const Offset(0, -6000));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('sign-out')).hitTestable(),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('state messages fit at 360x640 with text x2', (tester) async {
      setScreen(tester, const Size(360, 640), textScale: 2);
      await _pumpProfile(
        tester,
        profiles: FakeProfileService(profiles: {_uid: _ali})
          ..error = Exception('offline'),
      );
      expect(find.text('Couldn’t load your profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
