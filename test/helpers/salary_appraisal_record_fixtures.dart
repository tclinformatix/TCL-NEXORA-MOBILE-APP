import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import 'package:nexora/models/salaryAppraisal/salary_appraisal_record_models.dart';
import 'package:nexora/models/salaryAppraisal/salary_increment_models.dart';
import 'package:nexora/models/salary/salary_type_common_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

import 'salary_increment_fixtures.dart' show currentSalary;
import 'salary_structure_fixtures.dart' show emptyHistory;

const List<Map<String, dynamic>> _companies = [
  {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TCL'},
  {'id': 2, 'name': 'Tanvir Steel', 'short_name': 'TSL'},
];

/// The approval fields HR's responses carry. Without [signoff] the keys are
/// left out, as a server that predates the approval step does.
Map<String, dynamic> _approvalJson(String? signoff, bool applied) => {
  if (signoff != null) ...{
    'approval_status': signoff,
    'workflow_status': signoff == 'approved'
        ? (applied ? 'applied' : 'scheduled')
        : null,
  },
};

/// `utils/?static=true` as the backend sends it: the choice labels in capitals.
Map<String, dynamic> appraisalStaticUtilsJson() => {
  'companies': _companies,
  'appraisal_types': {'increment': 'INCREMENT', 'decrement': 'DECREMENT'},
  'approval_status': {
    'Pending': 'Pending',
    'Approved': 'Approved',
    'Rejected': 'Rejected',
  },
};

Map<String, dynamic> appraisalListJson({
  int id = 21,
  String code = 'TCL001',
  String name = 'Amina Rahman',
  String type = 'increment',
  String current = '40000.00',
  String change = '10.00',
  String finalSalary = '44000.00',
  bool applied = false,
  bool auto = false,
  String approval = 'Pending',
  String? signoff,
}) => {
  'id': id,
  ..._approvalJson(signoff, applied),
  'employee_details': {
    'employee_id': code,
    'employee_full_name': name,
    'employee_status': 'Active',
    'employee_department_name': 'Civil',
    'employee_designation_name': 'Engineer',
  },
  'appraisal_type': type,
  'appraisal_type_display': type.toUpperCase(),
  'current_salary': current,
  'change_by': change,
  'final_salary': finalSalary,
  'effective_from': '2027-01-01',
  'effective_to': null,
  'is_applied': applied,
  'auto_created': auto,
  'auto_created_approval_status': approval,
  'created_at': '2026-10-20T08:00:00Z',
};

Map<String, dynamic> appraisalDetailJson({
  int id = 21,
  String type = 'increment',
  bool applied = false,
  bool auto = false,
  String approval = 'Pending',
  bool excluded = false,
  bool canEdit = true,
  bool canDelete = true,
  bool canApprove = false,
  bool canReject = false,
  String? signoff,
  bool canSubmit = false,
  Map<String, dynamic>? signatory,
}) => {
  ..._approvalJson(signoff, applied),
  'signatory_details': signatory,
  'signatory_history': null,
  'can_submit': canSubmit,
  ...appraisalListJson(
    id: id,
    type: type,
    applied: applied,
    auto: auto,
    approval: approval,
  ),
  'company_details': {'id': 1, 'name': 'Tanvir Constructions'},
  'current_designation_details': {'id': 1, 'title': 'Engineer'},
  'current_salary_structure_details': {'id': 5, 'structure_name': 'Junior'},
  'current_working_location_details': {'id': 7, 'name': 'Dhaka'},
  'current_department_details': {'id': 9, 'name': 'Civil'},
  'final_designation_details': {'id': 2, 'title': 'Senior Engineer'},
  'final_salary_structure_details': {'id': 5, 'structure_name': 'Junior'},
  'final_working_location_details': {'id': 8, 'name': 'Chattogram'},
  'final_department_details': {'id': 9, 'name': 'Civil'},
  'applied_at': applied ? '2027-01-01T00:00:00Z' : null,
  'is_skipped_from_policy': excluded,
  'updated_at': '2026-10-21T08:00:00Z',
  'can_edit': canEdit,
  'can_delete': canDelete,
  'can_approve': canApprove,
  'can_reject': canReject,
};

SalaryAppraisalDetail appraisalDetail({
  int id = 21,
  String type = 'increment',
  bool applied = false,
  bool auto = false,
  String approval = 'Pending',
  bool excluded = false,
  bool canEdit = true,
  bool canDelete = true,
  bool canApprove = false,
  bool canReject = false,
  String? signoff,
  bool canSubmit = false,
  Map<String, dynamic>? signatory,
}) => SalaryAppraisalDetail.fromJson(
  appraisalDetailJson(
    id: id,
    type: type,
    applied: applied,
    auto: auto,
    approval: approval,
    excluded: excluded,
    canEdit: canEdit,
    canDelete: canDelete,
    canApprove: canApprove,
    canReject: canReject,
    signoff: signoff,
    canSubmit: canSubmit,
    signatory: signatory,
  ),
);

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

/// What both fake appraisal repositories answer: one set of data and the calls
/// recorded, so a test can assert what the app sent.
mixin FakeAppraisalApi {
  List<SalaryAppraisalListItem> records = [
    SalaryAppraisalListItem.fromJson(appraisalListJson()),
    SalaryAppraisalListItem.fromJson(
      appraisalListJson(
        id: 22,
        code: 'TCL002',
        name: 'Bilal Hossain',
        type: 'decrement',
        change: '5.00',
        finalSalary: '38000.00',
        applied: true,
        approval: 'Approved',
      ),
    ),
  ];
  SalaryAppraisalDetail detail = appraisalDetail();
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
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];
  final List<int> deleted = [];

  ApiException? listError;
  ApiException? detailsError;
  ApiException? mutationError;

  SalaryAppraisalListResponse pageOf(int? page, int pageSize) {
    return SalaryAppraisalListResponse(
      count: records.length,
      totalPages: 1,
      currentPage: page ?? 1,
      pageSize: pageSize,
      results: records,
    );
  }

  Future<SalaryAppraisalStaticUtils> fetchStaticUtils() async =>
      SalaryAppraisalStaticUtils.fromJson(appraisalStaticUtilsJson());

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

  Future<SalaryAppraisalListResponse> fetchRecords({
    required int companyId,
    String? employeeId,
    String? appraisalType,
    String? actionType,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'appraisal_type': appraisalType,
      'action_type': actionType,
      'status': status,
      'search': search,
      'page': page,
    });
    final error = listError;
    if (error != null) throw error;
    return pageOf(page, pageSize);
  }

  Future<SalaryAppraisalDetail> fetchDetail(int id) async {
    detailRequests.add(id);
    final error = detailsError;
    if (error != null) throw error;
    return detail;
  }

  Future<void> deleteRecord(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(id);
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    historyRequests.add(id);
    return emptyHistory(id);
  }
}

