import 'dart:async';

import '../models/admin_agenda.dart';
import '../models/attendance_register.dart';
import '../models/day_submissions.dart';
import '../models/school_class.dart';
import 'attendance_service.dart';
import 'class_service.dart';

/// Supplies the admin's agenda. Screens depend on this interface so tests
/// can supply a fixed or controllable agenda.
abstract class AdminAgendaService {
  /// Emits today's agenda, and again whenever the counts change.
  Stream<AdminAgenda> watchToday();
}

/// Today's agenda counted live from the registers and classes (FR-05,
/// FR-08), the same way the submissions screen counts them: it changes as
/// soon as a register arrives or is processed.
///
/// "Today" is the day when [watchToday] is listened to.
class LiveAdminAgendaService implements AdminAgendaService {
  LiveAdminAgendaService({
    required this.attendance,
    required this.classes,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AttendanceService attendance;
  final ClassService classes;
  final DateTime Function() _now;

  @override
  Stream<AdminAgenda> watchToday() {
    late final StreamController<AdminAgenda> controller;
    StreamSubscription<List<AttendanceRegister>>? registersSub;
    StreamSubscription<List<SchoolClass>>? classesSub;
    List<AttendanceRegister>? registers;
    List<SchoolClass>? schoolClasses;

    // Counts need both lists; until then the card shows it is loading.
    void emit() {
      if ((registers, schoolClasses) case (final r?, final c?)) {
        controller.add(AdminAgenda.forDay(DaySubmissions.from(r, c)));
      }
    }

    controller = StreamController<AdminAgenda>(
      onListen: () {
        registersSub = attendance.watchRegistersOn(_now()).listen((value) {
          registers = value;
          emit();
        }, onError: controller.addError);
        classesSub = classes.watchClasses().listen((value) {
          schoolClasses = value;
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await registersSub?.cancel();
        await classesSub?.cancel();
      },
    );
    return controller.stream;
  }
}
