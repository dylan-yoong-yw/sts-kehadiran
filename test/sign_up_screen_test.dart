import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/screens/auth/login_screen.dart';
import 'package:sts_kehadiran/screens/auth/sign_up_screen.dart';
import 'package:sts_kehadiran/screens/teacher/teacher_shell.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/sign_up_service.dart';
import 'package:sts_kehadiran/widgets/accent_marks.dart';
import 'package:sts_kehadiran/widgets/auth_background.dart';

import 'fakes/fake_auth_service.dart';
import 'fakes/fake_class_service.dart';
import 'fakes/fake_profile_service.dart';
import 'helpers/test_app.dart';

final _title = find.byKey(const Key('sign-up-title'));
final _name = find.byKey(const Key('sign-up-name'));
final _email = find.byKey(const Key('sign-up-email'));
final _password = find.byKey(const Key('sign-up-password'));
final _confirm = find.byKey(const Key('sign-up-confirm-password'));
final _submit = find.byKey(const Key('sign-up-submit'));
final _progress = find.byKey(const Key('sign-up-progress'));
final _error = find.byKey(const Key('sign-up-error'));
final _logIn = find.byKey(const Key('sign-up-login'));
final _scroll = find.byKey(const Key('sign-up-scroll'));

/// The area between the waves that the form scrolls in.
Rect _band(WidgetTester tester) => tester.getRect(_scroll);

double _scrollRange(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _scroll, matching: find.byType(Scrollable)).first,
    )
    .position
    .maxScrollExtent;

const _newEmail = 'aina@school.edu.my';
const _newPassword = 'secret123';

/// Opens the app signed out, with no profile for a new uid, and taps
/// "Sign up" on the login screen.
Future<(FakeAuthService, FakeProfileService)> _openSignUp(
  WidgetTester tester,
) async {
  final auth = FakeAuthService();
  final profiles = FakeProfileService(defaultProfile: null);
  // A new teacher is class teacher of no class.
  await pumpApp(tester, auth, profiles: profiles, classes: FakeClassService());
  final link = find.byKey(const Key('login-sign-up'));
  await tester.ensureVisible(link);
  await tester.tap(link);
  await tester.pumpAndSettle();
  expect(find.byType(SignUpScreen), findsOneWidget);
  return (auth, profiles);
}

Future<void> _chooseTitle(WidgetTester tester, String title) async {
  await tester.ensureVisible(_title);
  await tester.tap(_title);
  await tester.pumpAndSettle();
  await tester.tap(find.text(title).last);
  await tester.pumpAndSettle();
}

Future<void> _fill(
  WidgetTester tester, {
  String? title = 'Ms.',
  String name = 'Aina Binti Ali',
  String email = _newEmail,
  String password = _newPassword,
  String? confirm,
}) async {
  if (title != null) await _chooseTitle(tester, title);
  await tester.enterText(_name, name);
  await tester.enterText(_email, email);
  await tester.enterText(_password, password);
  await tester.enterText(_confirm, confirm ?? password);
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.ensureVisible(_submit);
  await tester.pumpAndSettle();
  await tester.tap(_submit);
  await tester.pump();
}

EditableText _editable(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );

