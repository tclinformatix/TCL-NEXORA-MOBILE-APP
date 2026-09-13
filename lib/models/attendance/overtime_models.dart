import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

/// A key/label pair for the small fixed label maps (`calculation_type`,
/// `status`) the utils endpoints return — see
/// `lib/screens/attendance/overtime_api_doc.txt`.
class KeyLabelOption {
  final String key;
  final String label;

  KeyLabelOption({required this.key, required this.label});
}

List<KeyLabelOption> keyLabelOptionsFromMap(Map<String, String> map) {
  return map.entries
      .map((e) => KeyLabelOption(key: e.key, label: e.value))
      .toList(growable: false);
}

Map<String, String> _stringMapFromJson(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

// ── Shared company model (both Overtime Type & Overtime Record utils) ───────

class OvertimeCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  OvertimeCompanyModel({required this.id, required this.name, this.shortName});

  factory OvertimeCompanyModel.fromJson(Map<String, dynamic> json) {
    return OvertimeCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
    );
  }
}

List<OvertimeCompanyModel> _companiesFromJson(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(OvertimeCompanyModel.fromJson)
      .toList(growable: false);
}

// ── Overtime Type ─────────────────────────────────────────────────────────────

/// Response of `GET /overtime-type/utils/?static=true`.
class OvertimeTypeUtilsResponse {
  final List<OvertimeCompanyModel> companies;
  final Map<String, String> calculationTypes;

  OvertimeTypeUtilsResponse({
    required this.companies,
    required this.calculationTypes,
  });

  factory OvertimeTypeUtilsResponse.fromJson(Map<String, dynamic> json) {
    return OvertimeTypeUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      calculationTypes: _stringMapFromJson(json['calculation_type']),
    );
  }
}

/// List item for `GET /overtime-type/fetch-all/` — also the shape returned by
/// create/update, and reused as the View/Edit modal's initial data (there is
/// no separate detail endpoint for overtime types).
class OvertimeTypeListItemModel {
  final int id;
  final int companyId;
  final String companyName;
  final String overtimeName;
  final String overtimeCode;
  final String calculationType;
  final String rateMultiplier;
  final bool isActive;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  OvertimeTypeListItemModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.overtimeName,
    required this.overtimeCode,
    required this.calculationType,
    required this.rateMultiplier,
    required this.isActive,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory OvertimeTypeListItemModel.fromJson(Map<String, dynamic> json) {
    return OvertimeTypeListItemModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      overtimeName: json['overtime_name'] as String? ?? '',
      overtimeCode: json['overtime_code'] as String? ?? '',
      calculationType: json['calculation_type'] as String? ?? '',
      rateMultiplier: json['rate_multiplier']?.toString() ?? '0',
      isActive: json['is_active'] as bool? ?? true,
      description: json['description'] as String? ?? '',
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'].toString()),
    );
  }
}

class OvertimeTypeListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<OvertimeTypeListItemModel> results;

  OvertimeTypeListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory OvertimeTypeListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return OvertimeTypeListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(OvertimeTypeListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

class OvertimeTypeHistoryByIdData {
  final String? modelName;
  final String? name;

  OvertimeTypeHistoryByIdData({this.modelName, this.name});

  factory OvertimeTypeHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return OvertimeTypeHistoryByIdData(
      modelName: json['model_name']?.toString(),
      name: (json['name'] ?? json['overtime_name'])?.toString(),
    );
  }
}

// ── Overtime Record ───────────────────────────────────────────────────────────

class OvertimeTypeRefModel {
  final int id;
  final String overtimeName;
  final String overtimeCode;

  OvertimeTypeRefModel({
    required this.id,
    required this.overtimeName,
    required this.overtimeCode,
  });

  factory OvertimeTypeRefModel.fromJson(Map<String, dynamic> json) {
    return OvertimeTypeRefModel(
      id: _asInt(json['id']),
      overtimeName: json['overtime_name'] as String? ?? '',
      overtimeCode: json['overtime_code'] as String? ?? '',
    );
  }
}

