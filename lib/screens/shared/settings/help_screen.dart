import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../data/help_content.dart';
import '../../../models/user_profile.dart';
import '../../../widgets/info_section.dart';
import 'settings_page.dart';

/// Profile → Help: short how-tos for the user's role, and who to contact.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key, required this.role});

  static const title = 'Help';

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SettingsPage(
      title: title,
      children: [
        const SectionHeading('How to'),
        const SizedBox(height: 8),
        for (final topic in HelpContent.topicsFor(role)) ...[
          SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  topic.title,
                  style: text.titleSmall?.copyWith(color: AppColors.navy),
                ),
                const SizedBox(height: 8),
                for (final (i, step) in topic.steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${i + 1}.',
                            style: text.bodyLarge?.copyWith(
                              color: AppColors.blue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Expanded(child: Text(step, style: text.bodyLarge)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 12),
        const SectionHeading('Still need help?'),
        const SizedBox(height: 8),
        SettingsCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.support_agent_rounded, color: AppColors.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      HelpContent.contactName,
                      style: text.titleSmall?.copyWith(color: AppColors.navy),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      HelpContent.contactEmail,
                      style: text.bodyLarge?.copyWith(color: AppColors.blue),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      HelpContent.contactHours,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.navyMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
