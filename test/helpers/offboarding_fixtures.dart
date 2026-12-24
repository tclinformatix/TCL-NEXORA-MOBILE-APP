import 'dart:async';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/offboarding/offboarding_common_models.dart';
import 'package:nexora/models/offboarding/offboarding_policy_models.dart';
import 'package:nexora/models/offboarding/resignation_models.dart';
import 'package:nexora/models/offboarding/termination_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_termination_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/my_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/offboarding_policy_repository_base.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException offboardingError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

AuditHistoryByIdResponse<OffboardingHistoryByIdData> _emptyHistory(
  String model,
  int pk,
) => AuditHistoryByIdResponse.fromJson(
  json: {
    'model_name': model,
    'record_id': '$pk',
    'total_changes': 0,
    'history': <dynamic>[],
  },
  moduleDataParser: OffboardingHistoryByIdData.fromJson,
);

// ── JSON, in the shapes the serializers send ─────────────────────────────────

Map<String, dynamic> offboardingEmployeeJson({
  String id = 'EMP-001',
  String name = 'Jane Doe',
  String status = 'Active',
}) => {
  'employee_id': id,
  'employee_full_name': name,
  'employee_status': status,
  'employee_department_name': 'Kitchen',
  'employee_designation_name': 'Cook',
};

Map<String, dynamic> resignationJson({
  required int id,
  String status = 'draft',
  String reason = 'personal_reasons',
  String reasonDisplay = 'Personal Reasons',
  String employee = 'Jane Doe',
  String employeeId = 'EMP-001',
  bool createdByHr = false,
  bool canEdit = true,
}) => {
  'id': id,
  'employee_details': offboardingEmployeeJson(id: employeeId, name: employee),
  'resignation_reason': reason,
  'resignation_reason_display': reasonDisplay,
  'status': status,
  'status_display': offboardingDefaultStatuses[status] ?? status,
  'submission_date': '2026-10-20',
  'notice_period_type': 3,
  'notice_period_type_display': 'Standard',
  'last_working_day': '2026-11-24',
  'created_by_hr': createdByHr,
  'created_at': '2026-10-20T09:00:00+06:00',
  'can_edit': canEdit,
  'can_delete': canEdit,
};

Map<String, dynamic> resignationDetailJson({
  int id = 1,
  String status = 'draft',
  String reason = 'personal_reasons',
  String reasonDisplay = 'Personal Reasons',
  String? reasonDetails = 'Moving to another city',
  bool canEdit = true,
  bool canCancel = true,
  bool canSubmit = true,
  bool createdByHr = false,
  String? payment,
  String? letter,
  int? actualDays = 30,
}) => {
  'id': id,
  'company_id': '7',
  'employee_details': offboardingEmployeeJson(),
  'resignation_reason': reason,
  'resignation_reason_display': reasonDisplay,
  'reason_details': reasonDetails,
  'status': status,
  'status_display': offboardingDefaultStatuses[status] ?? status,
  'submission_date': '2026-10-20',
  'notice_period_type': 3,
  'notice_period_type_display': 'Standard',
  'notice_period_policy_days': 30,
  'standard_notice_period_days': 30,
  'actual_notice_period_days': actualDays,
  'notice_period_start_date': '2026-10-25',
  'last_working_day': '2026-11-24',
  'payment_in_lieu_amount': payment,
  'resignation_letter': letter,
  'employee_comments': 'Happy to hand over',
  'created_by_hr': createdByHr,
  'created_at': '2026-10-20T09:00:00+06:00',
  'updated_at': '2026-10-21T09:00:00+06:00',
  'signatory_details': null,
  'signatory_history': null,
  'can_edit': canEdit,
  'can_cancel': canCancel,
  'can_submit': canSubmit,
};

