# Test inventory

Each Flutter test file in `test/`, the SRS requirements it checks, its
level and how many tests it holds. Requirement IDs come from the SRS
(`docs/requirements/TMA3084_SRS_G02_T17.docx`): FR-01 to FR-09, FR-AI-01 to
FR-AI-03, NFR-01 to NFR-11, NFR-AI-01 to NFR-AI-05, FR-SUS-01 and FR-SUS-02,
and NFR-SUS-01 to NFR-SUS-04.

- **Run:** `flutter test --coverage` on `main` at `859845e`, 2026-12-23,
  Flutter 3.47.5 (stable), Windows 11.
- **Result:** 964 tests, 964 passed, 0 failed, 0 skipped.
- **Counting:** the number of tests is what the test runner reports. A test
  written inside a loop counts once per case: for example, the layout tests
  run once for each phone size and text size, and the service tests run once
  against the in-memory service and once against Firestore.
- **Level:** a `test()` is a unit test and a `testWidgets()` is a widget
  test. The split comes from the runner's JSON output. "Firestore" tests run
  against `fake_cloud_firestore`, not a live database.
- **Layout and accessibility:** files marked NFR-11 have "no overflow" tests
  at 360×640, 390×844 and 412×915, at text sizes ×1.0, ×1.3 and ×2.0. Files
  marked NFR-SUS-01 check contrast, 48 dp tap targets, screen-reader labels
  or 200% text.

