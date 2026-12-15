import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/salary_structure_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/repositories/salaryRepositories/salary_structure_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

AuditHistoryByIdResponse<SalaryTypeHistoryByIdData> emptyHistory(int pk) =>
    AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'SalaryStructure',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );

const _companyJson = [
  {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 8, 'name': 'Tanvir Textiles', 'short_name': 'TTL'},
];

Map<String, dynamic> _paged(
  List<Map<String, dynamic>> results, {
  String? next,
}) => {'count': results.length, 'next': next, 'results': results};

SalaryStructureUtilsResponse structureStaticUtils() =>
    SalaryStructureUtilsResponse.fromJson({
      'companies': _companyJson,
      'salary_type': {
        'BASE_SALARY': 'Base Salary',
        'HOURLY_RATE': 'Hourly Rate',
      },
    });

const gradeRows = [
  {
    'id': 21,
    'grade_name': 'Senior',
    'grade_code': 'G-03',
    'min_salary': '30000.00',
    'max_salary': '80000.00',
  },
  {
    'id': 22,
    'grade_name': 'Junior',
    'grade_code': 'G-01',
    'min_salary': '10000.00',
    'max_salary': '29999.00',
  },
];

const allowanceRows = [
  {'id': 31, 'allowance_name': 'House Rent', 'allowance_code': 'ALW-HR'},
  {'id': 32, 'allowance_name': 'Medical', 'allowance_code': 'ALW-MED'},
  {'id': 33, 'allowance_name': 'Mobile', 'allowance_code': 'ALW-MOB'},
];

const deductionRows = [
  {'id': 41, 'deduction_name': 'Income Tax', 'deduction_code': 'DED-TAX'},
  {'id': 42, 'deduction_name': 'Provident Fund', 'deduction_code': 'DED-PF'},
];

const employeeRows = [
  {
    'employee_id': 'EMP-001',
    'employee_first_name': 'Jane',
    'employee_middle_name': '',
    'employee_last_name': 'Doe',
    'employee_department__name': 'Finance',
    'employee_designation__title': 'Accountant',
  },
  {
    'employee_id': 'EMP-002',
    'employee_first_name': 'John',
    'employee_middle_name': 'Q',
    'employee_last_name': 'Public',
    'employee_department__name': 'Civil',
    'employee_designation__title': 'Engineer',
  },
];

/// The company-scoped option lists, as `?company_id=…&salary_grade=true&…`
/// answers them (a list only when it was asked for).
SalaryStructureUtilsResponse structureScopedOptions({
  bool grades = false,
  bool allowances = false,
  bool deductions = false,
  bool employees = false,
  String? next,
}) => SalaryStructureUtilsResponse.fromJson({
  if (grades) 'salary_grade': _paged([...gradeRows], next: next),
  if (allowances) 'allowance_type': _paged([...allowanceRows]),
  if (deductions) 'deduction_type': _paged([...deductionRows]),
  if (employees) 'employees': _paged([...employeeRows]),
});

// ── Structures ──────────────────────────────────────────────────────────────

/// One structure in the shape `fetch-all/` sends it.
Map<String, dynamic> structureJson({
  required int id,
  String name = 'Site Supervisor',
  int? gradeId = 21,
  String? gradeName = 'Senior',
  String? baseSalary = '40000.00',
  String? hourlyRate,
  int allowances = 2,
  int deductions = 1,
  int employees = 3,
  bool isActive = true,
}) => {
  'id': id,
  'structure_name': name,
  'salary_grade': gradeId,
  'salary_grade_name': gradeName,
  'salary_type': baseSalary != null ? 'BASE_SALARY' : 'HOURLY_RATE',
  'base_salary': baseSalary,
  'hourly_rate': hourlyRate,
  'allowances_count': allowances,
  'deductions_count': deductions,
  'employees_count': employees,
  'is_active': isActive,
};

SalaryStructureModel structure({
  required int id,
  String name = 'Site Supervisor',
  int? gradeId = 21,
  String? gradeName = 'Senior',
  String? baseSalary = '40000.00',
  String? hourlyRate,
  int allowances = 2,
  int deductions = 1,
  int employees = 3,
  bool isActive = true,
}) => SalaryStructureModel.fromJson(
  structureJson(
    id: id,
    name: name,
    gradeId: gradeId,
    gradeName: gradeName,
    baseSalary: baseSalary,
    hourlyRate: hourlyRate,
    allowances: allowances,
    deductions: deductions,
    employees: employees,
    isActive: isActive,
  ),
);