Map<String, dynamic> terminationJson({
  required int id,
  String status = 'draft',
  String type = 'termination_by_company',
  String typeDisplay = 'Termination by Company',
  String employee = 'Jane Doe',
  String employeeId = 'EMP-001',
  bool canEdit = true,
}) => {
  'id': id,
  'employee_details': offboardingEmployeeJson(id: employeeId, name: employee),
  'termination_type': type,
  'termination_type_display': typeDisplay,
  'termination_reason': 'performance_issues',
  'termination_reason_display': 'Performance Issues',
  'initiated_by': 'hr_department',
  'initiated_by_display': 'HR Department',
  'status': status,
  'status_display': offboardingDefaultStatuses[status] ?? status,
  'initiation_date': '2026-10-20',
  'notice_period_type': 3,
  'notice_period_type_display': 'Standard',
  'last_working_day': '2026-11-24',
  'effective_date': '2026-11-25',
  'created_at': '2026-10-20T09:00:00+06:00',
  'can_edit': canEdit,
  'can_delete': canEdit,
};

Map<String, dynamic> terminationDetailJson({
  int id = 1,
  String status = 'draft',
  String type = 'termination_by_company',
  String typeDisplay = 'Termination by Company',
  bool canEdit = true,
  bool canCancel = true,
  bool canSubmit = true,
  bool agreement = false,
  String? settlement,
  String? payment,
}) => {
  'id': id,
  'employee_details': offboardingEmployeeJson(),
  'termination_type': type,
  'termination_type_display': typeDisplay,
  'termination_reason': 'performance_issues',
  'termination_reason_display': 'Performance Issues',
  'reason_details': 'Repeated misses',
  'initiated_by': 'hr_department',
  'initiated_by_display': 'HR Department',
  'initiated_by_user': 'hr.admin',
  'status': status,
  'status_display': offboardingDefaultStatuses[status] ?? status,
  'initiation_date': '2026-10-20',
  'notice_period_type': 3,
  'notice_period_type_display': 'Standard',
  'notice_period_policy_days': 30,
  'standard_notice_period_days': 30,
  'actual_notice_period_days': 30,
  'notice_period_start_date': '2026-10-25',
  'last_working_day': '2026-11-24',
  'effective_date': '2026-11-25',
  'payment_in_lieu_amount': payment,
  'termination_letter': null,
  'supporting_documents': null,
  'settlement_amount': settlement,
  'employee_agreement': agreement,
  'employee_agreement_date': agreement ? '2026-10-21T10:00:00+06:00' : null,
  'employee_comments': 'Noted',
  'created_at': '2026-10-20T09:00:00+06:00',
  'updated_at': '2026-10-21T09:00:00+06:00',
  'signatory_details': null,
  'signatory_history': null,
  'can_edit': canEdit,
  'can_cancel': canCancel,
  'can_submit': canSubmit,
};

Map<String, dynamic> policyJson({
  required int id,
  String name = 'Standard',
  int days = 30,
  String? description = 'The usual one month',
  int linked = 0,
  bool termination = false,
}) => {
  'id': id,
  'company': 7,
  'company_name': 'Tanvir Constructions',
  'notice_period_name': name,
  'notice_period_days': days,
  'description': description,
  (termination ? 'termination_count' : 'resignation_count'): linked,
  'created_at': '2026-09-01T09:00:00+06:00',
  'updated_at': '2026-09-02T09:00:00+06:00',
};

// ── Models ───────────────────────────────────────────────────────────────────

ResignationListItemModel resignationItem({
  required int id,
  String status = 'draft',
  String reason = 'personal_reasons',
  String reasonDisplay = 'Personal Reasons',
  String employee = 'Jane Doe',
  String employeeId = 'EMP-001',
  bool createdByHr = false,
}) => ResignationListItemModel.fromJson(
  resignationJson(
    id: id,
    status: status,
    reason: reason,
    reasonDisplay: reasonDisplay,
    employee: employee,
    employeeId: employeeId,
    createdByHr: createdByHr,
  ),
);

ResignationDetailModel resignationDetail({
  int id = 1,
  String status = 'draft',
  bool canEdit = true,
  bool canCancel = true,
  bool canSubmit = true,
  String? payment,
  String? letter,
}) => ResignationDetailModel.fromJson(
  resignationDetailJson(
    id: id,
    status: status,
    canEdit: canEdit,
    canCancel: canCancel,
    canSubmit: canSubmit,
    payment: payment,
    letter: letter,
  ),
);

