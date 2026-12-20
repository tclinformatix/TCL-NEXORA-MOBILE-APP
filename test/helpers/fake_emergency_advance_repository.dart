import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/utils/api_exception.dart';

/// Where a request stands, for [emergencyRecordJson]. Each scenario is a whole,
/// self-consistent response (status, next step, steps, payroll, advance).
enum EmergencyScenario {
  /// Unresolved; payroll approved and unpaid → "Pay from payroll".
  payable,

  /// Unresolved; payroll not approved → "Raise salary advance".
  needsAdvance,

  /// In progress; the linked advance is a draft → "Submit advance".
  advanceDraft,

  /// In progress; the advance is with the approvers → "Awaiting approval".
  advancePending,

  /// In progress; the advance is approved → "Disburse advance".
  advanceApproved,

  /// Unresolved but the salary is on hold → "Blocked".
  blocked,

  /// Resolved by a payroll payment.
  resolvedPayroll,

  /// Resolved by a disbursed salary advance.
  resolvedAdvance,
}

Map<String, dynamic> _payroll({
  String status = 'APPROVED',
  String statusDisplay = 'Approved',
  bool onHold = false,
  bool isPaid = false,
  Map<String, dynamic>? earlyPayoutRequest,
}) {
  final hasRun = status != 'NO_RUN';
  return {
    'status': status,
    'status_display': hasRun ? statusDisplay : 'Not calculated',
    'run': hasRun ? {'id': 312, 'run_name': 'HO November 2026'} : null,
    'payroll_record_id': hasRun ? 90 : null,
    'net_salary': hasRun ? 48500.0 : null,
    'amount_paid': hasRun ? (isPaid ? 48500.0 : 0.0) : null,
    'outstanding': hasRun ? (isPaid ? 0.0 : 48500.0) : null,
    'payment_status': hasRun ? (isPaid ? 'PAID' : 'UNPAID') : null,
    'is_paid': isPaid,
    'on_hold': onHold,
    'early_payout_request': earlyPayoutRequest,
  };
}

/// The projected payslip of [headroomEvaluationJson] (`projection.breakdown`): a
/// ৳45,000 gross pay less tax and a loan instalment, netting ৳15,500. It has no
/// payment block, as a forecast never does.
Map<String, dynamic> projectedBreakdownJson() => {
  'payroll_record_id': null,
  'sections': [
    {'key': 'gross_salary', 'kind': 'amount', 'amount': 40000.0},
    {
      'key': 'benefits',
      'kind': 'lines',
      'items': [
        {'key': 'House Rent', 'label': 'House Rent', 'amount': 5000.0},
      ],
      'total': 5000.0,
    },
    {'key': 'gross_pay', 'kind': 'amount', 'amount': 45000.0},
    {
      'key': 'attendance_deduction',
      'kind': 'lines',
      'items': <dynamic>[],
      'total': 0.0,
    },
    {
      'key': 'other_deductions',
      'kind': 'lines',
      'items': [
        {
          'key': 'Monthly Tax',
          'label': 'Monthly Tax',
          'amount': 2500.0,
          'group': 'Tax',
          'family': 'tax_deductions',
        },
        {
          'key': 'Car Loan',
          'label': 'Car Loan',
          'amount': 27000.0,
          'group': 'Loan',
          'family': 'loan_deductions',
        },
      ],
      'total': 29500.0,
    },
    {'key': 'net_wage', 'kind': 'amount', 'amount': 15500.0},
    {
      'key': 'outstanding_this_month',
      'kind': 'lines',
      'items': <dynamic>[],
      'total': 0.0,
    },
  ],
  'totals': <String, dynamic>{'salary_basis': 'FULL'},
  'payment': null,
};

Map<String, dynamic> headroomEvaluationJson({
  double maxRequestable = 15000,
  String binding = 'NET',
  List<Map<String, dynamic>> warnings = const [],
}) => {
  'scenario': 'NORMAL',
  'reason': null,
  'pay_period': {'id': 26, 'name': 'November 2026'},
  'headroom': {
    'basic_cap': 40000.0,
    'same_period_advances': 10000.0,
    'basic_headroom': 30000.0,
    'projected_net': 15500.0,
    'pending_same_period_advances': 500.0,
    'carried_forward': 0.0,
    'net_cap': 15000.0,
    'max_requestable': maxRequestable,
    'binding_constraint': binding,
    'evaluated_at': '2026-10-14T10:00:00+06:00',
  },
  'projection': {
    'net': 15500.0,
    'assumptions': [
      {
        'code': 'MESS_ESTIMATED_LAST_PERIOD',
        'message': 'Mess fooding estimated.',
      },
    ],
    'warnings': warnings,
    'breakdown': projectedBreakdownJson(),
  },
};