/// Three structures: a base-salary one, an hourly one and an inactive one.
List<SalaryStructureModel> defaultStructures() => [
  structure(id: 3, name: 'Site Supervisor'),
  structure(
    id: 2,
    name: 'Casual Labour',
    gradeId: 22,
    gradeName: 'Junior',
    baseSalary: null,
    hourlyRate: '150.00',
    allowances: 0,
    deductions: 0,
    employees: 1,
  ),
  structure(
    id: 1,
    name: 'Legacy Structure',
    gradeId: null,
    gradeName: null,
    baseSalary: '25000.00',
    allowances: 1,
    deductions: 1,
    employees: 0,
    isActive: false,
  ),
];

Map<String, dynamic> allowanceTypeJson({
  required int id,
  String name = 'House Rent',
  String code = 'ALW-HR',
  String calculationType = 'PERCENTAGE',
  String amount = '40.00',
  bool isActive = true,
}) => {
  'id': id,
  'allowance_name': name,
  'allowance_code': code,
  'calculation_type': calculationType,
  'calculation_type_display': calculationType == 'FIXED'
      ? 'Fixed Amount'
      : 'Percentage of Base Salary',
  'default_amount': amount,
  'is_taxable': true,
  'is_mandatory': false,
  'is_active': isActive,
};

Map<String, dynamic> deductionTypeJson({
  required int id,
  String name = 'Income Tax',
  String code = 'DED-TAX',
  String category = 'TAX',
  String calculationType = 'PERCENTAGE',
  String amount = '5.00',
  String? cap,
  bool isActive = true,
}) => {
  'id': id,
  'deduction_name': name,
  'deduction_code': code,
  'category': category,
  'category_display': 'Tax',
  'calculation_type': calculationType,
  'calculation_type_display': calculationType == 'FIXED'
      ? 'Fixed Amount'
      : 'Percentage of Gross Salary',
  'default_amount': amount,
  'max_deduction_amount': cap,
  'is_mandatory': true,
  'is_active': isActive,
};

/// The structure as `{pk}/details/` sends it.
Map<String, dynamic> structureDetailJson({
  required int id,
  String name = 'Site Supervisor',
  String? baseSalary = '40000.00',
  String? hourlyRate,
  bool isActive = true,
  int employees = 3,
  String description = 'For site supervisors.',
  List<Map<String, dynamic>>? allowances,
  List<Map<String, dynamic>>? deductions,
}) => {
  'id': id,
  'company_details': _companyJson.first,
  'structure_name': name,
  'salary_grade_details': {
    'id': 21,
    'grade_name': 'Senior',
    'grade_code': 'G-03',
    'min_salary': '30000.00',
    'max_salary': '80000.00',
  },
  'salary_type': baseSalary != null ? 'BASE_SALARY' : 'HOURLY_RATE',
  'base_salary': baseSalary,
  'hourly_rate': hourlyRate,
  'allowances':
      allowances ??
      [
        allowanceTypeJson(id: 31),
        allowanceTypeJson(
          id: 32,
          name: 'Medical',
          code: 'ALW-MED',
          calculationType: 'FIXED',
          amount: '1500.00',
        ),
      ],
  'deductions': deductions ?? [deductionTypeJson(id: 41)],
  'employees_count': employees,
  'is_active': isActive,
  'description': description,
  'created_at': '2026-10-01T09:30:00+06:00',
  'updated_at': '2026-10-05T14:00:00+06:00',
};

// ── Assigned employees ──────────────────────────────────────────────────────

Map<String, dynamic> assignedEmployeeJson({
  required int id,
  String code = 'EMP-001',
  String name = 'Jane Doe',
  String salaryType = 'BASE_SALARY',
  String? baseSalary = '40000.00',
  String? hourlyRate,
  String from = '2026-01-01',
  String? to,
  bool isActive = true,
}) => {
  'id': id,
  'employee': code,
  'employee_code': code,
  'employee_full_name': name,
  'salary_structure': 3,
  'structure_name': 'Site Supervisor',
  'company_name': 'Tanvir Constructions',
  'salary_type': salaryType,
  'base_salary': baseSalary,
  'hourly_rate': hourlyRate,
  'effective_from': from,
  'effective_to': to,
  'is_active': isActive,
};

