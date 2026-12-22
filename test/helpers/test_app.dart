import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sts_kehadiran/main.dart';
import 'package:sts_kehadiran/models/user_profile.dart';
import 'package:sts_kehadiran/services/attendance_service.dart';
import 'package:sts_kehadiran/services/auth_service.dart';
import 'package:sts_kehadiran/services/class_service.dart';
import 'package:sts_kehadiran/services/profile_service.dart';
import 'package:sts_kehadiran/services/settings_service.dart';
import 'package:sts_kehadiran/services/timetable_service.dart';
import 'package:sts_kehadiran/state/user_profile_controller.dart';

import '../fakes/fake_profile_service.dart';

import 'package:sts_kehadiran/services/my_classes_service.dart';
import 'package:sts_kehadiran/services/register_service.dart';
import 'package:sts_kehadiran/services/student_service.dart';

import '../fakes/fake_attendance_service.dart';
import '../fakes/fake_my_classes_service.dart';
import '../fakes/fake_register_service.dart';
import '../fakes/fake_student_service.dart';

/// The app wired to test fakes instead of Firebase.
///
/// Without [classes], the teacher screens show the sample teacher's
/// classes whoever signs in. With them, they show the classes of
/// [classes] whose teacher is the signed-in user, as in Firestore.
MyApp testApp(
  AuthService auth, {
  ProfileService? profiles,
  InMemoryClassService? classes,
  SettingsService? settings,
}) => MyApp(
  authService: auth,
  profileService: profiles ?? FakeProfileService(),
  settingsService: settings,
  classService: classes,
  myClassesService: classes == null
      ? null
      : FakeMyClassesService(
          classes: classes,
          currentUid: () => auth.currentUser?.uid ?? '',
        ),
);

/// [child] (a shell) with the signed-in user's [profile], which its Profile
/// tab reads, as RoleGate provides it. A teacher's Profile tab also reads
/// class names: give [classes] unless a [ClassService] is already above.
/// The teacher's classes are those of [classes] whose teacher is
/// `test-user`, unless [myClasses] is given; their registers are kept in
/// [attendance], or an empty store. The timetable uses [timetable], or an
/// empty in-memory one.
Widget withProfile(
  Widget child, {
  UserProfile profile = teacherLeong,
  ClassService? classes,
  MyClassesService? myClasses,
  InMemoryAttendanceService? attendance,
  TimetableService? timetable,
}) => MultiProvider(
  providers: [
    if (classes != null) Provider<ClassService>.value(value: classes),
    if (classes is InMemoryClassService) ...[
      Provider<MyClassesService>(
        create: (_) =>
            myClasses ??
            FakeMyClassesService(
              classes: classes,
              currentUid: () => 'test-user',
            ),
      ),
      Provider<StudentService>(
        create: (_) =>
            FakeStudentService(classes: classes, currentUid: () => 'test-user'),
      ),
      Provider<RegisterService>(
        create: (_) => FakeRegisterService(
          attendance: attendance ?? FakeAttendanceService(),
          classes: classes,
          currentUid: () => 'test-user',
        ),
      ),
    ],
    Provider<TimetableService>.value(
      value: timetable ?? InMemoryTimetableService(),
    ),
    ChangeNotifierProvider(
      create: (_) => UserProfileController(
        service: FakeProfileService(defaultProfile: profile),
        uid: 'test-user',
      ),
    ),
  ],
  child: child,
);

/// Pumps the app, then one more frame so the teacher profile has loaded.
Future<void> pumpApp(
  WidgetTester tester,
  AuthService auth, {
  ProfileService? profiles,
  InMemoryClassService? classes,
}) async {
  await tester.pumpWidget(testApp(auth, profiles: profiles, classes: classes));
  await tester.pump();
  await tester.pump();
}

/// Scrolls the open Profile tab down to its Sign Out button, which a lazy
/// list only builds once it is near the screen.
Future<void> scrollToSignOut(WidgetTester tester) async {
  final button = find.byKey(const Key('sign-out'));
  await tester.scrollUntilVisible(
    button,
    200,
    scrollable: find.descendant(
      of: find.byKey(const Key('profile-scroll')),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
}

/// Phone sizes the layout must support, in logical pixels.
const phoneSizes = [Size(360, 640), Size(390, 844), Size(412, 915)];

/// System font sizes the layout must support.
const textScales = [1.0, 1.3, 2.0];

/// Simulates a phone screen of [size] with the given system font scale.
void setScreen(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
