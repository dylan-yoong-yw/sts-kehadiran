import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/student.dart';

class StudentMove {
  const StudentMove({
    required this.studentId,
    required this.fromForm,
    required this.fromClassId,
    required this.fromClassName,
    required this.toClassId, // null when graduating Form 5
    required this.toClassName, // null when graduating Form 5
    required this.previousStatus,
    required this.previousGraduationYear,
    required this.previousArchiveLabel,
    required this.previousLastClassId,
    required this.previousLastPromotionBatchId,
  });

  final String studentId;
  final int fromForm;
  final String fromClassId;
  final String fromClassName;
  final String? toClassId;
  final String? toClassName;
  final String previousStatus;
  final int? previousGraduationYear;
  final String? previousArchiveLabel;
  final String? previousLastClassId;
  final String? previousLastPromotionBatchId;

  bool get isGraduating => fromForm == 5;
}

class PromotionPlan {
  const PromotionPlan({
    required this.closingYear,
    required this.moves,
    required this.formCounts,
    required this.missingTargetClasses,
    required this.alreadyPromoted,
    required this.expectedClassCounts,
  });

  final int closingYear;
  final List<StudentMove> moves;
  final Map<int, int> formCounts;
  final List<String> missingTargetClasses;
  final bool alreadyPromoted;
  final Map<String, int> expectedClassCounts;

  int get totalStudents => moves.length;
}

class YearEndPromotionService {
  YearEndPromotionService(this._db, this._currentAdminUid);

  final FirebaseFirestore _db;
  final String _currentAdminUid;
  static final RegExp _classPattern = RegExp(r'^([1-5])\s*(.*)$');

  /// A class name without case or spaces, so "4 Bijak" and "4bijak" match.
  static String _nameKey(String name) =>
      name.toUpperCase().replaceAll(RegExp(r'\s+'), '');

  static const int _maxPromoteStudentsPerBatch = 200; // 2 writes each = 400 ops
  static const int _maxUndoOpsPerBatch =
      400; // safely below Firestore's 500 limit
  static const int _maxWhereInValues = 30; // Firestore whereIn limit

