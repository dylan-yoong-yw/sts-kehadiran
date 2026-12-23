import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/user_profile.dart';
import '../../widgets/dashboard_widgets.dart';
import '../../widgets/expanding_scroll_view.dart';
import '../../widgets/greeting_header.dart';
import '../shared/contact_parents_screen.dart';
import 'agenda_card.dart';

/// The admin's home dashboard (the first tab of [AdminShell]).
class AdminHomeTab extends StatelessWidget {
  const AdminHomeTab({
    super.key,
    required this.adminName,
    required this.now,
    required this.onOpenSubmissions,
    required this.onOpenClasses,
  });

  final String adminName;
  final DateTime now;

  /// Opens the day's attendance submissions, in the Submissions tab.
  final VoidCallback onOpenSubmissions;

  /// Opens Student Management, in the Classes tab (FR-02).
  final VoidCallback onOpenClasses;

  static const viewSubmissions = 'View Attendance Submission';
  static const contactParents = 'Contact Parents';
  static const manageClasses = 'Manage Classes';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: AppSpacing.section);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        // The agenda card takes any spare height, so Quick Actions sit just
        // above the navigation bar on tall phones; shorter phones scroll.
        child: ExpandingScrollView(
          scrollKey: const Key('admin-home-scroll'),
          expandIndex: 1,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                gap,
                const AppHeader(),
                gap,
                GreetingHeader(name: adminName, now: now),
                const SizedBox(height: 20),
              ],
            ),
            AgendaCard(onOpenSubmissions: onOpenSubmissions),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                gap,
                Semantics(
                  header: true,
                  child: Text('Quick Actions', style: text.titleMedium),
                ),
                const SizedBox(height: 12),
                QuickActionsGrid(
                  actions: [
                    QuickAction(
                      icon: Icons.fact_check_rounded,
                      label: viewSubmissions,
                      onTap: onOpenSubmissions,
                    ),
                    QuickAction(
                      icon: Icons.contact_phone_rounded,
                      label: contactParents,
                      onTap: () => ContactParentsScreen.open(
                        context,
                        role: UserRole.admin,
                      ),
                    ),
                    QuickAction(
                      icon: Icons.groups,
                      label: manageClasses,
                      onTap: onOpenClasses,
                    ),
                  ],
                ),
                gap,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