List<SalaryStructureEmployeeModel> defaultAssignedEmployees() => [
  SalaryStructureEmployeeModel.fromJson(
    assignedEmployeeJson(id: 1, code: 'EMP-001', name: 'Jane Doe'),
  ),
  SalaryStructureEmployeeModel.fromJson(
    assignedEmployeeJson(
      id: 2,
      code: 'EMP-002',
      name: 'John Public',
      baseSalary: '45000.00',
      to: '2026-06-30',
      isActive: false,
    ),
  ),
];

// ── Breakdown / validate / compare / summary ────────────────────────────────

Map<String, dynamic> _line({
  required int id,
  required String name,
  required String code,
  String calculationType = 'FIXED',
  String rate = '1500.00',
  required String amount,
  String? category,
}) => {
  'type_id': id,
  'name': name,
  'code': code,
  'calculation_type': calculationType,
  'rate': rate,
  'amount': amount,
  if (category != null) 'category': category,
};

Map<String, dynamic> breakdownJson({
  String baseSalary = '40000.00',
  bool hourly = false,
  String allowances = '17500.00',
  String deductions = '2875.00',
}) => {
  'salary_type': hourly ? 'HOURLY_RATE' : 'BASE_SALARY',
  'base_salary': hourly ? null : baseSalary,
  'hourly_rate': hourly ? '150.00' : null,
  'monthly_salary': baseSalary,
  'allowances': [
    _line(
      id: 31,
      name: 'House Rent',
      code: 'ALW-HR',
      calculationType: 'PERCENTAGE',
      rate: '40.00',
      amount: '16000.00',
    ),
    _line(id: 32, name: 'Medical', code: 'ALW-MED', amount: '1500.00'),
  ],
  'deductions': [
    _line(
      id: 41,
      name: 'Income Tax',
      code: 'DED-TAX',
      calculationType: 'PERCENTAGE',
      rate: '5.00',
      amount: '2875.00',
      category: 'TAX',
    ),
  ],
  'totals': {
    'total_allowances': allowances,
    'total_deductions': deductions,
    'gross_salary': '57500.00',
    'net_salary': '54625.00',
  },
};

SalaryStructureBreakdownResponse breakdownResponse({
  bool custom = false,
  bool hourly = false,
  String baseSalary = '40000.00',
}) => SalaryStructureBreakdownResponse.fromJson({
  'structure_id': 3,
  'structure_name': 'Site Supervisor',
  'company_name': 'Tanvir Constructions',
  'calculation_base': custom ? 'custom' : 'structure',
  'breakdown': breakdownJson(baseSalary: baseSalary, hourly: hourly),
});

SalaryStructureValidation validationResult({
  bool valid = true,
  List<String> errors = const [],
  List<String> warnings = const [],
}) => SalaryStructureValidation.fromJson({
  'structure_id': 3,
  'structure_name': 'Site Supervisor',
  'is_valid': valid,
  'errors': errors,
  'warnings': warnings,
});

SalaryStructureComparison comparisonResult() =>
    SalaryStructureComparison.fromJson({
      'base_salary_used': 'structure',
      'comparison': [
        {
          'structure_id': 3,
          'structure_name': 'Site Supervisor',
          'company_name': 'Tanvir Constructions',
          'is_active': true,
          'breakdown': breakdownJson(),
        },
        {
          'structure_id': 2,
          'structure_name': 'Casual Labour',
          'company_name': 'Tanvir Constructions',
          'is_active': true,
          'breakdown': {
            'salary_type': 'BASE_SALARY',
            'base_salary': '20000.00',
            'hourly_rate': null,
            'monthly_salary': '20000.00',
            'allowances': [
              _line(id: 33, name: 'Mobile', code: 'ALW-MOB', amount: '500.00'),
              _line(
                id: 31,
                name: 'House Rent',
                code: 'ALW-HR',
                calculationType: 'PERCENTAGE',
                rate: '40.00',
                amount: '8000.00',
              ),
            ],
            'deductions': <dynamic>[],
            'totals': {
              'total_allowances': '8500.00',
              'total_deductions': '0.00',
              'gross_salary': '28500.00',
              'net_salary': '28500.00',
            },
          },
        },
      ],
      'summary': {
        'highest_net_salary': {'structure_id': 3, 'net_salary': '54625.00'},
        'lowest_net_salary': {'structure_id': 2, 'net_salary': '28500.00'},
        'average_net_salary': '41562.50',
        'difference_highest_lowest': '26125.00',
      },
    });