  Future<PromotionPlan> buildDryRunPlan({required int closingYear}) async {
    final existingBatch = await _db
        .collection('promotion_batches')
        .where('academicYear', isEqualTo: closingYear)
        .where('status', whereIn: ['in_progress', 'completed'])
        .limit(1)
        .get();

    if (existingBatch.docs.isNotEmpty) {
      return PromotionPlan(
        closingYear: closingYear,
        moves: const [],
        formCounts: const {},
        missingTargetClasses: const [],
        alreadyPromoted: true,
        expectedClassCounts: const {},
      );
    }

    final classesSnap = await _db.collection('classes').get();
    final classById = <String, Map<String, dynamic>>{};
    final classIdByName = <String, String>{};
    final classIdByNameKey = <String, String>{};
    final expectedCounts = <String, int>{};

    for (final doc in classesSnap.docs) {
      final data = doc.data();
      final name = (data['name'] as String? ?? '').trim();
      classById[doc.id] = data;
      classIdByName[name.toUpperCase()] = doc.id;
      classIdByNameKey[_nameKey(name)] = doc.id;
      expectedCounts[doc.id] = 0; // Form 1 classes naturally stay at 0
    }

    final studentsSnap = await _db
        .collection('students')
        .where('status', isEqualTo: 'active')
        .get();

    final moves = <StudentMove>[];
    final formCounts = <int, int>{};
    final missingTargets = <String>{};

    for (final doc in studentsSnap.docs) {
      final data = doc.data();
      final fromClassId = data['classId'] as String?;
      if (fromClassId == null || !classById.containsKey(fromClassId)) continue;

      final fromClassName = (classById[fromClassId]!['name'] as String? ?? '')
          .trim();
      final match = _classPattern.firstMatch(fromClassName);
      if (match == null) continue;

      final fromForm = int.parse(match.group(1)!);
      formCounts[fromForm] = (formCounts[fromForm] ?? 0) + 1;

      if (fromForm == 5) {
        moves.add(
          StudentMove(
            studentId: doc.id,
            fromForm: 5,
            fromClassId: fromClassId,
            fromClassName: fromClassName,
            toClassId: null,
            toClassName: null,
            previousStatus: data['status'] as String? ?? 'active',
            previousGraduationYear: data['graduationYear'] as int?,
            previousArchiveLabel: data['archiveLabel'] as String?,
            previousLastClassId: data['lastClassId'] as String?,
            previousLastPromotionBatchId:
                data['lastPromotionBatchId'] as String?,
          ),
        );
      } else {
        // The same name in the next form, e.g. "4 Bijak" to "5 Bijak". A
        // class spelled the same way wins over one spaced differently.
        final nextClassName = '${fromForm + 1}${fromClassName.substring(1)}';
        final toClassId =
            classIdByName[nextClassName.toUpperCase()] ??
            classIdByNameKey[_nameKey(nextClassName)];

        if (toClassId == null) {
          missingTargets.add(nextClassName);
          continue;
        }

        expectedCounts[toClassId] = (expectedCounts[toClassId] ?? 0) + 1;

        moves.add(
          StudentMove(
            studentId: doc.id,
            fromForm: fromForm,
            fromClassId: fromClassId,
            fromClassName: fromClassName,
            toClassId: toClassId,
            toClassName: nextClassName,
            previousStatus: data['status'] as String? ?? 'active',
            previousGraduationYear: data['graduationYear'] as int?,
            previousArchiveLabel: data['archiveLabel'] as String?,
            previousLastClassId: data['lastClassId'] as String?,
            previousLastPromotionBatchId:
                data['lastPromotionBatchId'] as String?,
          ),
        );
      }
    }

    return PromotionPlan(
      closingYear: closingYear,
      moves: moves,
      formCounts: formCounts,
      missingTargetClasses: missingTargets.toList()..sort(),
      alreadyPromoted: false,
      expectedClassCounts: expectedCounts,
    );
  }

  Future<String> executePromotion(PromotionPlan plan) async {
    final batchRef = _db.collection('promotion_batches').doc();

    // 1. Mark batch in_progress (idempotency lock)
    await batchRef.set({
      'academicYear': plan.closingYear,
      'status': 'in_progress',
      'executedBy': _currentAdminUid,
      'executedAt': FieldValue.serverTimestamp(),
      'totalStudents': plan.totalStudents,
      'formCounts': plan.formCounts.map((k, v) => MapEntry('$k', v)),
      'classCountsAfter': plan.expectedClassCounts,
    });

    // 2. Write snapshots + student updates in chunks of 200 students (400 writes)
    for (var i = 0; i < plan.moves.length; i += _maxPromoteStudentsPerBatch) {
      final end = (i + _maxPromoteStudentsPerBatch < plan.moves.length)
          ? i + _maxPromoteStudentsPerBatch
          : plan.moves.length;
      final chunk = plan.moves.sublist(i, end);
      final writeBatch = _db.batch();

      for (final move in chunk) {
        final snapshotRef = batchRef
            .collection('snapshots')
            .doc(move.studentId);
        writeBatch.set(snapshotRef, {
          'studentId': move.studentId,
          'previousClassId': move.fromClassId,
          'previousStatus': move.previousStatus,
          'previousGraduationYear': move.previousGraduationYear,
          'previousArchiveLabel': move.previousArchiveLabel,
          'previousLastClassId': move.previousLastClassId,
          'previousLastPromotionBatchId': move.previousLastPromotionBatchId,
        });

        final studentRef = _db.collection('students').doc(move.studentId);
        if (move.isGraduating) {
          // Keeps classId pointing to the old Form 5 class so teachers can
          // still read historical registers; status 'past_student' locks edits.
          writeBatch.update(studentRef, {
            'status': StudentStatus.pastStudent.stored,
            'graduationYear': plan.closingYear,
            'archiveLabel': 'Year ${plan.closingYear}',
            'archivedAt': FieldValue.serverTimestamp(),
            'lastClassId': move.fromClassId,
            'lastPromotionBatchId': batchRef.id,
            'updatedAt': FieldValue.serverTimestamp(),
            'updatedBy': _currentAdminUid,
          });
        } else {
          writeBatch.update(studentRef, {
            'classId': move.toClassId,
            'lastClassId': move.fromClassId,
            'lastPromotionBatchId': batchRef.id,
            'updatedAt': FieldValue.serverTimestamp(),
            'updatedBy': _currentAdminUid,
          });
        }
      }

      await writeBatch.commit();
    }

    // 3. Finalize batch (class totals are computed from active students)
    await batchRef.update({
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });

    return batchRef.id;
  }

