import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/user_profile.dart';
import '../../services/my_classes_service.dart';
import '../../state/user_profile_controller.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/sign_out_button.dart';
import '../teacher/homeroom_class_screen.dart';
import 'settings/accessibility_screen.dart';
import 'settings/class_reminders_screen.dart';
import 'settings/faq_screen.dart';
import 'settings/help_screen.dart';
import 'settings/language_screen.dart';
import 'settings/personal_information_screen.dart';

/// "My Profile", the last tab of both `TeacherShell` and `AdminShell`
/// (designs 7_myprofile and 11_myprofileAdmin).
///
/// Shows the signed-in user's `users/{uid}` document from the
/// [UserProfileController], and for a teacher the names of their classes
/// from the [MyClassesService] (their own classes, as firestore.rules
/// allows a teacher). Only the fields in our data model are shown: no
/// address, phone number or photo (PDPA data minimisation).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.role});

  /// The interface this screen is shown in. Decides whether the homeroom
  /// classes and the "Homeroom Class" setting appear.
  final UserRole role;

  /// The settings rows for [role], in their groups and in order: each
  /// group's heading and rows. Admins have no homeroom class, and their
  /// Help and FAQs are about admin work.
  static List<(String, List<String>)> sectionsFor(UserRole role) => [
    (
      'Account',
      [
        PersonalInformationScreen.title,
        if (role == UserRole.teacher) ...[
          HomeroomClassScreen.title,
          ClassRemindersScreen.title,
        ],
      ],
    ),
    ('Settings', [AccessibilityScreen.title, LanguageScreen.title]),
    ('Support', [HelpScreen.title, FaqScreen.title]),
  ];

  /// Every settings row for [role], in order: [sectionsFor] without its
  /// headings.
  static List<String> settingsFor(UserRole role) => [
    for (final (_, settings) in sectionsFor(role)) ...settings,
  ];

  /// The outline icon at the start of a settings row.
  static IconData iconFor(String setting) => switch (setting) {
    PersonalInformationScreen.title => Icons.person_outline_rounded,
    HomeroomClassScreen.title => Icons.school_outlined,
    ClassRemindersScreen.title => Icons.notifications_none_rounded,
    AccessibilityScreen.title => Icons.accessibility_new_rounded,
    LanguageScreen.title => Icons.language_rounded,
    HelpScreen.title => Icons.help_outline_rounded,
    FaqScreen.title => Icons.quiz_outlined,
    _ => throw ArgumentError.value(setting, 'setting', 'Unknown setting'),
  };

  /// The page a row of [settingsFor] opens.
  static Widget pageFor(String setting, UserRole role) => switch (setting) {
    PersonalInformationScreen.title => PersonalInformationScreen(role: role),
    HomeroomClassScreen.title => const HomeroomClassScreen(),
    ClassRemindersScreen.title => const ClassRemindersScreen(),
    AccessibilityScreen.title => const AccessibilityScreen(),
    LanguageScreen.title => const LanguageScreen(),
    HelpScreen.title => HelpScreen(role: role),
    FaqScreen.title => FaqScreen(role: role),
    _ => throw ArgumentError.value(setting, 'setting', 'Unknown setting'),
  };

  /// "Teacher" or "Administrator".
  static String roleLabel(UserRole role) => switch (role) {
    UserRole.teacher => 'Teacher',
    UserRole.admin => 'Administrator',
  };

  /// Up to two capital letters for the avatar: the first letters of the
  /// first and last words of [name], e.g. "Ali bin Abu" → "AA".
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return '';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<UserProfileController>();
    final profile = controller.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionAppBar(title: 'My Profile'),
        Expanded(
          child: switch (controller.status) {
            ProfileStatus.loading => const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading your profile',
              ),
            ),
            ProfileStatus.error => _StateMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Couldn’t load your profile',
              message: 'Check your internet connection and try again.',
              action: GradientButton(
                key: const Key('profile-retry'),
                label: 'Try again',
                icon: Icons.refresh_rounded,
                onPressed: controller.retry,
              ),
            ),
            ProfileStatus.missing => const _StateMessage(
              icon: Icons.manage_accounts_rounded,
              title: 'Profile not found',
              message:
                  'Your account has no profile yet. Please ask the school '
                  'administrator to set it up.',
              action: SignOutButton(),
            ),
            ProfileStatus.loaded => _ProfileBody(profile: profile!, role: role),
          },
        ),
      ],
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile, required this.role});

  final UserProfile profile;
  final UserRole role;

  /// Space between the title bar and the profile header.
  static const topGap = 24.0;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          key: const Key('profile-scroll'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            topGap,
            AppSpacing.screen,
            32,
          ),
          children: [
            _ProfileHeader(profile: profile, role: role),
            // Name, email and role are on the Personal Information page;
            // the header already shows the name and role.
            for (final (heading, settings) in ProfileScreen.sectionsFor(
              role,
            )) ...[
              const SizedBox(height: 32),
              _GroupHeading(heading),
              for (final (i, item) in settings.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: _SettingsRow.textStart,
                    color: AppColors.divider,
                  ),
                _SettingsRow(item, role: role),
              ],
            ],
            const SizedBox(height: 40),
            const Center(child: SignOutButton()),
          ],
        ),
      ),
    );
  }
}

