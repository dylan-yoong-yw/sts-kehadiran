import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/profile_service.dart';
import 'account_status_screens.dart';
import 'login_screen.dart';
import 'role_gate.dart';

/// Shows the login screen when signed out, and the [RoleGate] when signed in.
///
/// There is no loading screen in between. After "Log In" the login screen
/// stays, its button spinning, until the account has loaded and the home
/// screen opens; if it cannot load, the user is signed out again and the
/// login screen says so. A user who was already signed in when the app
/// opened sees the plain start screen meanwhile (see [RoleGate]).
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.authService,
    required this.profileService,
  });

  final AuthService authService;
  final ProfileService profileService;

  /// Shown on the login screen when the account could not be loaded after
  /// logging in.
  static const loadFailedMessage =
      'Couldn’t load your account. Check your internet connection and try '
      'again.';

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  /// Keeps the one login screen, with what was typed and its spinning
  /// button, while it moves from here into the [RoleGate] and back.
  final _loginKey = GlobalKey();

  StreamSubscription<AppUser?>? _subscription;
  AppUser? _user;

  /// Whether the user signing in did so from the login screen (not by
  /// signing up, nor already signed in when the app opened).
  bool _viaLogin = false;
  LoginFailure? _loginFailure;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) _follow();
  }

  /// Starts from the restored session so a signed-in teacher never sees
  /// the login screen flash on app start.
  void _follow() {
    _subscription?.cancel();
    _user = widget.authService.currentUser;
    _subscription = widget.authService.authStateChanges().listen((user) {
      if (!mounted) return;
      setState(() {
        _user = user;
        if (user == null) _viaLogin = false;
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onSigningIn(bool started) => _viaLogin = started;

  /// The account did not load after logging in: back to the login screen,
  /// which says so. It stays shown meanwhile ([_viaLogin] is reset once
  /// signed out), so it keeps what was typed.
  void _onLoadFailed() {
    setState(() => _loginFailure = LoginFailure(AuthGate.loadFailedMessage));
    unawaited(
      widget.authService.signOut().catchError(
        (Object error) => debugPrint('Could not sign out: $error'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final login = LoginScreen(
      key: _loginKey,
      failure: _loginFailure,
      onSigningIn: _onSigningIn,
    );
    final user = _user;
    return AuthScope(
      service: widget.authService,
      child: user == null
          ? login
          : RoleGate(
              // A new key per account so a different user never sees the
              // previous user's name or interface.
              key: ValueKey(user.uid),
              user: user,
              profileService: widget.profileService,
              whileLoading: _viaLogin ? login : const AppStartScreen(),
              onLoadFailed: _viaLogin ? _onLoadFailed : null,
            ),
    );
  }
}