SalaryStructureSummary summaryResult() => SalaryStructureSummary.fromJson({
  'company_id': 7,
  'structures': [
    {
      'id': 3,
      'structure_name': 'Site Supervisor',
      'salary_grade_name': 'Senior',
      'salary_type': 'BASE_SALARY',
      'monthly_salary': '40000.00',
      'gross_salary': '57500.00',
      'net_salary': '54625.00',
      'allowances_count': 2,
      'deductions_count': 1,
      'employees_count': 3,
      'is_active': true,
    },
    {
      'id': 2,
      'structure_name': 'Casual Labour',
      'salary_grade_name': 'Junior',
      'salary_type': 'BASE_SALARY',
      'monthly_salary': '20000.00',
      'gross_salary': '28500.00',
      'net_salary': '28500.00',
      'allowances_count': 2,
      'deductions_count': 0,
      'employees_count': 1,
      'is_active': true,
    },
    {
      'id': 1,
      'structure_name': 'Legacy Structure',
      'salary_grade_name': null,
      'salary_type': 'BASE_SALARY',
      'monthly_salary': '25000.00',
      'gross_salary': '25000.00',
      'net_salary': '25000.00',
      'allowances_count': 0,
      'deductions_count': 0,
      'employees_count': 0,
      'is_active': false,
    },
  ],
  'statistics': {
    'total_structures': 3,
    'active_structures': 2,
    'inactive_structures': 1,
    'average_gross_salary': '43000.00',
    'average_net_salary': '41562.50',
  },
});

// ── Fake repository ─────────────────────────────────────────────────────────