/// Employee option from the overtime-record utils `employee=true` flag.
///
/// NOTE: these entries carry no numeric `id` — only the string `employee_id`
/// (e.g. "TCL99999"), which is also what the detail response's `employee`
/// field holds (e.g. "TCL10126"). The create-request sample's
/// `"employee": 1` is treated as a documentation placeholder inconsistent
/// with every other overtime-record endpoint, so `employee` is sent/read as
/// this string id throughout — see the Known Gotchas section of
/// FEATURE_DEVELOPMENT_GUIDE.md for the general precedent.
class OvertimeEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  OvertimeEmployeeOptionModel({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  factory OvertimeEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return OvertimeEmployeeOptionModel(
      employeeId: json['employee_id'] as String? ?? '',
      firstName: json['employee_first_name'] as String? ?? '',
      middleName: json['employee_middle_name'] as String? ?? '',
      lastName: json['employee_last_name'] as String? ?? '',
      departmentName: json['employee_department__name']?.toString(),
      designationName: json['employee_designation__title']?.toString(),
    );
  }
}

class OvertimePayPeriodModel {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  OvertimePayPeriodModel({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
  });

  factory OvertimePayPeriodModel.fromJson(Map<String, dynamic> json) {
    return OvertimePayPeriodModel(
      id: _asInt(json['id']),
      periodName: json['period_name'] as String? ?? '',
      startDate: json['start_date'] == null
          ? null
          : DateTime.tryParse(json['start_date'].toString()),
      endDate: json['end_date'] == null
          ? null
          : DateTime.tryParse(json['end_date'].toString()),
    );
  }
}

/// Response of `GET /overtime-record/utils/`. Each field is only populated
/// when its corresponding query-param flag was requested.
class OvertimeRecordUtilsResponse {
  final List<OvertimeCompanyModel> companies;
  final Map<String, String> status;
  final UtilsPaginatedList<OvertimeTypeRefModel>? overtimeTypes;
  final UtilsPaginatedList<OvertimeEmployeeOptionModel>? employees;
  final UtilsPaginatedList<OvertimePayPeriodModel>? payPeriods;

  OvertimeRecordUtilsResponse({
    required this.companies,
    required this.status,
    this.overtimeTypes,
    this.employees,
    this.payPeriods,
  });

  factory OvertimeRecordUtilsResponse.fromJson(Map<String, dynamic> json) {
    return OvertimeRecordUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      status: _stringMapFromJson(json['status']),
      overtimeTypes: json['overtime_type'] != null
          ? UtilsPaginatedList.fromJson(
              json['overtime_type'],
              OvertimeTypeRefModel.fromJson,
            )
          : null,
      employees: json['employees'] != null
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              OvertimeEmployeeOptionModel.fromJson,
            )
          : null,
      payPeriods: json['payperiods'] != null
          ? UtilsPaginatedList.fromJson(
              json['payperiods'],
              OvertimePayPeriodModel.fromJson,
            )
          : null,
    );
  }
}

class OvertimeRecordListItemModel {
  final int id;
  final String employeeIdDisplay;
  final String employeeName;
  final String overtimeTypeName;
  final String overtimeCode;
  final String payPeriodName;
  final DateTime? overtimeDate;
  final String hoursWorked;
  final String totalAmount;
  final String status;
  final DateTime? createdAt;
  final bool canDelete;

  OvertimeRecordListItemModel({
    required this.id,
    required this.employeeIdDisplay,
    required this.employeeName,
    required this.overtimeTypeName,
    required this.overtimeCode,
    required this.payPeriodName,
    this.overtimeDate,
    required this.hoursWorked,
    required this.totalAmount,
    required this.status,
    this.createdAt,
    required this.canDelete,
  });