/// The avatar, name, role and (for a teacher) homeroom classes.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile, required this.role});

  final UserProfile profile;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final roleLabel = ProfileScreen.roleLabel(role);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Avatar(key: const Key('profile-avatar'), name: profile.name),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.displayName ?? roleLabel,
                style: text.titleMedium?.copyWith(color: AppColors.navy),
              ),
              const SizedBox(height: 2),
              Text(
                roleLabel,
                style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
              ),
              if (role == UserRole.teacher) ...[
                const SizedBox(height: 12),
                Text(
                  'Homeroom teacher of:',
                  style: text.titleSmall?.copyWith(color: AppColors.navy),
                ),
                const SizedBox(height: 2),
                const _HomeroomClasses(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A circle with the user's initials; there is no photo.
class _Avatar extends StatelessWidget {
  const _Avatar({super.key, required this.name});

  final String? name;

  static const size = 72.0;

  @override
  Widget build(BuildContext context) {
    final name = this.name;
    final initials = name == null ? '' : ProfileScreen.initialsOf(name);
    return Semantics(
      container: true,
      label: name == null ? 'Profile' : 'Profile of $name',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.navy,
            shape: BoxShape.circle,
          ),
          // Scaled to fit the circle at any system font size.
          child: initials.isEmpty
              ? FittedBox(
                  child: Icon(Icons.person_rounded, color: AppColors.onBlue),
                )
              : FittedBox(
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: AppColors.onBlue,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The names of the teacher's classes, one per line: the classes whose
/// `teacherId` is the teacher ([MyClassesService]). That field is the
/// record of who takes a class, so the list is right even when the
/// profile's `classIds` copy is missing or out of date, and it is the only
/// class query firestore.rules allows a teacher.
class _HomeroomClasses extends StatefulWidget {
  const _HomeroomClasses();

  @override
  State<_HomeroomClasses> createState() => _HomeroomClassesState();
}

class _HomeroomClassesState extends State<_HomeroomClasses> {
  late Stream<List<SchoolClass>> _classes;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  void _watch() => _classes = context.read<MyClassesService>().watchMyClasses();

  void _retry() => setState(_watch);

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: AppColors.navy);
    return StreamBuilder<List<SchoolClass>>(
      stream: _classes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Couldn’t load your classes.',
                style: style?.copyWith(color: AppColors.errorText),
              ),
              TextButton.icon(
                key: const Key('classes-retry'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _retry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          );
        }
        final classes = snapshot.data;
        if (classes == null) {
          return Text(
            'Loading classes…',
            style: style?.copyWith(color: AppColors.navyMuted),
          );
        }
        if (classes.isEmpty) {
          return Text('No classes assigned yet', style: style);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final schoolClass in classes)
              Text(schoolClass.name, style: style),
          ],
        );
      },
    );
  }
}

/// A group's heading, e.g. "Account", with a full-width line under it.
/// Marked as a heading for screen readers.
class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Its own node, so nothing next to it is read as part of it.
      Semantics(
        container: true,
        header: true,
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: AppColors.navy),
        ),
      ),
      const SizedBox(height: 10),
      Divider(height: 1, color: AppColors.divider),
    ],
  );
}

/// A settings row: its icon, title and ">". Opens its page on top of the
/// profile.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow(this.title, {required this.role});

  final String title;
  final UserRole role;

  static const _iconWidth = 24.0;
  static const _gap = 16.0;

  /// Where the title starts, from the row's left edge: the dividers between
  /// rows start here.
  static const textStart = _iconWidth + _gap;

  /// Opens the page. Pages open above the shell, so the profile is handed
  /// on to them.
  void _open(BuildContext context) {
    final profile = context.read<UserProfileController>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<UserProfileController>.value(
          value: profile,
          child: ProfileScreen.pageFor(title, role),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
    key: Key('setting-$title'),
    contentPadding: EdgeInsets.zero,
    minTileHeight: 60,
    minLeadingWidth: _iconWidth,
    horizontalTitleGap: _gap,
    leading: Icon(
      ProfileScreen.iconFor(title),
      size: _iconWidth,
      color: AppColors.navyMuted,
    ),
    title: Text(
      title,
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: AppColors.navy),
    ),
    trailing: Icon(Icons.chevron_right_rounded, color: AppColors.navyMuted),
    onTap: () => _open(context),
  );
}

/// The loading, error and missing-profile messages, scrollable so they fit
/// at large text sizes.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(icon, size: 56, color: AppColors.blue),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(color: AppColors.navy),
                ),
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center, style: text.bodyLarge),
              const SizedBox(height: 24),
              Center(child: action),
            ],
          ),
        ),
      ),
    );
  }
}