Map<String, dynamic> _advance(String status, String display) => {
  'id': 103,
  'status': status,
  'status_display': display,
  'advance_amount': 20000.0,
  'advance_date': '2026-10-14',
  'approved_at': status == 'DRAFT' || status == 'PENDING'
      ? null
      : '2026-10-15T09:00:00+06:00',
  'recovery_period_name': 'November 2026',
  'remaining_balance': 20000.0,
};

Map<String, dynamic> _step(
  String key,
  String label,
  String state, {
  String? at,
  String? by,
}) => {
  'key': key,
  'label': label,
  'state': state,
  'at': at,
  'by': by,
  'note': null,
};

const _actor = {
  'employee_id': 'TCL10001',
  'employee_full_name': 'Tanvir Ahmed',
  'employee_designation': 'Managing Director (MD)',
  'employee_department': 'Top Management',
};

/// A detail (`fetch/`) response for [scenario]. Create, update and the resolve
/// actions answer with the same shape.
Map<String, dynamic> emergencyRecordJson({
  int id = 8,
  EmergencyScenario scenario = EmergencyScenario.payable,
  String amount = '20000.00',
}) {
  final resolved =
      scenario == EmergencyScenario.resolvedPayroll ||
      scenario == EmergencyScenario.resolvedAdvance;
  final inProgress =
      scenario == EmergencyScenario.advanceDraft ||
      scenario == EmergencyScenario.advancePending ||
      scenario == EmergencyScenario.advanceApproved;
  final advanceRoute =
      scenario == EmergencyScenario.needsAdvance ||
      inProgress ||
      scenario == EmergencyScenario.resolvedAdvance;
  final status = resolved
      ? 'RESOLVED'
      : inProgress
      ? 'IN_PROGRESS'
      : 'UNRESOLVED';

  final advance = switch (scenario) {
    EmergencyScenario.advanceDraft => _advance('DRAFT', 'Draft'),
    EmergencyScenario.advancePending => _advance('PENDING', 'Pending'),
    EmergencyScenario.advanceApproved => _advance('APPROVED', 'Approved'),
    EmergencyScenario.resolvedAdvance => _advance('DISBURSED', 'Disbursed'),
    _ => null,
  };

  final (nextKey, nextLabel, hint) = switch (scenario) {
    EmergencyScenario.payable => (
      'PAY_FROM_PAYROLL',
      'Pay from payroll',
      'HO November 2026 is approved. Pay the employee from it now through '
          'payroll disbursement.',
    ),
    EmergencyScenario.needsAdvance => (
      'START_ADVANCE',
      'Raise salary advance',
      'Payroll for November 2026 is not approved, so the money has to go out '
          'as a salary advance: raise it, get it approved, then disburse it.',
    ),
    EmergencyScenario.advanceDraft => (
      'SUBMIT_ADVANCE',
      'Submit advance',
      'Salary advance #103 is a draft. Submit it so it goes to the approvers.',
    ),
    EmergencyScenario.advancePending => (
      'AWAIT_APPROVAL',
      'Awaiting approval',
      'Salary advance #103 is with the approvers.',
    ),
    EmergencyScenario.advanceApproved => (
      'DISBURSE_ADVANCE',
      'Disburse advance',
      'Salary advance #103 is approved. Disburse it to pay the employee and '
          'resolve this record.',
    ),
    EmergencyScenario.blocked => ('BLOCKED', 'Blocked', null),
    _ => ('NONE', 'Resolved', null),
  };

  final blockedReason = scenario == EmergencyScenario.blocked
      ? 'The salary is on hold. Release the hold in Payroll Disbursement to '
            'pay it.'
      : null;

  final payroll = switch (scenario) {
    EmergencyScenario.needsAdvance ||
    EmergencyScenario.advanceDraft ||
    EmergencyScenario.advancePending ||
    EmergencyScenario.advanceApproved => _payroll(
      status: 'CALCULATED',
      statusDisplay: 'Calculated',
    ),
    EmergencyScenario.blocked => _payroll(onHold: true),
    EmergencyScenario.resolvedPayroll => _payroll(
      status: 'APPROVED',
      isPaid: true,
    ),
    _ => _payroll(),
  };

  final steps = advanceRoute
      ? [
          _step(
            'RECORDED',
            'Recorded',
            'done',
            at: '2026-10-14T10:00:00+06:00',
            by: 'Tanvir Ahmed',
          ),
          _step(
            'ADVANCE_CREATED',
            'Advance raised',
            scenario == EmergencyScenario.needsAdvance ? 'current' : 'done',
          ),
          _step(
            'ADVANCE_SUBMITTED',
            'Submitted',
            scenario == EmergencyScenario.advanceDraft
                ? 'current'
                : (scenario == EmergencyScenario.needsAdvance
                      ? 'todo'
                      : 'done'),
          ),
          _step('ADVANCE_APPROVED', 'Approved', switch (scenario) {
            EmergencyScenario.advancePending => 'current',
            EmergencyScenario.advanceApproved ||
            EmergencyScenario.resolvedAdvance => 'done',
            _ => 'todo',
          }),
          _step('ADVANCE_DISBURSED', 'Disbursed', switch (scenario) {
            EmergencyScenario.advanceApproved => 'current',
            EmergencyScenario.resolvedAdvance => 'done',
            _ => 'todo',
          }),
        ]
      : [
          _step(
            'RECORDED',
            'Recorded',
            'done',
            at: '2026-10-14T10:00:00+06:00',
            by: 'Tanvir Ahmed',
          ),
          _step('PAYROLL_APPROVED', 'Payroll approved', 'done'),
          _step('PAID', 'Paid from payroll', resolved ? 'done' : 'current'),
        ];

  final route = resolved
      ? (scenario == EmergencyScenario.resolvedPayroll ? 'PAYROLL' : 'ADVANCE')
      : (advanceRoute ? 'ADVANCE' : 'PAYROLL');
  final canChange =
      scenario == EmergencyScenario.payable ||
      scenario == EmergencyScenario.needsAdvance ||
      scenario == EmergencyScenario.blocked;

  return {
    'id': id,
    'employee_id': 'TCL10126',
    'employee_name': 'Syed Saurav Anwar Niloy',
    'company_id': 1,
    'pay_period': 26,
    'pay_period_name': 'November 2026',
    'pay_period_start': '2026-11-01',
    'status': status,
    'status_display': switch (status) {
      'RESOLVED' => 'Resolved',
      'IN_PROGRESS' => 'In Progress',
      _ => 'Unresolved',
    },
    'resolution_route': resolved || inProgress ? route : null,
    'resolution_route_display': resolved || inProgress
        ? (route == 'PAYROLL' ? 'Payroll Disbursement' : 'Salary Advance')
        : null,
    'resolution_source': resolved
        ? (scenario == EmergencyScenario.resolvedPayroll ? 'RECORD' : 'ADVANCE')
        : null,
    'resolution_source_display': resolved
        ? (scenario == EmergencyScenario.resolvedPayroll
              ? 'Paid from payroll on this record'
              : 'Salary advance disbursed')
        : null,
    'amount': amount,
    'suggested_amount': '48500.00',
    'amount_basis': 'PAYROLL_OUTSTANDING',
    'amount_basis_display': 'Outstanding net salary',
    'reason': 'Medical',
    'remarks': '',
    'salary_advance_id': advance?['id'],
    'salary_advance_status': advance?['status'],
    'payroll': payroll,
    'next_action': {'key': nextKey, 'label': nextLabel, 'hint': hint},
    'resolved_at': resolved ? '2026-10-16T11:00:00+06:00' : null,
    'can_edit': canChange,
    'can_delete': canChange,
    'created_at': '2026-10-14T10:00:00+06:00',
    'updated_at': '2026-10-14T10:00:00+06:00',
    'employee_details': {
      'employee_id': 'TCL10126',
      'employee_full_name': 'Syed Saurav Anwar Niloy',
      'company_name': 'Tanvir Constructions Limited',
      'designation': 'Junior Software Engineer',
      'department': 'Information and Technology (IT)',
    },
    'resolution': {
      'status': status,
      'route': route,
      'available_route': resolved || scenario == EmergencyScenario.blocked
          ? (scenario == EmergencyScenario.blocked ? 'PAYROLL' : null)
          : route,
      'next_action': {'key': nextKey, 'label': nextLabel, 'hint': hint},
      'blocked_reason': blockedReason,
      'payroll': payroll,
      'advance': advance,
      'pay_amount': scenario == EmergencyScenario.payable ? 20000.0 : null,
      'steps': steps,
      'headroom_evaluation': scenario == EmergencyScenario.needsAdvance
          ? headroomEvaluationJson()
          : null,
    },
    'payroll_payment': scenario == EmergencyScenario.resolvedPayroll
        ? {
            'id': 17,
            'amount': '20000.00',
            'payment_date': '2026-10-16',
            'payment_method': 'BANK',
            'status': 'POSTED',
            'is_final': false,
            'payroll_run_id': 312,
            'payroll_run_name': 'HO November 2026',
          }
        : null,
    'events': [
      if (resolved)
        {
          'id': 2,
          'event': 'RESOLVED',
          'event_display': 'Resolved',
          'message': 'Resolved — paid from payroll on this record.',
          'actor': 'Tanvir Ahmed',
          'actor_id': 'TCL10001',
          'payload': <String, dynamic>{},
          'created_at': '2026-10-16T11:00:00+06:00',
        },
      {
        'id': 1,
        'event': 'CREATED',
        'event_display': 'Recorded',
        'message': 'Recorded 20,000.00 for November 2026.',
        'actor': 'Tanvir Ahmed',
        'actor_id': 'TCL10001',
        'payload': <String, dynamic>{},
        'created_at': '2026-10-14T10:00:00+06:00',
      },
    ],
    'route_started_at': advance != null ? '2026-10-15T08:00:00+06:00' : null,
    'created_by_info': _actor,
    'updated_by_info': _actor,
    'resolved_by_info': resolved ? _actor : <String, dynamic>{},
    'route_started_by_info': advance != null ? _actor : <String, dynamic>{},
  };
}

