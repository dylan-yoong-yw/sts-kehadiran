# Teacher services: a guide for screen builders

How the teacher screens (Take Attendance FR-03, My Students FR-02, absent
list FR-04) read and write data. Fields are in [data-model.md](../data-model.md).

## Getting the services

`MyApp` provides three services. Read them with Provider:

| Service | Use for |
| ------- | ------- |
| `MyClassesService` | `watchMyClasses()`: the signed-in teacher's classes |
| `StudentService` | `watchStudents`, `addStudent`, `updateStudent`, `archiveStudent`, `restoreStudent` |
| `RegisterService` | `watchRegister`, `watchRegisters`, `submitRegister` |

With `--dart-define=USE_FIRESTORE=false` they use sample data and act as
the sample teacher **Mr. Ali** (5 Bijak, 4 Cerdik, 5 Cerdik), whoever signed
in. They share the admin's sample data, so a sample submission shows on the
admin dashboard. List classes with `watchMyClasses()`, not
`profile.classIds`, so sample mode works. In tests, use the fakes in
`test/fakes/` (`FakeRegisterService`, `FakeStudentService`,
`FakeMyClassesService`); each can be set to loading, failing, `offline` or slow.

## Reading students

```dart
StreamBuilder<List<Student>>(
  // Active students by name; pass includeArchived: true for the full roll.
  stream: context.read<StudentService>().watchStudents(classId),
  builder: (context, snap) { /* loading / error / list */ },
);
```

Create the stream once (e.g. in `initState`), not in every `build`.

## Submitting a register

```dart
Future<void> submit() async {
  final registers = context.read<RegisterService>();
  try {
    final result = await registers.submitRegister(classId, today, marks);
    showMessage(switch (result) {
      SaveResult.sent => 'Sent',
      SaveResult.queued => "Saved offline - will send when you're back online",
    });
  } on RegisterLockedException catch (e) {
    showMessage(e.message); // "Already processed by the office; ask the admin to undo."
  } on RegisterValidationException catch (e) {
    highlight(e.missingStudentIds); // students with no mark yet
    showMessage(e.message);
  } on TeacherDataException catch (e) {
    showMessage(e.message); // not your class, offline with no copy, ...
  }
}
```

- `marks` is a `Map<String, AttendanceStatus>` with an entry for **every
  active student**.
- Submitting again for the same class and day updates the same register
  (`attendance/{classId}_{yyyy-MM-dd}`) and sets `editedAt`. It never makes
  a second register, so a "Retry" button is safe.
- Watch `watchRegister(classId, today)` to show "Not submitted" (null),
  "Submitted" or "Processed by the office" (`register.isProcessed`), and
  to pre-fill the marks when editing. It updates live when the admin
  presses Done or Undo.

## Showing the absent list (FR-04)

```dart
// Absent and late, A-Z. Watch the students with includeArchived: true; any
// still missing have left the class and show as "Transferred student".
final absent = absentStudents(register, students);
for (final a in absent) {
  ListTile(
    title: Text(a.name),
    subtitle: Text('${a.mark.label} · ${a.guardianName} · ${a.guardianPhone}'),
  );
}
```

## Student forms

Use the validators in `lib/core/validators.dart` on the fields:
`validateStudentName`, `validateGuardianName`, `validateGuardianPhone`.
The service checks again and throws `StudentValidationException`. Its
`fieldErrors` map (`name`, `guardianName`, `guardianPhone`) holds the
message to show under each field. Phones may be typed as `012-345 6789`;
they are stored as `+60123456789`. There is no delete (archive instead)
and no way to change a student's class (that is the admin's transfer,
FR-09). Every change returns a `SaveResult`; show the same two messages.

## Offline (NFR-SUS-03)

On Android and iOS, Firestore keeps a copy of what the app has read and
queues writes made without internet, even across app restarts. Nothing
needs setting up. Things to know:

- Changes return `SaveResult.queued` if the server has not confirmed them
  within about 3 seconds. They are sent automatically when the phone is
  back online.
- Until then a register's `submittedAt` is `null`. Show "Waiting to send"
  rather than a time.
- Submitting offline works for classes the phone has already loaded. For a
  class never opened on this phone it throws
  `NotAvailableOfflineException` ("Connect to the internet and try
  again").
- If the office processes a register while the phone is offline, the
  queued edit is refused when it reaches the server. The register then
  shows the office's version again.

## Publishing the rules and index

After merging, deploy the security rules and the `(classId, date)` index
(**done by Dylan**):

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

The index takes a few minutes to build; until then `watchRegisters` fails
with `failed-precondition`. Rule changes are tested in the emulator first:
see [tools/rules-test/README.md](../../tools/rules-test/README.md).
