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
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id'].toString()) ?? 0,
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
    this.createdAt,
    this.updatedAt,
  });

  factory AttendanceSettingsModel.fromJson(Map<String, dynamic> json) {
    final trackingRaw = json['tracking_methods'] as List<dynamic>? ?? [];
    final daysRaw = json['working_days'] as List<dynamic>? ?? [];

    return AttendanceSettingsModel(
      id: json['id'].toString(),
      company: json['company'] is int ? json['company'] as int : int.tryParse(json['company'].toString()) ?? 0,
      trackingMethods: trackingRaw.map((e) => e.toString()).toList(),
      workingDays: daysRaw.map((e) => e.toString()).toList(),
      standardWorkHours: double.tryParse(json['standard_work_hours'].toString()) ?? 0,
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
      createdAt: json['created_at'] == null ? null : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null ? null : DateTime.tryParse(json['updated_at'].toString()),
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
    };
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class AttendanceSettingsHistoryByIdData {
  final String? modelName;
  final String? companyName;

  AttendanceSettingsHistoryByIdData({this.modelName, this.companyName});

  factory AttendanceSettingsHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return AttendanceSettingsHistoryByIdData(
      modelName: json['model_name']?.toString(),
      companyName: json['company_name']?.toString(),
    );
  }
}
