# Data model

The Firestore collections that STS Kehadiran reads and writes. The teacher
side (taking attendance, FR-03) and the admin side (FR-05, FR-08) share
these collections, so any change to a field here must be agreed by both and
made in this file first.

The Dart models live in `lib/models/`, and each one's `fromMap` and `toMap`
match the fields below. Security rules are in `firestore.rules`.

## Conventions

- **Dates** are strings in the form `yyyy-MM-dd` (e.g. `2026-10-21`), using
  the school's local calendar day (Malaysia time, UTC+8). Strings, not
  timestamps, so a day never shifts with the device's time zone and can be
  used in document IDs and equality queries.
- **Times** (`submittedAt`, `processedAt`, `editedAt`, `updatedAt`) are
  Firestore timestamps set to the server's time
  (`FieldValue.serverTimestamp()`), never the device clock.
- **IDs** are Firestore document IDs. A field ending in `Id` holds the ID of
  a document in another collection (`teacherId` is a `users/{uid}` ID).
- **Enums** are stored as lower-case strings. Readers ignore unknown values
  instead of failing.

## `classes/{classId}`

A class, e.g. "5 Bijak".

| Field       | Type   | Required | Notes                                            |
| ----------- | ------ | -------- | ------------------------------------------------ |
| `name`      | string | yes      | Shown to users, e.g. `"5 Bijak"`.                |
| `teacherId` | string or `null` | no | The class teacher's uid. Missing or `null` means the class has no class teacher. |

`classes.teacherId` is **the** record of which teacher takes a class. Each
class has at most one class teacher; a teacher may have several classes.

`users/{uid}.classIds` mirrors it, so a teacher's app can find their
classes from their own profile. The two are only ever changed together, in
one transaction, by the admin's "Teacher assignment" screen
(`TeacherService` in `lib/services/teacher_service.dart`):

- **Assign** class C to teacher T: `classes/C.teacherId = T`, C is added to
  `users/T.classIds`, and removed from the previous teacher's `classIds` if
  C had one.
- **Remove** the class teacher of C: `classes/C.teacherId = null`, and C is
  removed from that teacher's `classIds`.

Do not edit either field by hand in the console without editing the other.

## `students/{studentId}`

| Field           | Type   | Required | Notes                                    |
| --------------- | ------ | -------- | ---------------------------------------- |
| `name`          | string | yes      | Full name.                               |
| `classId`       | string | yes      | The student's current class.             |
| `guardianName`  | string | yes      | Parent or guardian to contact (FR-02).   |
| `guardianPhone` | string | yes      | Malaysian number in one form: `+60` and the number without its leading 0, e.g. `"+60123456789"` (typed as `012-345 6789`). Mobiles have 9 or 10 digits after `+60`, landlines 8 or 9. |
| `status`        | string | yes      | `active` or `archived`.                  |
| `updatedAt`     | timestamp | set by the app | Server time a teacher last added or changed the student in the app. Missing on students entered in the console. |
| `updatedBy`     | string | set by the app | uid of that teacher. Missing on students entered in the console. |

Archived students (e.g. who have left the school) are kept so old registers
still show their names. New registers include only `active` students.
Students are never deleted from the app; archive them instead.

Teachers add students with an automatic document ID and edit only `name`,
`guardianName`, `guardianPhone` and `status`. They cannot change
`classId`: moving a student to another class is the admin's transfer
(FR-09). Names are 1 to 100 characters with no surrounding spaces.

## `attendance/{classId}_{yyyy-MM-dd}`

One class's attendance register for one day, e.g.
`attendance/5-bijak_2026-10-21`.

**The document ID is the class ID, an underscore, and the date.** This
guarantees one register per class per day: submitting again for the same
class and day writes to the same document instead of creating a second one.
Build the ID with `AttendanceRegister.idFor(classId, date)`.