| Test file | Requirement IDs | Level | Tests |
|---|---|---|---:|
| `absent_student_test.dart` | FR-04, FR-SUS-02 | unit | 4 |
| `admin_agenda_service_test.dart` | FR-05, FR-08 | unit | 9 |
| `admin_home_test.dart` | FR-05, FR-08, FR-04 (Contact Parents), NFR-11, NFR-SUS-01 | unit 4 + widget 34 | 38 |
| `ai_summary_service_test.dart` | FR-AI-01, FR-AI-02, FR-AI-03, NFR-09, NFR-AI-02, NFR-AI-03, NFR-AI-04, NFR-AI-05, NFR-SUS-03 | unit | 14 |
| `app_check_debug_token_test.dart` | NFR-AI-01 | unit | 4 |
| `app_settings_test.dart` | NFR-SUS-01 (contrast, text size, dark mode), FR-01 (personal information, homeroom classes) | unit 12 + widget 10 | 22 |
| `attendance_alert_test.dart` | FR-07 (pending-attendance alert) | unit | 9 |
| `attendance_hub_test.dart` | FR-05, FR-08, NFR-11, NFR-SUS-01 | widget | 19 |
| `attendance_models_test.dart` | FR-03, FR-08, FR-05, FR-02 (student model) | unit | 25 |
| `attendance_screen_test.dart` | FR-03, FR-04, FR-SUS-02, NFR-08, NFR-11, NFR-SUS-01 | widget | 29 |
| `attendance_service_test.dart` | FR-05, FR-08 | unit | 10 |
| `attendance_stats_calculator_test.dart` | FR-AI-02, FR-AI-03 (statistics) | unit | 8 |
| `auth_theme_test.dart` | FR-01 (login and sign-up screens), NFR-SUS-01 | widget | 6 |
| `class_detail_screen_test.dart` | FR-02, NFR-11, NFR-SUS-01 | widget | 22 |
| `class_reminders_test.dart` | FR-07 | widget | 4 |
| `classes_menu_screen_test.dart` | FR-02, FR-05, FR-09 (menu entry points), NFR-11, NFR-SUS-01 | widget | 24 |
| `date_format_test.dart` | none directly (date helper used by FR-03, FR-05) | unit | 2 |
| `feature_tile_test.dart` | NFR-SUS-01 (shared tile widget) | widget | 6 |
| `firestore_summary_repository_test.dart` | FR-AI-01, FR-AI-03, NFR-AI-03 | unit | 10 |
| `gradient_button_test.dart` | FR-01 (login button), NFR-SUS-01 | widget | 4 |
| `lesson_reminder_test.dart` | FR-07 | unit | 8 |
| `lesson_test.dart` | FR-06 | unit | 8 |
| `login_screen_test.dart` | FR-01, NFR-11, NFR-SUS-01 | unit 1 + widget 35 | 36 |
| `manage_classes_screen_test.dart` | FR-02 (add and rename class, duplicate names), NFR-11, NFR-SUS-01 | widget | 40 |
| `mock_attendance_test.dart` | none directly (sample data for FR-02, FR-03) | unit | 6 |
| `mock_teacher_services_test.dart` | FR-03, FR-05, FR-08, FR-01 (access control), FR-SUS-01 | unit 6 + widget 1 | 7 |
| `monthly_report_test.dart` | FR-05 (monthly report, below-80% flag) | unit 15 + widget 3 | 18 |
| `monthly_summary_screen_test.dart` | FR-AI-01, FR-AI-03, NFR-AI-05 (AI label) | widget | 3 |
| `my_classes_service_test.dart` | FR-01 (access control: own classes only), FR-03 | unit | 11 |
| `pii_guard_test.dart` | FR-AI-02, NFR-AI-04 | unit | 6 |
| `profile_screen_test.dart` | FR-01 (profile, role-based settings, sign out), NFR-11, NFR-SUS-01 | widget | 56 |
| `record_write_service_test.dart` | FR-09 | unit | 7 |
| `register_screen_test.dart` | FR-05, FR-08, NFR-11, NFR-SUS-01 | widget | 24 |
| `register_service_test.dart` | FR-03, FR-08 (processed register locked), FR-01 (access control), NFR-08 | unit | 38 |
| `reminder_sync_test.dart` | FR-07, FR-06 (an edited or deleted lesson reschedules its reminder) | unit | 6 |
| `remove_class_teacher_screen_test.dart` | FR-01 (FR-01-03 class assignment), NFR-11, NFR-SUS-01 | widget | 28 |
| `role_gate_test.dart` | FR-01, NFR-11 | widget | 25 |
| `school_admin_service_test.dart` | FR-02 | unit | 39 |
| `sign_up_screen_test.dart` | FR-01, NFR-11, NFR-SUS-01 | widget | 29 |
| `sign_up_service_test.dart` | FR-01 | unit | 10 |
| `student_code_mapper_test.dart` | FR-AI-02, NFR-AI-04 | unit | 5 |
| `student_details_screen_test.dart` | FR-04, FR-02, NFR-11, NFR-SUS-01 | widget | 19 |
| `student_list_test.dart` | FR-02 | unit | 7 |
| `student_management_screen_test.dart` | FR-02, NFR-11, NFR-SUS-01 | widget | 35 |
| `student_service_test.dart` | FR-02 | unit | 25 |
| `submissions_screen_test.dart` | FR-05, FR-08, NFR-11, NFR-SUS-01 | widget | 26 |
| `summary_validator_test.dart` | NFR-AI-05, FR-AI-01, FR-AI-03 | unit | 6 |
| `teacher_assignment_screen_test.dart` | FR-01 (FR-01-03 class assignment), FR-02, NFR-11, NFR-SUS-01 | widget | 29 |
| `teacher_model_test.dart` | FR-01 | unit | 4 |
| `teacher_name_test.dart` | FR-01 | widget | 6 |
| `teacher_screens_test.dart` | FR-01 (teacher navigation), FR-06, FR-04, FR-AI-01 | widget | 8 |
| `teacher_service_test.dart` | FR-01 (FR-01-03 class teacher assignment) | unit | 24 |
| `teacher_students_screen_test.dart` | FR-02 | widget | 5 |
| `theme_test.dart` | NFR-SUS-01 | unit | 27 |
| `timetable_test.dart` | FR-06 | unit 5 + widget 8 | 13 |
| `user_profile_test.dart` | FR-01 | unit | 12 |
| `validators_test.dart` | FR-01, FR-02 | unit | 15 |
| `widget_test.dart` | FR-03, FR-06, FR-01 (teacher with no classes), NFR-11 | widget | 25 |
| **Total: 58 files** | | **unit 402 + widget 563** | **965** |

## Firestore rules tests (outside Flutter)

`tools/rules-test/rules.test.js` checks `firestore.rules` in the Firestore
emulator. It runs on its own with `npm test` and is not part of
`flutter test` or CI. It ran on 2026-12-23 with Node 25.6.1,
firebase-tools 15.39.0 and JDK 25: **75 tests in 10 suites, 75 passed,
0 failed.**

| Suite (`describe`) | Requirement IDs | Tests |
|---|---|---:|
| classes | FR-01, NFR-02 | 7 |
| students | FR-02, NFR-02 | 8 |
| attendance | FR-03, FR-08, NFR-02 | 14 |
| admin rules are unchanged | FR-05, FR-08, NFR-02 | 4 |
| admin: classes | FR-02, NFR-02 | 8 |
| admin: students | FR-02, NFR-02 | 7 |
| admin: transfer (FR-09) | FR-09, NFR-02 | 7 |
| app settings and personal information | FR-01, NFR-02 | 7 |
| class access by role | FR-01, NFR-02 | 3 |
| AI summaries, usage and feedback (FR-AI-01, NFR-AI-03) | FR-AI-01, NFR-AI-03, NFR-02 | 10 |
| **Total** | | **75** |