void main() {
  setUpAll(() async {
    final font = FontLoader('Roboto');
    font.addFont(
      File('test/fixtures/fonts/Roboto-Regular.ttf')
          .readAsBytes()
          .then(ByteData.sublistView),
    );
    await font.load();
  });

  testWidgets('Shows the sign-up form with the four titles', (tester) async {
    await _openSignUp(tester);
    // "Create Account" is both the heading and the button.
    expect(
      tester.widget<Text>(find.byKey(const Key('sign-up-heading'))).data,
      'Create Account',
    );
    expect(
      find.descendant(of: _submit, matching: find.text('Create Account')),
      findsOneWidget,
    );
    expect(find.textContaining('school admin'), findsNothing);
    for (final label in [
      'Title',
      'Full Name',
      'Email',
      'Password',
      'Confirm Password',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('At least 8 characters'), findsOneWidget);

    await tester.tap(_title);
    await tester.pumpAndSettle();
    for (final title in ['Mr.', 'Ms.', 'Mdm.', 'Dr.']) {
      expect(find.text(title), findsWidgets, reason: title);
    }
  });

  testWidgets('An empty form shows every required-field error', (tester) async {
    final (auth, _) = await _openSignUp(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Please choose your title.'), findsOneWidget);
    expect(find.text('Please enter your full name.'), findsOneWidget);
    expect(find.text('Please enter your email.'), findsOneWidget);
    expect(find.text('Please enter a password.'), findsOneWidget);
    expect(find.text('Please confirm your password.'), findsOneWidget);
    expect(auth.createdAccounts, isEmpty);
  });

  testWidgets('Rejects a bad email, a short password and a mismatch', (
    tester,
  ) async {
    final (auth, _) = await _openSignUp(tester);
    await _fill(
      tester,
      email: 'aina@school',
      password: 'short',
      confirm: 'different',
    );
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(auth.createdAccounts, isEmpty);
  });

  testWidgets('The keyboard next key moves field to field and backspace '
      'still deletes', (tester) async {
    // Regression: "next" on Password used to land on the show/hide button,
    // where typing and backspace did nothing.
    await _openSignUp(tester);
    bool focused(Finder field) =>
        _editable(tester, field).focusNode.hasPrimaryFocus;

    await tester.ensureVisible(_name);
    await tester.tap(_name);
    await tester.pump();
    for (final (from, to) in [
      (_name, _email),
      (_email, _password),
      (_password, _confirm),
    ]) {
      await tester.enterText(from, 'abcd');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(focused(to), isTrue, reason: '$from -> $to');
    }
    await tester.enterText(_confirm, 'abcd');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(_editable(tester, _confirm).controller.text, 'abc');

    // Back in Password, backspace deletes too.
    await tester.tap(_password);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(_editable(tester, _password).controller.text, 'abc');
  });

  testWidgets('Each password field has its own show/hide toggle', (
    tester,
  ) async {
    await _openSignUp(tester);
    expect(_editable(tester, _password).obscureText, isTrue);
    expect(_editable(tester, _confirm).obscureText, isTrue);

    await tester.ensureVisible(find.byTooltip('Show password'));
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(_editable(tester, _password).obscureText, isFalse);
    expect(_editable(tester, _confirm).obscureText, isTrue);

    await tester.ensureVisible(find.byTooltip('Show confirm password'));
    await tester.tap(find.byTooltip('Show confirm password'));
    await tester.pump();
    expect(_editable(tester, _confirm).obscureText, isFalse);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(_editable(tester, _password).obscureText, isTrue);
    expect(_editable(tester, _confirm).obscureText, isFalse);

    await tester.tap(find.byTooltip('Hide confirm password'));
    await tester.pump();
    expect(_editable(tester, _confirm).obscureText, isTrue);
  });

  testWidgets('"Create Account" is full width and as tall as the fields', (
    tester,
  ) async {
    await _openSignUp(tester);
    final button = tester.getRect(_submit);
    for (final field in [_title, _name, _email, _confirm]) {
      final rect = tester.getRect(field);
      expect(button.height, moreOrLessEquals(rect.height), reason: '$field');
      expect(button.width, moreOrLessEquals(rect.width), reason: '$field');
    }
  });

  testWidgets('Shows a spinner while creating the account, then opens the '
      'teacher interface with no classes', (tester) async {
    final (auth, profiles) = await _openSignUp(tester);
    auth.createAccountGate = Completer<void>();
    await _fill(tester);
    await _tapSubmit(tester);

    expect(_progress, findsOneWidget);
    expect(
      find.descendant(of: _submit, matching: find.text('Create Account')),
      findsNothing,
    );
    expect(tester.widget<FilledButton>(_submit).onPressed, isNull);
    final emailField = tester.widget<TextField>(
      find.descendant(of: _email, matching: find.byType(TextField)),
    );
    expect(emailField.enabled, isFalse);
    // Tapping again while busy does not create a second account.
    await tester.tap(_submit, warnIfMissed: false);
    await tester.pump();

    auth.createAccountGate!.complete();
    await tester.pumpAndSettle();

    expect(auth.createdAccounts, [_newEmail]);
    expect(profiles.created[auth.newUid]?['role'], 'teacher');
    expect(profiles.created[auth.newUid]?['classIds'], isEmpty);
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.byType(TeacherShell), findsOneWidget);
    expect(find.text('Hello, Ms. Aina Binti Ali'), findsOneWidget);
    expect(find.text('No classes assigned yet'), findsOneWidget);
    expect(find.text('Take Attendance'), findsNothing);
  });

  testWidgets('A sign-up error is shown and the form can be retried', (
    tester,
  ) async {
    final (auth, _) = await _openSignUp(tester);
    auth.createAccountError = const AuthException(
      'An account with this email already exists. Try logging in instead.',
    );
    await _fill(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(_error, findsOneWidget);
    expect(
      find.text(
        'An account with this email already exists. Try logging in instead.',
      ),
      findsOneWidget,
    );
    expect(_progress, findsNothing);
    expect(tester.widget<FilledButton>(_submit).onPressed, isNotNull);
    expect(find.byType(SignUpScreen), findsOneWidget);

    auth.createAccountError = null;
    await _tapSubmit(tester);
    await tester.pumpAndSettle();
    expect(find.byType(TeacherShell), findsOneWidget);
  });

  testWidgets('A failed profile write removes the account and says so', (
    tester,
  ) async {
    final (auth, profiles) = await _openSignUp(tester);
    profiles.createError = Exception('[cloud_firestore/permission-denied]');
    await _fill(tester);
    await _tapSubmit(tester);
    await tester.pumpAndSettle();

    expect(find.text(SignUpService.profileFailedMessage), findsOneWidget);
    expect(find.textContaining('cloud_firestore'), findsNothing);
    expect(auth.deletedUids, [auth.newUid]);
    expect(auth.currentUser, isNull);
    expect(find.byType(SignUpScreen), findsOneWidget);

    final link = find.byKey(const Key('sign-up-login'));
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(TeacherShell), findsNothing);
  });

  testWidgets('"Log In" returns to the login screen', (tester) async {
    await _openSignUp(tester);
    final link = find.byKey(const Key('sign-up-login'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  // Like login, the form fits without scrolling on normal phones; it only
  // scrolls when it must (small phones, large text, keyboard open).
  for (final size in [
    const Size(390, 844),
    const Size(411.4, 914.3), // Android Studio "Medium Phone"
    const Size(412, 915),
  ]) {
    testWidgets('No scrolling at $size', (tester) async {
      tester.view.devicePixelRatio = 2.625;
      tester.view.physicalSize = size * 2.625;
      // Status bar and gesture bar, 24 dp each.
      tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
      addTearDown(tester.view.reset);
      await _openSignUp(tester);
      expect(_scrollRange(tester), 0);
    });
  }

  testWidgets('All five error messages fit without scrolling on a Medium '
      'Phone (411 x 914)', (tester) async {
    tester.view.devicePixelRatio = 2.625;
    tester.view.physicalSize = const Size(411.4, 914.3) * 2.625;
    tester.view.padding = const FakeViewPadding(top: 63, bottom: 63);
    addTearDown(tester.view.reset);
    await _openSignUp(tester);
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(find.text('Please choose your title.'), findsOneWidget);
    expect(find.text('Please confirm your password.'), findsOneWidget);
    expect(_scrollRange(tester), 0);
  });

  for (final size in phoneSizes) {
    for (final scale in textScales) {
      testWidgets('No overflow at $size, text x$scale, with errors shown', (
        tester,
      ) async {
        setScreen(tester, size, textScale: scale);
        await _openSignUp(tester);
        await _tapSubmit(tester);
        await tester.pumpAndSettle();
        expect(find.text('Please enter your full name.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Text never sits on a wave: the form is clipped to the band
        // between the waves, and the heading (top of the scroll) and the
        // footer (end of the scroll) sit inside it.
        final band = _band(tester);
        expect(
          band.top,
          greaterThanOrEqualTo(
            AuthWavesPainter.topDepthAt(AppSpacing.screen, size),
          ),
        );
        expect(
          band.bottom,
          lessThanOrEqualTo(
            size.height - AuthWavesPainter.bottomDepth(size.height),
          ),
        );
        expect(
          tester.widget<SingleChildScrollView>(_scroll).clipBehavior,
          isNot(Clip.none),
        );
        await tester.drag(_scroll, const Offset(0, 3000));
        await tester.pumpAndSettle();
        final heading = tester.getRect(
          find.byKey(const Key('sign-up-heading')),
        );
        expect(heading.top, greaterThanOrEqualTo(band.top));
        expect(heading.left, greaterThanOrEqualTo(AppSpacing.screen));
        await tester.drag(_scroll, const Offset(0, -3000));
        await tester.pumpAndSettle();
        final footer = tester.getRect(find.byKey(const Key('sign-up-footer')));
        expect(footer.bottom, lessThanOrEqualTo(band.bottom));
        expect(_logIn.hitTestable(), findsOneWidget);
      });
    }
  }

  testWidgets('Open keyboard does not overflow and the form scrolls', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 640));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _openSignUp(tester);
    await tester.showKeyboard(_confirm);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(
      find.byKey(const Key('sign-up-scroll')),
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(_submit).bottom, lessThanOrEqualTo(640 - 300));
    expect(_logIn.hitTestable(), findsOneWidget);
  });

  group('Accessibility', () {
    testWidgets('each field is announced by its label', (tester) async {
      final semantics = tester.ensureSemantics();
      await _openSignUp(tester);
      for (final (field, label) in [
        (_name, 'Full Name'),
        (_email, 'Email'),
        (_password, 'Password'),
        (_confirm, 'Confirm Password'),
      ]) {
        final node = tester.getSemantics(
          find.descendant(of: field, matching: find.byType(EditableText)),
        );
        expect(node.label, contains(label), reason: label);
        expect(node.flagsCollection.isTextField, isTrue, reason: label);
      }
      expect(find.bySemanticsLabel(RegExp('Title')), findsWidgets);
      // The password rule is read out with the password field.
      expect(find.bySemanticsLabel(RegExp('At least 8 characters')), findsOne);
      semantics.dispose();
    });

    testWidgets('waves and accent marks are decoration only', (tester) async {
      await _openSignUp(tester);
      // Accent marks are hidden from screen readers.
      final accent = find.byType(AccentMarks);
      expect(accent, findsOneWidget);
      expect(
        find.descendant(of: accent, matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
      // The waves are fixed in the background, like on login (hidden from
      // screen readers, ignoring taps), never inside the scrolling form;
      // sign-up has no corner icons.
      final scenery = find.descendant(
        of: find.byType(SignUpScreen),
        matching: find.byKey(const Key('auth-scenery')),
      );
      expect(tester.widget<ExcludeSemantics>(scenery).excluding, isTrue);
      final waves = find.descendant(
        of: scenery,
        matching: find.byKey(const Key('auth-waves')),
      );
      expect(
        tester.widget<CustomPaint>(waves).painter,
        isA<AuthWavesPainter>(),
      );
      expect(
        find.descendant(of: _scroll, matching: find.byType(AuthBackground)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _scroll,
          matching: find.byKey(const Key('auth-waves')),
        ),
        findsNothing,
      );
      expect(find.byIcon(Icons.calendar_month_outlined), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('meets tap target, label and contrast guidelines '
          'at text x$scale', (tester) async {
        final semantics = tester.ensureSemantics();
        setScreen(tester, const Size(390, 844), textScale: scale);
        await _openSignUp(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }

    testWidgets('field errors use the theme error colour', (tester) async {
      // AppColors.error is checked for 4.5:1 against both background
      // colours and the field fill in theme_test.dart.
      await _openSignUp(tester);
      await _tapSubmit(tester);
      await tester.pumpAndSettle();
      for (final message in [
        'Please choose your title.',
        'Please enter your full name.',
        'Please enter your email.',
        'Please enter a password.',
        'Please confirm your password.',
      ]) {
        final text = tester.widget<Text>(find.text(message));
        expect(text.style?.color, AppColors.error, reason: message);
      }
    });
  });
}
