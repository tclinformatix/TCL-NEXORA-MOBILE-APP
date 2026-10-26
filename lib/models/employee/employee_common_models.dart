import 'package:intl/intl.dart';

/// Parsing helpers and the small shapes every employee model shares: the
/// company, a page of results, the audit-history header and the employment
/// statuses. Employee List, the export, the bulk upload and Add Employee all
/// speak the same dialect.

int employeeInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// A nullable amount: the serializers send `"1000.00"`, or `null` for none.
double? employeeNumber(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

bool employeeBool(dynamic v) {
  if (v is bool) return v;
  final text = v?.toString().toLowerCase();
  return text == 'true' || text == '1';
}

DateTime? employeeDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

String employeeString(dynamic v) => v?.toString().trim() ?? '';

String? employeeNullableString(dynamic v) {
  final text = v?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

Map<String, dynamic> employeeMap(dynamic v) =>
    v is Map<String, dynamic> ? v : const {};

/// `{key: label}` choice maps from `utils/?static=true`, in the backend's order.
Map<String, String> employeeLabelMap(dynamic v) => v is Map
    ? v.map((key, label) => MapEntry(key.toString(), label?.toString() ?? ''))
    : const {};

/// The last path segment of a stored file's URL (its file name).
String? employeeFileName(String? url) {
  if (url == null) return null;
  final segments = Uri.tryParse(url)?.pathSegments ?? const <String>[];
  return segments.isEmpty ? url : segments.last;
}

/// The `yyyy-MM-dd` every employee endpoint takes and answers.
String employeeApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

/// `12 Mar 2025` for a date shown to the user; an em dash for none.
String formatEmployeeDate(DateTime? date) =>
    date == null ? '—' : DateFormat('dd MMM yyyy').format(date);

/// A date held without a time of day.
DateTime employeeDateOnly(DateTime date) =>
    DateTime(date.year, date.month, date.day);

DateTime employeeToday() => employeeDateOnly(DateTime.now());

/// The documents an employee form takes (certificates, scanned copies) and the
/// photo, as the backend and the web accept them.
const List<String> employeeDocumentExtensions = [
  'pdf',
  'doc',
  'docx',
  'jpg',
  'jpeg',
  'png',
];

/// National ID and passport scans are not offered as Word documents.
const List<String> employeeIdentityScanExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
];
const List<String> employeePhotoExtensions = ['jpg', 'jpeg', 'png'];
const int employeeDocumentMaxBytes = 10 * 1024 * 1024;
const int employeePhotoMaxBytes = 5 * 1024 * 1024;

// ── Statuses ────────────────────────────────────────────────────────────────

/// The employment statuses `employee-basic-utils/?static=true` lists, used until
/// (or when) the answer is missing.
const Map<String, String> employeeDefaultStatuses = {
  'Active': 'Active',
  'Inactive': 'Inactive',
  'On Leave': 'On Leave',
  'Resigned': 'Resigned',
  'Terminated': 'Terminated',
  'Retired': 'Retired',
};

/// The list opens on Active employees, as the web's does.
const String employeeDefaultStatusFilter = 'Active';

/// The date an exit status requires, by status → request field. Any other date
/// is dropped by the backend, so only the matching one is ever sent.
const Map<String, String> employeeExitDateFields = {
  'Resigned': 'employee_resigned_date',
  'Terminated': 'employee_termination_date',
  'Retired': 'employee_retired_date',
  'Inactive': 'employee_inactive_date',
};

/// What the exit date of [status] is called ("Resignation Date"…); null when
/// the status carries none.
String? employeeExitDateLabel(String status) => switch (status) {
  'Resigned' => 'Resignation Date',
  'Terminated' => 'Termination Date',
  'Retired' => 'Retirement Date',
  'Inactive' => 'Inactive Date',
  _ => null,
};

// ── Company ─────────────────────────────────────────────────────────────────

class EmployeeCompanyOption {
  final int id;
  final String name;

  const EmployeeCompanyOption({required this.id, required this.name});

  factory EmployeeCompanyOption.fromJson(Map<String, dynamic> json) {
    return EmployeeCompanyOption(
      id: employeeInt(json['id']),
      name: json['name']?.toString() ?? '',
    );
  }
}

List<EmployeeCompanyOption> employeeCompanies(dynamic raw) => raw is List
    ? raw
          .whereType<Map<String, dynamic>>()
          .map(EmployeeCompanyOption.fromJson)
          .toList(growable: false)
    : const [];

// ── Pagination ──────────────────────────────────────────────────────────────

/// `count`, `total_pages`, `current_page`, `page_size` of a paginated list.
class EmployeePageInfo {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;

  const EmployeePageInfo({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
  });

  factory EmployeePageInfo.fromJson(Map<String, dynamic> json) {
    return EmployeePageInfo(
      count: employeeInt(json['count']),
      totalPages: employeeInt(json['total_pages'], 1),
      currentPage: employeeInt(json['current_page'], 1),
      pageSize: employeeInt(json['page_size'], 20),
    );
  }
}

class EmployeePage<T> {
  final List<T> results;
  final EmployeePageInfo page;

  const EmployeePage({required this.results, required this.page});

  factory EmployeePage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final raw = json['results'];
    return EmployeePage(
      results: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(parse)
                .toList(growable: false)
          : const [],
      page: EmployeePageInfo.fromJson(json),
    );
  }
}

// ── Audit history module data ───────────────────────────────────────────────

/// What a `{pk}/history/` answer says about the record itself.
class EmployeeHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const EmployeeHistoryByIdData({this.modelName, this.recordId});

  factory EmployeeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return EmployeeHistoryByIdData(
      modelName: employeeNullableString(json['model_name']),
      recordId: employeeNullableString(json['record_id']),
    );
  }
}
