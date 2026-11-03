// ── Utils Models ──────────────────────────────────────────────────────────────

class AttendanceSettingsCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  AttendanceSettingsCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory AttendanceSettingsCompanyModel.fromJson(Map<String, dynamic> json) {
    return AttendanceSettingsCompanyModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

class AttendanceSettingsUtils {
  final List<AttendanceSettingsCompanyModel> companies;
  final Map<String, String> trackingMethods;
  final Map<String, String> dayChoices;

  AttendanceSettingsUtils({
    this.companies = const [],
    this.trackingMethods = const {},
    this.dayChoices = const {},
  });

  factory AttendanceSettingsUtils.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? [];
    final trackingRaw = json['tracking_methods'] as Map<String, dynamic>? ?? {};
    final daysRaw = json['day_choices'] as Map<String, dynamic>? ?? {};

    return AttendanceSettingsUtils(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(AttendanceSettingsCompanyModel.fromJson)
          .toList(growable: false),
      trackingMethods: trackingRaw.map((k, v) => MapEntry(k, v.toString())),
      dayChoices: daysRaw.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}

// ── Settings Model ────────────────────────────────────────────────────────────

/// Ordered so that index matches the backend's `week_start_date` integer
/// (Monday = 0 ... Sunday = 6), as confirmed by the audit history samples.
const List<String> attendanceSettingsWeekStartDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class AttendanceSettingsModel {
  final String id;
  final int company;
  final List<String> trackingMethods;
  final List<String> workingDays;
  final double standardWorkHours;
  final bool overtimeEnabled;
  final bool geolocationRequired;
  final bool strictAttendance;
  final bool autoLockEnabled;
  final int lockDayOfMonth;
  final int weekStartDate;

  /// How early before shift start / how late after shift end a punch still
  /// counts. `null` means any time.
  final int? punchBeforeShiftMinutes;
  final int? punchAfterShiftMinutes;

  /// `HH:mm` — where one attendance day hands over to the next.
  final String dayStartTime;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AttendanceSettingsModel({
    required this.id,
    required this.company,
    required this.trackingMethods,
    required this.workingDays,
    required this.standardWorkHours,
    required this.overtimeEnabled,
    required this.geolocationRequired,
    required this.strictAttendance,
    required this.autoLockEnabled,
    required this.lockDayOfMonth,
    required this.weekStartDate,
    this.punchBeforeShiftMinutes,
    this.punchAfterShiftMinutes,
    this.dayStartTime = defaultDayStartTime,
    this.createdAt,
    this.updatedAt,
  });

  factory AttendanceSettingsModel.fromJson(Map<String, dynamic> json) {
    final trackingRaw = json['tracking_methods'] as List<dynamic>? ?? [];
    final daysRaw = json['working_days'] as List<dynamic>? ?? [];

    return AttendanceSettingsModel(
      id: json['id'].toString(),
      company: json['company'] is int
          ? json['company'] as int
          : int.tryParse(json['company'].toString()) ?? 0,
      trackingMethods: trackingRaw.map((e) => e.toString()).toList(),
      // The backend answers with day labels ("Monday"), in its own order, but
      // accepts and the form works in keys ("monday") — the web lowercases too.
      workingDays: daysRaw.map((e) => e.toString().toLowerCase()).toList(),
      standardWorkHours:
          double.tryParse(json['standard_work_hours'].toString()) ?? 0,
      overtimeEnabled: json['overtime_enabled'] as bool? ?? false,
      geolocationRequired: json['geolocation_required'] as bool? ?? false,
      strictAttendance: json['strict_attendance'] as bool? ?? false,
      autoLockEnabled: json['auto_lock_enabled'] as bool? ?? false,
      lockDayOfMonth: json['lock_day_of_month'] is int
          ? json['lock_day_of_month'] as int
          : int.tryParse(json['lock_day_of_month'].toString()) ?? 1,
      weekStartDate: json['week_start_date'] is int
          ? json['week_start_date'] as int
          : int.tryParse(json['week_start_date'].toString()) ?? 0,
      punchBeforeShiftMinutes: _intOrNull(json['punch_before_shift_minutes']),
      punchAfterShiftMinutes: _intOrNull(json['punch_after_shift_minutes']),
      dayStartTime: normalizeDayStartTime(json['day_start_time']),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'].toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'company': company,
      'tracking_methods': trackingMethods,
      'working_days': workingDays,
      'standard_work_hours': standardWorkHours,
      'overtime_enabled': overtimeEnabled,
      'geolocation_required': geolocationRequired,
      'strict_attendance': strictAttendance,
      'auto_lock_enabled': autoLockEnabled,
      'lock_day_of_month': lockDayOfMonth,
      'week_start_date': weekStartDate,
      'punch_before_shift_minutes': punchBeforeShiftMinutes,
      'punch_after_shift_minutes': punchAfterShiftMinutes,
      'day_start_time': dayStartTime,
    };
  }
}

// ── Punch Window ──────────────────────────────────────────────────────────────

const String defaultDayStartTime = '00:00';

/// Upper bound the backend accepts for either punch limit.
const int maxPunchLimitMinutes = 1440;

int? _intOrNull(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  return int.tryParse(value.toString());
}

/// `"06:30:00"` / `"06:30"` → `"06:30"`; anything unusable → `"00:00"`.
String normalizeDayStartTime(dynamic value) {
  final text = value?.toString() ?? '';
  return text.length >= 5 ? text.substring(0, 5) : defaultDayStartTime;
}

/// Human wording for one punch limit; `null` minutes means "any time".
/// [before] selects the side: before shift start, or after shift end.
String formatPunchLimit(int? minutes, {required bool before}) {
  if (minutes == null) return 'Any time';
  if (minutes == 0) return before ? 'From shift start' : 'Until shift end';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  final span = [if (hours > 0) '${hours}h', if (rest > 0) '${rest}m'].join(' ');
  return '$span ${before ? 'before' : 'after'} shift';
}

/// One location of a company with its own punch window, or `null` when it
/// simply follows the company's.
class LocationPunchWindowModel {
  final String id;
  final int company;
  final int location;
  final int? punchBeforeShiftMinutes;
  final int? punchAfterShiftMinutes;
  final String dayStartTime;