  factory OvertimeRecordListItemModel.fromJson(Map<String, dynamic> json) {
    return OvertimeRecordListItemModel(
      id: _asInt(json['id']),
      employeeIdDisplay: json['employee_id_display'] as String? ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      overtimeTypeName: json['overtime_type_name'] as String? ?? '',
      overtimeCode: json['overtime_code'] as String? ?? '',
      payPeriodName: json['pay_period_name'] as String? ?? '',
      overtimeDate: json['overtime_date'] == null
          ? null
          : DateTime.tryParse(json['overtime_date'].toString()),
      hoursWorked: json['hours_worked']?.toString() ?? '0',
      totalAmount: json['total_amount']?.toString() ?? '0',
      status: json['status'] as String? ?? '',
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }
}

class OvertimeRecordListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<OvertimeRecordListItemModel> results;

  OvertimeRecordListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory OvertimeRecordListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return OvertimeRecordListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(OvertimeRecordListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

/// `GET /overtime-record/{pk}/detail/` — also the shape returned by
/// create/update.
class OvertimeRecordDetailModel {
  final int? id;
  final String employeeId;
  final String employeeName;
  final String employeeIdDisplay;
  final int? overtimeTypeId;
  final String overtimeTypeName;
  final int? payPeriodId;
  final String payPeriodName;
  final DateTime? overtimeDate;
  final String hoursWorked;
  final String hourlyRate;
  final String totalAmount;
  final num calculatedTotal;
  final String status;
  final String? approvedBy;
  final String? approvedByName;
  final DateTime? approvedAt;
  final String remarks;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool canUpdate;
  final bool canDelete;
  final bool canApprove;
  final bool canReject;

  OvertimeRecordDetailModel({
    this.id,
    required this.employeeId,
    required this.employeeName,
    required this.employeeIdDisplay,
    this.overtimeTypeId,
    required this.overtimeTypeName,
    this.payPeriodId,
    required this.payPeriodName,
    this.overtimeDate,
    required this.hoursWorked,
    required this.hourlyRate,
    required this.totalAmount,
    required this.calculatedTotal,
    required this.status,
    this.approvedBy,
    this.approvedByName,
    this.approvedAt,
    required this.remarks,
    this.createdAt,
    this.updatedAt,
    required this.canUpdate,
    required this.canDelete,
    required this.canApprove,
    required this.canReject,
  });

  factory OvertimeRecordDetailModel.fromJson(Map<String, dynamic> json) {
    return OvertimeRecordDetailModel(
      id: json['id'] == null ? null : _asInt(json['id']),
      employeeId: json['employee']?.toString() ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      employeeIdDisplay: json['employee_id_display'] as String? ?? '',
      overtimeTypeId: json['overtime_type'] == null
          ? null
          : _asInt(json['overtime_type']),
      overtimeTypeName: json['overtime_type_name'] as String? ?? '',
      payPeriodId: json['pay_period'] == null
          ? null
          : _asInt(json['pay_period']),
      payPeriodName: json['pay_period_name'] as String? ?? '',
      overtimeDate: json['overtime_date'] == null
          ? null
          : DateTime.tryParse(json['overtime_date'].toString()),
      hoursWorked: json['hours_worked']?.toString() ?? '0',
      hourlyRate: json['hourly_rate']?.toString() ?? '0',
      totalAmount: json['total_amount']?.toString() ?? '0',
      calculatedTotal: json['calculated_total'] is num
          ? json['calculated_total'] as num
          : 0,
      status: json['status'] as String? ?? '',
      approvedBy: json['approved_by']?.toString(),
      approvedByName: json['approved_by_name']?.toString(),
      approvedAt: json['approved_at'] == null
          ? null
          : DateTime.tryParse(json['approved_at'].toString()),
      remarks: json['remarks'] as String? ?? '',
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'].toString()),
      canUpdate: json['can_update'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
      canApprove: json['can_approve'] as bool? ?? false,
      canReject: json['can_reject'] as bool? ?? false,
    );
  }
}

class OvertimeRecordHistoryByIdData {
  final String? modelName;
  final String? name;

  OvertimeRecordHistoryByIdData({this.modelName, this.name});

  factory OvertimeRecordHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return OvertimeRecordHistoryByIdData(
      modelName: json['model_name']?.toString(),
      name: (json['employee_name'] ?? json['overtime_type_name'])?.toString(),
    );
  }
}
