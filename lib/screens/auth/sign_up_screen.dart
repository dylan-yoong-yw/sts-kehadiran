import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../services/auth_service.dart';
import '../../services/sign_up_service.dart';
import '../../widgets/accent_marks.dart';
import '../../widgets/auth_background.dart';
import '../../widgets/form_error_banner.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/password_field.dart';

/// Teacher registration (FR-01), opened from the "Sign up" link on the
/// login screen.
///
/// On success the new teacher is signed in, the auth gate underneath has
/// already switched to the teacher interface, and this screen closes.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SignUpScreen());

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _title;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final signUp = context.read<SignUpService>();
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await signUp.signUpTeacher(
        title: _title!,
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      // Signed in: reveal the teacher interface beneath this screen.
      if (mounted) navigator.popUntil((route) => route.isFirst);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = FirebaseAuthService.genericMessage);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return PopScope(
      // Stay put while the account is being created, so the result (or an
      // error) is never lost.
      canPop: !_busy,
      child: AuthBackground(
        backgroundKey: const Key('sign-up-background'),
        showIcons: false,
        // The waves scroll with the form (below), so on a short screen or
        // with large text no field or link ever sits on a wave.
        showWaves: false,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: LayoutBuilder(
            builder: (context, viewport) {
              // The top wave also covers the status bar.
              final screen = MediaQuery.sizeOf(context).height;
              final insets = MediaQuery.paddingOf(context);
              final top = math.max(
                AuthWavesPainter.topDepth(screen),
                insets.top,
              );
              final bottom = math.max(
                AuthWavesPainter.bottomDepth(screen),
                insets.bottom,
              );
              return SingleChildScrollView(
                key: const Key('sign-up-scroll'),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewport.maxHeight),
                  // No semantics: the painter adds none, and it ignores taps.
                  child: CustomPaint(
                    key: const Key('sign-up-waves'),
                    painter: AuthWavesPainter(screenHeight: screen),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.screen,
                        top + AppSpacing.section,
                        AppSpacing.screen,
                        bottom + AppSpacing.section,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: Theme(
                            data: AppTheme.authForm(theme),
                            child: _buildForm(text),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildForm(TextTheme text) {
    const gap = SizedBox(height: AppSpacing.section);
    final linkStyle = text.labelLarge?.copyWith(
      decoration: TextDecoration.underline,
    );
    final title = text.displaySmall!.copyWith(color: AppColors.navy);
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              // Shrinks only when the title would not fit on one line
              // (narrow phones with very large system text).
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Create Account',
                      key: const Key('sign-up-heading'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: title,
                    ),
                    Transform.translate(
                      offset: Offset(2, -title.fontSize! * 0.3),
                      child: AccentMarks(
                        key: const Key('sign-up-accent'),
                        size: title.fontSize! * 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            DropdownButtonFormField<String>(
              key: const Key('sign-up-title'),
              initialValue: _title,
              isExpanded: true,
              style: text.bodyLarge,
              icon: const Icon(Icons.keyboard_arrow_down),
              iconEnabledColor: AppColors.navyMuted,
              borderRadius: BorderRadius.circular(AppSpacing.section),
              decoration: const InputDecoration(
                labelText: 'Title',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              items: [
                for (final title in teacherTitles)
                  DropdownMenuItem(value: title, child: Text(title)),
              ],
              onChanged: _busy ? null : (value) => _title = value,
              validator: validateTitle,
            ),
            gap,
            TextFormField(
              key: const Key('sign-up-name'),
              controller: _nameController,
              enabled: !_busy,
              style: text.bodyLarge,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              maxLength: maxNameLength,
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: validateName,
            ),
            gap,
            TextFormField(
              key: const Key('sign-up-email'),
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
            gap,
            PasswordField(
              key: const Key('sign-up-password'),
              controller: _passwordController,
              label: 'Password',
              enabled: !_busy,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              toggleKey: const Key('sign-up-toggle-password'),
              helper: Row(
                key: const Key('sign-up-password-helper'),
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.navyMuted,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'At least $minPasswordLength characters',
                      style: text.bodySmall?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ),
                ],
              ),
              validator: validateNewPassword,
            ),
            gap,
            PasswordField(
              key: const Key('sign-up-confirm-password'),
              controller: _confirmController,
              label: 'Confirm Password',
              enabled: !_busy,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onFieldSubmitted: (_) => _submit(),
              toggleKey: const Key('sign-up-toggle-confirm'),
              showTooltip: 'Show confirm password',
              hideTooltip: 'Hide confirm password',
              validator: (value) =>
                  validateConfirmPassword(value, _passwordController.text),
            ),
            const SizedBox(height: 24),
            if (_error case final error?) ...[
              FormErrorBanner(key: const Key('sign-up-error'), message: error),
              gap,
            ],
            GradientButton(
              buttonKey: const Key('sign-up-submit'),
              progressKey: const Key('sign-up-progress'),
              label: 'Create Account',
              busy: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 24),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Wrap(
              key: const Key('sign-up-footer'),
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account?',
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(color: AppColors.navyMuted),
                ),
                TextButton(
                  key: const Key('sign-up-login'),
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).maybePop(),
                  style: TextButton.styleFrom(textStyle: linkStyle),
                  child: const Text('Log In'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
