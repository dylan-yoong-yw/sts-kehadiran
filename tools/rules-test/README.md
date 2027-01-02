# Firestore rules tests

Checks `firestore.rules` in the Firestore emulator: the teacher side
(classes, students, attendance; FR-02, FR-03), the admin's classes and
students (FR-02), the admin's student transfer (FR-09), the year-end
promotion and that the other admin rules still work. **Not part of
Flutter CI**: run it by hand after changing the rules, before publishing
them.

## Needs

- Node.js 20 or later.
- The Firebase CLI (`npm install -g firebase-tools`).
- **Java 21 or later** (firebase-tools 15 refuses older Java). Check with
  `java -version`. If several JDKs are installed, put a 21+ one first for
  the run, e.g. in Git Bash:

  ```bash
  export JAVA_HOME="C:\Program Files\Java\jdk-25.0.2"
  export PATH="/c/Program Files/Java/jdk-25.0.2/bin:$PATH"
  ```

  or in PowerShell:

  ```powershell
  $env:JAVA_HOME = 'C:\Program Files\Java\jdk-25.0.2'
  $env:Path = "$env:JAVA_HOME\bin;$env:Path"
  ```

## Run

```bash
cd tools/rules-test
npm install      # first time only
npm test
```

`npm test` starts the emulator from the repository root (so it loads the
real `firestore.rules` through `firebase.json`), runs `rules.test.js` with
Node's built-in test runner, and stops the emulator. The project ID
`demo-sts-rules` is a demo project: nothing touches the real database.

Every test should show ✔. Each `assertFails` case is a request the rules
must refuse; each `assertSucceeds` case one they must allow.

## What it covers

- **classes**: a teacher reads only the classes whose `teacherId` is
  theirs.
- **students**: read, add, edit, archive and restore only in an own class;
  new students active with valid fields and `updatedAt`/`updatedBy`;
  `classId` never changed; no deletes.
- **attendance**: submit only for an own class, at the ID
  `{classId}_{date}`, as yourself, `submitted`, sent now; read own
  registers (by ID even before one exists, or by `classId` query);
  resubmit only while `submitted`, changing only `entries`, `submittedAt`
  and `editedAt`; a teacher can never mark a register `processed`; no
  deletes.
- **admin**: reading, Done and Undo still work; admins cannot change marks.
- **admin: classes**: only admins add a class, with exactly a valid name
  (2 to 30 characters, no surrounding spaces) and `teacherId: null`;
  renaming changes only a valid name; assigning a class teacher still
  works; only admins delete a class, also together with taking it from its
  teacher's `classIds`.
- **admin: students**: admins add a student to any class that exists
  (with the teacher's field checks, `updatedBy` = their uid, sent now),
  and edit, archive and restore any student; an edit never changes
  `classId`; only admins delete a student, after a query for their marks in
  every class's registers.
- **admin: transfer (FR-09)**: only an admin moves a student, changing
  only `classId` (to a class that exists), `updatedAt` and `updatedBy`;
  teachers cannot, even between their own classes. Marks stay in the old
  class's registers: an admin cannot move or change one, with a transfer
  or without. The old class's teacher can still resubmit with the
  transferred student's mark kept.
- **admin: year-end promotion**: only an admin promotes students, and only
  as part of a batch that is `in_progress`, including 200 students into 30
  classes in one write; only a `completed` batch can be undone. Nobody edits,
  archives, restores or transfers a past student. Batches are never deleted,
  and their snapshots never changed.