  Future<void> undoPromotion(String batchId) async {
    final batchRef = _db.collection('promotion_batches').doc(batchId);
    final batchDoc = await batchRef.get();
    if (!batchDoc.exists || batchDoc.data()?['status'] != 'completed') {
      throw StateError('This promotion batch cannot be undone.');
    }

    // Block undo if any new active Form 1 students were enrolled post-transfer
    final classesSnap = await _db.collection('classes').get();
    final form1ClassIds = <String>[];
    for (final c in classesSnap.docs) {
      final name = (c.data()['name'] as String? ?? '').trim();
      final match = _classPattern.firstMatch(name);
      if (match != null && match.group(1) == '1') {
        form1ClassIds.add(c.id);
      }
    }

    for (var i = 0; i < form1ClassIds.length; i += _maxWhereInValues) {
      final end = (i + _maxWhereInValues < form1ClassIds.length)
          ? i + _maxWhereInValues
          : form1ClassIds.length;
      final idChunk = form1ClassIds.sublist(i, end);

      final form1Students = await _db
          .collection('students')
          .where('status', isEqualTo: 'active')
          .where('classId', whereIn: idChunk)
          .limit(1)
          .get();

      if (form1Students.docs.isNotEmpty) {
        throw StateError(
          'Cannot auto-undo because new Form 1 students have already been enrolled.',
        );
      }
    }

    final snapshots = await batchRef.collection('snapshots').get();

    for (var i = 0; i < snapshots.docs.length; i += _maxUndoOpsPerBatch) {
      final end = (i + _maxUndoOpsPerBatch < snapshots.docs.length)
          ? i + _maxUndoOpsPerBatch
          : snapshots.docs.length;
      final chunk = snapshots.docs.sublist(i, end);
      final wb = _db.batch();

      for (final snap in chunk) {
        final d = snap.data();
        final prevClassId = d['previousClassId'] as String;
        final prevStatus = d['previousStatus'] as String? ?? 'active';
        final prevGraduationYear = d['previousGraduationYear'] as int?;
        final prevArchiveLabel = d['previousArchiveLabel'] as String?;
        final prevLastClassId = d['previousLastClassId'] as String?;
        final prevLastPromotionBatchId =
            d['previousLastPromotionBatchId'] as String?;

        wb.update(_db.collection('students').doc(snap.id), {
          'classId': prevClassId,
          'status': prevStatus,
          'graduationYear': prevGraduationYear ?? FieldValue.delete(),
          'archiveLabel': prevArchiveLabel ?? FieldValue.delete(),
          'archivedAt': FieldValue.delete(),
          'lastClassId': prevLastClassId ?? FieldValue.delete(),
          'lastPromotionBatchId':
              prevLastPromotionBatchId ?? FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': _currentAdminUid,
        });
      }

      await wb.commit();
    }

    await batchRef.update({
      'status': 'undone',
      'undoneBy': _currentAdminUid,
      'undoneAt': FieldValue.serverTimestamp(),
    });
  }
}
