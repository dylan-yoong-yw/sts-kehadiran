import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_background.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/password_field.dart';
import 'sign_up_screen.dart';

/// A failure to show on the login screen that happened after signing in,
/// e.g. the account could not be loaded. A new object each time, so the
/// same message can be shown again.
class LoginFailure {
  LoginFailure(this.message);

  final String message;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.failure, this.onSigningIn});

  /// Shown in place of the form's error when it changes; also stops the
  /// "Log In" button's spinner.
  final LoginFailure? failure;

  /// Called with true when a sign-in from this screen starts, and false if
  /// it fails. A sign-in that succeeds keeps the button spinning until the
  /// app opens (or [failure] arrives).
  final ValueChanged<bool>? onSigningIn;

  /// The school crest shown above the login card.
  static const crest = AssetImage('assets/images/sts_logo.png');

  /// What screen readers announce for [crest].
  static const crestLabel = 'SMK Tinggi Sarikei school crest';

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;
  bool _crestPrecached = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    widget.onSigningIn?.call(true);
    try {
      await AuthScope.of(context).signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      // Signed in: the button keeps spinning while the account loads, then
      // the auth gate opens the home screen in place of this one.
    } on AuthException catch (error) {
      _failed(error.message);
    } catch (_) {
      _failed('Something went wrong. Please try again.');
    }
  }

  void _failed(String message) {
    widget.onSigningIn?.call(false);
    if (!mounted) return;
    setState(() {
      _error = message;
      _busy = false;
    });
  }

  @override
  void didUpdateWidget(LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final failure = widget.failure;
    if (failure != null && !identical(failure, oldWidget.failure)) {
      _error = failure.message;
      _busy = false;
    }
  }

  Future<void> _resetPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    void show(String message) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    final email = _emailController.text.trim();
    if (validateEmail(email) != null) {
      show('Enter your email above, then tap “Forgot password?” again.');
      return;
    }
    try {
      await AuthScope.of(context).sendPasswordReset(email);
      show('If an account exists for $email, a reset link has been sent.');
    } on AuthException catch (error) {
      show(error.message);
    } catch (_) {
      show('Something went wrong. Please try again.');
    }
  }

  void _openSignUp() => Navigator.of(context).push(SignUpScreen.route());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_crestPrecached) {
      _crestPrecached = true;
      precacheImage(LoginScreen.crest, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final linkStyle = text.labelLarge?.copyWith(
      decoration: TextDecoration.underline,
    );
    return AuthBackground(
      backgroundKey: const Key('login-background'),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          // Centred when it fits; scrolls on short phones, with large
          // system text and with the keyboard open.
          child: LayoutBuilder(
            builder: (context, viewport) => SingleChildScrollView(
              key: const Key('login-scroll'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.section,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(
                    0,
                    viewport.maxHeight - AppSpacing.section * 2,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(text),
                        const SizedBox(height: 24),
                        DecoratedBox(
                          key: const Key('login-card'),
                          decoration: AppTheme.loginCardDecoration,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.card,
                              24,
                              AppSpacing.card,
                              8,
                            ),
                            child: Theme(
                              data: AppTheme.authForm(theme),
                              child: _buildForm(text, linkStyle),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(TextTheme text) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Image(
          key: const Key('login-crest'),
          image: LoginScreen.crest,
          width: AppSizes.crest,
          height: AppSizes.crest,
          fit: BoxFit.contain,
          semanticLabel: LoginScreen.crestLabel,
        ),
      ),
      const SizedBox(height: AppSpacing.section),
      // Shrinks only when the title would not fit on one line (narrow
      // phones with very large system text).
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'STS Kehadiran',
          key: const Key('login-title'),
          textAlign: TextAlign.center,
          maxLines: 1,
          style: text.displaySmall?.copyWith(color: AppColors.brandNavy),
        ),
      ),
    ],
  );

  Widget _buildForm(TextTheme text, TextStyle? linkStyle) => Form(
    key: _formKey,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Please sign in to your account',
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: AppColors.loginMuted),
          ),
          const SizedBox(height: 24),
          TextFormField(
            key: const Key('login-email'),
            controller: _emailController,
            enabled: !_busy,
            style: text.bodyLarge,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: validateEmail,
          ),
          const SizedBox(height: AppSpacing.section),
          PasswordField(
            key: const Key('login-password'),
            controller: _passwordController,
            label: 'Password',
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _signIn(),
            toggleKey: const Key('login-password-toggle'),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Please enter your password.' : null,
          ),
          const SizedBox(height: AppSpacing.section),
          if (_error != null) ...[
            FormErrorBanner(key: const Key('login-error'), message: _error!),
            const SizedBox(height: AppSpacing.section),
          ],
          GradientButton(
            buttonKey: const Key('login-submit'),
            label: 'Log In',
            icon: Icons.login,
            busy: _busy,
            onPressed: _signIn,
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('login-forgot-password'),
              onPressed: _busy ? null : _resetPassword,
              style: TextButton.styleFrom(textStyle: linkStyle),
              child: const Text('Forgot password?'),
            ),
          ),
          const Divider(height: AppSpacing.section),
          Wrap(
            key: const Key('login-footer'),
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Don’t have an account?',
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: AppColors.loginMuted),
              ),
              TextButton(
                key: const Key('login-sign-up'),
                onPressed: _busy ? null : _openSignUp,
                style: TextButton.styleFrom(textStyle: linkStyle),
                child: const Text('Sign Up'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
