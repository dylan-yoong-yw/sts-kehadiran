import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../core/validators.dart';
import '../../../models/user_profile.dart';
import '../../../services/auth_service.dart';
import '../../../state/user_profile_controller.dart';
import '../../../widgets/form_error_banner.dart';
import '../../../widgets/gradient_button.dart';
import '../../../widgets/info_section.dart';
import '../profile_screen.dart';
import 'settings_page.dart';

/// Profile → Personal Information: the user changes their own title and
/// name. Email and role are shown but locked: firestore.rules lets a user
/// change only `title` and `name` in `users/{uid}`.
class PersonalInformationScreen extends StatefulWidget {
  const PersonalInformationScreen({super.key, required this.role});

  static const title = 'Personal Information';

  final UserRole role;

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  String? _title;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = context.read<UserProfileController>().profile;
    _name = TextEditingController(text: profile?.name ?? '');
    // A title typed by hand in the console (e.g. "Encik") is not offered,
    // so the user picks one of the allowed titles.
    _title = teacherTitles.contains(profile?.title) ? profile?.title : null;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    final controller = context.read<UserProfileController>();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await controller.service.updateNameAndTitle(
        uid: controller.uid,
        title: _title!,
        name: _name.text.trim(),
      );
      if (!mounted) return;
      showSettingsMessage(context, 'Your details are saved.');
      Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Could not save personal information: $error');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error =
            'Couldn’t save your details. Check your connection and '
            'try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<UserProfileController>().profile;
    final email =
        profile?.email ??
        AuthScope.maybeOf(context)?.currentUser?.email ??
        'Not provided';
    return SettingsPage(
      title: PersonalInformationScreen.title,
      children: [
        Form(
          key: _formKey,
          child: SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: const Key('personal-title'),
                  initialValue: _title,
                  decoration: const InputDecoration(labelText: 'Title'),
                  dropdownColor: AppColors.surface,
                  items: [
                    for (final title in teacherTitles)
                      DropdownMenuItem(value: title, child: Text(title)),
                  ],
                  validator: validateTitle,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _title = value),
                ),
                const SizedBox(height: AppSpacing.section),
                TextFormField(
                  key: const Key('personal-name'),
                  controller: _name,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  maxLength: maxNameLength,
                  validator: validateName,
                  onFieldSubmitted: (_) => _save(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeading('Account'),
        const SizedBox(height: 4),
        InfoLine(label: 'Email', value: email),
        InfoLine(label: 'Role', value: ProfileScreen.roleLabel(widget.role)),
        SettingsNote(
          widget.role == UserRole.teacher
              ? 'Your email and role can only be changed by the school '
                    'administrator.'
              : 'Your email and role are managed in the Firebase console.',
          icon: Icons.lock_outline_rounded,
        ),
        if (_error case final error?) ...[
          FormErrorBanner(message: error),
          const SizedBox(height: AppSpacing.section),
        ],
        GradientButton(
          buttonKey: const Key('personal-save'),
          label: 'Save changes',
          icon: Icons.check_rounded,
          busy: _saving,
          busyLabel: 'Saving',
          onPressed: _save,
        ),
      ],
    );
  }
}
