import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';

import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';

// Employee Investment Management (HR) and My Investment Requests (self-service)
// return the same list / detail / create / update / cancel / submit shapes, so
// one set of models serves both. Only the employee lookup and the audit-history
// module data are specific to the HR feature (and live here too, since they are
// small).

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

Map<String, dynamic> _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : const {};

String? _nullableString(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

Map<String, String> _asLabelMap(dynamic value) => value is Map
    ? value.map(
        (key, label) => MapEntry(key.toString(), label?.toString() ?? ''),
      )
    : const {};

/// The declaration statuses the backend lists in `utils/?static=true`, used when
/// a screen has no utils response of its own (the details page).
const _statusLabels = {
  'Draft': 'Draft',
  'Pending': 'Pending',
  'Approved': 'Approved',
  'Rejected': 'Rejected',
  'Cancelled': 'Cancelled',
};

/// Human label for a declaration [status] key; [labels] (the utils map) wins
/// when it has the key.
String investmentStatusLabel(String status, [Map<String, String>? labels]) {
  final fromUtils = labels?[status];
  if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
  return _statusLabels[status] ?? (status.isEmpty ? '—' : status);
}

/// The fiscal years the filters and the form offer: three years either side of
/// [currentYear] (this year when omitted), oldest first.
List<String> investmentFiscalYearOptions([int? currentYear]) {
  final year = currentYear ?? DateTime.now().year;
  return [for (var y = year - 3; y <= year + 3; y++) y.toString()];
}

/// "2026-09-15" — the date format every investment endpoint speaks.
String investmentApiDate(DateTime date) =>
    DateFormat('yyyy-MM-dd').format(date);

class InvestmentCompanyModel {
  final int id;
  final String name;
  final String? shortName;

  const InvestmentCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
  });

  factory InvestmentCompanyModel.fromJson(Map<String, dynamic> json) {
    return InvestmentCompanyModel(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      shortName: _nullableString(json['short_name']),
    );
  }
}

/// One employee of the HR lookup (`utils/?company_id=…&employee=true`).
class InvestmentEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const InvestmentEmployeeOptionModel({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.departmentName = '',
    this.designationTitle = '',
  });

  factory InvestmentEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return InvestmentEmployeeOptionModel(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      departmentName: json['employee_department__name']?.toString() ?? '',
      designationTitle: json['employee_designation__title']?.toString() ?? '',
    );
  }

  /// "TCL Informatix Ltd Admin" — the parts that are present, in order.
  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  /// "TCL Informatix Ltd Admin (TCL99999)"
  String get displayName =>
      fullName.isEmpty ? employeeId : '$fullName ($employeeId)';
}

/// Response of `utils/`. `static=true` fills [companies], [investmentTypes] and
/// [declarationStatuses]; the HR feature's `company_id` + `employee=true` fills
/// [employees].
class InvestmentUtilsResponse {
  final List<InvestmentCompanyModel> companies;

  /// Investment type key → label, in the backend's order.
  final Map<String, String> investmentTypes;

  /// Declaration status key → label.
  final Map<String, String> declarationStatuses;
  final UtilsPaginatedList<InvestmentEmployeeOptionModel>? employees;

  const InvestmentUtilsResponse({
    required this.companies,
    required this.investmentTypes,
    required this.declarationStatuses,
    this.employees,
  });

  factory InvestmentUtilsResponse.fromJson(Map<String, dynamic> json) {
    final rawCompanies = json['companies'];
    return InvestmentUtilsResponse(
      companies: rawCompanies is List
          ? rawCompanies
                .whereType<Map<String, dynamic>>()
                .map(InvestmentCompanyModel.fromJson)
                .toList(growable: false)
          : const [],
      investmentTypes: _asLabelMap(json['investment_type']),
      declarationStatuses: _asLabelMap(json['declaration_status']),
      employees: json['employees'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              InvestmentEmployeeOptionModel.fromJson,
            )
          : null,
    );
  }
}

/// `employee_details` of a list row / the details response.
class InvestmentEmployeeModel {
  final String employeeId;
  final String fullName;
  final String status;
  final String department;
  final String designation;

