import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/models/app_settings.dart';
import 'package:sts_kehadiran/screens/auth/account_status_screens.dart';
import 'package:sts_kehadiran/screens/auth/login_screen.dart';
import 'package:sts_kehadiran/screens/auth/sign_up_screen.dart';
import 'package:sts_kehadiran/screens/teacher/teacher_shell.dart';
import 'package:sts_kehadiran/services/settings_service.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_profile_service.dart';
import 'helpers/test_app.dart';

/// Settings in which teacher-1 (FakeAuthService's user) picked Dark.
InMemorySettingsService _darkUser() => InMemorySettingsService(
  initial: {'teacher-1': const AppSettings(themeMode: AppThemeMode.dark)},
);

/// The brightness [finder]'s screen is drawn in, from its theme and from
/// the palette that AppColors reads.
Brightness _brightnessOf(WidgetTester tester, Finder finder) {
  final theme = Theme.of(tester.element(finder));
  expect(AppPalette.current.brightness, theme.brightness);
  return theme.brightness;
}

void main() {
  tearDown(() => AppPalette.current = AppPalette.light);

  /// The phone in dark mode for this test.
  void darkPhone(WidgetTester tester) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  testWidgets('login is light on a dark phone', (tester) async {
    darkPhone(tester);
    await pumpApp(tester, FakeAuthService());
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(_brightnessOf(tester, find.byType(LoginScreen)), Brightness.light);
  });

  testWidgets('sign-up is light on a dark phone', (tester) async {
    darkPhone(tester);
    await pumpApp(tester, FakeAuthService());
    final link = find.byKey(const Key('login-sign-up'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(_brightnessOf(tester, find.byType(SignUpScreen)), Brightness.light);
  });

  testWidgets('the account screens stay light for a user who picked Dark', (
    tester,
  ) async {
    final profiles = FakeProfileService(defaultProfile: null);
    await tester.pumpWidget(
      testApp(
        FakeAuthService.signedIn(),
        profiles: profiles,
        settings: _darkUser(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AccountNotSetUpScreen), findsOneWidget);
    expect(
      _brightnessOf(tester, find.byType(AccountNotSetUpScreen)),
      Brightness.light,
    );

    // Once the administrator sets the account up, the app turns dark.
    profiles.update('teacher-1', teacherLeong);
    await tester.pumpAndSettle();
    expect(_brightnessOf(tester, find.byType(TeacherShell)), Brightness.dark);
  });

  testWidgets('the loading screen stays light for a user who picked Dark', (
    tester,
  ) async {
    final profiles = FakeProfileService()..gate = Completer<void>();
    await tester.pumpWidget(
      testApp(
        FakeAuthService.signedIn(),
        profiles: profiles,
        settings: _darkUser(),
      ),
    );
    await tester.pump();
    expect(find.byType(AccountLoadingScreen), findsOneWidget);
    expect(
      _brightnessOf(tester, find.byType(AccountLoadingScreen)),
      Brightness.light,
    );
    profiles.gate!.complete();
    await tester.pumpAndSettle();
    expect(_brightnessOf(tester, find.byType(TeacherShell)), Brightness.dark);
  });

  testWidgets('the app follows the user’s Dark, and login is light again '
      'after signing out', (tester) async {
    final auth = FakeAuthService.signedIn();
    await tester.pumpWidget(testApp(auth, settings: _darkUser()));
    await tester.pumpAndSettle();
    expect(_brightnessOf(tester, find.byType(TeacherShell)), Brightness.dark);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(_brightnessOf(tester, find.byType(LoginScreen)), Brightness.light);

    // Signing in again brings the user's Dark back.
    await auth.signIn(email: testEmail, password: testPassword);
    await tester.pumpAndSettle();
    expect(_brightnessOf(tester, find.byType(TeacherShell)), Brightness.dark);
  });

  testWidgets('on a dark phone, sign-up stays light until it closes, then '
      'the new teacher’s app follows the phone', (tester) async {
    darkPhone(tester);
    final auth = FakeAuthService();
    final profiles = FakeProfileService(defaultProfile: null);
    await pumpApp(
      tester,
      auth,
      profiles: profiles,
      classes: FakeClassService(),
    );
    final link = find.byKey(const Key('login-sign-up'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();

    final title = find.byKey(const Key('sign-up-title'));
    await tester.ensureVisible(title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ms.').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('sign-up-name')),
      'Aina Binti Ali',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-email')),
      'aina@school.edu.my',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-password')),
      'secret123',
    );
    await tester.enterText(
      find.byKey(const Key('sign-up-confirm-password')),
      'secret123',
    );
    // Hold the profile write: the new teacher is signed in by now.
    profiles.createGate = Completer<void>();
    final submit = find.byKey(const Key('sign-up-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump();
    expect(auth.currentUser, isNotNull);
    expect(_brightnessOf(tester, find.byType(SignUpScreen)), Brightness.light);

    profiles.createGate!.complete();
    // Every frame while sign-up is still showing is light.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(SignUpScreen).evaluate().isNotEmpty) {
        expect(AppPalette.current.brightness, Brightness.light);
      }
    }
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsNothing);
    expect(_brightnessOf(tester, find.byType(TeacherShell)), Brightness.dark);
  });
}
