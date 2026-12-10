import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../data/help_content.dart';
import '../../../models/user_profile.dart';
import 'settings_page.dart';

/// Profile → FAQs: questions for the user's role, each opening its answer.
class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key, required this.role});

  static const title = 'FAQs';

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final faqs = HelpContent.faqsFor(role);
    return SettingsPage(
      title: title,
      children: [
        SettingsCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, faq) in faqs.indexed) ...[
                if (i > 0) const Divider(height: 1),
                ExpansionTile(
                  key: Key('faq-$i'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  iconColor: AppColors.blue,
                  collapsedIconColor: AppColors.navy,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  title: Text(
                    faq.question,
                    style: text.titleSmall?.copyWith(color: AppColors.navy),
                  ),
                  children: [Text(faq.answer, style: text.bodyLarge)],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
