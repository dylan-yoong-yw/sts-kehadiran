// Firestore security rules tests for the teacher side (FR-02, FR-03), the
// admin's classes and students (FR-02), the admin's student transfer
// (FR-09), the year-end promotion and a regression check of the rest
// of the admin side. Runs in the Firestore emulator; see README.md. Not part
// of Flutter CI.

import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  FieldPath,
  Timestamp,
  arrayRemove,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-sts-rules',
    firestore: {
      rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

after(() => env?.cleanup());

// ali: class teacher of 5-bijak and form_5 (an ID with "_").
// tan: class teacher of 5-mesra. lee: a teacher with no class.
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const set = (path, data) => setDoc(doc(db, path), data);
    await set('users/admin', { name: 'Admin', role: 'admin', classIds: [] });
    await set('users/ali', { name: 'Ali', role: 'teacher', classIds: ['5-bijak', 'form_5'] });
    await set('users/tan', { name: 'Tan', role: 'teacher', classIds: ['5-mesra'] });
    await set('users/lee', { name: 'Lee', role: 'teacher', classIds: [] });

    await set('classes/5-bijak', { name: '5 Bijak', teacherId: 'ali' });
    await set('classes/form_5', { name: 'Form 5', teacherId: 'ali' });
    await set('classes/5-mesra', { name: '5 Mesra', teacherId: 'tan' });
    await set('classes/1-amanah', { name: '1 Amanah', teacherId: null });

    const student = (classId, name) => ({
      name,
      classId,
      guardianName: 'Guardian',
      guardianPhone: '+60120000001',
      status: 'active',
    });
    await set('students/b1', student('5-bijak', 'Aisyah'));
    await set('students/m1', student('5-mesra', 'Emily'));

    const register = (classId, date, status, teacherId) => ({
      classId,
      className: classId,
      date,
      teacherId,
      entries: { b1: 'present' },
      status,
      submittedAt: Timestamp.fromDate(new Date('2026-10-20T07:30:00+08:00')),
      processedAt: status === 'processed' ? Timestamp.now() : null,
      processedBy: status === 'processed' ? 'admin' : null,
      editedAt: null,
    });
    await set('attendance/5-bijak_2026-10-20', register('5-bijak', '2026-10-20', 'submitted', 'ali'));
    await set('attendance/5-bijak_2026-10-19', register('5-bijak', '2026-10-19', 'processed', 'ali'));
    await set('attendance/5-mesra_2026-10-20', register('5-mesra', '2026-10-20', 'submitted', 'tan'));
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// A student as StudentService.addStudent writes it.
const newStudent = (classId, uid, changes = {}) => ({
  name: 'Zara Sofea',
  classId,
  guardianName: 'Johari bin Talib',
  guardianPhone: '+60120000999',
  status: 'active',
  updatedAt: serverTimestamp(),
  updatedBy: uid,
  ...changes,
});

// A register as RegisterService.submitRegister writes it.
const newRegister = (classId, date, uid, changes = {}) => ({
  classId,
  className: classId,
  date,
  teacherId: uid,
  entries: { b1: 'present', b2: 'absent', b3: 'late' },
  status: 'submitted',
  submittedAt: serverTimestamp(),
  processedAt: null,
  processedBy: null,
  editedAt: null,
  ...changes,
});

// What RegisterService writes when resubmitting.
const resubmit = (changes = {}) => ({
  entries: { b1: 'absent' },
  submittedAt: serverTimestamp(),
  editedAt: serverTimestamp(),
  ...changes,
});

describe('classes', () => {
  test('a teacher reads their own class', () =>
    assertSucceeds(getDoc(doc(as('ali'), 'classes/5-bijak'))));

  test("a teacher cannot read another teacher's class", () =>
    assertFails(getDoc(doc(as('ali'), 'classes/5-mesra'))));

  test('a teacher lists their classes by teacherId', async () => {
    const snap = await assertSucceeds(
      getDocs(query(collection(as('ali'), 'classes'), where('teacherId', '==', 'ali'))),
    );
    if (snap.size !== 2) throw new Error(`expected 2 classes, got ${snap.size}`);
  });

  test('a teacher cannot list all classes', () =>
    assertFails(getDocs(collection(as('ali'), 'classes'))));

  test('an unassigned teacher can list (no) classes of their own only', async () => {
    await assertSucceeds(
      getDocs(query(collection(as('lee'), 'classes'), where('teacherId', '==', 'lee'))),
    );
    await assertFails(getDoc(doc(as('lee'), 'classes/5-bijak')));
  });

  test('a teacher cannot change a class teacher', () =>
    assertFails(updateDoc(doc(as('ali'), 'classes/1-amanah'), { teacherId: 'ali' })));

  test('signed-out users read nothing', () =>
    assertFails(getDoc(doc(anon(), 'classes/5-bijak'))));
});

describe('students', () => {
  const ofClass = (db, classId) =>
    query(collection(db, 'students'), where('classId', '==', classId));

  test("own class: read, list, add, edit, archive, restore", async () => {
    const db = as('ali');
    await assertSucceeds(getDoc(doc(db, 'students/b1')));
    await assertSucceeds(getDocs(ofClass(db, '5-bijak')));
    await assertSucceeds(setDoc(doc(db, 'students/new1'), newStudent('5-bijak', 'ali')));
    const by = { updatedAt: serverTimestamp(), updatedBy: 'ali' };
    await assertSucceeds(
      updateDoc(doc(db, 'students/b1'), {
        name: 'Aisyah binti Kamal',
        guardianName: 'Kamal bin Yusof',
        guardianPhone: '+60198765432',
        ...by,
      }),
    );
    await assertSucceeds(updateDoc(doc(db, 'students/b1'), { status: 'archived', ...by }));
    await assertSucceeds(updateDoc(doc(db, 'students/b1'), { status: 'active', ...by }));
  });

  test("another teacher's class: no read, list, add or edit", async () => {
    const db = as('ali');
    await assertFails(getDoc(doc(db, 'students/m1')));
    await assertFails(getDocs(ofClass(db, '5-mesra')));
    await assertFails(setDoc(doc(db, 'students/new1'), newStudent('5-mesra', 'ali')));
    await assertFails(
      updateDoc(doc(db, 'students/m1'), {
        status: 'archived',
        updatedAt: serverTimestamp(),
        updatedBy: 'ali',
      }),
    );
  });

  test('an unassigned teacher is denied', async () => {
    const db = as('lee');
    await assertFails(getDocs(ofClass(db, '5-bijak')));
    await assertFails(setDoc(doc(db, 'students/new1'), newStudent('5-bijak', 'lee')));
  });

  test('a teacher cannot list all students', () =>
    assertFails(getDocs(collection(as('ali'), 'students'))));

  test('a new student must be active and valid, with who and when', async () => {
    const db = as('ali');
    const add = (changes) => setDoc(doc(db, 'students/new1'), newStudent('5-bijak', 'ali', changes));
    await assertFails(add({ status: 'archived' }));
    await assertFails(add({ guardianPhone: '012-345 6789' }));
    await assertFails(add({ guardianPhone: '+6512345678' }));
    await assertFails(add({ name: '' }));
    await assertFails(add({ name: ' Padded ' }));
    await assertFails(add({ name: 'x'.repeat(101) }));
    await assertFails(add({ guardianName: '' }));
    await assertFails(add({ updatedBy: 'tan' }));
    await assertFails(add({ updatedAt: Timestamp.fromDate(new Date('2026-01-01')) }));
    await assertFails(add({ extra: true }));
  });

  test('changing classId is denied, even to another own class', async () => {
    const db = as('ali');
    const by = { updatedAt: serverTimestamp(), updatedBy: 'ali' };
    await assertFails(updateDoc(doc(db, 'students/b1'), { classId: '5-mesra', ...by }));
    await assertFails(updateDoc(doc(db, 'students/b1'), { classId: 'form_5', ...by }));
  });

  test('edits must be valid and record who and when', async () => {
    const ref = doc(as('ali'), 'students/b1');
    const by = { updatedAt: serverTimestamp(), updatedBy: 'ali' };
    await assertFails(updateDoc(ref, { status: 'deleted', ...by }));
    await assertFails(updateDoc(ref, { guardianPhone: '0123456789', ...by }));
    await assertFails(updateDoc(ref, { name: '' , ...by }));
    await assertFails(updateDoc(ref, { name: 'Aisyah' }));
    await assertFails(updateDoc(ref, { name: 'Aisyah', updatedAt: serverTimestamp(), updatedBy: 'tan' }));
  });

  test('a teacher cannot delete a student, even in their own class', () =>
    assertFails(deleteDoc(doc(as('ali'), 'students/b1'))));
});

describe('attendance', () => {
  const register = (db, id) => doc(db, `attendance/${id}`);

  test('own class: submit a new register', () =>
    assertSucceeds(
      setDoc(register(as('ali'), '5-bijak_2026-10-21'), newRegister('5-bijak', '2026-10-21', 'ali')),
    ));

  test('a class ID with "_" works', () =>
    assertSucceeds(
      setDoc(register(as('ali'), 'form_5_2026-10-21'), newRegister('form_5', '2026-10-21', 'ali')),
    ));

  test("another teacher's class is denied", () =>
    assertFails(
      setDoc(register(as('ali'), '5-mesra_2026-10-21'), newRegister('5-mesra', '2026-10-21', 'ali')),
    ));

  test('an unassigned teacher is denied', () =>
    assertFails(
      setDoc(register(as('lee'), '5-bijak_2026-10-21'), newRegister('5-bijak', '2026-10-21', 'lee')),
    ));

  test('a class with no teacher is denied', () =>
    assertFails(
      setDoc(register(as('ali'), '1-amanah_2026-10-21'), newRegister('1-amanah', '2026-10-21', 'ali')),
    ));

  test('a new register must be the teacher\'s own, unprocessed, sent now', async () => {
    const db = as('ali');
    const submit = (changes) =>
      setDoc(register(db, '5-bijak_2026-10-21'), newRegister('5-bijak', '2026-10-21', 'ali', changes));
    await assertFails(submit({ teacherId: 'tan' }));
    await assertFails(submit({ status: 'processed' }));
    await assertFails(submit({ processedAt: serverTimestamp(), processedBy: 'ali' }));
    await assertFails(submit({ processedBy: 'ali' }));
    await assertFails(submit({ editedAt: serverTimestamp() }));
    await assertFails(submit({ submittedAt: Timestamp.fromDate(new Date('2026-10-21T07:00:00+08:00')) }));
    await assertFails(submit({ entries: 'everyone present' }));
    await assertFails(submit({ extra: 1 }));
    // The ID must match the class and date inside.
    await assertFails(submit({ date: '2026-10-22' }));
    await assertFails(
      setDoc(register(db, '5-bijak_2026-10-21'), newRegister('5-mesra', '2026-10-21', 'ali')),
    );
  });

  test('read: own class by ID (even before it exists) and by query', async () => {
    const db = as('ali');
    await assertSucceeds(getDoc(register(db, '5-bijak_2026-10-20')));
    await assertSucceeds(getDoc(register(db, '5-bijak_2026-10-21')));
    await assertSucceeds(
      getDocs(
        query(
          collection(db, 'attendance'),
          where('classId', '==', '5-bijak'),
          where('date', '>=', '2026-10-01'),
          where('date', '<=', '2026-10-31'),
        ),
      ),
    );
  });

  test("read: another teacher's class, or all registers, is denied", async () => {
    const db = as('ali');
    await assertFails(getDoc(register(db, '5-mesra_2026-10-20')));
    await assertFails(getDoc(register(db, '5-mesra_2026-10-21')));
    await assertFails(getDocs(query(collection(db, 'attendance'), where('classId', '==', '5-mesra'))));
    await assertFails(getDocs(query(collection(db, 'attendance'), where('date', '==', '2026-10-20'))));
    await assertFails(getDocs(query(collection(as('lee'), 'attendance'), where('classId', '==', '5-bijak'))));
  });

  test('resubmitting while submitted: entries, submittedAt, editedAt', () =>
    assertSucceeds(updateDoc(register(as('ali'), '5-bijak_2026-10-20'), resubmit())));

  test('editing a processed register is denied', () =>
    assertFails(updateDoc(register(as('ali'), '5-bijak_2026-10-19'), resubmit())));

  test('a teacher cannot mark a register processed', async () => {
    const ref = register(as('ali'), '5-bijak_2026-10-20');
    await assertFails(
      updateDoc(ref, { status: 'processed', processedAt: serverTimestamp(), processedBy: 'ali' }),
    );
    await assertFails(updateDoc(ref, resubmit({ status: 'processed' })));
  });

  test('a resubmission may not change anything else', async () => {
    const ref = register(as('ali'), '5-bijak_2026-10-20');
    await assertFails(updateDoc(ref, resubmit({ classId: 'form_5' })));
    await assertFails(updateDoc(ref, resubmit({ teacherId: 'tan' })));
    await assertFails(updateDoc(ref, resubmit({ date: '2026-10-21' })));
    // Must say it was edited, now.
    await assertFails(updateDoc(ref, { entries: { b1: 'absent' }, submittedAt: serverTimestamp() }));
    await assertFails(
      updateDoc(ref, resubmit({ editedAt: Timestamp.fromDate(new Date('2026-10-20T08:00:00+08:00')) })),
    );
  });

  test("another teacher cannot resubmit someone else's class", () =>
    assertFails(updateDoc(register(as('tan'), '5-bijak_2026-10-20'), resubmit())));

  test('nobody deletes registers from the app', async () => {
    await assertFails(deleteDoc(register(as('ali'), '5-bijak_2026-10-20')));
    await assertFails(deleteDoc(register(as('admin'), '5-bijak_2026-10-20')));
  });
});

describe('admin rules are unchanged', () => {
  test('admins read registers and students', async () => {
    const db = as('admin');
    await assertSucceeds(getDocs(query(collection(db, 'attendance'), where('date', '==', '2026-10-20'))));
    await assertSucceeds(getDocs(collection(db, 'students')));
    await assertSucceeds(getDocs(collection(db, 'classes')));
  });

  test('Done and Undo', async () => {
    const ref = doc(as('admin'), 'attendance/5-bijak_2026-10-20');
    await assertSucceeds(
      updateDoc(ref, { status: 'processed', processedAt: serverTimestamp(), processedBy: 'admin' }),
    );
    await assertSucceeds(updateDoc(ref, { status: 'submitted', processedAt: null, processedBy: null }));
  });

  test('admins do not change marks or submit registers', async () => {
    const db = as('admin');
    await assertFails(updateDoc(doc(db, 'attendance/5-bijak_2026-10-20'), resubmit()));
    await assertFails(
      setDoc(doc(db, 'attendance/5-bijak_2026-10-21'), newRegister('5-bijak', '2026-10-21', 'admin')),
    );
  });

  test('a teacher still reads only their own profile', async () => {
    await assertSucceeds(getDoc(doc(as('ali'), 'users/ali')));
    await assertFails(getDoc(doc(as('ali'), 'users/tan')));
  });
});

// Manage Classes (FR-02, admin side): admins add classes with no class
// teacher and rename them; nobody deletes them.
describe('admin: classes', () => {
  const newClass = (changes = {}) => ({ name: '6 Gemilang', teacherId: null, ...changes });

  test('an admin adds a class with no class teacher', () =>
    assertSucceeds(setDoc(doc(as('admin'), 'classes/new1'), newClass())));

  test('teachers and signed-out users cannot add a class', async () => {
    await assertFails(setDoc(doc(as('ali'), 'classes/new1'), newClass()));
    await assertFails(setDoc(doc(as('lee'), 'classes/new1'), newClass()));
    await assertFails(setDoc(doc(anon(), 'classes/new1'), newClass()));
  });

  test('a new class must be exactly a valid name and no teacher', async () => {
    const add = (data) => setDoc(doc(as('admin'), 'classes/new1'), data);
    await assertFails(add(newClass({ extra: true })));
    await assertFails(add({ name: '6 Gemilang' }));
    await assertFails(add(newClass({ name: 'A' })));
    await assertFails(add(newClass({ name: 'x'.repeat(31) })));
    await assertFails(add(newClass({ name: ' 6 Gemilang ' })));
    await assertFails(add(newClass({ name: 6 })));
    await assertFails(add(newClass({ teacherId: 'ali' })));
    // The limits themselves are allowed.
    await assertSucceeds(add(newClass({ name: '6A' })));
    await assertSucceeds(setDoc(doc(as('admin'), 'classes/new2'), newClass({ name: 'x'.repeat(30) })));
  });

  test('an admin renames a class, assigned or not', async () => {
    const db = as('admin');
    await assertSucceeds(updateDoc(doc(db, 'classes/5-bijak'), { name: '5 Bestari' }));
    await assertSucceeds(updateDoc(doc(db, 'classes/1-amanah'), { name: '1 Amanah Baru' }));
  });

  test('a rename changes only a valid name', async () => {
    const ref = doc(as('admin'), 'classes/5-bijak');
    await assertFails(updateDoc(ref, { name: 'B' }));
    await assertFails(updateDoc(ref, { name: '5 Bestari ' }));
    await assertFails(updateDoc(ref, { name: 'x'.repeat(31) }));
    await assertFails(updateDoc(ref, { name: '5 Bestari', teacherId: 'tan' }));
    await assertFails(updateDoc(ref, { name: '5 Bestari', extra: 1 }));
    await assertFails(updateDoc(ref, { extra: 1 }));
  });

  test('a teacher cannot rename a class, even their own', () =>
    assertFails(updateDoc(doc(as('ali'), 'classes/5-bijak'), { name: '5 Bestari' })));

  test('assigning a class teacher still works', () =>
    assertSucceeds(updateDoc(doc(as('admin'), 'classes/1-amanah'), { teacherId: 'lee' })));

  test('an admin deletes a class', () =>
    assertSucceeds(deleteDoc(doc(as('admin'), 'classes/1-amanah'))));

  // As SchoolAdminService.deleteClass does it.
  test('an admin checks a class for registers and students, then deletes it and takes it from its teacher in one transaction', async () => {
    const db = as('admin');
    for (const name of ['attendance', 'students']) {
      const snap = await assertSucceeds(
        getDocs(query(collection(db, name), where('classId', '==', 'form_5'), limit(1))),
      );
      assert.equal(snap.size, 0);
    }
    await assertSucceeds(
      runTransaction(db, async (tx) => {
        const schoolClass = await tx.get(doc(db, 'classes/form_5'));
        const teacher = await tx.get(doc(db, `users/${schoolClass.data().teacherId}`));
        tx.delete(schoolClass.ref);
        tx.update(teacher.ref, { classIds: arrayRemove('form_5') });
      }),
    );
    assert.equal((await getDoc(doc(db, 'classes/form_5'))).exists(), false);
    assert.deepEqual((await getDoc(doc(db, 'users/ali'))).data().classIds, ['5-bijak']);
  });

  test('a teacher cannot delete a class, even their own; nor can a signed-out user', async () => {
    await assertFails(deleteDoc(doc(as('ali'), 'classes/5-bijak')));
    await assertFails(deleteDoc(doc(as('ali'), 'classes/1-amanah')));
    await assertFails(deleteDoc(doc(anon(), 'classes/1-amanah')));
  });
});

// Manage Classes → a class's students (FR-02, admin side): admins add,
// edit, archive and restore students in any class that exists, but never
// delete them. Moving them is the transfer (FR-09), below.
describe('admin: students', () => {
  const by = { updatedAt: serverTimestamp(), updatedBy: 'admin' };

  test('an admin adds a student to any existing class', async () => {
    const db = as('admin');
    await assertSucceeds(setDoc(doc(db, 'students/new1'), newStudent('5-bijak', 'admin')));
    // Also one with no class teacher yet.
    await assertSucceeds(setDoc(doc(db, 'students/new2'), newStudent('1-amanah', 'admin')));
  });

  test('an admin cannot add a student to a class that does not exist', async () => {
    const db = as('admin');
    await assertFails(setDoc(doc(db, 'students/new1'), newStudent('9-missing', 'admin')));
    await assertFails(setDoc(doc(db, 'students/new1'), newStudent('5-bijak', 'admin', { classId: 5 })));
  });

  test("an admin's new student must be active and valid, with who and when", async () => {
    const add = (changes) =>
      setDoc(doc(as('admin'), 'students/new1'), newStudent('1-amanah', 'admin', changes));
    await assertFails(add({ guardianPhone: '012-345 6789' }));
    await assertFails(add({ guardianPhone: '+6512345678' }));
    await assertFails(add({ status: 'archived' }));
    await assertFails(add({ name: '' }));
    await assertFails(add({ guardianName: ' Padded ' }));
    await assertFails(add({ updatedBy: 'ali' }));
    await assertFails(add({ updatedAt: Timestamp.fromDate(new Date('2026-01-01')) }));
    await assertFails(add({ extra: true }));
  });

  test('an admin edits, archives and restores a student', async () => {
    const ref = doc(as('admin'), 'students/m1');
    await assertSucceeds(
      updateDoc(ref, {
        name: 'Emily Chua',
        guardianName: 'Chua Lay Kim',
        guardianPhone: '+60198765432',
        ...by,
      }),
    );
    await assertSucceeds(updateDoc(ref, { status: 'archived', ...by }));
    await assertSucceeds(updateDoc(ref, { status: 'active', ...by }));
  });

  test("an admin's edits must be valid and record who and when", async () => {
    const ref = doc(as('admin'), 'students/m1');
    await assertFails(updateDoc(ref, { guardianPhone: '0123456789', ...by }));
    await assertFails(updateDoc(ref, { name: '', ...by }));
    await assertFails(updateDoc(ref, { status: 'deleted', ...by }));
    await assertFails(updateDoc(ref, { name: 'Emily' }));
    await assertFails(updateDoc(ref, { name: 'Emily', updatedAt: serverTimestamp(), updatedBy: 'ali' }));
    await assertFails(updateDoc(ref, { extra: 1, ...by }));
  });

  test('an edit cannot change a student\'s class at the same time', async () => {
    const ref = doc(as('admin'), 'students/m1');
    await assertFails(updateDoc(ref, { classId: '1-amanah', name: 'Emily Chua', ...by }));
    await assertFails(updateDoc(ref, { classId: '1-amanah', status: 'archived', ...by }));
  });

  test('an admin deletes a student', () =>
    assertSucceeds(deleteDoc(doc(as('admin'), 'students/m1'))));

  // The query SchoolAdminService.deleteStudent makes first. b1 is marked in
  // the registers of 5-bijak and 5-mesra; m1 in none.
  test("an admin finds a student's marks in any class's registers", async () => {
    const marks = (id) =>
      getDocs(
        query(collection(as('admin'), 'attendance'), where(new FieldPath('entries', id), '!=', null)),
      );
    const classes = (await assertSucceeds(marks('b1'))).docs.map((d) => d.data().classId);
    assert.deepEqual(new Set(classes), new Set(['5-bijak', '5-mesra']));
    assert.equal((await assertSucceeds(marks('m1'))).size, 0);
  });

  test('a teacher cannot delete a student, even in their own class; nor can a signed-out user', async () => {
    await assertFails(deleteDoc(doc(as('tan'), 'students/m1')));
    await assertFails(deleteDoc(doc(as('ali'), 'students/m1')));
    await assertFails(deleteDoc(doc(anon(), 'students/m1')));
  });
});

// Transfer Student Record (FR-09): only an admin moves a student to another
// class, in a transaction as RecordWriteService.transferStudent writes it.
// Marks already taken stay in the old class's registers: nobody moves them.
describe('admin: transfer (FR-09)', () => {
  const by = { updatedAt: serverTimestamp(), updatedBy: 'admin' };
  const seed = (path, data) =>
    env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), path), data));
  const register = (classId, entries, status = 'submitted') => ({
    classId,
    className: classId,
    date: '2026-10-20',
    teacherId: null,
    entries,
    status,
    submittedAt: Timestamp.fromDate(new Date('2026-10-20T07:30:00+08:00')),
    processedAt: status === 'processed' ? Timestamp.now() : null,
    processedBy: status === 'processed' ? 'admin' : null,
    editedAt: null,
  });

  // What RecordWriteService.transferStudent writes: only the student's new
  // class. [takeOut] and [putIn] also move their mark between that day's
  // registers, as the app did before transfers were kept to after school.
  const transfer = (db, { student, from, to, takeOut = false, putIn }) =>
    runTransaction(db, async (tx) => {
      await tx.get(doc(db, `students/${student}`));
      await tx.get(doc(db, `classes/${to}`));
      tx.update(doc(db, `students/${student}`), { classId: to, ...by });
      if (takeOut) {
        tx.update(doc(db, `attendance/${from}_2026-10-20`), { [`entries.${student}`]: deleteField() });
      }
      if (putIn !== undefined) {
        tx.update(doc(db, `attendance/${to}_2026-10-20`), { [`entries.${student}`]: putIn });
      }
    });

  const read = async (path) => (await getDoc(doc(as('admin'), path))).data();

  test('an admin moves a student to another existing class, recording who and when', async () => {
    await assertSucceeds(updateDoc(doc(as('admin'), 'students/m1'), { classId: '5-bijak', ...by }));
    // Also to a class with no class teacher yet.
    await assertSucceeds(updateDoc(doc(as('admin'), 'students/b1'), { classId: '1-amanah', ...by }));
  });

  test('a transfer changes only classId, to a class that exists, with who and when', async () => {
    const ref = doc(as('admin'), 'students/m1');
    await assertFails(updateDoc(ref, { classId: '9-missing', ...by }));
    await assertFails(updateDoc(ref, { classId: 5, ...by }));
    await assertFails(updateDoc(ref, { classId: '5-bijak' }));
    await assertFails(updateDoc(ref, { classId: '5-bijak', updatedAt: serverTimestamp(), updatedBy: 'ali' }));
    await assertFails(
      updateDoc(ref, { classId: '5-bijak', updatedAt: Timestamp.fromDate(new Date('2026-01-01')), updatedBy: 'admin' }),
    );
    await assertFails(updateDoc(ref, { classId: '5-bijak', status: 'archived', ...by }));
  });

  test('teachers cannot transfer, even into a class of their own', async () => {
    await assertFails(updateDoc(doc(as('tan'), 'students/m1'), { classId: '5-bijak', ...by }));
    await assertFails(updateDoc(doc(as('ali'), 'students/m1'), { classId: '5-bijak', updatedBy: 'ali', updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(as('ali'), 'students/b1'), { classId: 'form_5', updatedBy: 'ali', updatedAt: serverTimestamp() }));
  });

  test('a transfer leaves both registers as they are', async () => {
    await seed('attendance/1-amanah_2026-10-20', register('1-amanah', { a1: 'absent' }));
    await assertSucceeds(transfer(as('admin'), { student: 'b1', from: '5-bijak', to: '1-amanah' }));

    assert.equal((await read('students/b1')).classId, '1-amanah');
    assert.deepEqual((await read('attendance/5-bijak_2026-10-20')).entries, { b1: 'present' });
    assert.deepEqual((await read('attendance/1-amanah_2026-10-20')).entries, { a1: 'absent' });
  });

  test("a transfer cannot move the student's mark, even unchanged between unprocessed registers", async () => {
    await seed('attendance/1-amanah_2026-10-20', register('1-amanah', { a1: 'absent' }));
    await assertFails(
      transfer(as('admin'), { student: 'b1', from: '5-bijak', to: '1-amanah', takeOut: true, putIn: 'present' }),
    );

    // Refused as a whole: the student has not moved either.
    assert.equal((await read('students/b1')).classId, '5-bijak');
    assert.deepEqual((await read('attendance/5-bijak_2026-10-20')).entries, { b1: 'present' });
    assert.deepEqual((await read('attendance/1-amanah_2026-10-20')).entries, { a1: 'absent' });
  });

  test('nor only take the mark out, or only put one in', async () => {
    await seed('attendance/1-amanah_2026-10-20', register('1-amanah', {}));
    const db = as('admin');
    await assertFails(transfer(db, { student: 'b1', from: '5-bijak', to: '1-amanah', takeOut: true }));
    await assertFails(transfer(db, { student: 'b1', from: '5-bijak', to: '1-amanah', putIn: 'present' }));
  });

  test('an admin cannot change marks before or after a transfer', async () => {
    await seed('attendance/1-amanah_2026-10-20', register('1-amanah', {}));
    const db = as('admin');
    const changeMarks = async () => {
      await assertFails(updateDoc(doc(db, 'attendance/5-bijak_2026-10-20'), { 'entries.b1': deleteField() }));
      await assertFails(updateDoc(doc(db, 'attendance/1-amanah_2026-10-20'), { 'entries.b1': 'present' }));
    };
    await changeMarks();
    await assertSucceeds(transfer(db, { student: 'b1', from: '5-bijak', to: '1-amanah' }));
    await changeMarks();
  });

  test("the old class's teacher can still resubmit, keeping the transferred student's mark", async () => {
    await seed('students/b1', { ...newStudent('5-mesra', 'admin'), updatedAt: Timestamp.now() });
    const entries = { b1: 'present', b2: 'late' };
    await assertSucceeds(
      updateDoc(doc(as('ali'), 'attendance/5-bijak_2026-10-20'), {
        entries,
        submittedAt: serverTimestamp(),
        editedAt: serverTimestamp(),
      }),
    );
    assert.deepEqual((await read('attendance/5-bijak_2026-10-20')).entries, entries);
  });
});

