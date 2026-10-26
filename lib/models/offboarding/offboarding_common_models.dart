import 'package:intl/intl.dart';

/// Parsing helpers and the small shapes every offboarding model shares: the
/// company, an employee (as a utils option and as the `employee_details` blob of
/// a row), a notice-period policy option, and the request statuses. Resignations,
/// terminations and the two policy settings all speak the same dialect.

int offboardingInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// A nullable amount: the serializers send `"1000.00"`, or `null` for none.
double? offboardingMoney(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

DateTime? offboardingDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

String? offboardingNullableString(dynamic v) {
  final text = v?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

Map<String, dynamic> offboardingMap(dynamic v) =>
    v is Map<String, dynamic> ? v : const {};

/// `{key: label}` choice maps from `utils/?static=true`, in the backend's order.
Map<String, String> offboardingLabelMap(dynamic v) => v is Map
    ? v.map((key, label) => MapEntry(key.toString(), label?.toString() ?? ''))
    : const {};

/// The last path segment of a stored file's URL (its file name).
String? offboardingFileName(String? url) {
  if (url == null) return null;
  final segments = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  return segments.isEmpty ? url : segments.last;
}

/// The `yyyy-MM-dd` every offboarding endpoint takes and answers.
String offboardingApiDate(DateTime date) =>
    DateFormat('yyyy-MM-dd').format(date);

/// The longest notice the backend accepts, in days.
const int offboardingMaxNoticeDays = 365;

/// The largest amount the backend accepts (`99999999.99`).
const double offboardingMaxAmount = 99999999.99;

/// The letter / supporting document limits, as the serializers enforce them.
const List<String> offboardingDocumentExtensions = [
  'pdf',
  'doc',
  'docx',
  'jpg',
  'jpeg',
  'png',
];
const int offboardingDocumentMaxBytes = 10 * 1024 * 1024;

// ── Statuses ────────────────────────────────────────────────────────────────

/// The request statuses `utils/?static=true` lists, used until (or when) a
/// screen has no utils answer of its own.
const Map<String, String> offboardingDefaultStatuses = {
  'draft': 'Draft',
  'pending': 'Pending',
  'approved': 'Approved',
  'rejected': 'Rejected',
  'cancelled': 'Cancelled',
};

/// A status key's label; [labels] (the utils map) wins when it has the key.
String offboardingStatusLabel(String status, [Map<String, String>? labels]) {
  final fromUtils = labels?[status];
  if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
  return offboardingDefaultStatuses[status] ?? (status.isEmpty ? '—' : status);
}

// ── Company ─────────────────────────────────────────────────────────────────

class OffboardingCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const OffboardingCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory OffboardingCompanyModel.fromJson(Map<String, dynamic> json) {
    return OffboardingCompanyModel(
      id: offboardingInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: offboardingNullableString(json['short_name']),
    );
  }
}

List<OffboardingCompanyModel> offboardingCompanies(dynamic raw) => raw is List
    ? raw
          .whereType<Map<String, dynamic>>()
          .map(OffboardingCompanyModel.fromJson)
          .toList(growable: false)
    : const [];

// ── Employee ────────────────────────────────────────────────────────────────

/// One employee of the HR lookup (`utils/?company_id=…&employee=true`).
class OffboardingEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const OffboardingEmployeeOption({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.departmentName = '',
    this.designationTitle = '',
  });

  factory OffboardingEmployeeOption.fromJson(Map<String, dynamic> json) {
    return OffboardingEmployeeOption(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      departmentName: json['employee_department__name']?.toString() ?? '',
      designationTitle: json['employee_designation__title']?.toString() ?? '',
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  /// `"Jane Doe (EMP-001)"` — the web's label.
  String get label => fullName.isEmpty ? employeeId : '$fullName ($employeeId)';
}

/// `employee_details` of a list row / the details response.
class OffboardingEmployeeModel {
  final String employeeId;
  final String fullName;
  final String status;
  final String department;
  final String designation;

  const OffboardingEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.status,
    required this.department,
    required this.designation,
  });

  factory OffboardingEmployeeModel.fromJson(Map<String, dynamic> json) {
    return OffboardingEmployeeModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      status: json['employee_status']?.toString() ?? '',
      department: json['employee_department_name']?.toString() ?? '',
      designation: json['employee_designation_name']?.toString() ?? '',
    );
  }

  /// "Name (ID)", or whichever of the two is known.
  String get displayName {
    if (fullName.isEmpty) return employeeId;
    return employeeId.isEmpty ? fullName : '$fullName ($employeeId)';
  }
}

// ── Notice-period policy option ─────────────────────────────────────────────

/// One notice-period policy from `utils/?company_id=…&resignation_policy=true`
/// (or `termination_policy=true`): `{id, notice_period_name, notice_period_days}`.
class OffboardingNoticePolicyOption {
  final int id;
  final String name;
  final int days;

  const OffboardingNoticePolicyOption({
    required this.id,
    required this.name,
    required this.days,
  });

  factory OffboardingNoticePolicyOption.fromJson(Map<String, dynamic> json) {
    return OffboardingNoticePolicyOption(
      id: offboardingInt(json['id']),
      name: json['notice_period_name']?.toString() ?? '',
      days: offboardingInt(json['notice_period_days'], 30),
    );
  }

  /// `"Standard (30 Days)"`.
  String get label =>
      '${name.isEmpty ? 'Policy #$id' : name} ($days ${days == 1 ? 'Day' : 'Days'})';

  /// The web treats a policy whose name mentions "lieu" as payment in lieu of
  /// notice, which is what asks for the payment amount.
  bool get isPaymentInLieu => name.toLowerCase().contains('lieu');
}

// ── Audit history module data ───────────────────────────────────────────────

/// What a `{pk}/history/` answer says about the record itself. The docs only say
/// "same structure as every other audit history by id", so it is parsed
/// defensively.
class OffboardingHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const OffboardingHistoryByIdData({this.modelName, this.recordId});

  factory OffboardingHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return OffboardingHistoryByIdData(
      modelName: offboardingNullableString(json['model_name']),
      recordId: offboardingNullableString(json['record_id']),
    );
  }
}

// ── Pagination ──────────────────────────────────────────────────────────────

/// `count`, `total_pages`, `current_page`, `page_size` of a paginated list.
class OffboardingPageInfo {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;

  const OffboardingPageInfo({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
  });

  factory OffboardingPageInfo.fromJson(Map<String, dynamic> json) {
    return OffboardingPageInfo(
      count: offboardingInt(json['count']),
      totalPages: offboardingInt(json['total_pages'], 1),
      currentPage: offboardingInt(json['current_page'], 1),
      pageSize: offboardingInt(json['page_size'], 20),
    );
  }
}

List<T> offboardingResults<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) parse,
) {
  final raw = json['results'];
  return raw is List
      ? raw.whereType<Map<String, dynamic>>().map(parse).toList(growable: false)
      : const [];
}
