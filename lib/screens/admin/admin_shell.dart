import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../widgets/app_navigation_bar.dart';
import '../shared/profile_screen.dart';
import 'admin_home_tab.dart';
import 'classes_menu_screen.dart';
import 'manage_classes_screen.dart';
import 'submissions_screen.dart';

/// The admin interface: home dashboard, attendance submissions (FR-05,
/// FR-08), Student Management in the Classes tab (FR-01, FR-02, FR-09) and
/// the shared profile, sharing one navigation bar (FR-01).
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
  static const classesTab = 2;

  /// The Submissions and Classes tabs keep their own page stacks
  /// (submissions → register; menu → students → student details, menu →
  /// Manage Classes → a class, transfer, or class teacher screens), so the
  /// navigation bar stays visible, as in the designs.
  final _attendanceNavigator = GlobalKey<NavigatorState>();
  final _classesNavigator = GlobalKey<NavigatorState>();

  int _selectedTab = 0;

  /// Whether the Classes tab has been opened. It is built then, so the
  /// school's teachers and classes load only when needed, and kept, with
  /// its open pages, until sign-out.
  bool _submissionsOpened = false;
  bool _classesOpened = false;

  /// Whether the Classes tab is first built with Manage Classes already
  /// open on its menu.
  bool _classesStartAtManage = false;

  GlobalKey<NavigatorState>? _navigatorOf(int tab) => switch (tab) {
    submissionsTab => _attendanceNavigator,
    classesTab => _classesNavigator,
    _ => null,
  };

  void _selectTab(int index) {
    // Tapping the open Submissions or Classes tab again returns to its
    // first page.
    if (index == _selectedTab) _popToFirst(index);
    setState(() {
      _selectedTab = index;
      if (index == submissionsTab) _submissionsOpened = true;
      if (index == classesTab) _classesOpened = true;
    });
  }

  void _popToFirst(int tab) =>
      _navigatorOf(tab)?.currentState?.popUntil((route) => route.isFirst);

  /// From the home screen: straight to the day's submissions.
  void _openSubmissions() {
    _popToFirst(submissionsTab);
    setState(() {
      _selectedTab = submissionsTab;
      _submissionsOpened = true;
    });
  }

  /// From the home screen's "Manage Classes": the Classes tab, at Manage
  /// Classes on top of its menu, so Back leads to the menu. Manage Classes
  /// is there from the tab's first frame, so the menu never shows first.
  void _openClasses() {
    final navigator = _classesNavigator.currentState;
    _popToFirst(classesTab);
    navigator?.push(ManageClassesScreen.instantRoute());
    setState(() {
      _selectedTab = classesTab;
      _classesOpened = true;
      // The first time, the tab has no navigator yet: it starts with the
      // page open.
      if (navigator == null) _classesStartAtManage = true;
    });
  }

  /// [tab]'s own page stack, starting at [firstPage], with [openPage] on
  /// top if given. The system back
  /// gesture closes the tab's pages first; only while the tab is showing,
  /// as the other tabs stay built.
  Widget _tabNavigator(
    int tab,
    WidgetBuilder firstPage, {
    Route<void> Function()? openPage,
  }) {
    final navigator = _navigatorOf(tab)!;
    return NavigatorPopHandler(
      enabled: _selectedTab == tab,
      // Every tab's handler is told of a back gesture, even when disabled,
      // so only the showing tab closes a page; otherwise a hidden tab
      // would lose its first page.
      onPopWithResult: (_) {
        if (_selectedTab == tab) navigator.currentState?.pop();
      },
      child: Navigator(
        key: navigator,
        // Only used when the navigator is first built.
        onGenerateInitialRoutes: (_, _) => [
          MaterialPageRoute<void>(builder: firstPage),
          ?openPage?.call(),
        ],
      ),
    );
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
            onOpenClasses: _openClasses,
          ),
          if (_submissionsOpened)
            _tabNavigator(
              submissionsTab,
              (_) =>
                  SubmissionsScreen(adminUid: widget.adminUid, now: widget.now),
            )
          else
            const SizedBox.shrink(),
          if (_classesOpened)
            _tabNavigator(
              classesTab,
              (_) => const ClassesMenuScreen(),
              openPage: _classesStartAtManage
                  ? ManageClassesScreen.instantRoute
                  : null,
            )
          else
            const SizedBox.shrink(),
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
