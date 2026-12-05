import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../widgets/app_navigation_bar.dart';
import '../shared/profile_screen.dart';
import 'admin_home_tab.dart';
import 'attendance_hub_screen.dart';
import 'classes_screen.dart';
import 'submissions_screen.dart';

/// The admin interface: home dashboard, attendance (FR-05, FR-08), a
/// placeholder Classes tab and the shared profile, sharing one navigation
/// bar (FR-01).
class AdminShell extends StatefulWidget {
  const AdminShell({
    super.key,
    required this.adminUid,
    this.adminName = 'Admin',
    this.now,
  });

  /// The signed-in admin's uid, recorded when a register is processed.
  final String adminUid;

  /// How the signed-in admin is addressed, e.g. "Mr. Adam".
  final String adminName;

  /// Clock for the date; overridable in tests.
  final DateTime Function()? now;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const submissionsTab = 1;

  /// The Submissions tab keeps its own page stack (hub → submissions →
  /// register), so the navigation bar stays visible, as in the designs.
  final _attendanceNavigator = GlobalKey<NavigatorState>();

  int _selectedTab = 0;

  void _selectTab(int index) {
    // Tapping the open Submissions tab again returns to its first page.
    if (index == submissionsTab && _selectedTab == submissionsTab) {
      _attendanceNavigator.currentState?.popUntil((route) => route.isFirst);
    }
    setState(() => _selectedTab = index);
  }

  void _pushSubmissions(NavigatorState navigator) => SubmissionsScreen.open(
    navigator,
    adminUid: widget.adminUid,
    now: widget.now,
  );

  /// From the home screen: straight to the day's submissions.
  void _openSubmissions() {
    setState(() => _selectedTab = submissionsTab);
    final navigator = _attendanceNavigator.currentState!;
    navigator.popUntil((route) => route.isFirst);
    _pushSubmissions(navigator);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: IndexedStack(
        index: _selectedTab,
        children: [
          AdminHomeTab(
            adminName: widget.adminName,
            now: (widget.now ?? DateTime.now)(),
            onOpenSubmissions: _openSubmissions,
          ),
          // The system back gesture closes the tab's pages first; only
          // while the tab is showing, as the other tabs stay built.
          NavigatorPopHandler(
            enabled: _selectedTab == submissionsTab,
            onPopWithResult: (_) => _attendanceNavigator.currentState?.pop(),
            child: Navigator(
              key: _attendanceNavigator,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) => AttendanceHubScreen(
                  onViewSubmissions: () =>
                      _pushSubmissions(Navigator.of(context)),
                ),
              ),
            ),
          ),
          const ClassesScreen(),
          const ProfileScreen(role: UserRole.admin),
        ],
      ),
    ),
    bottomNavigationBar: AppNavigationBar(
      selectedIndex: _selectedTab,
      onDestinationSelected: _selectTab,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
        // "Attendance Submission" cannot fit one line in a quarter of a
        // phone's width, so the bar shows a short label; the tooltip gives
        // the full name.
        NavigationDestination(
          icon: Icon(Icons.checklist_rtl_rounded),
          label: 'Submissions',
          tooltip: 'Attendance Submission',
        ),
        NavigationDestination(
          icon: Icon(Icons.groups_rounded),
          label: 'Classes',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_circle_rounded),
          label: 'Profile',
        ),
      ],
    ),
  );
}
