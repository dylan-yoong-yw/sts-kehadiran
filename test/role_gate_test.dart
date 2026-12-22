import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/models/app_user.dart';
import 'package:sts_kehadiran/models/school_class.dart';
import 'package:sts_kehadiran/models/user_profile.dart';
import 'package:sts_kehadiran/screens/admin/admin_shell.dart';
import 'package:sts_kehadiran/screens/auth/account_status_screens.dart';
import 'package:sts_kehadiran/screens/auth/auth_gate.dart';
import 'package:sts_kehadiran/screens/auth/login_screen.dart';
import 'package:sts_kehadiran/screens/teacher/teacher_shell.dart';
import 'package:sts_kehadiran/state/user_profile_controller.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_profile_service.dart';
import 'helpers/test_app.dart';

/// The fake auth service signs [testEmail] in with this uid.
const _uid = 'teacher-1';

const _signedIn = AppUser(uid: _uid, email: testEmail);

void _expectTeacher() {
  expect(find.byType(TeacherShell), findsOneWidget);
  expect(find.byType(AdminShell), findsNothing);
  expect(find.byType(AccountNotSetUpScreen), findsNothing);
}

void _expectAdmin() {
  expect(find.byType(AdminShell), findsOneWidget);
  expect(find.byType(TeacherShell), findsNothing);
  expect(find.byType(AccountNotSetUpScreen), findsNothing);
}

void _expectNotSetUp() {
  expect(find.byType(AccountNotSetUpScreen), findsOneWidget);
  expect(find.text('Account not set up'), findsOneWidget);
  expect(find.text('Signed in as $testEmail'), findsOneWidget);
  expect(find.byType(TeacherShell), findsNothing);
  expect(find.byType(AdminShell), findsNothing);
}