// Profile → App Settings: users/{uid}/settings/app, and a user's own title
// and name (Personal Information).
// Year-end promotion, written as YearEndPromotionService writes it. Every
// change to a student names a batch in promotion_batches.
describe('admin: year-end promotion', () => {
  const by = (uid = 'admin') => ({ updatedAt: serverTimestamp(), updatedBy: uid });
  const student = (db, id) => doc(db, `students/${id}`);
  const seed = (writes) =>
    env.withSecurityRulesDisabled(async (ctx) => {
      const batch = writeBatch(ctx.firestore());
      for (const [path, data] of Object.entries(writes)) batch.set(doc(ctx.firestore(), path), data);
      await batch.commit();
    });
  const active = (classId, changes = {}) => ({
    name: 'Student',
    classId,
    guardianName: 'Guardian',
    guardianPhone: '+60120000001',
    status: 'active',
    ...changes,
  });
  const batchDoc = (status, classIds = ['4-bijak', '5-bijak', '5-mesra', '1-amanah']) => ({
    academicYear: 2026,
    status,
    classCountsAfter: Object.fromEntries(classIds.map((id) => [id, 0])),
  });

  const move = (from, to, changes = {}) => ({
    classId: to,
    lastClassId: from,
    lastPromotionBatchId: 'running',
    ...by(),
    ...changes,
  });
  const graduate = (from, changes = {}) => ({
    status: 'past_student',
    graduationYear: 2026,
    archiveLabel: 'Year 2026',
    archivedAt: serverTimestamp(),
    lastClassId: from,
    lastPromotionBatchId: 'running',
    ...by(),
    ...changes,
  });
  const undo = (to, changes = {}) => ({
    classId: to,
    status: 'active',
    graduationYear: deleteField(),
    archiveLabel: deleteField(),
    archivedAt: deleteField(),
    lastClassId: deleteField(),
    lastPromotionBatchId: deleteField(),
    ...by(),
    ...changes,
  });

  // f4 is still to be promoted. moved and grad were promoted by the batch
  // "done"; movedNow and gradNow by "running", which has not finished.
  beforeEach(() => {
    const moved = (batch) => active('5-bijak', { lastClassId: '4-bijak', lastPromotionBatchId: batch });
    const grad = (batch) =>
      active('5-bijak', {
        status: 'past_student',
        graduationYear: 2026,
        archiveLabel: 'Year 2026',
        archivedAt: Timestamp.now(),
        lastClassId: '5-bijak',
        lastPromotionBatchId: batch,
      });
    return seed({
      'classes/4-bijak': { name: '4 Bijak', teacherId: 'ali' },
      'promotion_batches/running': batchDoc('in_progress'),
      'promotion_batches/done': batchDoc('completed'),
      'promotion_batches/undone': batchDoc('undone'),
      'promotion_batches/done/snapshots/moved': { studentId: 'moved', previousClassId: '4-bijak' },
      'students/f4': active('4-bijak'),
      'students/left': active('4-bijak', { status: 'archived' }),
      'students/moved': moved('done'),
      'students/movedNow': moved('running'),
      'students/grad': grad('done'),
      'students/gradNow': grad('running'),
    });
  });

  test('an admin moves a student up and graduates Form 5 in a running batch', async () => {
    const db = as('admin');
    await assertSucceeds(updateDoc(student(db, 'f4'), move('4-bijak', '5-bijak')));
    await assertSucceeds(updateDoc(student(db, 'b1'), graduate('5-bijak')));
  });

  test('a student promoted last year is promoted again', () =>
    assertSucceeds(updateDoc(student(as('admin'), 'moved'), graduate('5-bijak'))));

  test('teachers and signed-out users cannot promote, graduate or undo', async () => {
    for (const db of [as('ali'), anon()]) {
      await assertFails(updateDoc(student(db, 'f4'), move('4-bijak', '5-bijak', by('ali'))));
      await assertFails(updateDoc(student(db, 'b1'), graduate('5-bijak', by('ali'))));
      await assertFails(updateDoc(student(db, 'moved'), undo('4-bijak', by('ali'))));
      await assertFails(updateDoc(student(db, 'grad'), undo('5-bijak', by('ali'))));
    }
  });

  test('a promotion needs a batch that is running', async () => {
    const db = as('admin');
    for (const lastPromotionBatchId of ['done', 'undone', 'missing', 5]) {
      await assertFails(updateDoc(student(db, 'f4'), move('4-bijak', '5-bijak', { lastPromotionBatchId })));
      await assertFails(updateDoc(student(db, 'b1'), graduate('5-bijak', { lastPromotionBatchId })));
    }
    const { lastPromotionBatchId: _, ...noBatch } = graduate('5-bijak');
    await assertFails(updateDoc(student(db, 'b1'), noBatch));
  });

  test('a move is to a class in the batch, with the old class, who and when', async () => {
    const ref = student(as('admin'), 'f4');
    await assertFails(updateDoc(ref, move('4-bijak', '9-missing')));
    await assertFails(updateDoc(ref, move('4-bijak', null)));
    await assertFails(updateDoc(ref, move('5-mesra', '5-bijak')));
    await assertFails(updateDoc(ref, move('4-bijak', '5-bijak', { updatedBy: 'ali' })));
    await assertFails(updateDoc(ref, move('4-bijak', '5-bijak', { updatedAt: Timestamp.fromDate(new Date('2026-01-01')) })));
    await assertFails(updateDoc(ref, move('4-bijak', '5-bijak', { name: 'Renamed' })));
    await assertFails(updateDoc(ref, move('4-bijak', '5-bijak', { status: 'archived' })));
  });

  test("graduating records the batch's year and the time, and keeps the class", async () => {
    const ref = student(as('admin'), 'b1');
    await assertFails(updateDoc(ref, graduate('5-bijak', { graduationYear: 2025 })));
    await assertFails(updateDoc(ref, graduate('5-bijak', { graduationYear: '2026' })));
    await assertFails(updateDoc(ref, graduate('5-bijak', { archiveLabel: 2026 })));
    await assertFails(updateDoc(ref, graduate('5-bijak', { archivedAt: Timestamp.fromDate(new Date('2026-01-01')) })));
    await assertFails(updateDoc(ref, graduate('5-bijak', { classId: '5-mesra' })));
    await assertFails(updateDoc(ref, graduate('5-bijak', { classId: null })));
  });

  test('only active students are promoted', async () => {
    const db = as('admin');
    await assertFails(updateDoc(student(db, 'left'), move('4-bijak', '5-bijak')));
    await assertFails(updateDoc(student(db, 'grad'), move('5-bijak', '5-mesra')));
    await assertFails(updateDoc(student(db, 'grad'), graduate('5-bijak')));
  });

  test('a past student cannot be edited, archived, restored or transferred', async () => {
    for (const uid of ['admin', 'ali']) {
      for (const id of ['grad', 'gradNow']) {
        const ref = student(as(uid), id);
        await assertFails(updateDoc(ref, { name: 'Renamed', ...by(uid) }));
        await assertFails(updateDoc(ref, { guardianPhone: '+60198765432', ...by(uid) }));
        await assertFails(updateDoc(ref, { status: 'archived', ...by(uid) }));
        await assertFails(updateDoc(ref, { status: 'active', ...by(uid) }));
        await assertFails(updateDoc(ref, { classId: '5-mesra', ...by(uid) }));
      }
    }
  });

  test('nobody makes a past student by an ordinary edit', async () => {
    await assertFails(updateDoc(student(as('admin'), 'b1'), { status: 'past_student', ...by() }));
    await assertFails(updateDoc(student(as('ali'), 'b1'), { status: 'past_student', ...by('ali') }));
  });

  test("a past student's teacher can still read them", () =>
    assertSucceeds(getDoc(student(as('ali'), 'grad'))));

  test('an admin undoes a completed batch, and can repeat it', async () => {
    const db = as('admin');
    for (const [id, classId] of [['moved', '4-bijak'], ['grad', '5-bijak']]) {
      await assertSucceeds(updateDoc(student(db, id), undo(classId)));
      // Pressing Undo again after it stopped partway.
      await assertSucceeds(updateDoc(student(db, id), undo(classId)));
      const data = (await getDoc(student(db, id))).data();
      assert.equal(data.status, 'active');
      assert.equal(data.classId, classId);
      assert.equal('graduationYear' in data, false);
    }
  });

  test("undoing puts back the year before's promotion fields", () =>
    assertSucceeds(
      updateDoc(student(as('admin'), 'moved'), undo('4-bijak', { lastClassId: '1-amanah', lastPromotionBatchId: 'undone' })),
    ));

  test('a batch that is not completed cannot be undone', async () => {
    await assertFails(updateDoc(student(as('admin'), 'gradNow'), undo('5-bijak')));
    await assertFails(updateDoc(student(as('admin'), 'movedNow'), undo('4-bijak')));
  });

  test('an undo changes nothing else, and leaves the student active', async () => {
    const ref = student(as('admin'), 'grad');
    await assertFails(updateDoc(ref, undo('9-missing')));
    await assertFails(updateDoc(ref, undo('5-bijak', { status: 'archived' })));
    await assertFails(updateDoc(ref, undo('5-bijak', { name: 'Renamed' })));
    await assertFails(updateDoc(ref, undo('5-bijak', { archivedAt: serverTimestamp() })));
    await assertFails(updateDoc(ref, undo('5-bijak', { updatedBy: 'ali' })));
  });

  test('a full write of 200 students into 30 classes is allowed, and undone', async () => {
    const ids = Array.from({ length: 200 }, (_, i) => `s${i}`);
    const classIds = Array.from({ length: 30 }, (_, i) => `c${i}`);
    const from = (i) => classIds[i % 30];
    const to = (i) => classIds[(i + 1) % 30];
    await seed({
      ...Object.fromEntries(classIds.map((id) => [`classes/${id}`, { name: id, teacherId: null }])),
      ...Object.fromEntries(ids.map((id, i) => [`students/${id}`, active(from(i))])),
      'promotion_batches/running': batchDoc('in_progress', classIds),
    });
    const db = as('admin');
    const run = writeBatch(db);
    ids.forEach((id, i) => {
      run.set(doc(db, `promotion_batches/running/snapshots/${id}`), { studentId: id, previousClassId: from(i) });
      run.update(student(db, id), i % 5 === 0 ? graduate(from(i)) : move(from(i), to(i)));
    });
    await assertSucceeds(run.commit());

    await assertSucceeds(updateDoc(doc(db, 'promotion_batches/running'), { status: 'completed' }));
    const back = writeBatch(db);
    ids.forEach((id, i) => back.update(student(db, id), undo(from(i))));
    await assertSucceeds(back.commit());
  });

  test('batches: admins read, create and update; nobody deletes', async () => {
    const db = as('admin');
    await assertSucceeds(getDocs(query(collection(db, 'promotion_batches'), where('status', '==', 'completed'))));
    await assertSucceeds(setDoc(doc(db, 'promotion_batches/new'), batchDoc('in_progress')));
    await assertSucceeds(updateDoc(doc(db, 'promotion_batches/new'), { status: 'completed' }));
    await assertFails(deleteDoc(doc(db, 'promotion_batches/new')));
  });

  test('snapshots: admins read and create; nobody changes or deletes one', async () => {
    const db = as('admin');
    await assertSucceeds(getDocs(collection(db, 'promotion_batches/done/snapshots')));
    await assertSucceeds(setDoc(doc(db, 'promotion_batches/running/snapshots/f4'), { studentId: 'f4' }));
    await assertFails(updateDoc(doc(db, 'promotion_batches/done/snapshots/moved'), { previousClassId: '5-mesra' }));
    await assertFails(deleteDoc(doc(db, 'promotion_batches/done/snapshots/moved')));
  });

  test('teachers and signed-out users cannot use batches or snapshots', async () => {
    for (const db of [as('ali'), anon()]) {
      for (const path of ['promotion_batches/done', 'promotion_batches/done/snapshots/moved']) {
        await assertFails(getDoc(doc(db, path)));
        await assertFails(updateDoc(doc(db, path), { status: 'undone' }));
        await assertFails(deleteDoc(doc(db, path)));
      }
      await assertFails(setDoc(doc(db, 'promotion_batches/new'), batchDoc('in_progress')));
      await assertFails(setDoc(doc(db, 'promotion_batches/running/snapshots/f4'), { studentId: 'f4' }));
    }
  });
});

