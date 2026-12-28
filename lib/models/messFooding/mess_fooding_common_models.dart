/// Parsing helpers and the small shapes every mess fooding model shares: the
/// company, the pay period, an employee and a location as the utils lists and
/// the nested `…_information` objects send them.
library;

int messFoodingInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// Money arrives as a string (`"1500.00"`) from the serializers and as a
/// Decimal-encoded string from the aggregates; a plain number is accepted too.
double messFoodingDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

DateTime? messFoodingDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

// ── Company ─────────────────────────────────────────────────────────────────

/// A company as the utils `companies` list and a config's `company_information`
/// send it (`id`, `name`, `short_name`).
class MessFoodingCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const MessFoodingCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory MessFoodingCompanyModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingCompanyModel(
      id: messFoodingInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }

  String get label {
    final short = shortName;
    return short == null || short.isEmpty ? name : '$name ($short)';
  }
}

// ── Location ────────────────────────────────────────────────────────────────

/// A company location from the utils `locations` list (`id`, `name`,
/// `location_code`).
class MessFoodingLocationOption {
  final int id;
  final String name;
  final String? locationCode;

  const MessFoodingLocationOption({
    required this.id,
    required this.name,
    this.locationCode,
  });

  factory MessFoodingLocationOption.fromJson(Map<String, dynamic> json) {
    return MessFoodingLocationOption(
      id: messFoodingInt(json['id']),
      name: json['name'] as String? ?? '',
      locationCode: json['location_code']?.toString(),
    );
  }

  /// `"HQ - Head Office"`, the web's label.
  String get label {
    final code = locationCode;
    return code == null || code.isEmpty ? name : '$code - $name';
  }
}

// ── Pay period ──────────────────────────────────────────────────────────────

/// A pay period. The header's `pay_period_information` carries all of it; the
/// utils `payperiods` list carries only `id`, `period_name`, `start_date` and
/// `end_date`, so the rest is optional.
class MessFoodingPayPeriodModel {
  final int id;
  final int? companyId;
  final String? companyName;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? paymentDate;
  final String? status;

  const MessFoodingPayPeriodModel({
    required this.id,
    this.companyId,
    this.companyName,
    required this.periodName,
    this.startDate,
    this.endDate,
    this.paymentDate,
    this.status,
  });

  factory MessFoodingPayPeriodModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingPayPeriodModel(
      id: messFoodingInt(json['id']),
      companyId: json['company'] == null
          ? null
          : messFoodingInt(json['company']),
      companyName: json['company_name']?.toString(),
      periodName: json['period_name'] as String? ?? '',
      startDate: messFoodingDate(json['start_date']),
      endDate: messFoodingDate(json['end_date']),
      paymentDate: messFoodingDate(json['payment_date']),
      status: json['status']?.toString(),
    );
  }

  /// Entries (disbursements, collections) can only be written to an open
  /// period; the backend refuses any other.
  bool get isOpen => (status ?? 'OPEN').toUpperCase() == 'OPEN';
}

// ── Employee ────────────────────────────────────────────────────────────────

/// An active employee from the collection utils `employees` list.
class MessFoodingEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  const MessFoodingEmployeeOption({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  factory MessFoodingEmployeeOption.fromJson(Map<String, dynamic> json) {
    return MessFoodingEmployeeOption(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name'] as String? ?? '',
      middleName: json['employee_middle_name'] as String? ?? '',
      lastName: json['employee_last_name'] as String? ?? '',
      departmentName: json['employee_department__name']?.toString(),
      designationName: json['employee_designation__title']?.toString(),
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  /// `"EMP-001 - Jane Doe"`.
  String get label => fullName.isEmpty ? employeeId : '$employeeId - $fullName';
}

// ── Audit history module data ───────────────────────────────────────────────

/// What a `{pk}/history/` answer says about the record itself: only the model
/// name and id (the caller already has the record's own name).
class MessFoodingHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const MessFoodingHistoryByIdData({this.modelName, this.recordId});

  factory MessFoodingHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return MessFoodingHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}

// ── Pagination ──────────────────────────────────────────────────────────────

/// `count`, `total_pages`, `current_page`, `page_size` of a paginated list.
class MessFoodingPageInfo {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;

  const MessFoodingPageInfo({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
  });

  factory MessFoodingPageInfo.fromJson(Map<String, dynamic> json) {
    return MessFoodingPageInfo(
      count: messFoodingInt(json['count']),
      totalPages: messFoodingInt(json['total_pages'], 1),
      currentPage: messFoodingInt(json['current_page'], 1),
      pageSize: messFoodingInt(json['page_size'], 20),
    );
  }
}

List<T> messFoodingResults<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) parse,
) {
  final raw = json['results'] as List<dynamic>? ?? const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(parse)
      .toList(growable: false);
}
