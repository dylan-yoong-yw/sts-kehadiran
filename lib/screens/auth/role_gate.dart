import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/user_profile.dart';
import '../../services/profile_service.dart';
import '../../state/user_profile_controller.dart';
import '../../widgets/user_theme_scope.dart';
import '../admin/admin_shell.dart';
import '../teacher/teacher_shell.dart';
import 'account_status_screens.dart';

/// Opens the interface for the signed-in user's role (FR-01):
/// teacher → [TeacherShell], admin → [AdminShell], and
/// [AccountNotSetUpScreen] when `users/{uid}` is missing or has no known
/// role. Until the profile is first read it shows [whileLoading], never a
/// loading screen of its own.
///
/// The profile is watched as a stream, so a role changed in the Firebase
/// console takes effect straight away.
class RoleGate extends StatefulWidget {
  const RoleGate({
    super.key,
    required this.user,
    required this.profileService,
    this.whileLoading = const AppStartScreen(),
    this.onLoadFailed,
  });

  final AppUser user;
  final ProfileService profileService;

  /// Shown until the profile is first read: the login screen, its button
  /// still spinning, just after logging in; [AppStartScreen] otherwise.
  final Widget whileLoading;

  /// When set, a profile that cannot be read before it first loads (an
  /// error, or `UserProfileController.loadTimeout`) calls this, once, and
  /// [whileLoading] stays, instead of [AccountErrorScreen].
  final VoidCallback? onLoadFailed;

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late final UserProfileController _controller;

  /// Whether the profile has been read (or found missing) at least once.
  bool _settled = false;
  bool _reportedFailure = false;

  /// Whether a read has failed, so a new one is a retry from
  /// [AccountErrorScreen].
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = UserProfileController(
      service: widget.profileService,
      uid: widget.user.uid,
    )..addListener(_onProfileChanged);
  }

  void _onProfileChanged() {
    switch (_controller.status) {
      case ProfileStatus.loaded || ProfileStatus.missing:
        _settled = true;
      case ProfileStatus.error:
        _failed = true;
        final onLoadFailed = widget.onLoadFailed;
        if (!_settled && onLoadFailed != null && !_reportedFailure) {
          _reportedFailure = true;
          onLoadFailed();
        }
      case ProfileStatus.loading:
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The profile's name, else the account's display name, else [fallback].
  String _nameFor(UserProfile profile, String fallback) {
    final authName = widget.user.displayName?.trim();
    return profile.displayName ??
        (authName == null || authName.isEmpty ? fallback : authName);
  }

  Widget _screen() {
    final profile = _controller.profile;
    return switch (_controller.status) {
      ProfileStatus.loading =>
        _failed
            ? AccountErrorScreen(onRetry: _controller.retry, retrying: true)
            : widget.whileLoading,
      ProfileStatus.error =>
        !_settled && widget.onLoadFailed != null
            ? widget.whileLoading
            : AccountErrorScreen(onRetry: _controller.retry),
      ProfileStatus.missing => const AccountNotSetUpScreen(),
      // Only the shells follow the user's light or dark choice; the
      // account screens above stay light, like login.
      ProfileStatus.loaded => switch (profile?.role) {
        UserRole.teacher => UserThemeScope(
          child: TeacherShell(teacherName: _nameFor(profile!, 'Teacher')),
        ),
        UserRole.admin => UserThemeScope(
          child: AdminShell(
            adminUid: widget.user.uid,
            adminName: _nameFor(profile!, 'Admin'),
          ),
        ),
        null => const AccountNotSetUpScreen(),
      },
    };
  }

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<UserProfileController>.value(
        value: _controller,
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _screen(),
        ),
      );
}
