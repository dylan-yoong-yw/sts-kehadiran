# Test results

Results of the automated tests on `main` at `859845e`
("wip: Contact Parents and Quick Actions (#76)"), run on 2026-12-23 on
Windows 11 with Flutter 3.47.5 (stable). The individual tests are listed in
[test_inventory.md](test_inventory.md) and the chosen test cases in
[test_cases.md](test_cases.md).

## 1. Execution summary

| Suite | Command | Tests | Passed | Failed | Skipped |
|---|---|---:|---:|---:|---:|
| Flutter unit and widget tests (`test/`) | `flutter test --coverage` | 965 | 965 | 0 | 0 |
| Firestore rules tests (`tools/rules-test/`) | `npm test` (Firestore emulator) | 75 | 75 | 0 | 0 |
| **Total** | | **1,040** | **1,040** | **0** | **0** |

`flutter analyze` reported no issues. The Flutter suite ran twice, once with
the expanded reporter and once with the JSON reporter, and both runs gave
965 of 965 passed. Test counts are as the runner reports them, so a test
inside a loop counts once per case. The rules tests are not part of
`flutter test` or CI: they ran in the Firestore emulator with Node 25.6.1,
firebase-tools 15.39.0 and JDK 25.

### Tests by level

| Level | How it is counted | Tests | Passed | Failed |
|---|---|---:|---:|---:|
| Unit | Flutter `test()`: models, services, controllers, validators | 402 | 402 | 0 |
| Widget | Flutter `testWidgets()`: screens and widgets in a test harness | 563 | 563 | 0 |
| Firestore rules | `@firebase/rules-unit-testing` against `firestore.rules` | 75 | 75 | 0 |
| Integration | none in the repository | 0 | 0 | 0 |

## 2. Line coverage

Coverage comes from `coverage/lcov.info`, summarised by
[`lcov_summary.py`](lcov_summary.py) because lcov is not installed.
To repeat it, run `python docs/testing/lcov_summary.py` after
`flutter test --coverage`.

| Scope | Lines hit | Lines found | Coverage |
|---|---:|---:|---:|
| (a) Overall `lib/` | 7,135 | 8,121 | **87.9%** |
| (b) Business logic: `lib/services` + `lib/models` + `lib/state` | 1,998 | 2,417 | **82.7%** |

NFR-06 asks for at least 60% coverage on business logic and 0 analyzer
errors. **Both are met** (82.7%, and no analyzer issues).

### Per folder

| Folder | Files | Lines hit | Lines found | Coverage |
|---|---:|---:|---:|---:|
| `lib/` (root: `main.dart`, `firebase_options.dart`) | 2 | 71 | 118 | 60.2% |
| `lib/core` | 5 | 258 | 258 | 100.0% |
| `lib/data` | 3 | 76 | 78 | 97.4% |
| `lib/models` | 18 | 484 | 573 | 84.5% |
| `lib/screens` | 39 | 3,855 | 4,337 | 88.9% |
| `lib/services` | 32 | 1,387 | 1,689 | 82.1% |
| `lib/state` | 3 | 127 | 155 | 81.9% |
| `lib/widgets` | 25 | 877 | 913 | 96.1% |

### Least-covered business-logic files

These are mostly the real Firebase and platform adapters. The tests use
in-memory or fake versions of them instead.

| File | Coverage | Why |
|---|---:|---|
| `services/local_reminder_service.dart` | 0.0% (0/68) | Calls the device notification plugin; the tests use `InMemoryReminderService` |
| `services/report_saver_io.dart` | 0.0% (0/5) | Writes the .xlsx file to the device |
| `services/profile_service.dart` | 8.7% (2/23) | Firestore profile adapter; the tests use `FakeProfileService` |
| `services/gemini_ai_client.dart` | 20.0% (4/20) | The live Gemini call; only `problemOf` (mapping errors to offline, busy or error) is tested |
| `services/current_uid.dart` | 25.0% (1/4) | Reads `FirebaseAuth.instance` |
| `services/auth_service.dart` | 38.0% (19/50) | Firebase Auth adapter; only `messageFor` is tested |
| `services/settings_service.dart` | 45.5% (10/22) | Firestore settings adapter |
| `services/record_write_service.dart` | 45.8% (44/96) | FR-09 transfer: the in-memory path is tested; the Firestore transaction path is not |
| `services/timetable_service.dart` | 50.0% (24/48) | The Firestore timetable adapter is not tested |
| `state/ai_summary_controller.dart` | 62.1% (41/66) | Some controller states are not reached by the screen tests |