| Field         | Type                 | Required | Notes |
| ------------- | -------------------- | -------- | ----- |
| `classId`     | string               | yes      | Same as the first part of the document ID. |
| `className`   | string               | yes      | Copy of `classes/{classId}.name` when submitted, so lists need no extra reads. |
| `date`        | string (`yyyy-MM-dd`) | yes     | Same as the last part of the document ID. |
| `teacherId`   | string               | yes      | uid of the teacher who submitted it. |
| `entries`     | map                  | yes      | `studentId` → `present`, `absent` or `late`. One entry per student marked. |
| `status`      | string               | yes      | `submitted` or `processed`. |
| `submittedAt` | timestamp            | yes      | Server time of the latest submission. |
| `processedAt` | timestamp or `null`  | yes      | Server time the admin pressed "Done"; `null` while `submitted`. |
| `processedBy` | string or `null`     | yes      | uid of that admin; `null` while `submitted`. |
| `editedAt`    | timestamp or `null`  | yes      | Server time the teacher last resubmitted the register while it was `submitted` (FR-03 edit rule), so the admin can see it was changed; `null` if never edited. Registers written before this field existed may lack it: read as `null`. |

### Status lifecycle (FR-08)

```
teacher submits ──► submitted ──(admin: Done)──► processed
                        ▲                            │
                        └────────(admin: Undo)───────┘
```

- **Submit** (teacher): creates the document with `status: submitted`,
  `processedAt: null`, `processedBy: null`, `editedAt: null`.
- **Resubmit** (teacher, only while `submitted`): changes only `entries`,
  `submittedAt` and `editedAt` (both set to the server time). A
  `processed` register cannot be changed by the teacher; the admin must
  Undo first.
- **Done** (admin), once the register is keyed into the school system:
  `status: processed`, `processedAt: <server time>`, `processedBy: <admin uid>`.
- **Undo** (admin): `status: submitted`, `processedAt: null`,
  `processedBy: null`.

The admin changes only these three fields; the register's contents belong
to the teacher.

### Example

```jsonc
// attendance/5-bijak_2026-10-21
{
  "classId": "5-bijak",
  "className": "5 Bijak",
  "date": "2026-10-21",
  "teacherId": "uid-of-teacher",
  "entries": {
    "student-1": "present",
    "student-2": "absent",
    "student-3": "late"
  },
  "status": "submitted",
  "submittedAt": "<timestamp>",
  "processedAt": null,
  "processedBy": null,
  "editedAt": null
}
```

## `users/{uid}` (existing, for reference)

Created at sign-up (FR-01); see `lib/models/user_profile.dart`.

| Field       | Type          | Notes                                   |
| ----------- | ------------- | --------------------------------------- |
| `title`     | string        | `Mr.`, `Ms.`, `Mdm.` or `Dr.`           |
| `name`      | string        |                                         |
| `email`     | string        |                                         |
| `role`      | string        | `teacher` or `admin`; set by hand in the console for admins. |
| `classIds`  | list<string>  | The classes this teacher is class teacher of; mirrors `classes.teacherId` (see above). Empty at sign-up. |
| `createdAt` | timestamp     |                                         |

## Indexes

`firestore.indexes.json` defines one composite index, on `attendance`:
`classId` ascending, `date` ascending. A teacher's month of registers
(`RegisterService.watchRegisters`) asks for one `classId` and a range of
`date`, which Firestore cannot answer without it. Deploy it together with
the rules (`firebase deploy --only firestore:rules,firestore:indexes`).

## Who may do what

A teacher **owns** a class when `classes/{classId}.teacherId` is their uid.

| Collection   | Teacher                                       | Admin                                   |
| ------------ | --------------------------------------------- | --------------------------------------- |
| `users`      | Read own; edit own title and name only        | Read own; read teachers; update only a teacher's `classIds` |
| `classes`    | Read own classes only                         | Read; update only `teacherId` (to `null` or a teacher's uid) |
| `students`   | In own classes only: read; create (`status: active`, valid fields, `updatedAt` = server time, `updatedBy` = own uid); update only `name`, `guardianName`, `guardianPhone`, `status` (`active`/`archived`), `updatedAt`, `updatedBy`, never `classId` | Read |
| `attendance` | In own classes only: read (by ID, or a query on `classId`); create at `{classId}_{date}` with `teacherId` = own uid, `status: submitted`, `submittedAt` = server time, `processedAt`, `processedBy` and `editedAt` `null`; update only while `submitted`, and only `entries`, `submittedAt` and `editedAt` (both server time) | Read; update `status`, `processedAt`, `processedBy` only |

Nobody deletes students or registers from the app. Anything not listed is
denied. See `firestore.rules`, and `tools/rules-test` for the emulator tests
that check it.
