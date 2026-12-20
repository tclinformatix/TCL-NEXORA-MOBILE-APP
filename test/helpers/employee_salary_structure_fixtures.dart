import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_salary_structure_models.dart';
import 'package:nexora/repositories/employeeRepositories/employee_salary_structure_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const _companyJson = [
  {'id': 7, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 8, 'name': 'Tanvir Textiles', 'short_name': 'TTL'},
];

EmployeeSalaryStructureUtilsResponse employeeSalaryStructureStaticUtils() =>
    EmployeeSalaryStructureUtilsResponse.fromJson({'companies': _companyJson});

Map<String, dynamic> _paged(
  List<Map<String, dynamic>> results, {
  String? next,
}) => {'count': results.length, 'next': next, 'results': results};

const _employeeRows = [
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

const _structureRows = [
  {
    'id': 3,
    'structure_name': 'Standard Staff',
    'base_salary': '30000.00',
    'hourly_rate': null,
  },
  {
    'id': 4,
    'structure_name': 'Hourly Crew',
    'base_salary': null,
    'hourly_rate': '250.00',
  },
];

/// One assignment in the shape `fetch-all/` sends it (money as strings, the
/// figure a pay type doesn't use as `null`).
Map<String, dynamic> assignmentJson({
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  int structureId = 3,
  String structureName = 'Standard Staff',
  String salaryType = 'BASE_SALARY',
  String? baseSalary = '30000.00',
  String? hourlyRate,
  String effectiveFrom = '2026-01-01',
  String? effectiveTo,
  bool isActive = true,
}) => {
  'id': id,
  'employee': employeeId,
  'employee_code': employeeId,
  'employee_full_name': employeeName,
  'salary_structure': structureId,
  'structure_name': structureName,
  'company_name': 'Tanvir Constructions',
  'salary_type': salaryType,
  'base_salary': baseSalary,
  'hourly_rate': hourlyRate,
  'effective_from': effectiveFrom,
  'effective_to': effectiveTo,
  'is_active': isActive,
};

/// The assignment as `{pk}/details/` sends it, with a breakdown that has an
/// allowance the structure supplies, one the employee overrides and a deduction.
Map<String, dynamic> assignmentDetailJson({
  required int id,
  String? customBaseSalary,
  String? customHourlyRate,
  String remarks = '',
  bool isActive = true,
  String? effectiveTo,
  bool withBreakdown = true,
}) => {
  'id': id,
  'employee': 'EMP-001',
  'employee_details': {
    'employee_id': 'EMP-001',
    'employee_full_name': 'Jane Doe',
    'company_name': 'Tanvir Constructions',
    'designation': 'Accountant',
    'department': 'Finance',
  },
  'salary_structure': 3,
  'salary_structure_details': {
    'id': 3,
    'structure_name': 'Standard Staff',
    'company_name': 'Tanvir Constructions',
    'salary_grade_name': 'Grade B',
    'salary_type': 'BASE_SALARY',
    'base_salary': '30000.00',
    'hourly_rate': null,
    'is_active': true,
  },
  'salary_type': 'BASE_SALARY',
  'base_salary': customBaseSalary ?? '30000.00',
  'hourly_rate': null,
  'custom_base_salary': customBaseSalary,
  'custom_hourly_rate': customHourlyRate,
  'effective_from': '2026-01-01',
  'effective_to': effectiveTo,
  'is_active': isActive,
  'remarks': remarks,
  'salary_breakdown': withBreakdown
      ? {
          'calculation_date': '2026-10-28',
          'monthly_salary': customBaseSalary ?? '30000.00',
          'allowances': [
            {
              'id': null,
              'source': 'STRUCTURE',
              'type_id': 1,
              'name': 'House Rent',
              'code': 'HR',
              'calculation_type': 'PERCENTAGE',
              'rate': '40.00',
              'is_overridden': false,
              'amount': '12000.00',
            },
            {
              'id': 9,
              'source': 'EMPLOYEE',
              'type_id': 2,
              'name': 'Medical',
              'code': 'MED',
              'calculation_type': 'FIXED',
              'rate': '1500.00',
              'is_overridden': true,
              'amount': '1500.00',
            },
          ],
          'deductions': [
            {
              'id': null,
              'source': 'STRUCTURE',
              'type_id': 5,
              'name': 'Provident Fund',
              'code': 'PF',
              'calculation_type': 'PERCENTAGE',
              'rate': '10.00',
              'is_overridden': false,
              'amount': '3000.00',
            },
          ],
          'totals': {
            'total_allowances': '13500.00',
            'total_deductions': '3000.00',
            'gross_salary': '43500.00',
            'net_salary': '40500.00',
          },
        }
      : null,
  'created_at': '2026-01-02T09:30:00+06:00',
  'updated_at': '2026-02-03T14:00:00+06:00',
};

EmployeeSalaryStructureModel assignment({
  required int id,
  String employeeId = 'EMP-001',
  String employeeName = 'Jane Doe',
  String structureName = 'Standard Staff',
  String salaryType = 'BASE_SALARY',
  String? baseSalary = '30000.00',
  String? hourlyRate,
  String? effectiveTo,
  bool isActive = true,
}) => EmployeeSalaryStructureModel.fromJson(
  assignmentJson(
    id: id,
    employeeId: employeeId,
    employeeName: employeeName,
    structureName: structureName,
    salaryType: salaryType,
    baseSalary: baseSalary,
    hourlyRate: hourlyRate,
    effectiveTo: effectiveTo,
    isActive: isActive,
  ),
);

/// Three assignments: a base salary, an hourly one, and one that has ended.
List<EmployeeSalaryStructureModel> defaultAssignments() => [
  assignment(id: 3, employeeId: 'EMP-003', employeeName: 'Carl Base'),
  assignment(
    id: 2,
    employeeId: 'EMP-002',
    employeeName: 'Bob Hourly',
    structureName: 'Hourly Crew',
    salaryType: 'HOURLY_RATE',
    baseSalary: null,
    hourlyRate: '250.00',
  ),
  assignment(
    id: 1,
    employeeId: 'EMP-001',
    employeeName: 'Amy Base',
    effectiveTo: '2026-06-30',
    isActive: false,
  ),
];

AuditHistoryByIdResponse<EmployeeHistoryByIdData> emptyAssignmentHistory(
  int pk,
) => AuditHistoryByIdResponse.fromJson(
  json: {
    'model_name': 'EmployeeSalaryStructure',
    'record_id': '$pk',
    'total_changes': 0,
    'history': <dynamic>[],
  },
  moduleDataParser: EmployeeHistoryByIdData.fromJson,
);

/// Serves [assignments] page by page and records what it was asked. Filters are
/// recorded, not applied: the tests are about what the app sends.
class FakeEmployeeSalaryStructureRepository extends Fake
    implements EmployeeSalaryStructureRepository {
  List<EmployeeSalaryStructureModel> assignments;

  FakeEmployeeSalaryStructureRepository({
    List<EmployeeSalaryStructureModel>? assignments,
  }) : assignments = assignments ?? defaultAssignments();

  /// One map per `fetchAssignments` call, in order.
  final List<Map<String, dynamic>> listQueries = [];

  /// One map per `fetchScopedOptions` call, in order.
  final List<Map<String, dynamic>> scopedQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<String> historyRequests = [];

  /// Thrown by the next create / update / delete.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;

  /// What `fetchDetails` answers; defaults to a record built from the id.
  EmployeeSalaryStructureDetailModel? detail;

  EmployeeSalaryStructuresPage page(int page, int pageSize) {
    final totalPages = assignments.isEmpty
        ? 1
        : (assignments.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= assignments.length
        ? <EmployeeSalaryStructureModel>[]
        : assignments.skip(start).take(pageSize).toList();
    return EmployeePage(
      results: results,
      page: EmployeePageInfo(
        count: assignments.length,
        totalPages: totalPages,
        currentPage: page,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<EmployeeSalaryStructureUtilsResponse> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return employeeSalaryStructureStaticUtils();
  }

  @override
  Future<EmployeeSalaryStructureUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool structures = false,
    String? employeeSearch,
    String? structureSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    scopedQueries.add({
      'company_id': companyId,
      'employees': employees,
      'structures': structures,
      'employee_search': employeeSearch,
      'structure_search': structureSearch,
      'page_params': pageParams,
    });
    return EmployeeSalaryStructureUtilsResponse.fromJson({
      if (employees) 'employees': _paged([..._employeeRows]),
      if (structures) 'salary_structure': _paged([..._structureRows]),
    });
  }

  @override
  Future<EmployeeSalaryStructuresPage> fetchAssignments({
    required int companyId,
    String? employeeId,
    int? structureId,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'structure_id': structureId,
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
  Future<EmployeeSalaryStructureDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detail ??
        EmployeeSalaryStructureDetailModel.fromJson(
          assignmentDetailJson(id: pk),
        );
  }

  @override
  Future<EmployeeSalaryStructureDetailModel> createAssignment(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return EmployeeSalaryStructureDetailModel.fromJson(
      assignmentDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<EmployeeSalaryStructureDetailModel> updateAssignment(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return EmployeeSalaryStructureDetailModel.fromJson(
      assignmentDetailJson(id: pk),
    );
  }

  @override
  Future<void> deleteAssignment(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    assignments = assignments.where((a) => a.id != pk).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String id,
  ) async {
    historyRequests.add(id);
    return emptyAssignmentHistory(int.tryParse(id) ?? 0);
  }
}