TerminationListItemModel terminationItem({
  required int id,
  String status = 'draft',
  String type = 'termination_by_company',
  String typeDisplay = 'Termination by Company',
  String employee = 'Jane Doe',
}) => TerminationListItemModel.fromJson(
  terminationJson(
    id: id,
    status: status,
    type: type,
    typeDisplay: typeDisplay,
    employee: employee,
  ),
);

TerminationDetailModel terminationDetail({
  int id = 1,
  String status = 'draft',
  String type = 'termination_by_company',
  String typeDisplay = 'Termination by Company',
  bool canEdit = true,
  bool canCancel = true,
  bool canSubmit = true,
  bool agreement = false,
  String? settlement,
}) => TerminationDetailModel.fromJson(
  terminationDetailJson(
    id: id,
    status: status,
    type: type,
    typeDisplay: typeDisplay,
    canEdit: canEdit,
    canCancel: canCancel,
    canSubmit: canSubmit,
    agreement: agreement,
    settlement: settlement,
  ),
);

OffboardingPolicyModel policyModel({
  required int id,
  String name = 'Standard',
  int days = 30,
  String? description = 'The usual one month',
  int linked = 0,
  bool termination = false,
}) => OffboardingPolicyModel.fromJson(
  policyJson(
    id: id,
    name: name,
    days: days,
    description: description,
    linked: linked,
    termination: termination,
  ),
);