Five `lib/` files are never loaded by a test, so they are missing from
`lcov.info` and their lines are not counted at all:
`core/app_check_debug_token_web.dart`, `services/report_saver.dart` and
`services/report_saver_web.dart` (web-only conditional imports), and
`widgets/feature_placeholder.dart` and `widgets/hub_button.dart` (127 lines
of source in all). `lib/firebase_options.dart` (generated, 0/11) is counted
in the root figure.

## 3. Requirements with no test

Each SRS requirement was checked against the inventory, including the rules
tests.

### No automated test

| Req. ID | Requirement | SRS verification method |
|---|---|---|
| NFR-01 | Main screens load in under 2 s | Manual timing, Flutter DevTools |
| NFR-03 | At least 4 of 5 client staff finish the core task unaided | Usability test with the client |
| NFR-05 | Runs on Android API 21+ and iOS 12+ | Emulator matrix |
| NFR-07 | 50+ concurrent writes per minute at under 3 s | Load testing |
| NFR-10 | Emergency phone numbers encrypted at rest | Firebase configuration audit |
| NFR-SUS-02 | Install size ≤ 35 MB, cold start ≤ 3 s | Build size and start-up measurement (SUS-T02, SUS-T05) |
| NFR-SUS-04 | Firebase and Gemini use stays within the free tier | Console review at M3 |

NFR-06 is not a test either: it is measured by this report (section 2).

### Tested only outside Flutter

| Req. ID | Where |
|---|---|
| NFR-02 (Firestore rules deny unauthenticated reads) | `tools/rules-test`, all 10 suites (for example "signed-out users read nothing" and "signed out, settings are denied") |

### Partly tested (part of the target has no test)

| Req. ID | Tested | Not tested |
|---|---|---|
| NFR-04 | Offline and error paths at unit and widget level (queued saves, AI offline fallback, load errors with Retry) | An offline integration test on a device ("0 crashes") |
| NFR-08 | No duplicate on resubmission or retry; offline saves reported as queued | The network-toggle test with 100 offline submissions |
| NFR-09, NFR-AI-02 | The timeout fallback (with a 50 ms limit in the test; 10 s in the app) | Real Gemini latency (under 10 s for 9 of 10 requests) |
| NFR-11 | No overflow at 360, 390 and 412 dp wide, at text ×1.0, ×1.3 and ×2.0 | Widths from 413 to 800 dp (one test uses 800×1280) |
| NFR-AI-01 | The App Check debug token is not in the code | A repository secret scan (GitHub secret scanning) |
| NFR-SUS-03 | The AI is called only on request, and a saved summary is reused | Cached rosters and timetables loading with 0 Firestore reads |
| FR-SUS-01 | The in-app workflow from submission to the admin's Done (`mock_teacher_services_test`) | "0 paper sheets" is a process check |
| FR-SUS-02 | Absent and late students with contacts after submission | The 2 s timing |

### Functional requirements: SRS flows with no test

Every FR has tests. These parts of their SRS specifications do not:

| Req. ID | Flow with no test |
|---|---|
| FR-01 | The login screen showing a network error. The message mapping (`network-request-failed`) is tested in `sign_up_service_test`; the screen with no network is not. |
| FR-02 | "Corrupted import file": there is no student import feature in `lib/`, so there is nothing to test |
| FR-03 | Automatic sync after reconnecting is left to Firestore offline persistence; only the "queued" result is tested |
| FR-04 | The plain-text fallback when the OS blocks clipboard copy |
| FR-06 | An end time earlier than the start time. The check exists in `edit_timetable_screen.dart` ("The end time must be after the start time.") but has no test. |
| FR-07 (Should) | The real notification and vibration on the device (`local_reminder_service.dart`, 0% covered); only the schedule calculation is tested |
| FR-08 | A teacher being refused when they change the status: tested only by the rules test "a teacher cannot mark a register processed" |
| FR-09 | Rollback after a failure mid-transfer (the Firestore transaction is not unit-tested), the consolidated transfer summary report, and the Transfer Student screen itself (it is only opened from the Classes menu test) |
| FR-AI-01 | The AC1 timing ("within 10 s") |
| FR-AI-02 | Deleting the code list after the summary is shown |

## 4. Firestore rules tests

`tools/rules-test/rules.test.js` has **75 tests in 10 suites**. All 75
passed on 2026-12-23 (13.9 s in the emulator).

| Suite | Tests |
|---|---:|
| classes | 7 |
| students | 8 |
| attendance | 14 |
| admin rules are unchanged | 4 |
| admin: classes | 8 |
| admin: students | 7 |
| admin: transfer (FR-09) | 7 |
| app settings and personal information | 7 |
| class access by role | 3 |
| AI summaries, usage and feedback (FR-AI-01, NFR-AI-03) | 10 |
| **Total** | **75** |