/// The same request as a `fetch-all/` row: the list serializer's fields only,
/// and its `payroll` is `{run_id, run_name, status, is_paid}` (from the query's
/// annotations) rather than the detail's fuller snapshot.
Map<String, dynamic> emergencyListRowJson({
  int id = 8,
  EmergencyScenario scenario = EmergencyScenario.payable,
  String amount = '20000.00',
}) {
  final detail = emergencyRecordJson(
    id: id,
    scenario: scenario,
    amount: amount,
  );
  final payroll = detail['payroll'] as Map<String, dynamic>;
  final nextAction = detail['next_action'] as Map<String, dynamic>;
  const detailOnly = {
    'employee_details',
    'resolution',
    'payroll_payment',
    'events',
    'route_started_at',
    'created_by_info',
    'updated_by_info',
    'resolved_by_info',
    'route_started_by_info',
  };
  return {
    for (final entry in detail.entries)
      if (!detailOnly.contains(entry.key)) entry.key: entry.value,
    'payroll': {
      'run_id': 312,
      'run_name': 'HO November 2026',
      'status': payroll['status'],
      'is_paid': payroll['is_paid'],
    },
    'next_action': {'key': nextAction['key'], 'label': nextAction['label']},
  };
}

/// One record of a `bulk-resolution/` answer.
Map<String, dynamic> emergencyBulkRecordJson({
  int id = 8,
  EmergencyScenario scenario = EmergencyScenario.payable,
  String amount = '20000.00',
  String employeeId = 'TCL10126',
  String name = 'Syed Saurav Anwar Niloy',
  int runId = 312,
  bool overCapAcknowledged = false,
}) {
  final resolution =
      emergencyRecordJson(
            id: id,
            scenario: scenario,
            amount: amount,
          )['resolution']
          as Map<String, dynamic>;
  return {
    'id': id,
    'employee_id': employeeId,
    'employee_name': name,
    'pay_period_name': 'November 2026',
    'location_name': 'Head Office',
    'amount': amount,
    'over_cap_acknowledged': overCapAcknowledged,
    'resolution': {
      ...resolution,
      'payroll': {
        ...resolution['payroll'] as Map<String, dynamic>,
        'run': {'id': runId, 'run_name': 'HO November 2026'},
      },
    },
  };
}