const List<OffboardingCompanyModel> defaultOffboardingCompanies = [
  OffboardingCompanyModel(
    id: 7,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  OffboardingCompanyModel(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

const Map<String, String> defaultResignationReasons = {
  'better_opportunity': 'Better Opportunity',
  'personal_reasons': 'Personal Reasons',
  'other': 'Other',
};

const TerminationChoices defaultTerminationChoices = TerminationChoices(
  types: {
    'termination_by_company': 'Termination by Company',
    'mutual_agreement': 'Mutual Agreement',
    'early_retirement': 'Early Retirement',
  },
  reasons: {
    'performance_issues': 'Performance Issues',
    'misconduct': 'Misconduct',
    'other': 'Other',
  },
  initiatedBy: {
    'department_head': 'Department Head',
    'hr_department': 'HR Department',
    'management': 'Management',
  },
);

const List<OffboardingNoticePolicyOption> defaultNoticePolicies = [
  OffboardingNoticePolicyOption(id: 3, name: 'Standard', days: 30),
  OffboardingNoticePolicyOption(id: 4, name: 'Payment in Lieu', days: 15),
];

const List<OffboardingEmployeeOption> defaultOffboardingEmployees = [
  OffboardingEmployeeOption(
    employeeId: 'EMP-001',
    firstName: 'Jane',
    lastName: 'Doe',
  ),
  OffboardingEmployeeOption(
    employeeId: 'EMP-002',
    firstName: 'John',
    lastName: 'Roe',
  ),
];

OffboardingPageInfo _pageInfo(int total, int page, int pageSize) =>
    OffboardingPageInfo(
      count: total,
      totalPages: total == 0 ? 1 : (total / pageSize).ceil(),
      currentPage: page,
      pageSize: pageSize,
    );

List<T> _slice<T>(List<T> all, int page, int pageSize) {
  final start = (page - 1) * pageSize;
  return start >= all.length ? <T>[] : all.skip(start).take(pageSize).toList();
}

UtilsPaginatedList<T> _utilsPage<T>(List<T> items, {String? next}) =>
    UtilsPaginatedList<T>(count: items.length, next: next, results: items);

// ── Resignation ──────────────────────────────────────────────────────────────

/// What the two resignation repositories share, served from [resignations] and
/// recorded: filters are recorded, not applied, because the tests are about what
/// the app sends. A throwing field ([mutationError], [listError], …) refuses the
/// matching call.
mixin FakeResignationApi {
  List<ResignationListItemModel> resignations = [
    resignationItem(
      id: 2,
      reason: 'better_opportunity',
      reasonDisplay: 'Better Opportunity',
    ),
    resignationItem(id: 1),
  ];
  ResignationDetailModel detail = resignationDetail();

  /// Per-id records, and gates that hold an id's reply until completed (a
  /// slow reply for a row picked before the current one).
  final Map<int, ResignationDetailModel> detailsById = {};
  final Map<int, Completer<void>> detailGates = {};
  List<OffboardingCompanyModel> companies = defaultOffboardingCompanies;
  Map<String, String> reasons = defaultResignationReasons;
  Map<String, String> statuses = offboardingDefaultStatuses;
  List<OffboardingNoticePolicyOption> policies = defaultNoticePolicies;

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> policyQueries = [];
  final List<ResignationFormData> created = [];
  final List<(int, ResignationFormData)> updated = [];
  final List<int> cancelled = [];
  final List<int> submitted = [];
  final List<int> detailRequests = [];

  ApiException? utilsError;
  ApiException? listError;
  ApiException? detailError;
  ApiException? mutationError;

  Future<ResignationUtilsResponse> fetchStaticUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return ResignationUtilsResponse(
      companies: companies,
      reasons: reasons,
      statuses: statuses,
    );
  }

  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>> fetchPolicies({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    policyQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(policies);
  }

  Future<ResignationListResponse> fetchResignations({
    int? companyId,
    String? employeeId,
    String? reason,
    int? noticePeriodType,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'reason': reason,
      'notice_period_type': noticePeriodType,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return ResignationListResponse(
      page: _pageInfo(resignations.length, page ?? 1, pageSize),
      results: _slice(resignations, page ?? 1, pageSize),
    );
  }

  Future<ResignationDetailModel> fetchDetail(int id) async {
    detailRequests.add(id);
    await detailGates[id]?.future;
    final error = detailError;
    if (error != null) throw error;
    return detailsById[id] ?? detail;
  }

  Future<ResignationDetailModel> createResignation(
    ResignationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return resignationDetail(id: 100 + created.length);
  }

  Future<ResignationDetailModel> updateResignation(
    int id,
    ResignationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id, data));
    return detail;
  }

  Future<void> cancelResignation(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    cancelled.add(id);
    detail = resignationDetail(
      id: id,
      status: 'cancelled',
      canEdit: false,
      canCancel: false,
      canSubmit: false,
    );
  }

  Future<ResignationDetailModel> submitResignation(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(id);
    detail = resignationDetail(
      id: id,
      status: 'pending',
      canEdit: false,
      canCancel: false,
      canSubmit: false,
    );
    return detail;
  }
}

class FakeMyResignationRepository extends Fake
    with FakeResignationApi
    implements MyResignationRepository {}

class FakeEmployeeResignationRepository extends Fake
    with FakeResignationApi
    implements EmployeeResignationRepository {
  List<OffboardingEmployeeOption> employees = defaultOffboardingEmployees;
  final List<Map<String, dynamic>> employeeQueries = [];
  final List<int> historyRequests = [];

  @override
  Future<UtilsPaginatedList<OffboardingEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(employees);
  }

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    historyRequests.add(id);
    return _emptyHistory('EmployeeResignation', id);
  }
}

// ── Termination ──────────────────────────────────────────────────────────────