/// Lets a profile update travel through the stream and be shown.
Future<void> _deliver(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('A teacher sees the teacher interface', (tester) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: teacherLeong}),
    );
    _expectTeacher();
    expect(find.text('Hello, Mr. Leong'), findsOneWidget);
    expect(find.text('Take Attendance'), findsOneWidget);
  });

  testWidgets('A teacher with no classes sees "No classes assigned yet"', (
    tester,
  ) async {
    final profiles = FakeProfileService(
      profiles: {
        _uid: const UserProfile(
          title: 'Ms.',
          name: 'Aina',
          role: UserRole.teacher,
        ),
      },
    );
    final classes = FakeClassService();
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: profiles,
      classes: classes,
    );
    _expectTeacher();
    expect(find.text('Hello, Ms. Aina'), findsOneWidget);
    expect(find.text('Today’s Attendance'), findsOneWidget);
    expect(find.text('No classes assigned yet'), findsOneWidget);
    expect(find.text('Take Attendance'), findsNothing);
    // The sample schedule card stays until timetables are stored.
    expect(find.text('Today’s Schedule'), findsOneWidget);

    // Classes assigned by an admin appear without signing in again.
    classes.putClass(
      const SchoolClass(id: '1-amanah', name: '1 Amanah', teacherId: _uid),
    );
    await _deliver(tester);
    expect(find.text('No classes assigned yet'), findsNothing);
    expect(find.text('1 Amanah'), findsOneWidget);
    expect(find.text('Take Attendance'), findsOneWidget);
  });

  testWidgets('An admin sees the admin interface', (tester) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: adminAdam}),
    );
    _expectAdmin();
    expect(find.text('Hello, Mr. Adam'), findsOneWidget);
    expect(find.text('Today’s agenda'), findsOneWidget);
    expect(find.text('Take Attendance'), findsNothing);
  });

  testWidgets('An admin without a name is greeted as "Admin"', (tester) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(
        profiles: {_uid: const UserProfile(role: UserRole.admin)},
      ),
    );
    expect(find.text('Hello, Admin'), findsOneWidget);
  });

  testWidgets('A missing profile shows "Account not set up"', (tester) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: null}),
    );
    _expectNotSetUp();
  });

  testWidgets('A profile without a known role shows "Account not set up"', (
    tester,
  ) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(
        profiles: {_uid: const UserProfile(title: 'Mr.', name: 'Adam')},
      ),
    );
    _expectNotSetUp();
  });

  testWidgets('"Account not set up" signs out straight away', (tester) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: null}),
    );
    final signOut = find.byKey(const Key('sign-out'));
    expect(tester.getSize(signOut).height, greaterThanOrEqualTo(48));
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  group('No loading screen', () {
    final email = find.byKey(const Key('login-email'));
    final password = find.byKey(const Key('login-password'));
    final submit = find.byKey(const Key('login-submit'));
    final spinner = find.descendant(
      of: submit,
      matching: find.byType(CircularProgressIndicator),
    );

    Future<void> logIn(WidgetTester tester) async {
      await tester.enterText(email, testEmail);
      await tester.enterText(password, testPassword);
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await _deliver(tester);
    }

    testWidgets('after Log In the button spins until the home screen opens', (
      tester,
    ) async {
      final profiles = FakeProfileService(profiles: {_uid: adminAdam})
        ..gate = Completer<void>();
      final auth = FakeAuthService();
      await pumpApp(tester, auth, profiles: profiles);
      await logIn(tester);

      expect(auth.currentUser, isNotNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(spinner, findsOneWidget);
      // What was typed stays while the account loads.
      expect(find.text(testEmail), findsOneWidget);
      expect(find.byType(AppStartScreen), findsNothing);
      expect(find.byType(AdminShell), findsNothing);

      profiles.gate!.complete();
      await _deliver(tester);
      _expectAdmin();
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('an account that does not load in time signs out and says '
        'so on the login screen', (tester) async {
      final profiles = FakeProfileService(profiles: {_uid: teacherLeong})
        ..gate = Completer<void>();
      final auth = FakeAuthService();
      await pumpApp(tester, auth, profiles: profiles);
      await logIn(tester);
      expect(spinner, findsOneWidget);

      await tester.pump(UserProfileController.defaultLoadTimeout);
      await tester.pumpAndSettle();
      expect(auth.currentUser, isNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(spinner, findsNothing);
      expect(find.text(AuthGate.loadFailedMessage), findsOneWidget);
      expect(find.text(testEmail), findsOneWidget);
      expect(find.byType(AccountErrorScreen), findsNothing);

      // Logging in again works once the account loads.
      profiles.gate = null;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      _expectTeacher();
    });

    testWidgets('an unreadable account signs out and says so on the login '
        'screen', (tester) async {
      final profiles = FakeProfileService(
        profiles: {_uid: teacherLeong},
        error: Exception('unavailable'),
      );
      final auth = FakeAuthService();
      await pumpApp(tester, auth, profiles: profiles);
      await logIn(tester);
      await tester.pumpAndSettle();

      expect(auth.currentUser, isNull);
      expect(find.text(AuthGate.loadFailedMessage), findsOneWidget);
      expect(find.byType(AccountErrorScreen), findsNothing);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    });

    testWidgets('an account without a profile still shows "Account not set '
        'up" after Log In', (tester) async {
      final auth = FakeAuthService();
      await pumpApp(
        tester,
        auth,
        profiles: FakeProfileService(profiles: {_uid: null}),
      );
      await logIn(tester);
      await tester.pumpAndSettle();
      _expectNotSetUp();
    });

    testWidgets('the error is not shown again after signing out normally', (
      tester,
    ) async {
      final profiles = FakeProfileService(
        profiles: {_uid: teacherLeong},
        error: Exception('unavailable'),
      );
      final auth = FakeAuthService();
      await pumpApp(tester, auth, profiles: profiles);
      await logIn(tester);
      await tester.pumpAndSettle();
      expect(find.text(AuthGate.loadFailedMessage), findsOneWidget);

      profiles.error = null;
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      _expectTeacher();
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text(AuthGate.loadFailedMessage), findsNothing);
      expect(spinner, findsNothing);
    });

    testWidgets('opening the app signed in shows a plain screen until the '
        'profile arrives', (tester) async {
      final profiles = FakeProfileService(profiles: {_uid: adminAdam})
        ..gate = Completer<void>();
      await pumpApp(
        tester,
        FakeAuthService(user: _signedIn),
        profiles: profiles,
      );
      expect(find.byType(AppStartScreen), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('Loading'), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(AdminShell), findsNothing);

      profiles.gate!.complete();
      await _deliver(tester);
      _expectAdmin();
    });

    testWidgets('opening the app signed in, a profile that does not load in '
        'time shows the error screen, until it arrives', (tester) async {
      final profiles = FakeProfileService(profiles: {_uid: teacherLeong})
        ..gate = Completer<void>();
      final auth = FakeAuthService(user: _signedIn);
      await pumpApp(tester, auth, profiles: profiles);

      await tester.pump(UserProfileController.defaultLoadTimeout);
      await tester.pump();
      expect(find.byType(AccountErrorScreen), findsOneWidget);
      expect(auth.currentUser, isNotNull);

      profiles.gate!.complete();
      await _deliver(tester);
      _expectTeacher();
    });
  });

  testWidgets('An unreadable profile shows an error that can be retried', (
    tester,
  ) async {
    final profiles = FakeProfileService(
      profiles: {_uid: teacherLeong},
      error: Exception('unavailable'),
    );
    await pumpApp(tester, FakeAuthService(user: _signedIn), profiles: profiles);
    expect(find.byType(AccountErrorScreen), findsOneWidget);
    expect(find.text('Couldn’t load your account'), findsOneWidget);
    expect(find.byType(TeacherShell), findsNothing);
    expect(tester.takeException(), isNull);

    profiles
      ..error = null
      ..gate = Completer<void>();
    final retry = find.text('Try again');
    expect(
      tester.getSize(find.widgetWithText(FilledButton, 'Try again')).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(retry);
    await _deliver(tester);
    // The error screen stays, its button spinning, while it reads again.
    expect(find.byType(AccountErrorScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    profiles.gate!.complete();
    await _deliver(tester);
    expect(profiles.reads, 2);
    _expectTeacher();
  });

  testWidgets('A role change in Firestore takes effect immediately', (
    tester,
  ) async {
    final profiles = FakeProfileService(profiles: {_uid: teacherLeong});
    await pumpApp(tester, FakeAuthService(user: _signedIn), profiles: profiles);
    _expectTeacher();

    profiles.update(_uid, adminAdam);
    await _deliver(tester);
    _expectAdmin();

    profiles.update(_uid, const UserProfile(name: 'Adam', role: null));
    await _deliver(tester);
    _expectNotSetUp();

    profiles.update(_uid, teacherLeong);
    await _deliver(tester);
    _expectTeacher();
    // Only one read: the change arrived through the open stream.
    expect(profiles.reads, 1);
  });

  testWidgets('Signing in through the login screen routes an admin', (
    tester,
  ) async {
    await pumpApp(
      tester,
      FakeAuthService(),
      profiles: FakeProfileService(profiles: {_uid: adminAdam}),
    );
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.enterText(find.byKey(const Key('login-email')), testEmail);
    await tester.enterText(
      find.byKey(const Key('login-password')),
      testPassword,
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    _expectAdmin();
    expect(find.text('Hello, Mr. Adam'), findsOneWidget);
  });

  testWidgets('Signing out of the admin interface returns to login', (
    tester,
  ) async {
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: adminAdam}),
    );
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await scrollToSignOut(tester);
    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AdminShell), findsNothing);
  });

  testWidgets('Signing out forgets the class chosen in Student Management', (
    tester,
  ) async {
    final classField = find.byKey(const Key('student-class-field'));
    final studentList = find.byKey(const Key('view-student-list'));
    await pumpApp(
      tester,
      FakeAuthService(user: _signedIn),
      profiles: FakeProfileService(profiles: {_uid: adminAdam}),
    );
    await tester.tap(find.text('Classes'));
    await tester.pumpAndSettle();
    await tester.tap(studentList);
    await tester.pumpAndSettle();
    await tester.tap(classField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 Bijak'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a class to see its students.'), findsNothing);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await scrollToSignOut(tester);
    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('login-email')), testEmail);
    await tester.enterText(
      find.byKey(const Key('login-password')),
      testPassword,
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    _expectAdmin();

    // The Classes tab starts again at its menu.
    await tester.tap(find.text('Classes'));
    await tester.pumpAndSettle();
    expect(studentList, findsOneWidget);
    expect(classField, findsNothing);
    await tester.tap(studentList);
    await tester.pumpAndSettle();
    expect(find.text('Choose a class to see its students.'), findsOneWidget);
  });

  for (final size in phoneSizes) {
    testWidgets('"No classes assigned yet" has no overflow at $size, text x2', (
      tester,
    ) async {
      setScreen(tester, size, textScale: 2);
      await pumpApp(
        tester,
        FakeAuthService(user: _signedIn),
        profiles: FakeProfileService(
          profiles: {_uid: const UserProfile(role: UserRole.teacher)},
        ),
        classes: FakeClassService(),
      );
      expect(find.byKey(const Key('no-classes')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Account screens have no overflow at $size, text x2', (
      tester,
    ) async {
      setScreen(tester, size, textScale: 2);
      final profiles = FakeProfileService(profiles: {_uid: null});
      await pumpApp(
        tester,
        FakeAuthService(user: _signedIn),
        profiles: profiles,
      );
      _expectNotSetUp();
      expect(tester.takeException(), isNull);
    });
  }
}