describe('app settings and personal information', () => {
  const settings = (overrides = {}) => ({
    themeMode: 'dark',
    textScale: 1.2,
    language: 'ms',
    updatedAt: serverTimestamp(),
    ...overrides,
  });

  test('teachers and admins save and read their own settings', async () => {
    for (const uid of ['ali', 'admin']) {
      const ref = doc(as(uid), `users/${uid}/settings/app`);
      await assertSucceeds(setDoc(ref, settings()));
      await assertSucceeds(setDoc(ref, settings({ themeMode: 'light', textScale: 0.8 })));
      await assertSucceeds(setDoc(ref, settings({ textScale: 2.0, classReminders: false })));
      await assertSucceeds(getDoc(ref));
    }
  });

  test('the theme mode is system, light or dark, and nothing else', async () => {
    const ref = doc(as('ali'), 'users/ali/settings/app');
    // System (follow the phone), the default for new users, on create and
    // on update.
    await assertSucceeds(setDoc(ref, settings({ themeMode: 'system' })));
    await assertSucceeds(setDoc(ref, settings({ themeMode: 'light' })));
    await assertSucceeds(updateDoc(ref, { themeMode: 'system', updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { themeMode: 'dark', updatedAt: serverTimestamp() }));
    for (const themeMode of ['System', 'auto', 'read', 'neon', '', null, 1, true]) {
      await assertFails(setDoc(ref, settings({ themeMode })));
      await assertFails(updateDoc(ref, { themeMode, updatedAt: serverTimestamp() }));
    }
    const { themeMode, ...missing } = settings();
    await assertFails(setDoc(ref, missing));
  });

  test("nobody reads or writes someone else's settings", async () => {
    await assertSucceeds(setDoc(doc(as('tan'), 'users/tan/settings/app'), settings()));
    await assertFails(getDoc(doc(as('ali'), 'users/tan/settings/app')));
    await assertFails(getDoc(doc(as('admin'), 'users/tan/settings/app')));
    await assertFails(setDoc(doc(as('ali'), 'users/tan/settings/app'), settings()));
    await assertFails(setDoc(doc(as('admin'), 'users/tan/settings/app'), settings()));
  });

  test('only the app document, with valid values and no extra fields', async () => {
    const db = as('ali');
    const ref = doc(db, 'users/ali/settings/app');
    await assertFails(setDoc(doc(db, 'users/ali/settings/other'), settings()));
    await assertFails(setDoc(ref, settings({ themeMode: 'neon' })));
    await assertFails(setDoc(ref, settings({ textScale: 2.1 })));
    await assertFails(setDoc(ref, settings({ themeMode: 'read' })));
    await assertFails(setDoc(ref, settings({ classReminders: 'yes' })));
    await assertFails(setDoc(ref, settings({ textScale: 0.5 })));
    await assertFails(setDoc(ref, settings({ textScale: 'big' })));
    await assertFails(setDoc(ref, settings({ language: 'fr' })));
    await assertFails(setDoc(ref, settings({ role: 'admin' })));
    await assertFails(setDoc(ref, settings({ updatedAt: Timestamp.now() })));
    const { language, ...missing } = settings();
    await assertFails(setDoc(ref, missing));
  });

  test('settings are not deleted from the app', async () => {
    const ref = doc(as('ali'), 'users/ali/settings/app');
    await assertSucceeds(setDoc(ref, settings()));
    await assertFails(deleteDoc(ref));
  });

  test('signed out, settings are denied', async () => {
    const db = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(db, 'users/ali/settings/app')));
    await assertFails(setDoc(doc(db, 'users/ali/settings/app'), settings()));
  });

  test('users change their own title and name, nothing else', async () => {
    for (const uid of ['ali', 'admin']) {
      const ref = doc(as(uid), `users/${uid}`);
      await assertSucceeds(updateDoc(ref, { title: 'Dr.', name: 'New Name' }));
      await assertFails(updateDoc(ref, { title: 'Encik' }));
      await assertFails(updateDoc(ref, { name: ' Padded ' }));
      await assertFails(updateDoc(ref, { role: uid === 'admin' ? 'teacher' : 'admin' }));
      await assertFails(updateDoc(ref, { classIds: ['5-mesra'] }));
    }
    await assertFails(updateDoc(doc(as('ali'), 'users/tan'), { name: 'Hacked' }));
  });
});

