import 'attendance_records_models.dart';

/// Editing the days of an employee's weekly or monthly attendance report
/// (`PATCH manual-attendance/employee-bulk-save/`).

/// The statuses a day can be set to, as the stored values.
const Map<String, String> reportAttendanceStatuses = {
  'present': 'Present',
  'absent': 'Absent',
  'late': 'Late',
  'half_day': 'Half Day',
  'on_leave': 'On Leave',
  'exchanged_leave': 'Exchanged Leave',
  'holiday': 'Holiday',
};

/// Statuses that carry no check-in / check-out.
const Set<String> reportNoTimeStatuses = {'absent', 'holiday', 'on_leave'};

/// One day as it is being edited: stored status, `HH:mm` times and the day's
/// own remark.
class AttendanceDayDraft {
  final String status;
  final String checkIn;
  final String checkOut;
  final int? leaveId;
  final String remarks;

  const AttendanceDayDraft({
    this.status = '',
    this.checkIn = '',
    this.checkOut = '',
    this.leaveId,
    this.remarks = '',
  });

  factory AttendanceDayDraft.of(WeeklyMonthlyAttendanceDataModel day) =>
      AttendanceDayDraft(
        status: day.rawStatus ?? '',
        checkIn: day.clockInHm ?? '',
        checkOut: day.clockOutHm ?? '',
        leaveId: day.leaveId,
      );

  bool get takesTimes => !reportNoTimeStatuses.contains(status);

  AttendanceDayDraft copyWith({
    String? checkIn,
    String? checkOut,
    String? remarks,
  }) => AttendanceDayDraft(
    status: status,
    checkIn: checkIn ?? this.checkIn,
    checkOut: checkOut ?? this.checkOut,
    leaveId: leaveId,
    remarks: remarks ?? this.remarks,
  );

  AttendanceDayDraft withLeave(int? id) => AttendanceDayDraft(
    status: status,
    checkIn: checkIn,
    checkOut: checkOut,
    leaveId: id,
    remarks: remarks,
  );

  /// The draft after picking [next]. A status without times drops them; one
  /// with times starts from the day's own, or 09:00 - 18:00.
  AttendanceDayDraft withStatus(
    String next,
    WeeklyMonthlyAttendanceDataModel day,
  ) {
    if (reportNoTimeStatuses.contains(next)) {
      return AttendanceDayDraft(
        status: next,
        leaveId: next == 'on_leave' ? leaveId : null,
        remarks: remarks,
      );
    }
    String firstSet(String current, String? original, String fallback) =>
        current.isNotEmpty ? current : (original ?? fallback);
    final start = firstSet(checkIn, day.clockInHm, '09:00');
    return AttendanceDayDraft(
      status: next,
      checkIn: start,
      checkOut: bumpCheckOutIfSameAsCheckIn(
        start,
        firstSet(checkOut, day.clockOutHm, '18:00'),
      ),
      remarks: remarks,
    );
  }

  bool differsFrom(WeeklyMonthlyAttendanceDataModel day) {
    final original = AttendanceDayDraft.of(day);
    return status != original.status ||
        checkIn != original.checkIn ||
        checkOut != original.checkOut ||
        leaveId != original.leaveId ||
        remarks.trim().isNotEmpty;
  }

  /// Why the day can't be saved, or null.
  String? validate(String sharedRemarks) {
    if (status.isEmpty) return 'Select a status';
    if (status == 'on_leave' && leaveId == null) return 'Select a leave type';
    if (takesTimes && (checkIn.isEmpty || checkOut.isEmpty)) {
      return 'Check-in and check-out are required';
    }
    if (remarks.trim().isEmpty && sharedRemarks.trim().isEmpty) {
      return 'Remarks are required';
    }
    return null;
  }

  Map<String, dynamic> toRow(DateTime date) {
    String? apiTime(String value) =>
        !takesTimes || value.isEmpty ? null : '$value:00';
    return {
      'date': reportDayKey(date),
      'status': status,
      'check_in_time': apiTime(checkIn),
      'check_out_time': apiTime(checkOut),
      'leave_id': status == 'on_leave' ? leaveId : null,
      'remarks': remarks.trim(),
    };
  }
}

/// A single punch comes back with identical in and out times, which the API
/// rejects, so check-out starts a minute later. 23:59 is left as it is.
String bumpCheckOutIfSameAsCheckIn(String checkIn, String checkOut) {
  if (checkIn.isEmpty || checkIn != checkOut) return checkOut;
  final parts = checkIn.split(':');
  if (parts.length < 2) return checkOut;
  final hours = int.tryParse(parts[0]);
  final minutes = int.tryParse(parts[1]);
  if (hours == null || minutes == null) return checkOut;
  final total = hours * 60 + minutes + 1;
  if (total >= 24 * 60) return checkOut;
  String pad(int value) => value.toString().padLeft(2, '0');
  return '${pad(total ~/ 60)}:${pad(total % 60)}';
}

/// `yyyy-MM-dd`, the key a day goes by in the request and in its errors.
String reportDayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Why a day can't be edited, or null when it can.
String? reportDayLockReason(
  WeeklyMonthlyAttendanceDataModel day, {
  required bool canUpdate,
  required bool canCreate,
  required DateTime today,
}) {
  if (day.isLocked) return 'Attendance is locked';
  if (day.hasRecord) {
    return canUpdate ? null : 'You do not have permission to update attendance';
  }
  if (!canCreate) return 'You do not have permission to create attendance';
  final todayOnly = DateTime(today.year, today.month, today.day);
  if (day.date.isAfter(todayOnly)) {
    return 'Attendance cannot be entered for a future date';
  }
  return null;
}

class ReportAttendanceSaveResult {
  final int created;
  final int updated;

  const ReportAttendanceSaveResult({this.created = 0, this.updated = 0});

  factory ReportAttendanceSaveResult.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'];
    int count(String key) =>
        summary is Map ? int.tryParse(summary[key]?.toString() ?? '') ?? 0 : 0;
    return ReportAttendanceSaveResult(
      created: count('created'),
      updated: count('updated'),
    );
  }
}

/// The failing days of a refused save (`{errors: [{date, error}]}`), keyed by
/// `yyyy-MM-dd`. Empty when the refusal is not about particular days.
Map<String, String> reportRowErrors(Map<String, dynamic>? body) {
  final errors = body?['errors'];
  if (errors is! List) return const {};
  return {
    for (final entry in errors.whereType<Map>())
      if (entry['date'] != null)
        entry['date'].toString(): entry['error']?.toString() ?? 'Not saved',
  };
}