class FakeEmployeeTerminationRepository extends Fake
    implements EmployeeTerminationRepository {
  List<TerminationListItemModel> terminations = [
    terminationItem(id: 2, status: 'pending'),
    terminationItem(id: 1),
  ];
  TerminationDetailModel detail = terminationDetail();

  /// Per-id records, and gates that hold an id's reply until completed (a
  /// slow reply for a row picked before the current one).
  final Map<int, TerminationDetailModel> detailsById = {};
  final Map<int, Completer<void>> detailGates = {};
  List<OffboardingCompanyModel> companies = defaultOffboardingCompanies;
  TerminationChoices choices = defaultTerminationChoices;
  Map<String, String> statuses = offboardingDefaultStatuses;
  List<OffboardingNoticePolicyOption> policies = defaultNoticePolicies;
  List<OffboardingEmployeeOption> employees = defaultOffboardingEmployees;

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> policyQueries = [];
  final List<Map<String, dynamic>> employeeQueries = [];
  final List<TerminationFormData> created = [];
  final List<(int, TerminationFormData)> updated = [];
  final List<int> cancelled = [];
  final List<int> submitted = [];
  final List<int> historyRequests = [];

  ApiException? utilsError;
  ApiException? listError;
  ApiException? detailError;
  ApiException? mutationError;

  @override
  Future<TerminationUtilsResponse> fetchStaticUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return TerminationUtilsResponse(
      companies: companies,
      types: choices.types,
      reasons: choices.reasons,
      initiatedBy: choices.initiatedBy,
      statuses: statuses,
    );
  }

  @override
  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>> fetchPolicies({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    policyQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(policies);
  }

  @override
  Future<UtilsPaginatedList<OffboardingEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _utilsPage(employees);
  }

  @override
  Future<TerminationListResponse> fetchTerminations({
    required int companyId,
    String? employeeId,
    String? type,
    String? reason,
    String? initiatedBy,
    int? noticePeriodType,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'type': type,
      'reason': reason,
      'initiated_by': initiatedBy,
      'notice_period_type': noticePeriodType,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return TerminationListResponse(
      page: _pageInfo(terminations.length, page ?? 1, pageSize),
      results: _slice(terminations, page ?? 1, pageSize),
    );
  }

  @override
  Future<TerminationDetailModel> fetchDetail(int id) async {
    await detailGates[id]?.future;
    final error = detailError;
    if (error != null) throw error;
    return detailsById[id] ?? detail;
  }

  @override
  Future<TerminationDetailModel> createTermination(
    TerminationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return terminationDetail(id: 100 + created.length);
  }

  @override
  Future<TerminationDetailModel> updateTermination(
    int id,
    TerminationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id, data));
    return detail;
  }

  @override
  Future<void> cancelTermination(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    cancelled.add(id);
    detail = terminationDetail(
      id: id,
      status: 'cancelled',
      canEdit: false,
      canCancel: false,
      canSubmit: false,
    );
  }

  @override
  Future<TerminationDetailModel> submitTermination(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    submitted.add(id);
    detail = terminationDetail(
      id: id,
      status: 'pending',
      canEdit: false,
      canCancel: true,
      canSubmit: false,
    );
    return detail;
  }

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    historyRequests.add(id);
    return _emptyHistory('CompanyTermination', id);
  }
}

// ── Policies ─────────────────────────────────────────────────────────────────

/// What the two policy repositories share.
mixin FakePolicyApi {
  List<OffboardingPolicyModel> policies = [
    policyModel(id: 2, name: 'Probation', days: 7),
    policyModel(id: 1, linked: 3),
  ];
  List<OffboardingCompanyModel> companies = defaultOffboardingCompanies;

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<(int, Map<String, dynamic>)> updated = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];
  final List<int> detailRequests = [];

  ApiException? utilsError;
  ApiException? listError;
  ApiException? detailError;
  ApiException? mutationError;

  Future<OffboardingPolicyUtilsResponse> fetchStaticUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return OffboardingPolicyUtilsResponse(companies: companies);
  }

  Future<OffboardingPolicyListResponse> fetchPolicies({
    required int companyId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) throw error;
    return OffboardingPolicyListResponse(
      page: _pageInfo(policies.length, page ?? 1, pageSize),
      results: _slice(policies, page ?? 1, pageSize),
    );
  }

  Future<OffboardingPolicyModel> fetchDetail(int id) async {
    detailRequests.add(id);
    final error = detailError;
    if (error != null) throw error;
    return policies.firstWhere((p) => p.id == id);
  }

  Future<OffboardingPolicyModel> createPolicy(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return policyModel(id: 100 + created.length);
  }

  Future<OffboardingPolicyModel> updatePolicy(
    int id,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id, data));
    return policies.firstWhere((p) => p.id == id);
  }

  Future<void> deletePolicy(int id) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(id);
    policies = policies.where((p) => p.id != id).toList();
  }

  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    historyRequests.add(id);
    return _emptyHistory('Policy', id);
  }
}

class FakeResignationPolicyRepository extends Fake
    with FakePolicyApi
    implements ResignationPolicyRepository {}

class FakeTerminationPolicyRepository extends Fake
    with FakePolicyApi
    implements TerminationPolicyRepository {}
