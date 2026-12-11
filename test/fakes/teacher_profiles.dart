import 'package:sts_kehadiran/models/user_profile.dart';
import 'package:sts_kehadiran/services/profile_service.dart';
import 'package:sts_kehadiran/services/teacher_service.dart';

/// [ProfileService] that reads teachers' profiles from an
/// [InMemoryTeacherService], so the two share one set of users, as
/// `users/{uid}` is shared in Firestore. An assignment made through the
/// teacher service then reaches the teacher's home like a live Firestore
/// update would.
class TeacherProfiles implements ProfileService {
  TeacherProfiles(this.teachers);

  final InMemoryTeacherService teachers;

  @override
  Stream<UserProfile?> watchProfile(String uid) => teachers
      .watchTeachers()
      .map((list) => list.where((t) => t.id == uid).firstOrNull)
      .map(
        (teacher) => teacher == null
            ? null
            : UserProfile(
                title: teacher.title,
                name: teacher.name,
                role: UserRole.teacher,
                classIds: teacher.classIds,
              ),
      )
      .distinct();

  @override
  Future<void> createTeacherProfile({
    required String uid,
    required String title,
    required String name,
    required String email,
  }) => throw UnimplementedError('Not used by these tests.');

  @override
  Future<void> updateNameAndTitle({
    required String uid,
    required String title,
    required String name,
  }) => throw UnimplementedError('Not used by these tests.');
}