  const LocationPunchWindowModel({
    required this.id,
    required this.company,
    required this.location,
    this.punchBeforeShiftMinutes,
    this.punchAfterShiftMinutes,
    this.dayStartTime = defaultDayStartTime,
  });

  factory LocationPunchWindowModel.fromJson(Map<String, dynamic> json) {
    return LocationPunchWindowModel(
      id: json['id'].toString(),
      company: _intOrNull(json['company']) ?? 0,
      location: _intOrNull(json['location']) ?? 0,
      punchBeforeShiftMinutes: _intOrNull(json['punch_before_shift_minutes']),
      punchAfterShiftMinutes: _intOrNull(json['punch_after_shift_minutes']),
      dayStartTime: normalizeDayStartTime(json['day_start_time']),
    );
  }
}

/// A row of the `attendance-location-settings/list/` answer: every location
/// the user can see, each with its override or `null`.
class LocationPunchWindowRow {
  final int locationId;
  final String locationName;
  final LocationPunchWindowModel? override;

  const LocationPunchWindowRow({
    required this.locationId,
    required this.locationName,
    this.override,
  });

  factory LocationPunchWindowRow.fromJson(Map<String, dynamic> json) {
    final override = json['override'];
    return LocationPunchWindowRow(
      locationId: _intOrNull(json['location']) ?? 0,
      locationName: json['location_name']?.toString() ?? '',
      override: override is Map<String, dynamic>
          ? LocationPunchWindowModel.fromJson(override)
          : null,
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class AttendanceSettingsHistoryByIdData {
  final String? modelName;
  final String? companyName;

  AttendanceSettingsHistoryByIdData({this.modelName, this.companyName});

  factory AttendanceSettingsHistoryByIdData.fromJson(
    Map<String, dynamic> json,
  ) {
    return AttendanceSettingsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      companyName: json['company_name']?.toString(),
    );
  }
}