  const InvestmentEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.status,
    required this.department,
    required this.designation,
  });

  factory InvestmentEmployeeModel.fromJson(Map<String, dynamic> json) {
    return InvestmentEmployeeModel(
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

/// One row of `fetch/`.
class InvestmentListItemModel {
  final int id;
  final InvestmentEmployeeModel employee;
  final String fiscalYear;
  final String investmentType;
  final String investmentTypeDisplay;
  final double amount;
  final DateTime? investmentDate;
  final DateTime? maturityDate;
  final String status;
  final String statusDisplay;
  final DateTime? declarationDate;
  final bool createdByHr;
  final bool canEdit;
  final bool canCancel;

  const InvestmentListItemModel({
    required this.id,
    required this.employee,
    required this.fiscalYear,
    required this.investmentType,
    required this.investmentTypeDisplay,
    required this.amount,
    required this.investmentDate,
    required this.maturityDate,
    required this.status,
    required this.statusDisplay,
    required this.declarationDate,
    required this.createdByHr,
    required this.canEdit,
    required this.canCancel,
  });

  factory InvestmentListItemModel.fromJson(Map<String, dynamic> json) {
    return InvestmentListItemModel(
      id: _asInt(json['id']),
      employee: InvestmentEmployeeModel.fromJson(
        _asMap(json['employee_details']),
      ),
      fiscalYear: json['fiscal_year']?.toString() ?? '',
      investmentType: json['investment_type']?.toString() ?? '',
      investmentTypeDisplay: json['investment_type_display']?.toString() ?? '',
      amount: _asDouble(json['investment_amount']),
      investmentDate: DateTime.tryParse(
        json['investment_date']?.toString() ?? '',
      ),
      maturityDate: DateTime.tryParse(json['maturity_date']?.toString() ?? ''),
      status: json['declaration_status']?.toString() ?? '',
      statusDisplay: json['declaration_status_display']?.toString() ?? '',
      declarationDate: DateTime.tryParse(
        json['declaration_date']?.toString() ?? '',
      ),
      createdByHr: json['created_by_hr'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
    );
  }

  /// The type's label, falling back to its key.
  String get typeLabel =>
      investmentTypeDisplay.isEmpty ? investmentType : investmentTypeDisplay;
}

class InvestmentListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final String? next;
  final String? previous;
  final List<InvestmentListItemModel> results;

  const InvestmentListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.next,
    required this.previous,
    required this.results,
  });

  factory InvestmentListResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return InvestmentListResponse(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 10),
      next: json['next']?.toString(),
      previous: json['previous']?.toString(),
      results: rawResults is List
          ? rawResults
                .whereType<Map<String, dynamic>>()
                .map(InvestmentListItemModel.fromJson)
                .toList(growable: false)
          : const [],
    );
  }
}

/// `signatory_details` of the details response: HRM wraps the layer-number map
/// in `data` and adds the task metadata the shared signatory section needs.
class InvestmentSignatoryDetailsModel {
  final bool success;
  final String overallStatus;
  final String taskType;
  final int? taskContentTypeId;
  final String taskObjectId;
  final Map<int, List<SignatoryDetailModel>> layers;

  const InvestmentSignatoryDetailsModel({
    required this.success,
    required this.overallStatus,
    required this.taskType,
    this.taskContentTypeId,
    required this.taskObjectId,
    required this.layers,
  });

  factory InvestmentSignatoryDetailsModel.fromJson(Map<String, dynamic> json) {
    final layers = <int, List<SignatoryDetailModel>>{};
    for (final entry in _asMap(json['data']).entries) {
      final layer = int.tryParse(entry.key);
      final value = entry.value;
      if (layer == null || value is! List) continue;
      layers[layer] = value
          .whereType<Map<String, dynamic>>()
          .map(SignatoryDetailModel.fromJson)
          .toList(growable: false);
    }
    return InvestmentSignatoryDetailsModel(
      success: json['success'] as bool? ?? false,
      overallStatus: json['overall_status']?.toString() ?? '',
      taskType: json['task_type']?.toString() ?? '',
      taskContentTypeId: json['task_content_type_id'] == null
          ? null
          : _asInt(json['task_content_type_id']),
      taskObjectId: json['task_object_id']?.toString() ?? '',
      layers: layers,
    );
  }
}

