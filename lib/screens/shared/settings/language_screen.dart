import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../models/app_settings.dart';
import '../../../state/app_settings_controller.dart';
import 'settings_page.dart';

/// Profile → Language: English or Bahasa Melayu, saved to the user's
/// account and used as the app's locale.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  static const title = 'Language';

  Future<void> _choose(BuildContext context, AppLanguage? language) async {
    if (language == null) return;
    final controller = context.read<AppSettingsController>();
    final saved = await controller.save(
      controller.settings.copyWith(language: language),
    );
    if (!saved && context.mounted) {
      showSettingsMessage(
        context,
        'Couldn’t save your language. Check your connection and try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<AppSettingsController>().settings.language;
    final text = Theme.of(context).textTheme;
    return SettingsPage(
      title: title,
      children: [
        SettingsCard(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: RadioGroup<AppLanguage>(
            groupValue: language,
            onChanged: (value) => _choose(context, value),
            child: Column(
              children: [
                for (final (i, option) in AppLanguage.values.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  RadioListTile<AppLanguage>(
                    key: Key('language-${option.code}'),
                    value: option,
                    title: Text(
                      option.label,
                      style: text.bodyLarge?.copyWith(color: AppColors.navy),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SettingsNote(
          'Screens are in English for now. BM will be coming soon',
        ),
      ],
    );
  }
}
