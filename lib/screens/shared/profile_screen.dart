import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/school_class.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/class_service.dart';
import '../../state/user_profile_controller.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/info_section.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/sign_out_button.dart';
import 'settings/accessibility_screen.dart';
import 'settings/faq_screen.dart';
import 'settings/help_screen.dart';
import 'settings/homeroom_class_screen.dart';
import 'settings/language_screen.dart';
import 'settings/personal_information_screen.dart';

/// "My Profile", the last tab of both `TeacherShell` and `AdminShell`
/// (designs 7_myprofile and 11_myprofileAdmin).
///
/// Shows the signed-in user's `users/{uid}` document from the
/// [UserProfileController], and for a teacher the names of their classes
/// from the [ClassService]. Only the fields in our data model are shown: no
/// address, phone number or photo (PDPA data minimisation).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.role});

  /// The interface this screen is shown in. Decides whether the homeroom
  /// classes and the "Homeroom Class" setting appear.
  final UserRole role;

  /// The "App Settings" rows for [role], in order. Admins have no
  /// homeroom class, and their Help and FAQs are about admin work.
  static List<String> settingsFor(UserRole role) => [
    PersonalInformationScreen.title,
    if (role == UserRole.teacher) HomeroomClassScreen.title,
    AccessibilityScreen.title,
    LanguageScreen.title,
    HelpScreen.title,
    FaqScreen.title,
  ];

  /// The page a row of [settingsFor] opens.
  static Widget pageFor(String setting, UserRole role) => switch (setting) {
    PersonalInformationScreen.title => PersonalInformationScreen(role: role),
    HomeroomClassScreen.title => const HomeroomClassScreen(),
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

  @override
  Widget build(BuildContext context) {
    // The document's email, else the signed-in account's.
    final email =
        profile.email ??
        AuthScope.maybeOf(context)?.currentUser?.email ??
        'Not provided';
    final settings = ProfileScreen.settingsFor(role);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          key: const Key('profile-scroll'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            8,
            AppSpacing.screen,
            32,
          ),
          children: [
            _ProfileHeader(profile: profile, role: role),
            const SizedBox(height: 28),
            const SectionHeading('Personal Information'),
            const SizedBox(height: 8),
            InfoLine(
              label: 'Name',
              value: profile.displayName ?? 'Not provided',
            ),
            InfoLine(label: 'Email', value: email),
            InfoLine(label: 'Role', value: ProfileScreen.roleLabel(role)),
            const SizedBox(height: 24),
            const SectionHeading('App Settings'),
            for (final (i, item) in settings.indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.divider),
              _SettingsRow(item, role: role),
            ],
            Divider(height: 1, color: AppColors.divider),
            const SizedBox(height: 32),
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
        _Avatar(name: profile.name),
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
                _HomeroomClasses(classIds: profile.classIds),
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
  const _Avatar({required this.name});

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

/// The names of the teacher's classes, one per line.
class _HomeroomClasses extends StatefulWidget {
  const _HomeroomClasses({required this.classIds});

  final List<String> classIds;

  @override
  State<_HomeroomClasses> createState() => _HomeroomClassesState();
}

class _HomeroomClassesState extends State<_HomeroomClasses> {
  Stream<List<SchoolClass>>? _classes;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  void _watch() {
    if (widget.classIds.isEmpty) return;
    _classes = context.read<ClassService>().watchClasses();
  }

  void _retry() => setState(_watch);

  @override
  void didUpdateWidget(_HomeroomClasses oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.classIds.isEmpty != widget.classIds.isEmpty) _watch();
  }

  /// The name of each of the teacher's classes, by name. A class missing
  /// from [classes] shows its id, as elsewhere in the app.
  List<String> _namesFrom(List<SchoolClass> classes) {
    final byId = {for (final c in classes) c.id: c.name};
    return [for (final id in widget.classIds) byId[id] ?? id]
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: AppColors.navy);
    final classes = _classes;
    if (widget.classIds.isEmpty || classes == null) {
      return Text('No classes assigned yet', style: style);
    }
    return StreamBuilder<List<SchoolClass>>(
      stream: classes,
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
        final data = snapshot.data;
        if (data == null) {
          return Text(
            'Loading classes…',
            style: style?.copyWith(color: AppColors.navyMuted),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final name in _namesFrom(data)) Text(name, style: style),
          ],
        );
      },
    );
  }
}

/// A row of "App Settings"; opens its page on top of the profile.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow(this.title, {required this.role});

  final String title;
  final UserRole role;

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
    minTileHeight: 56,
    title: Text(
      title,
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: AppColors.navy),
    ),
    trailing: Icon(Icons.chevron_right_rounded, color: AppColors.navy),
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
