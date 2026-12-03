import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/login_background.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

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
  bool _obscurePassword = true;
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
    try {
      await AuthScope.of(context).signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      // On success the auth gate replaces this screen with the dashboard.
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
    return LoginBackground(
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
                              data: AppTheme.loginCard(theme),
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
          style: text.displaySmall?.copyWith(color: AppColors.navy),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'School Attendance & Class Reminder App',
        key: const Key('login-subtitle'),
        textAlign: TextAlign.center,
        style: text.bodyLarge?.copyWith(
          color: AppColors.navy,
          fontWeight: FontWeight.w500,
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
            'Login',
            key: const Key('login-card-title'),
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(color: AppColors.navy),
          ),
          const SizedBox(height: 4),
          Text(
            'Please sign in to your account',
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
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
          TextFormField(
            key: const Key('login-password'),
            controller: _passwordController,
            enabled: !_busy,
            style: text.bodyLarge,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _signIn(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: IconButton(
                  key: const Key('login-password-toggle'),
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Please enter your password.' : null,
          ),
          const SizedBox(height: AppSpacing.section),
          if (_error != null) ...[
            FormErrorBanner(key: const Key('login-error'), message: _error!),
            const SizedBox(height: AppSpacing.section),
          ],
          DecoratedBox(
            decoration: AppTheme.loginButtonDecoration,
            child: FilledButton(
              key: const Key('login-submit'),
              style: AppTheme.loginButton,
              onPressed: _busy ? null : _signIn,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.onBlue,
                      ),
                    )
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.login),
                        SizedBox(width: 12),
                        Flexible(child: Text('Log In')),
                      ],
                    ),
            ),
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
                style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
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
