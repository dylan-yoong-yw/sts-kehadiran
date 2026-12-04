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
- **Times** (`submittedAt`, `processedAt`) are Firestore timestamps set to
  the server's time (`FieldValue.serverTimestamp()`), never the device
  clock.
- **IDs** are Firestore document IDs. A field ending in `Id` holds the ID of
  a document in another collection (`teacherId` is a `users/{uid}` ID).
- **Enums** are stored as lower-case strings. Readers ignore unknown values
  instead of failing.

## `classes/{classId}`

A class, e.g. "5 Bijak".

| Field       | Type   | Required | Notes                                            |
| ----------- | ------ | -------- | ------------------------------------------------ |
| `name`      | string | yes      | Shown to users, e.g. `"5 Bijak"`.                |
| `teacherId` | string | no       | The class teacher's uid. Missing or `null` means no teacher is assigned yet. |

`classes.teacherId` is **the** record of which teacher takes a class. The
older `users/{uid}.classIds` list (below) is kept only until the "Assign
teacher to class" screen is built; that screen will update both, or
`classIds` will be removed.

## `students/{studentId}`

| Field           | Type   | Required | Notes                                    |
| --------------- | ------ | -------- | ---------------------------------------- |
| `name`          | string | yes      | Full name.                               |
| `classId`       | string | yes      | The student's current class.             |
| `guardianName`  | string | yes      | Parent or guardian to contact (FR-02).   |
| `guardianPhone` | string | yes      | e.g. `"+60123456789"`.                   |
| `status`        | string | yes      | `active` or `archived`.                  |

Archived students (e.g. who have left the school) are kept so old registers
still show their names. New registers include only `active` students.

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

### Status lifecycle (FR-08)

```
teacher submits ──► submitted ──(admin: Done)──► processed
                        ▲                            │
                        └────────(admin: Undo)───────┘
```

- **Submit** (teacher): creates the document with `status: submitted`,
  `processedAt: null`, `processedBy: null`.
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
  "processedBy": null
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
| `classIds`  | list<string>  | Being replaced by `classes.teacherId` (see above). |
| `createdAt` | timestamp     |                                         |

## Who may do what

| Collection   | Teacher                                       | Admin                                   |
| ------------ | --------------------------------------------- | --------------------------------------- |
| `users`      | Read and edit own title and name              | Read own; others via the console        |
| `classes`    | (teacher side, to be added)                   | Read                                    |
| `students`   | (teacher side, to be added)                   | Read                                    |
| `attendance` | (teacher side, to be added: create and read own classes) | Read; update `status`, `processedAt`, `processedBy` only |

Anything not listed is denied. See `firestore.rules`.