/// A `creation-state/` response.
Map<String, dynamic> creationStateJson({
  String? route = 'PAYROLL',
  double? suggested = 48500,
  double? max = 48500,
  String? blockedReason,
  int? existingRecordId,
  List<String> warnings = const [],
  List<Map<String, dynamic>> projectionWarnings = const [],
}) {
  final payroll = route == 'PAYROLL'
      ? _payroll()
      : _payroll(status: 'CALCULATED', statusDisplay: 'Calculated');
  return {
    'pay_period': {
      'id': 26,
      'period_name': 'November 2026',
      'start_date': '2026-11-01',
      'end_date': '2026-11-30',
      'status': 'OPEN',
    },
    'payroll': payroll,
    'route': blockedReason != null ? null : route,
    'suggested_amount': blockedReason != null ? null : suggested,
    'max_amount': blockedReason != null ? null : max,
    'amount_basis': blockedReason != null
        ? null
        : (route == 'PAYROLL' ? 'PAYROLL_OUTSTANDING' : 'ADVANCE_HEADROOM'),
    'headroom_evaluation': route == 'ADVANCE' && blockedReason == null
        ? headroomEvaluationJson(warnings: projectionWarnings)
        : null,
    'warnings': warnings,
    'blocked_reason': blockedReason,
    'existing_record_id': existingRecordId,
  };
}

