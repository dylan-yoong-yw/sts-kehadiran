import 'date_format.dart';

/// The time of day, in Malaysia time, from which a student can be
/// transferred on Monday to Friday (FR-09): after school, so that day's
/// attendance is not affected. To change the cut-off, change only this.
const transferCutOff = Duration(hours: 14, minutes: 30);

/// Malaysia time (Asia/Kuala_Lumpur) is UTC+8 all year.
const _malaysiaUtcOffset = Duration(hours: 8);

/// Whether a student can be transferred at [now]: from [transferCutOff] on
/// Monday to Friday, and at any time on Saturday and Sunday. Uses Malaysia
/// time whatever the phone's time zone.
bool isTransferAllowedAt(DateTime now) {
  final malaysia = now.toUtc().add(_malaysiaUtcOffset);
  if (malaysia.weekday >= DateTime.saturday) return true;
  final timeOfDay = Duration(hours: malaysia.hour, minutes: malaysia.minute);
  return timeOfDay >= transferCutOff;
}

/// Shown while [isTransferAllowedAt] is false.
final transferHoursMessage =
    'Transfers can be made after school hours (from '
    '${DateFormats.time(DateTime.utc(2000).add(transferCutOff))}), '
    "so today's attendance is not affected.";
