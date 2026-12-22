import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../widgets/app_navigation_bar.dart';
import '../shared/profile_screen.dart';
import 'attendance_screen.dart';
import 'class_reminder_scope.dart';
import 'home_tab.dart';
import 'students_screen.dart';
import 'timetable_screen.dart';

class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key, this.teacherName = 'Teacher', this.now});

  /// How the signed-in teacher is addressed, e.g. "Mr. Dylan".
  final String teacherName;

  /// Clock for the date and next lesson; overridable in tests.
  final DateTime Function()? now;

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  /// Index of the Attendance tab in the navigation bar.
  static const _attendanceTab = 1;
  static const _studentsTab = 2;

  int _selectedTab = 0;

  void _selectTab(int index) => setState(() => _selectedTab = index);

  @override
  Widget build(BuildContext context) {
    // Class reminders run while the teacher is signed in (FR-07).
    return ClassReminderScope(child: _buildShell(context));
  }

  Widget _buildShell(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _selectedTab,
          children: [
            HomeTab(
              teacherName: widget.teacherName,
              now: (widget.now ?? DateTime.now)(),
              onTakeAttendance: () => _selectTab(_attendanceTab),
              onOpenClasses: () => _selectTab(_studentsTab),
            ),
            const AttendanceScreen(),
            const StudentsScreen(),
            const TimetableScreen(),
            const ProfileScreen(role: UserRole.teacher),
          ],
        ),
      ),
      // Material 3 navigation bar; colours, indicator and the always-visible
      // labels come from AppTheme.
      bottomNavigationBar: AppNavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_rounded),
            label: 'Students',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: 'Timetable',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_circle_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