// Who reads which classes: admins every class and student; teachers only
// their own classes (the Profile's Homeroom Class and "Homeroom teacher
// of" ask with teacherId == their uid).
describe('class access by role', () => {
  test('admins list every class, assigned or not, and any class\'s students', async () => {
    const db = as('admin');
    const classes = await assertSucceeds(getDocs(collection(db, 'classes')));
    assert.deepEqual(
      classes.docs.map((d) => d.id).sort(),
      ['1-amanah', '5-bijak', '5-mesra', 'form_5'],
    );
    await assertSucceeds(getDoc(doc(db, 'classes/5-mesra')));
    await assertSucceeds(getDocs(query(collection(db, 'students'), where('classId', '==', '5-mesra'))));
    await assertSucceeds(getDocs(collection(db, 'students')));
  });

  test('a teacher lists their own classes and their students', async () => {
    const db = as('ali');
    const mine = await assertSucceeds(
      getDocs(query(collection(db, 'classes'), where('teacherId', '==', 'ali'))),
    );
    assert.deepEqual(mine.docs.map((d) => d.id).sort(), ['5-bijak', 'form_5']);
    await assertSucceeds(getDoc(doc(db, 'classes/5-bijak')));
    await assertSucceeds(getDocs(query(collection(db, 'students'), where('classId', '==', '5-bijak'))));
  });

  test('a teacher cannot list every class or read another class', async () => {
    const db = as('ali');
    await assertFails(getDocs(collection(db, 'classes')));
    await assertFails(getDoc(doc(db, 'classes/5-mesra')));
    await assertFails(getDocs(query(collection(db, 'students'), where('classId', '==', '5-mesra'))));
    await assertFails(getDocs(collection(db, 'students')));
  });
});

