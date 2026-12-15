import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import 'package:nexora/models/salaryAppraisal/salary_increment_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import 'package:nexora/utils/api_exception.dart';

import 'salary_structure_fixtures.dart' show emptyHistory;

const List<Map<String, dynamic>> _companies = [
  {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 2, 'name': 'Tanvir Steel', 'short_name': 'TSL'},
];

Map<String, dynamic> incrementListJson({
  int id = 11,
  String code = 'TCL001',
  String name = 'Amina Rahman',
  String status = 'draft',
  String statusDisplay = 'Draft',
  String current = '40000.00',
  String percentage = '10.00',
  String finalSalary = '44000.00',
  bool byHr = false,
  bool applied = false,
  bool canEdit = true,
}) => {
  'id': id,
  'employee_details': {
    'employee_id': code,
    'employee_full_name': name,
    'employee_status': 'Active',
    'employee_department_name': 'Civil',
    'employee_designation_name': 'Engineer',
  },
  'status': status,
  'status_display': statusDisplay,
  'current_salary': current,
  'increment_percentage': percentage,
  'final_salary': finalSalary,
  'effective_from': '2027-01-01',
  'effective_to': null,
  'created_by_hr': byHr,
  'is_applied': applied,
  'created_at': '2026-10-20T08:00:00Z',
  'can_edit': canEdit,
};

Map<String, dynamic> incrementDetailJson({
  int id = 11,
  String status = 'draft',
  String statusDisplay = 'Draft',
  bool canEdit = true,
  bool canSubmit = true,
  bool canCancel = false,
  bool byHr = false,
  Map<String, dynamic>? signatory,
}) => {
  ...incrementListJson(
    id: id,
    status: status,
    statusDisplay: statusDisplay,
    byHr: byHr,
    canEdit: canEdit,
  ),
  'final_increment': '4000.00',
  'current_designation_details': {'id': 1, 'title': 'Engineer'},
  'current_salary_structure_details': {'id': 5, 'structure_name': 'Junior'},
  'current_working_location_details': {'id': 7, 'name': 'Dhaka'},
  'current_department_details': {'id': 9, 'name': 'Civil'},
  'final_designation': 2,
  'final_designation_details': {'id': 2, 'title': 'Senior Engineer'},
  'final_salary_structure': 5,
  'final_salary_structure_details': {'id': 5, 'structure_name': 'Junior'},
  'final_working_location': 8,
  'final_working_location_details': {'id': 8, 'name': 'Chattogram'},
  'final_department': 9,
  'final_department_details': {'id': 9, 'name': 'Civil'},
  'remarks': 'Annual review',
  'applied_at': null,
  'updated_at': '2026-10-21T08:00:00Z',
  'signatory_details': signatory,
  'signatory_history': null,
  'can_cancel': canCancel,
  'can_submit': canSubmit,
};

SalaryIncrementDetailModel incrementDetail({
  int id = 11,
  String status = 'draft',
  bool canEdit = true,
  bool canSubmit = true,
  bool canCancel = false,
  bool byHr = false,
}) => SalaryIncrementDetailModel.fromJson(
  incrementDetailJson(
    id: id,
    status: status,
    statusDisplay: status[0].toUpperCase() + status.substring(1),
    canEdit: canEdit,
    canSubmit: canSubmit,
    canCancel: canCancel,
    byHr: byHr,
  ),
);

/// HR's `current-salary/`. [placement] adds `current_placement` — where the
/// employee sits today, with ids — as the appraisal create form is sent it.
SalaryIncrementCurrentSalary currentSalary({
  bool hourly = false,
  bool placement = false,
}) => SalaryIncrementCurrentSalary.fromJson(
  currentSalaryJson(hourly: hourly, placement: placement),
);

Map<String, dynamic> currentSalaryJson({
  bool hourly = false,
  bool placement = false,
}) => {
  // The server nests the employee (the assignment's detail serializer).
  'employee': {
    'employee_id': 'TCL001',
    'employee_first_name': 'Amina',
    'employee_last_name': 'Rahman',
    'full_name': 'Amina Rahman',
    'employee_status': 'Active',
  },
  'employee_full_name': 'Amina Rahman',
  'structure_name': 'Junior',
  'base_salary': hourly ? null : '40000.00',
  'hourly_rate': hourly ? '250.00' : null,
  'salary_type': hourly ? 'HOURLY_RATE' : 'BASE_SALARY',
  'effective_from': '2025-01-01',
  'employee_department': 'Civil',
  'employee_designation': 'Engineer',
  if (placement)
    'current_placement': {
      'designation': {'id': 1, 'title': 'Engineer'},
      'salary_structure': {'id': 5, 'structure_name': 'Junior'},
      'working_location': {'id': 7, 'name': 'Dhaka'},
      'department': {'id': 9, 'name': 'Civil'},
    },
};

UtilsPaginatedList<SalaryIncrementOption> _opts(
  List<(int, String)> rows, {
  String? search,
}) {
  final q = search?.toLowerCase();
  final results = [
    for (final r in rows)
      if (q == null || r.$2.toLowerCase().contains(q))
        SalaryIncrementOption(id: r.$1, label: r.$2),
  ];
  return UtilsPaginatedList(
    count: results.length,
    next: null,
    results: results,
  );
}