const emergencyEmployee = EmergencyAdvanceEmployeeOption(
  employeeId: 'TCL10126',
  firstName: 'Syed',
  lastName: 'Niloy',
);

const emergencyPayPeriod = EmergencyAdvancePayPeriodOption(
  id: 26,
  periodName: 'November 2026',
);

/// Records every call and serves canned responses; swap the closures to change
/// what comes back (or to delay / fail a response).
class FakeEmergencyAdvanceRepository
    implements EmergencyAdvancePayoutRepository {
  /// The pay window's payload of each payroll payment.
  final List<Map<String, dynamic>?> payrollPayments = [];

  final List<Map<String, dynamic>> listCalls = [];

  /// How many pages of [rows] the server says it has.
  int totalPages = 1;
  final List<Map<String, dynamic>> summaryCalls = [];
  final List<Map<String, dynamic>> scopedCalls = [];
  final List<Map<String, dynamic>> employeeCalls = [];
  final List<Map<String, dynamic>> periodCalls = [];
  final List<Map<String, dynamic>> contextCalls = [];
  final List<Map<String, dynamic>> stateCalls = [];
  final List<Map<String, dynamic>> createCalls = [];
  final List<Map<String, dynamic>> updateCalls = [];
  final List<int> payrollCalls = [];
  final List<Map<String, dynamic>> advanceCalls = [];
  final List<int> deleteCalls = [];

  /// The rows `fetch-all/` serves and the body `{id}/fetch/` serves.
  List<Map<String, dynamic>> rows = [emergencyListRowJson()];
  Map<String, dynamic> Function(int id) detailJson = (id) =>
      emergencyRecordJson(id: id);

  /// What `summary/` serves.
  Map<String, dynamic> summaryJson = {
    'total': 12,
    'unresolved': 5,
    'in_progress': 2,
    'resolved': 5,
    'payable_now': 3,
    'needs_advance': 2,
    'awaiting_approval': 1,
    'to_disburse': 1,
  };

  Future<EmergencyAdvanceCreationState> Function(int periodId)? stateResponder;
  Future<EmergencyAdvancePayoutDetail> Function()? createResponder;

  /// Bulk create: the calls made, employees whose lines the preview blocks, and
  /// a refusal the next real save answers with (nothing saved).
  final List<Map<String, dynamic>> bulkPreviewCalls = [];
  final List<Map<String, dynamic>> bulkCreateCalls = [];
  Set<String> bulkBlockedEmployees = {};
  ApiException? bulkCreateError;
  double bulkCap = 48500;
  Future<EmergencyAdvancePayoutDetail> Function()? payrollResponder;
  Future<EmergencyAdvancePayoutDetail> Function()? advanceResponder;
  Object? summaryError;
  Object? deleteError;
  Object? updateError;

  /// What the create / edit form's pay period lookup answers.
  List<EmergencyAdvancePayPeriodOption> periodResults = const [
    emergencyPayPeriod,
  ];

  @override
  Future<EmergencyAdvanceStaticUtils> fetchStaticUtils() async {
    return const EmergencyAdvanceStaticUtils(
      companies: [
        MyEarlyPayoutCompanyModel(id: 1, name: 'Tanvir Constructions Limited'),
        MyEarlyPayoutCompanyModel(id: 2, name: 'Second Company'),
      ],
      statuses: {
        'UNRESOLVED': 'Unresolved',
        'IN_PROGRESS': 'In Progress',
        'RESOLVED': 'Resolved',
      },
      routes: {'PAYROLL': 'Payroll Disbursement', 'ADVANCE': 'Salary Advance'},
      nextActions: {
        'PAY_FROM_PAYROLL': 'Pay from payroll',
        'START_ADVANCE': 'Raise salary advance',
        'SUBMIT_ADVANCE': 'Submit advance',
        'AWAIT_APPROVAL': 'Awaiting approval',
        'DISBURSE_ADVANCE': 'Disburse advance',
        'BLOCKED': 'Blocked',
        'NONE': 'Resolved',
      },
    );
  }

  @override
  Future<EmergencyAdvanceScopedOptions> fetchScopedOptions({
    required int companyId,
  }) async {
    scopedCalls.add({'companyId': companyId});
    return const EmergencyAdvanceScopedOptions(
      employees: UtilsPaginatedList(
        count: 2,
        next:
            'http://x/utils/?company_id=1&employee=true&pay_period=true&employees_page=2',
        results: [emergencyEmployee],
      ),
      payPeriods: UtilsPaginatedList(
        count: 1,
        next: null,
        results: [emergencyPayPeriod],
      ),
    );
  }

  @override
  Future<UtilsPaginatedList<EmergencyAdvanceEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    employeeCalls.add({
      'companyId': companyId,
      'search': search,
      'pageParams': pageParams,
    });
    return UtilsPaginatedList(
      count: 2,
      next: pageParams == null
          ? 'http://x/utils/?company_id=$companyId&employee=true&employees_page=2'
          : null,
      results: const [emergencyEmployee],
    );
  }

  @override
  Future<UtilsPaginatedList<EmergencyAdvancePayPeriodOption>> fetchPayPeriods({
    required int companyId,
    String? employeeId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    periodCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'search': search,
    });
    return UtilsPaginatedList(
      count: periodResults.length,
      next: null,
      results: periodResults,
    );
  }

  @override
  Future<EmergencyAdvanceEmployeeContext> fetchEmployeeContext({
    required int companyId,
    required String employeeId,
  }) async {
    contextCalls.add({'companyId': companyId, 'employeeId': employeeId});
    return const EmergencyAdvanceEmployeeContext();
  }

  @override
  Future<EmergencyAdvanceCreationState> fetchCreationState({
    required int companyId,
    required String employeeId,
    required int payPeriodId,
    int? recordId,
  }) {
    stateCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'payPeriodId': payPeriodId,
      'recordId': ?recordId,
    });
    final responder = stateResponder;
    if (responder != null) return responder(payPeriodId);
    return Future.value(
      EmergencyAdvanceCreationState.fromJson(creationStateJson()),
    );
  }

  @override
  Future<EmergencyAdvancePayoutListResponse> fetchRecords({
    required int companyId,
    String? employeeId,
    int? payPeriodId,
    String? status,
    String? route,
    String? nextAction,
    String? search,
    int? page,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async {
    listCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'payPeriodId': payPeriodId,
      'status': status,
      'route': route,
      'nextAction': nextAction,
      'search': search,
      'page': page,
      'pageSize': pageSize,
    });
    return EmergencyAdvancePayoutListResponse.fromJson({
      'count': 1,
      'total_pages': totalPages,
      'current_page': page ?? 1,
      'page_size': pageSize,
      'results': rows,
    });
  }

  @override
  Future<EmergencyAdvanceSummary> fetchSummary({
    required int companyId,
    String? employeeId,
    int? payPeriodId,
    String? route,
    String? search,
  }) async {
    summaryCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'payPeriodId': payPeriodId,
      'route': route,
      'search': search,
    });
    final error = summaryError;
    if (error != null) throw error;
    return EmergencyAdvanceSummary.fromJson(summaryJson);
  }

  @override
  Future<EmergencyAdvancePayoutDetail> create({
    required int companyId,
    required String employeeId,
    required int payPeriodId,
    required double amount,
    required String reason,
    String remarks = '',
    bool acknowledgeOverCap = false,
  }) {
    createCalls.add({
      'companyId': companyId,
      'employeeId': employeeId,
      'payPeriodId': payPeriodId,
      'amount': amount,
      'reason': reason,
      'remarks': remarks,
      'acknowledgeOverCap': acknowledgeOverCap,
    });
    return createResponder?.call() ??
        Future.value(
          EmergencyAdvancePayoutDetail.fromJson(emergencyRecordJson(id: 42)),
        );
  }

  Map<String, dynamic> _bulkCall(
    int companyId,
    String reason,
    List<EmergencyAdvanceBulkRow> rows,
  ) => {
    'companyId': companyId,
    'reason': reason,
    'rows': [for (final r in rows) r.toJson()],
  };

  @override
  Future<EmergencyAdvanceBulkPreview> previewBulkCreate({
    required int companyId,
    required String reason,
    required List<EmergencyAdvanceBulkRow> rows,
  }) async {
    bulkPreviewCalls.add(_bulkCall(companyId, reason, rows));
    return EmergencyAdvanceBulkPreview.fromJson({
      'preview': true,
      'ok': !rows.any((r) => bulkBlockedEmployees.contains(r.employeeId)),
      'rows': [
        for (var i = 0; i < rows.length; i++)
          if (bulkBlockedEmployees.contains(rows[i].employeeId))
            {
              'index': i,
              'employee_name': 'Syed Niloy',
              'pay_period_name': 'November 2026',
              'blocked_reason': 'Nothing is left to pay on this salary.',
            }
          else
            {
              'index': i,
              'employee_name': 'Syed Niloy',
              'pay_period_name': 'November 2026',
              'route': 'PAYROLL',
              'suggested_amount': bulkCap,
              'cap': bulkCap,
              'amount': double.tryParse(rows[i].amount.trim()) ?? bulkCap,
              'over_cap': (() {
                final typed = double.tryParse(rows[i].amount.trim());
                return typed == null || typed <= bulkCap ? 0 : typed - bulkCap;
              })(),
              'warnings': <String>[],
              'blocked_reason': null,
            },
      ],
    });
  }

  @override
  Future<EmergencyAdvanceBulkResult> bulkCreate({
    required int companyId,
    required String reason,
    required List<EmergencyAdvanceBulkRow> rows,
  }) async {
    bulkCreateCalls.add(_bulkCall(companyId, reason, rows));
    final error = bulkCreateError;
    if (error != null) throw error;
    return EmergencyAdvanceBulkResult(
      createdIds: [for (var i = 0; i < rows.length; i++) 200 + i],
      count: rows.length,
      total: rows.fold<double>(
        0,
        (sum, r) => sum + (double.tryParse(r.amount.trim()) ?? bulkCap),
      ),
    );
  }

  @override
  Future<EmergencyAdvancePayoutDetail> resolveViaPayroll(
    int id, {
    Map<String, dynamic>? payment,
  }) {
    payrollCalls.add(id);
    payrollPayments.add(payment);
    return payrollResponder?.call() ??
        Future.value(
          EmergencyAdvancePayoutDetail.fromJson(
            emergencyRecordJson(
              id: id,
              scenario: EmergencyScenario.resolvedPayroll,
            ),
          ),
        );
  }

  /// The live records `bulk-resolution/` answers from; an id asked about that
  /// is not among them comes back as missing.
  List<Map<String, dynamic>> bulkRecords = [];
  final List<List<int>> bulkResolutionCalls = [];
  final List<({List<int> ids, Map<String, dynamic> payment})> bulkPayments = [];
  ApiException? bulkPayError;
  final List<({List<({int id, double amount})> items, String remarks})>
  bulkRaises = [];

  /// Records the bulk raise refuses, with why.
  Map<int, String> bulkRaiseRefusals = {};
  ApiException? bulkRaiseError;

  @override
  Future<EmergencyAdvanceBulkResolution> fetchBulkResolution({
    required int companyId,
    required List<int> ids,
  }) async {
    bulkResolutionCalls.add(ids);
    return EmergencyAdvanceBulkResolution.fromJson({
      'results': [
        for (final record in bulkRecords)
          if (ids.contains(record['id'])) record,
      ],
      'missing': [
        for (final id in ids)
          if (!bulkRecords.any((record) => record['id'] == id)) id,
      ],
    });
  }

  @override
  Future<EmergencyAdvanceBulkPayment> bulkResolveViaPayroll({
    required List<int> ids,
    required Map<String, dynamic> payment,
  }) async {
    bulkPayments.add((ids: ids, payment: payment));
    final error = bulkPayError;
    if (error != null) throw error;
    return EmergencyAdvanceBulkPayment.fromJson({
      'count': ids.length,
      'total': '40000.00',
      'payroll_run': 'HO November 2026',
    });
  }

  @override
  Future<EmergencyAdvanceBulkRaiseResult> bulkStartAdvance({
    required List<({int id, double amount})> items,
    String remarks = '',
  }) async {
    bulkRaises.add((items: items, remarks: remarks));
    final error = bulkRaiseError;
    if (error != null) throw error;
    return EmergencyAdvanceBulkRaiseResult.fromJson({
      'results': [
        for (final item in items)
          if (bulkRaiseRefusals[item.id] case final why?)
            {'id': item.id, 'ok': false, 'error': why}
          else
            {'id': item.id, 'ok': true, 'advance_id': 100 + item.id},
      ],
    });
  }

  @override
  Future<EmergencyAdvancePayoutDetail> startAdvance(
    int id, {
    required double amount,
    String remarks = '',
    bool submitNow = true,
  }) {
    advanceCalls.add({
      'id': id,
      'amount': amount,
      'remarks': remarks,
      'submitNow': submitNow,
    });
    return advanceResponder?.call() ??
        Future.value(
          EmergencyAdvancePayoutDetail.fromJson(
            emergencyRecordJson(
              id: id,
              // An emergency advance is approved as it is raised.
              scenario: EmergencyScenario.advanceApproved,
            ),
          ),
        );
  }

  @override
  Future<EmergencyAdvancePayoutDetail> update(
    int id, {
    int? payPeriodId,
    double? amount,
    String? reason,
    String? remarks,
    bool acknowledgeOverCap = false,
  }) async {
    updateCalls.add({
      'id': id,
      'payPeriodId': ?payPeriodId,
      'amount': amount,
      'reason': reason,
      'remarks': remarks,
      'acknowledgeOverCap': acknowledgeOverCap,
    });
    final error = updateError;
    if (error != null) throw error;
    return EmergencyAdvancePayoutDetail.fromJson({
      ...detailJson(id),
      if (amount != null) 'amount': amount.toStringAsFixed(2),
      'reason': ?reason,
      'remarks': ?remarks,
    });
  }

  @override
  Future<void> delete(int id) async {
    deleteCalls.add(id);
    final error = deleteError;
    if (error != null) throw error;
  }

  @override
  Future<EmergencyAdvancePayoutDetail> fetchDetail(int id) async {
    return EmergencyAdvancePayoutDetail.fromJson(detailJson(id));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The two Salary Advance Management calls the details page makes on a linked
/// advance.
class FakeAdvanceActionsRepository
    implements SalaryAdvanceManagementRepository {
  final List<int> submitCalls = [];
  final List<({int id, Map<String, dynamic> payload})> disburseCalls = [];
  Object? submitError;
  Object? disburseError;

  /// Runs when the advance is submitted / disbursed, so a test can make the
  /// record the details page re-reads reflect the new state.
  void Function()? onSubmitted;
  void Function()? onDisbursed;

  @override
  Future<SalaryAdvanceDetailModel> submitSalaryAdvance(int id) async {
    submitCalls.add(id);
    final error = submitError;
    if (error != null) throw error;
    onSubmitted?.call();
    return SalaryAdvanceDetailModel.fromJson({
      'id': id,
      'employee': 'TCL10126',
      'advance_amount': '20000.00',
      'status': 'PENDING',
    });
  }

  /// The payload of each batch disbursement.
  final List<Map<String, dynamic>> batches = [];

  @override
  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    batches.add(data);
    final error = disburseError;
    if (error != null) throw error;
    onDisbursed?.call();
    return SalaryAdvanceDisburseBatchResult.fromJson({
      'message': 'Disbursed in one voucher',
      'count': (data['items'] as List).length,
    });
  }

  @override
  Future<SalaryAdvanceDisburseResult> disburseSalaryAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    disburseCalls.add((id: id, payload: data));
    final error = disburseError;
    if (error != null) throw error;
    onDisbursed?.call();
    return const SalaryAdvanceDisburseResult(
      message: 'ok',
      disbursementId: 1,
      disbursedAmount: '20000.00',
      voucherNo: 'JV-1',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ApiException refusal(String message) =>
    ApiException(statusCode: 400, message: message);