/// `{id}/details/` response; create, update, cancel and submit return the same
/// shape.
class InvestmentDetailModel {
  final int id;
  final InvestmentEmployeeModel employee;
  final String fiscalYear;
  final String investmentType;
  final String investmentTypeDisplay;
  final double amount;
  final String? description;
  final DateTime? investmentDate;
  final DateTime? maturityDate;
  final int? daysToMaturity;
  final bool? isMatured;
  final String? documentUrl;
  final String status;
  final String statusDisplay;
  final DateTime? declarationDate;
  final bool createdByHr;
  final InvestmentSignatoryDetailsModel? signatoryDetails;
  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const InvestmentDetailModel({
    required this.id,
    required this.employee,
    required this.fiscalYear,
    required this.investmentType,
    required this.investmentTypeDisplay,
    required this.amount,
    required this.description,
    required this.investmentDate,
    required this.maturityDate,
    required this.daysToMaturity,
    required this.isMatured,
    required this.documentUrl,
    required this.status,
    required this.statusDisplay,
    required this.declarationDate,
    required this.createdByHr,
    required this.signatoryDetails,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  factory InvestmentDetailModel.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    return InvestmentDetailModel(
      id: _asInt(json['id']),
      employee: InvestmentEmployeeModel.fromJson(
        _asMap(json['employee_details']),
      ),
      fiscalYear: json['fiscal_year']?.toString() ?? '',
      investmentType: json['investment_type']?.toString() ?? '',
      investmentTypeDisplay: json['investment_type_display']?.toString() ?? '',
      amount: _asDouble(json['investment_amount']),
      description: _nullableString(json['investment_description']),
      investmentDate: DateTime.tryParse(
        json['investment_date']?.toString() ?? '',
      ),
      maturityDate: DateTime.tryParse(json['maturity_date']?.toString() ?? ''),
      daysToMaturity: json['days_to_maturity'] == null
          ? null
          : _asInt(json['days_to_maturity']),
      isMatured: json['is_matured'] as bool?,
      documentUrl: _nullableString(json['investment_document']),
      status: json['declaration_status']?.toString() ?? '',
      statusDisplay: json['declaration_status_display']?.toString() ?? '',
      declarationDate: DateTime.tryParse(
        json['declaration_date']?.toString() ?? '',
      ),
      createdByHr: json['created_by_hr'] as bool? ?? false,
      signatoryDetails: signatories is Map<String, dynamic>
          ? InvestmentSignatoryDetailsModel.fromJson(signatories)
          : null,
      canEdit: json['can_edit'] as bool? ?? false,
      canCancel: json['can_cancel'] as bool? ?? false,
      canSubmit: json['can_submit'] as bool? ?? false,
    );
  }

  String get typeLabel =>
      investmentTypeDisplay.isEmpty ? investmentType : investmentTypeDisplay;

  /// The attached document's file name (the last segment of its URL).
  String? get documentFileName {
    final url = documentUrl;
    if (url == null) return null;
    final segments = Uri.tryParse(url)?.pathSegments ?? const <String>[];
    return segments.isEmpty ? url : segments.last;
  }
}

/// What the create / edit form hands back: the caller does the API call.
///
/// [employeeId] is only set when HR creates a declaration for an employee (it is
/// the one field the self-service payload leaves out). [document] is the file
/// picked in this session, if any.
class InvestmentFormData {
  final String? employeeId;
  final String fiscalYear;
  final String investmentType;
  final double amount;
  final DateTime investmentDate;
  final DateTime? maturityDate;
  final String description;
  final PlatformFile? document;

  const InvestmentFormData({
    this.employeeId,
    required this.fiscalYear,
    required this.investmentType,
    required this.amount,
    required this.investmentDate,
    this.maturityDate,
    this.description = '',
    this.document,
  });

  /// The multipart text fields. On create an unset optional field is left out; on
  /// update it is sent empty so clearing it in the form really clears it.
  Map<String, String> toFields({required bool isUpdate}) {
    final maturity = maturityDate;
    return {
      if (!isUpdate && employeeId != null && employeeId!.isNotEmpty)
        'employee': employeeId!,
      'fiscal_year': fiscalYear,
      'investment_type': investmentType,
      'investment_amount': amount.toStringAsFixed(2),
      'investment_date': investmentApiDate(investmentDate),
      if (maturity != null)
        'maturity_date': investmentApiDate(maturity)
      else if (isUpdate)
        'maturity_date': '',
      if (isUpdate || description.isNotEmpty)
        'investment_description': description,
    };
  }
}

/// Module data of `{id}/history/`: what the audit modal's header needs. Parsed
/// defensively — the doc only says "same structure as all other audit history by
/// id responses".
class InvestmentHistoryByIdData {
  final String? modelName;
  final String? employeeName;

  const InvestmentHistoryByIdData({this.modelName, this.employeeName});

  factory InvestmentHistoryByIdData.fromJson(Map<String, dynamic> json) {
    final rawEmployee = json['employee_details'] ?? json['employee'];
    final nestedName = rawEmployee is Map
        ? _nullableString(rawEmployee['employee_full_name'])
        : null;
    return InvestmentHistoryByIdData(
      modelName: _nullableString(json['model_name']),
      employeeName:
          _nullableString(json['employee_name']) ??
          _nullableString(json['employee_full_name']) ??
          nestedName,
    );
  }
}
