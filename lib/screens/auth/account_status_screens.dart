import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/sign_out_button.dart';

/// Shown while the profile of a user who was already signed in when the
/// app opened is read: the plain app background, like the phone's launch
/// screen, so the home screen follows it without a loading message. Usually
/// only a moment, as the profile is kept on the phone. If it never arrives
/// (e.g. offline on first use), [AccountErrorScreen] takes over after
/// `UserProfileController.loadTimeout`.
class AppStartScreen extends StatelessWidget {
  const AppStartScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      Semantics(label: 'Opening STS Kehadiran', child: const Scaffold());
}

/// Shown when `users/{uid}` is missing or has no known role (FR-01).
class AccountNotSetUpScreen extends StatelessWidget {
  const AccountNotSetUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final email = AuthScope.maybeOf(context)?.currentUser?.email;
    return _AccountMessage(
      icon: Icon(
        Icons.manage_accounts_rounded,
        size: 56,
        color: AppColors.blue,
      ),
      title: 'Account not set up',
      message:
          'Your account has not been given access to STS Kehadiran yet. '
          'Please ask the school administrator to set it up. This screen '
          'updates on its own once they have.',
      detail: email == null ? null : 'Signed in as $email',
      actions: const [SignOutButton(confirm: false)],
    );
  }
}

/// Shown when the profile cannot be read, e.g. offline or permission
/// denied, or does not arrive in time.
class AccountErrorScreen extends StatelessWidget {
  const AccountErrorScreen({
    super.key,
    required this.onRetry,
    this.retrying = false,
  });

  final VoidCallback onRetry;

  /// Reading again after "Try again": the button spins meanwhile.
  final bool retrying;

  @override
  Widget build(BuildContext context) => _AccountMessage(
    icon: Icon(Icons.cloud_off_rounded, size: 56, color: AppColors.blue),
    title: 'Couldn’t load your account',
    message: 'Check your internet connection and try again.',
    actions: [
      GradientButton(
        onPressed: onRetry,
        busy: retrying,
        busyLabel: 'Trying again',
        // The same 8 dp icon gap as before.
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.refresh_rounded),
            SizedBox(width: 8),
            Flexible(child: Text('Try again')),
          ],
        ),
      ),
      const SignOutButton(confirm: false),
    ],
  );
}

class _AccountMessage extends StatelessWidget {
  const _AccountMessage({
    required this.icon,
    required this.title,
    this.message,
    this.detail,
    required this.actions,
  });

  final Widget icon;
  final String title;
  final String? message;
  final String? detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: icon),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                  if (message case final message?) ...[
                    const SizedBox(height: 12),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: text.bodyLarge,
                    ),
                  ],
                  if (detail case final detail?) ...[
                    const SizedBox(height: 8),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  for (final (i, action) in actions.indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    action,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