class FakeHrSalaryAppraisalRepository extends Fake
    with FakeAppraisalApi
    implements HrSalaryAppraisalRepository {
  SalaryIncrementCurrentSalary salary = currentSalary();
  ApiException? salaryError;

  final List<String?> salaryQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> submitted = [];
  final List<({bool excel, int companyId, String? employeeId})> reports = [];

  @override
  Future<SalaryIncrementCurrentSalary> fetchCurrentSalary({
    String? employeeId,
  }) async {
    salaryQueries.add(employeeId);
    final error = salaryError;
    if (error != null) throw error;
    return salary;
  }

  @override
  Future<SalaryAppraisalDetail> createRecord(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return appraisalDetail(id: 99);
  }

  @override
  Future<SalaryAppraisalDetail> updateRecord(
    int id,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: id, data: data));
    return detail;
  }

  @override
  Future<void> submitRecord(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(id);
    detail = appraisalDetail(
      signoff: 'pending',
      canEdit: false,
      canDelete: false,
    );
  }

  @override
  Future<DownloadResult> downloadReport({
    required int companyId,
    required bool excel,
    String? employeeId,
  }) async {
    final error = mutationError;
    if (error != null) throw error;
    reports.add((excel: excel, companyId: companyId, employeeId: employeeId));
    return DownloadResult(
      fileName: excel ? 'report.xlsx' : 'report.pdf',
      savedPath: null,
    );
  }
}

class FakeAutoSalaryAppraisalRepository extends Fake
    with FakeAppraisalApi
    implements AutoSalaryAppraisalRepository {
  final List<({int id, Map<String, dynamic> data})> approved = [];
  final List<int> rejected = [];

  FakeAutoSalaryAppraisalRepository() {
    detail = appraisalDetail(
      auto: true,
      canEdit: false,
      canApprove: true,
      canReject: true,
    );
  }

  @override
  Future<SalaryAppraisalDetail> approveRecord(
    int id,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    approved.add((id: id, data: data));
    detail = appraisalDetail(
      auto: true,
      applied: true,
      approval: 'Approved',
      canEdit: false,
      canDelete: false,
    );
    return detail;
  }

  @override
  Future<SalaryAppraisalDetail> rejectRecord(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    rejected.add(id);
    detail = appraisalDetail(auto: true, approval: 'Rejected', canEdit: false);
    return detail;
  }
}

/// The values of a choice list, for asserting what a filter offers.
List<String> choiceValues(List<SalaryTypeChoice> choices) => [
  for (final c in choices) c.value,
];