class FakeSalaryStructureRepository extends Fake
    implements SalaryStructureRepository {
  List<SalaryStructureModel> structures;
  List<SalaryStructureEmployeeModel> employees;
  SalaryStructureUtilsResponse utils;

  FakeSalaryStructureRepository({
    List<SalaryStructureModel>? structures,
    List<SalaryStructureEmployeeModel>? employees,
  }) : structures = structures ?? defaultStructures(),
       employees = employees ?? defaultAssignedEmployees(),
       utils = structureStaticUtils();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> employeeQueries = [];
  final List<Map<String, dynamic>> optionQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<({int id, Map<String, dynamic> data})> cloned = [];
  final List<({int id, Map<String, dynamic> data})> assigned = [];
  final List<({int id, Map<String, dynamic> data})> removed = [];
  final List<({int id, String? baseSalary, String? hourlyRate})> breakdowns =
      [];
  final List<({List<int> ids, String? baseSalary})> compares = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> validations = [];
  final List<int> historyRequests = [];
  int summaryRequests = 0;

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? employeesError;
  ApiException? analysisError;

  SalaryStructureDetailModel? detail;
  SalaryStructureBreakdownResponse? breakdown;
  SalaryStructureValidation? validation;
  SalaryStructureComparison? comparison;
  SalaryStructureSummary? summary;

  SalaryStructuresListResponseModel page(int page, int pageSize) {
    final totalPages = structures.isEmpty
        ? 1
        : (structures.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= structures.length
        ? <SalaryStructureModel>[]
        : structures.skip(start).take(pageSize).toList();
    return SalaryStructuresListResponseModel(
      count: structures.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<SalaryStructureUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return utils;
  }

  @override
  Future<SalaryStructureUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool grades = false,
    bool allowanceTypes = false,
    bool deductionTypes = false,
    bool employees = false,
    String? gradeSearch,
    String? allowanceTypeSearch,
    String? deductionTypeSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    optionQueries.add({
      'company_id': companyId,
      'grades': grades,
      'allowance_types': allowanceTypes,
      'deduction_types': deductionTypes,
      'employees': employees,
      'grade_search': gradeSearch,
      'allowance_search': allowanceTypeSearch,
      'deduction_search': deductionTypeSearch,
      'employee_search': employeeSearch,
      'page_params': pageParams,
    });
    return structureScopedOptions(
      grades: grades,
      allowances: allowanceTypes,
      deductions: deductionTypes,
      employees: employees,
    );
  }

  @override
  Future<SalaryStructuresListResponseModel> fetchStructures({
    required int companyId,
    int? salaryGradeId,
    String? salaryType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'salary_grade_id': salaryGradeId,
      'salary_type': salaryType,
      'is_active': isActive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<SalaryStructureDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        SalaryStructureDetailModel.fromJson(structureDetailJson(id: pk));
  }

  @override
  Future<SalaryStructureDetailModel> createStructure(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return SalaryStructureDetailModel.fromJson(
      structureDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<SalaryStructureDetailModel> updateStructure(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return SalaryStructureDetailModel.fromJson(structureDetailJson(id: pk));
  }

  @override
  Future<void> deleteStructure(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    structures = structures.where((s) => s.id != pk).toList();
  }

  @override
  Future<SalaryStructureDetailModel> cloneStructure(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    cloned.add((id: pk, data: data));
    return SalaryStructureDetailModel.fromJson(
      structureDetailJson(id: 200 + cloned.length),
    );
  }

  @override
  Future<SalaryStructureBreakdownResponse> fetchBreakdown(
    int pk, {
    String? baseSalary,
    String? hourlyRate,
  }) async {
    breakdowns.add((id: pk, baseSalary: baseSalary, hourlyRate: hourlyRate));
    final error = analysisError;
    if (error != null) throw error;
    return breakdown ??
        breakdownResponse(custom: baseSalary != null || hourlyRate != null);
  }

  @override
  Future<SalaryStructureValidation> validateStructure(int pk) async {
    validations.add(pk);
    final error = analysisError;
    if (error != null) throw error;
    return validation ?? validationResult();
  }

  @override
  Future<SalaryStructureComparison> compareStructures({
    required List<int> structureIds,
    String? baseSalary,
  }) async {
    compares.add((ids: structureIds, baseSalary: baseSalary));
    final error = analysisError;
    if (error != null) throw error;
    return comparison ?? comparisonResult();
  }

  @override
  Future<SalaryStructureSummary> fetchSummary({
    required int companyId,
    bool includeInactive = true,
  }) async {
    summaryRequests++;
    final error = analysisError;
    if (error != null) throw error;
    return summary ?? summaryResult();
  }

  @override
  Future<SalaryStructureEmployeesResponseModel> fetchEmployees(
    int pk, {
    String? search,
    bool? isActive,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    employeeQueries.add({
      'id': pk,
      'search': search,
      'is_active': isActive,
      'page': page,
      'page_size': pageSize,
    });
    final error = employeesError;
    if (error != null) throw error;

    final query = search?.toLowerCase();
    final matching = employees.where((e) {
      if (isActive != null && e.isActive != isActive) return false;
      if (query == null) return true;
      return e.employeeCode.toLowerCase().contains(query) ||
          e.employeeFullName.toLowerCase().contains(query);
    }).toList();
    final current = page ?? 1;
    final totalPages = matching.isEmpty
        ? 1
        : (matching.length / pageSize).ceil();
    return SalaryStructureEmployeesResponseModel(
      count: matching.length,
      totalPages: totalPages,
      currentPage: current,
      pageSize: pageSize,
      results: matching.skip((current - 1) * pageSize).take(pageSize).toList(),
    );
  }

  @override
  Future<SalaryStructureAssignResult> assignEmployees(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    assigned.add((id: pk, data: data));
    final count = (data['employees'] as List).length;
    return SalaryStructureAssignResult(
      message: "Assigned $count employee(s) to 'Site Supervisor'",
      createdCount: count,
      updatedCount: 0,
    );
  }

  @override
  Future<SalaryStructureRemoveResult> removeEmployees(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    removed.add((id: pk, data: data));
    final codes = (data['employees'] as List).cast<String>();
    employees = employees
        .where((e) => !codes.contains(e.employeeCode))
        .toList();
    return SalaryStructureRemoveResult(
      message: "Removed ${codes.length} employee(s) from 'Site Supervisor'",
      removedCount: codes.length,
    );
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyHistory(pk);
  }
}
