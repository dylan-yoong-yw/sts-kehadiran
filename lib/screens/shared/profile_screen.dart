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
import '../../widgets/placeholder_page.dart';
import '../../widgets/section_app_bar.dart';
import '../../widgets/sign_out_button.dart';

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

  /// The "App Settings" rows for [role], in order.
  static List<String> settingsFor(UserRole role) => [
    'Personal Information',
    if (role == UserRole.teacher) 'Homeroom Class',
    'Accessibility',
    'Language',
    'Help',
    'FAQs',
  ];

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
            const _SectionHeading('Personal Information'),
            const SizedBox(height: 8),
            _InfoLine(
              label: 'Name',
              value: profile.displayName ?? 'Not provided',
            ),
            _InfoLine(label: 'Email', value: email),
            _InfoLine(label: 'Role', value: ProfileScreen.roleLabel(role)),
            const SizedBox(height: 24),
            const _SectionHeading('App Settings'),
            for (final (i, item) in settings.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.divider),
              _SettingsRow(item),
            ],
            const Divider(height: 1, color: AppColors.divider),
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
          decoration: const BoxDecoration(
            color: AppColors.navy,
            shape: BoxShape.circle,
          ),
          // Scaled to fit the circle at any system font size.
          child: initials.isEmpty
              ? const FittedBox(
                  child: Icon(Icons.person_rounded, color: AppColors.onBlue),
                )
              : FittedBox(
                  child: Text(
                    initials,
                    style: const TextStyle(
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

/// A section title with a line running to the right, as in the design.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Stack(
      alignment: Alignment.centerLeft,
      children: [
        // The line runs the full width behind the title, whose background
        // hides it, so a title that wraps at large text sizes never
        // overflows.
        const Positioned.fill(
          child: Center(child: Divider(height: 1, color: AppColors.navy)),
        ),
        Container(
          color: AppColors.background,
          padding: const EdgeInsets.only(right: 12),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: AppColors.navy),
            ),
          ),
        ),
      ],
    ),
  );
}

/// "Label: value", wrapping onto more lines when long.
class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: AppColors.navy);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
        style: style,
      ),
    );
  }
}

/// A row of "App Settings"; opens a placeholder until the feature exists.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow(this.title);

  final String title;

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
    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.navy),
    onTap: () =>
        PlaceholderPage.open(context, title, message: '$title is coming soon'),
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
