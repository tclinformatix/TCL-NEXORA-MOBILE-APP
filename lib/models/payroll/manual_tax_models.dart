import '../utils_paginated_list_model.dart';
import 'tax_common_models.dart';

/// An employee in a manual-tax picker: `{employee_id, employee_first_name, …}`.
/// The employee's code *is* the id the API takes and returns.
class ManualTaxEmployeeOption {
  final String employeeId;
  final String name;

  const ManualTaxEmployeeOption({required this.employeeId, required this.name});

  String get label => name.isEmpty ? employeeId : '$employeeId - $name';

  factory ManualTaxEmployeeOption.fromJson(Map<String, dynamic> json) {
    final name = [
      json['employee_first_name'],
      json['employee_middle_name'],
      json['employee_last_name'],
    ].map((part) => part?.toString().trim() ?? '').where((p) => p.isNotEmpty);
    return ManualTaxEmployeeOption(
      employeeId: json['employee_id']?.toString() ?? '',
      name: name.join(' '),
    );
  }
}

/// The four pickers `manual-tax/utils/` can fill, with the keys each uses.
enum ManualTaxOptionKind {
  location('location', 'locations', 'location_search', 'locations_page'),
  department(
    'department',
    'departments',
    'department_search',
    'departments_page',
  ),
  designation(
    'designation',
    'designations',
    'designation_search',
    'designations_page',
  ),
  employee('employee', 'employees', 'employee_search', 'employees_page');

  /// The utils flag (`location=true`).
  final String flag;

  /// The response key the list comes back under.
  final String responseKey;
  final String searchParam;
  final String pageParam;

  const ManualTaxOptionKind(
    this.flag,
    this.responseKey,
    this.searchParam,
    this.pageParam,
  );
}

/// One flagged `manual-tax/utils/` answer: any of the four lists.
class ManualTaxOptionsResponse {
  final UtilsPaginatedList<TaxScopeOption>? locations;
  final UtilsPaginatedList<TaxScopeOption>? departments;
  final UtilsPaginatedList<TaxScopeOption>? designations;
  final UtilsPaginatedList<ManualTaxEmployeeOption>? employees;

  const ManualTaxOptionsResponse({
    this.locations,
    this.departments,
    this.designations,
    this.employees,
  });

  factory ManualTaxOptionsResponse.fromJson(Map<String, dynamic> json) {
    UtilsPaginatedList<T>? list<T>(
      ManualTaxOptionKind kind,
      T Function(Map<String, dynamic>) parser,
    ) {
      final raw = json[kind.responseKey];
      if (raw == null) return null;
      return UtilsPaginatedList.fromJson(raw, parser);
    }

    return ManualTaxOptionsResponse(
      locations: list(ManualTaxOptionKind.location, TaxScopeOption.location),
      departments: list(
        ManualTaxOptionKind.department,
        TaxScopeOption.department,
      ),
      designations: list(
        ManualTaxOptionKind.designation,
        TaxScopeOption.designation,
      ),
      employees: list(
        ManualTaxOptionKind.employee,
        ManualTaxEmployeeOption.fromJson,
      ),
    );
  }
}

/// A fixed tax amount for one employee (`EmployeeTaxListSerializer`). The list
/// row is all there is: the details endpoint answers the same serializer.
class ManualTaxModel {
  final int id;
  final int companyId;
  final String companyName;

  /// The employee's code.
  final String employeeId;
  final String employeeName;
  final double amount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ManualTaxModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.employeeId,
    required this.employeeName,
    required this.amount,
    this.createdAt,
    this.updatedAt,
  });

  factory ManualTaxModel.fromJson(Map<String, dynamic> json) {
    return ManualTaxModel(
      id: taxAsInt(json['id']),
      companyId: taxAsInt(json['company']),
      companyName: json['company_name'] as String? ?? '',
      employeeId: json['employee']?.toString() ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      amount: taxAsDouble(json['amount']),
      createdAt: taxAsDate(json['created_at']),
      updatedAt: taxAsDate(json['updated_at']),
    );
  }
}

class ManualTaxListResponse {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<ManualTaxModel> results;

  const ManualTaxListResponse({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory ManualTaxListResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['results'] as List<dynamic>? ?? const [];
    return ManualTaxListResponse(
      count: taxAsInt(json['count']),
      totalPages: taxAsInt(json['total_pages'], 1),
      currentPage: taxAsInt(json['current_page'], 1),
      pageSize: taxAsInt(json['page_size'], 20),
      results: raw
          .whereType<Map<String, dynamic>>()
          .map(ManualTaxModel.fromJson)
          .toList(growable: false),
    );
  }
}