/// What both fake increment repositories answer: one set of data and the calls
/// recorded, so a test can assert what the app sent.
mixin FakeIncrementApi {
  List<SalaryIncrementListItem> requests = [
    SalaryIncrementListItem.fromJson(incrementListJson()),
    SalaryIncrementListItem.fromJson(
      incrementListJson(
        id: 12,
        code: 'TCL002',
        name: 'Bilal Hossain',
        status: 'approved',
        statusDisplay: 'Approved',
        applied: true,
        byHr: true,
      ),
    ),
  ];
  SalaryIncrementDetailModel detail = incrementDetail();
  SalaryIncrementCurrentSalary salary = currentSalary();
  List<BonusEmployeeOption> employees = [
    const BonusEmployeeOption(
      employeeId: 'TCL001',
      firstName: 'Amina',
      middleName: '',
      lastName: 'Rahman',
    ),
    const BonusEmployeeOption(
      employeeId: 'TCL002',
      firstName: 'Bilal',
      middleName: '',
      lastName: 'Hossain',
    ),
  ];

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> optionQueries = [];
  final List<String?> salaryQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> submitted = [];
  final List<int> cancelled = [];
  final List<int> detailRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? salaryError;
  ApiException? detailsError;

  SalaryIncrementListResponse pageOf(int? page, int pageSize) {
    return SalaryIncrementListResponse(
      count: requests.length,
      totalPages: 1,
      currentPage: page ?? 1,
      pageSize: pageSize,
      results: requests,
    );
  }

  Future<SalaryIncrementUtilsResponse> fetchStaticUtils() async =>
      SalaryIncrementUtilsResponse(
        companies: [
          for (final c in _companies) SalaryTypeCompanyModel.fromJson(c),
        ],
        statuses: defaultSalaryIncrementStatuses,
      );

  Future<SalaryIncrementUtilsResponse> fetchOptions({
    required int companyId,
    bool designations = false,
    bool salaryStructures = false,
    bool locations = false,
    bool departments = false,
    bool employees = false,
    String? designationSearch,
    String? salaryStructureSearch,
    String? locationSearch,
    String? departmentSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    optionQueries.add({
      'company_id': companyId,
      'designations': designations,
      'salary_structures': salaryStructures,
      'locations': locations,
      'departments': departments,
      'employees': employees,
      'designation_search': designationSearch,
      'employee_search': employeeSearch,
    });
    final q = employeeSearch?.toLowerCase();
    final people = [
      for (final e in this.employees)
        if (q == null ||
            e.fullName.toLowerCase().contains(q) ||
            e.employeeId.toLowerCase().contains(q))
          e,
    ];
    return SalaryIncrementUtilsResponse(
      designations: designations
          ? _opts([
              (1, 'Engineer'),
              (2, 'Senior Engineer'),
            ], search: designationSearch)
          : null,
      salaryStructures: salaryStructures
          ? _opts([(5, 'Junior'), (6, 'Senior')])
          : null,
      locations: locations ? _opts([(7, 'Dhaka'), (8, 'Chattogram')]) : null,
      departments: departments ? _opts([(9, 'Civil'), (10, 'Store')]) : null,
      employees: employees
          ? UtilsPaginatedList(
              count: people.length,
              next: null,
              results: people,
            )
          : null,
    );
  }

  Future<SalaryIncrementCurrentSalary> fetchCurrentSalary({
    String? employeeId,
  }) async {
    salaryQueries.add(employeeId);
    final error = salaryError;
    if (error != null) throw error;
    return salary;
  }

  Future<SalaryIncrementDetailModel> fetchDetail(int requestId) async {
    detailRequests.add(requestId);
    final error = detailsError;
    if (error != null) throw error;
    return detail;
  }

  Future<SalaryIncrementDetailModel> createRequest(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return incrementDetail(id: 99);
  }

  Future<SalaryIncrementDetailModel> updateRequest(
    int requestId,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: requestId, data: data));
    return detail;
  }

  Future<void> cancelRequest(int requestId) async {
    final error = mutationError;
    if (error != null) throw error;
    cancelled.add(requestId);
  }

  Future<SalaryIncrementDetailModel> submitRequest(int requestId) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(requestId);
    detail = incrementDetail(
      status: 'pending',
      canEdit: false,
      canSubmit: false,
    );
    return detail;
  }
}

class FakeSalaryIncrementManagementRepository extends Fake
    with FakeIncrementApi
    implements SalaryIncrementManagementRepository {
  final List<int> historyRequests = [];

  @override
  Future<SalaryIncrementListResponse> fetchRequests({
    required int companyId,
    String? status,
    String? employeeId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'status': status,
      'employee_id': employeeId,
      'search': search,
      'page': page,
    });
    final error = listError;
    if (error != null) throw error;
    return pageOf(page, pageSize);
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int requestId,
  ) async {
    historyRequests.add(requestId);
    return emptyHistory(requestId);
  }
}

class FakeMySalaryIncrementRepository extends Fake
    with FakeIncrementApi
    implements MySalaryIncrementRepository {
  @override
  Future<SalaryIncrementListResponse> fetchRequests({
    String? status,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({'status': status, 'page': page});
    final error = listError;
    if (error != null) throw error;
    return pageOf(page, pageSize);
  }
}