describe('AI summaries, usage and feedback (FR-AI-01, NFR-AI-03)', () => {
  const summary = (classId, uid, changes = {}) => ({
    classId,
    className: classId,
    month: '2026-10',
    language: 'en',
    summaryText: 'In October 2026, the attendance rate of 5 Bijak was 92.4%.',
    statsKey: '1a2b3c4d',
    generatedBy: uid,
    generatedAt: serverTimestamp(),
    ...changes,
  });
  const summaryDoc = (db, id) => doc(db, `aiSummaries/${id}`);

  test('own class: save and read a summary', async () => {
    const db = as('ali');
    await assertSucceeds(setDoc(summaryDoc(db, '5-bijak_2026-10_en'), summary('5-bijak', 'ali')));
    await assertSucceeds(getDoc(summaryDoc(db, '5-bijak_2026-10_en')));
  });

  test('checking for a summary not saved yet is allowed', () =>
    assertSucceeds(getDoc(summaryDoc(as('ali'), 'form_5_2026-10_ms'))));

  test("another teacher's class is denied", async () => {
    await assertFails(setDoc(summaryDoc(as('ali'), '5-mesra_2026-10_en'), summary('5-mesra', 'ali')));
    await assertFails(getDoc(summaryDoc(as('ali'), '5-mesra_2026-10_en')));
  });

  test('admins cannot save or read summaries (teachers only)', async () => {
    await assertFails(setDoc(summaryDoc(as('admin'), '5-mesra_2026-10_en'), summary('5-mesra', 'admin')));
    await assertFails(getDoc(summaryDoc(as('admin'), '5-bijak_2026-10_en')));
  });

  test('admins cannot use the daily AI limit or rate summaries', async () => {
    await assertFails(setDoc(doc(as('admin'), 'aiUsage/admin_2026-10-21'), { uid: 'admin', date: '2026-10-21', requestCount: 1 }));
    await assertFails(setDoc(doc(as('admin'), 'aiFeedback/5-bijak_2026-10_en_admin'), {
      summaryId: '5-bijak_2026-10_en',
      uid: 'admin',
      rating: 'up',
      createdAt: serverTimestamp(),
    }));
  });

  test('a summary must match its ID, be by the user and saved now', async () => {
    const save = (id, changes) => setDoc(summaryDoc(as('ali'), id), summary('5-bijak', 'ali', changes));
    await assertFails(save('5-bijak_2026-11_en', {}));
    await assertFails(save('5-bijak_2026-10_zh', { language: 'zh' }));
    await assertFails(save('5-bijak_2026-10_en', { generatedBy: 'tan' }));
    await assertFails(save('5-bijak_2026-10_en', { generatedAt: Timestamp.now() }));
    await assertFails(save('5-bijak_2026-10_en', { studentNames: ['Aisyah'] }));
  });

  test('summaries cannot be listed or deleted', async () => {
    await assertFails(getDocs(collection(as('ali'), 'aiSummaries')));
    await assertFails(deleteDoc(summaryDoc(as('admin'), '5-bijak_2026-10_en')));
  });

  const usageDoc = (db, id) => doc(db, `aiUsage/${id}`);

  test('daily usage: created at 1, then +1 at a time up to 5', async () => {
    const db = as('ali');
    const usage = usageDoc(db, 'ali_2026-10-21');
    await assertFails(setDoc(usage, { uid: 'ali', date: '2026-10-21', requestCount: 0 }));
    await assertSucceeds(setDoc(usage, { uid: 'ali', date: '2026-10-21', requestCount: 1 }));
    for (let count = 2; count <= 5; count++) {
      await assertSucceeds(updateDoc(usage, { requestCount: increment(1) }));
    }
    await assertFails(updateDoc(usage, { requestCount: increment(1) }));
    await assertSucceeds(getDoc(usage));
  });

  test('usage cannot be reset, skipped or written for someone else', async () => {
    const db = as('ali');
    const usage = usageDoc(db, 'ali_2026-10-21');
    await assertSucceeds(setDoc(usage, { uid: 'ali', date: '2026-10-21', requestCount: 1 }));
    await assertFails(updateDoc(usage, { requestCount: 0 }));
    await assertFails(updateDoc(usage, { requestCount: 3 }));
    await assertFails(deleteDoc(usage));
    await assertFails(setDoc(usageDoc(db, 'tan_2026-10-21'), { uid: 'tan', date: '2026-10-21', requestCount: 1 }));
    await assertFails(getDoc(usageDoc(as('tan'), 'ali_2026-10-21')));
  });

  const feedbackDoc = (db, id) => doc(db, `aiFeedback/${id}`);
  const rating = (uid, value) => ({
    summaryId: '5-bijak_2026-10_en',
    uid,
    rating: value,
    createdAt: serverTimestamp(),
  });

  test('feedback: own rating only; admins read it', async () => {
    await assertSucceeds(setDoc(feedbackDoc(as('ali'), '5-bijak_2026-10_en_ali'), rating('ali', 'up')));
    await assertSucceeds(setDoc(feedbackDoc(as('ali'), '5-bijak_2026-10_en_ali'), rating('ali', 'down')));
    await assertFails(setDoc(feedbackDoc(as('ali'), '5-bijak_2026-10_en_tan'), rating('tan', 'up')));
    await assertFails(setDoc(feedbackDoc(as('ali'), '5-bijak_2026-10_en_ali'), rating('ali', 'meh')));
    await assertFails(getDoc(feedbackDoc(as('ali'), '5-bijak_2026-10_en_ali')));
    await assertSucceeds(getDoc(feedbackDoc(as('admin'), '5-bijak_2026-10_en_ali')));
  });
});
