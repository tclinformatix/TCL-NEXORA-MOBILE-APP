import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/payroll/bank_advice_models.dart'
    show BankAdviceActionResult;
import 'package:nexora/models/payroll/payroll_cost_center_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/models/payroll/payroll_run_records_models.dart';
import 'package:nexora/models/payroll/payroll_run_simulation_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/payrollRepositories/bank_advice_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_cost_center_repository.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_run_repository.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

import 'bank_advice_fixtures.dart' show adviceJson;

ApiException runApiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const payrollRunCompanies = [
  PayrollDisbursementCompany(id: 7, name: 'Tanvir Constructions'),
  PayrollDisbursementCompany(id: 8, name: 'Tanvir Textiles'),
];

const payrollRunLocations = [
  PayrollDisbursementLocation(id: 1, name: 'Head Office'),
  PayrollDisbursementLocation(id: 2, name: 'Plant 2'),
];

final payrollRunPayPeriods = [
  PayrollDisbursementPayPeriod(
    id: 31,
    periodName: 'January 2026',
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 1, 31),
  ),
  PayrollDisbursementPayPeriod(
    id: 32,
    periodName: 'February 2026',
    startDate: DateTime(2026, 2, 1),
    endDate: DateTime(2026, 2, 28),
  ),
];

/// One run, in the shape `fetch/` sends it.
Map<String, dynamic> payrollRunListJson({
  required int id,
  String name = 'Regular Payroll',
  String period = 'January 2026',
  String status = 'DRAFT',
  String net = '0.00',
  int employees = 0,
  bool canDelete = true,
  Map<String, dynamic>? disbursement,
}) => {
  'id': id,
  'company_name': 'Tanvir Constructions',
  'location_names': 'Head Office, Plant 2',
  'location_count': 2,
  'pay_period_name': period,
  'run_name': name,
  'status': status,
  'status_display': PayrollRunStatus.labelOf(status),
  'total_employees': employees,
  'total_net_pay': net,
  'can_delete': canDelete,
  'created_at': '2026-02-01T09:00:00Z',
  'disbursement': disbursement,
};

List<PayrollRunListItem> defaultPayrollRuns() => [
  PayrollRunListItem.fromJson(
    payrollRunListJson(id: 3, name: 'March Draft', period: 'March 2026'),
  ),
  PayrollRunListItem.fromJson(
    payrollRunListJson(
      id: 2,
      name: 'February Payroll',
      period: 'February 2026',
      status: 'APPROVED',
      net: '900000.00',
      employees: 40,
      canDelete: false,
      disbursement: {
        'net_total': '900000.00',
        'paid_total': '450000.00',
        'held_amount': '0.00',
        'partial_count': 1,
        'held_count': 0,
      },
    ),
  ),
  PayrollRunListItem.fromJson(
    payrollRunListJson(
      id: 1,
      name: 'January Payroll',
      status: 'PAID',
      net: '880000.00',
      employees: 39,
      canDelete: false,
    ),
  ),
];

/// A run's `detail/` answer.
Map<String, dynamic> payrollRunDetailJson({
  int id = 5,
  String status = 'CALCULATED',
  String name = 'January Payroll',
  Map<String, dynamic> extra = const {},
}) {
  final draft = status == 'DRAFT';
  return {
    'id': id,
    'company': 7,
    'company_name': 'Tanvir Constructions',
    'pay_period': 31,
    'pay_period_name': 'January 2026',
    'run_name': name,
    'notes': 'Monthly payroll.',
    'status': status,
    'locations': [
      {'id': 1, 'name': 'Head Office', 'short_name': 'HO'},
      {'id': 2, 'name': 'Plant 2', 'short_name': 'P2'},
    ],
    'total_employees': 3,
    'total_gross_pay': draft ? '0.00' : '100000.00',
    'total_deductions': draft ? '0.00' : '20000.00',
    'total_net_pay': draft ? '0.00' : '80000.00',
    'include_overtime': true,
    'include_bonuses': true,
    'include_loans': true,
    'include_advances': false,
    'override_rebate_requirement': true,
    'skip_loan_for_employee': true,
    'apply_rebate_for_employees': [
      {'employee_id': 'EMP-001', 'name': 'Anika Rahman'},
    ],
    'skip_loan_for_employees': [
      {'employee_id': 'EMP-002', 'name': 'Babul Mia'},
    ],
    'can_edit': status == 'DRAFT' || status == 'CALCULATED',
    'can_delete': draft,
    'can_calculate': draft,
    'can_recalculate': status == 'CALCULATED',
    'can_finalize': status == 'CALCULATED',
    'can_mark_as_paid': status == 'APPROVED',
    'can_view_payroll_records': !draft,
    'created_at': '2026-02-01T09:00:00Z',
    'updated_at': '2026-02-02T09:00:00Z',
    'calculation_completed_at': draft ? null : '2026-02-02T08:00:00Z',
    'created_by_info': {
      'employee_id': 'EMP-900',
      'employee_full_name': 'Payroll Officer',
      'employee_designation': 'Officer',
      'employee_department': 'HR',
    },
    'total_paid': {
      'total_paid_count': 1,
      'total_paid_amount': '30000.00',
      'partially_paid_count': 0,
    },
    'total_unpaid': {
      'total_unpaid_count': 2,
      'total_unpaid_amount': '50000.00',
      'held_count': 0,
      'held_amount': '0.00',
    },
    'insights': draft
        ? null
        : {
            'by_location': [
              {
                'name': 'Head Office',
                'headcount': 2,
                'net': '60000.00',
                'paid': '30000.00',
              },
              {
                'name': 'Plant 2',
                'headcount': 1,
                'net': '20000.00',
                'paid': '0.00',
              },
            ],
            'salary_bands': [
              {'label': '< 15k', 'headcount': 0, 'net': '0.00'},
              {'label': '15k–30k', 'headcount': 3, 'net': '80000.00'},
            ],
          },
    'signatory_details': null,
    'signatory_history': null,
    ...extra,
  };
}

Map<String, dynamic> recoveryPreviewJson() => {
  'pay_period': {'id': 31, 'name': 'January 2026'},
  'employee_count': 3,
  'loans': [
    {
      'employee_id': 'EMP-001',
      'employee_name': 'Anika Rahman',
      'department': 'Accounts',
      'loan_id': 11,
      'loan_type': 'Car Loan',
      'installment': '5000.00',
      'arrears': '1000.00',
    },
    {
      'employee_id': 'EMP-002',
      'employee_name': 'Babul Mia',
      'department': 'Stores',
      'loan_id': 12,
      'loan_type': 'House Loan',
      'installment': '3000.00',
      'arrears': '0.00',
    },
  ],
  'advances': [
    {
      'employee_id': 'EMP-003',
      'employee_name': 'Chayan Das',
      'department': 'Stores',
      'advance_id': 21,
      'installment': '2000.00',
      'arrears': '500.00',
    },
  ],
  'excluded': [
    {
      'kind': 'loan',
      'record_id': 13,
      'employee_id': 'EMP-003',
      'employee_name': 'Chayan Das',
      'label': 'Car Loan',
      'amount': '4000.00',
      'reason': 'Approved but not disbursed yet',
    },
  ],
};

Map<String, dynamic> simulationRecordJson({
  String id = 'EMP-001',
  String name = 'Anika Rahman',
  String location = 'Head Office',
  String gross = '50000.00',
  String deductions = '8000.00',
  String net = '42000.00',
}) => {
  'employee_id_display': id,
  'employee_name': name,
  'employee_designation': 'Officer',
  'employee_department': 'Accounts',
  'employee_payroll_location': location,
  'base_salary': '30000.00',
  'gross_salary': gross,
  'total_deductions': deductions,
  'net_salary': net,
  'allowances': {'House Rent': '15000.00', 'Medical': '5000.00'},
  'overtime': <String, dynamic>{},
  'bonuses': <String, dynamic>{},
  'attendance_deductions': {'Late Deduction': '500.00', 'Absent Deduction': 0},
  'tax_deductions': {'Income Tax': '2500.00'},
  'loan_deductions': {'Car Loan': '5000.00'},
  'advance_deductions': <String, dynamic>{},
  'regular_deductions': <String, dynamic>{},
  'outstanding_deductions': {'Paid Outstanding Car Loan': '200.00'},
  'outstanding_deductions_for_current_month': {'Outstanding PF': '300.00'},
  'arrears_owed_at_period_start': {'Outstanding Car Loan': '1000.00'},
  'deduction_order': {
    'loan_deductions': ['Car Loan'],
    'tax_deductions': ['Income Tax'],
  },
  'total_working_days': 26,
  'days_present': 25,
  'line_items': [
    {
      'line_item_type': 'ALLOWANCE',
      'description': 'House Rent',
      'amount': '15000.00',
      'formula': 'basic * 0.5',
    },
    {
      'line_item_type': 'LOAN',
      'description': 'Car Loan installment',
      'amount': '5000.00',
    },
  ],
  'outstanding_items': <dynamic>[],
};

Map<String, dynamic> simulationResultJson({
  int? id,
  String name = '',
  bool totalsChanged = false,
}) => {
  'id': ?id,
  'name': name,
  'notes': '',
  'pay_period': {'id': 31, 'name': 'January 2026'},
  'locations': [
    {'id': 1, 'name': 'Head Office'},
  ],
  'summary': {
    'total_employees': 2,
    'total_gross_pay': '90000.00',
    'total_deductions': '12000.00',
    'total_net_pay': '78000.00',
  },
  'errors': ['EMP-009 has no salary structure'],
  'warnings': <dynamic>[],
  'records': [
    simulationRecordJson(),
    simulationRecordJson(
      id: 'EMP-002',
      name: 'Babul Mia',
      location: 'Plant 2',
      gross: '40000.00',
      deductions: '4000.00',
      net: '36000.00',
    ),
  ],
  'totals_changed': totalsChanged,
};

PayrollRunCandidate candidate(
  String id,
  String name, {
  String location = 'Head Office',
  String reason = '',
}) => PayrollRunCandidate(
  employeeId: id,
  fullName: name,
  designation: 'Officer',
  department: 'Accounts',
  location: location,
  excludedReason: reason,
);

/// Records what the screens ask for and serves canned data. A method set to
/// fail throws [failure].
/// One row of the record sheet, as `payroll-records/fetch-all/` sends it.
Map<String, dynamic> sheetRecordJson({
  int id = 11,
  String employeeId = 'EMP-001',
  String name = 'Anika Rahman',
  String location = 'Head Office',
  bool paid = false,
  String basis = 'FULL',
}) => {
  'id': id,
  'employee': 100 + id,
  'employee_id_display': employeeId,
  'employee_name': name,
  'employee_designation': 'Officer',
  'employee_department': 'Accounts',
  'employee_payroll_location': location,
  'employee_payroll_location_id': location == 'Head Office' ? 1 : 2,
  'employee_location_short': location == 'Head Office' ? 'HO' : 'P2',
  'employee_working_location': location,
  'employee_joining_date': '2020-01-15',
  'salary_basis': basis,
  'base_salary': '30000.00',
  'total_allowances': '20000.00',
  'gross_salary': '50000.00',
  'total_income': '49500.00',
  'total': '2500.00',
  'total_deductions': '8000.00',
  'net_salary': '42000.00',
  'total_days_in_the_month': 30,
  'total_working_days': 26,
  'days_present': 24,
  'days_absent': 1,
  'days_late': 1,
  'days_half_day': 0,
  'days_on_leave': 0,
  'days_unrecorded': 0,
  'weekly_holidays': 4,
  'special_holidays': 0,
  'unpaid_days': 0,
  'overtime_hours': 0,
  'allowances': {'House Rent': '15000.00', 'Medical': '5000.00'},
  'overtime': <String, dynamic>{},
  'bonuses': <String, dynamic>{},
  'attendance_deductions': {'Late Deduction': '500.00', 'Absent Deduction': 0},
  'unpaid_attendance': <String, dynamic>{},
  'tax_deductions': {'Monthly Tax': '2500.00'},
  'loan_deductions': {'Car Loan': '5000.00'},
  'advance_deductions': <String, dynamic>{},
  'regular_deductions': <String, dynamic>{},
  'outstanding_deductions': <String, dynamic>{},
  'outstanding_deductions_for_current_month': <String, dynamic>{},
  'arrears_owed_at_period_start': <String, dynamic>{},
  'remaining_amount_after_company_tax_policy': <String, dynamic>{},
  'carried_by_family': <String, dynamic>{},
  'leave': <String, dynamic>{},
  'deduction_order': {
    'loan_deductions': ['Car Loan'],
    'tax_deductions': ['Monthly Tax'],
  },
  'remarks': '',
  'is_paid': paid,
  'amount_paid': paid ? '42000.00' : '0.00',
  'line_items': [
    {
      'line_item_type': 'ALLOWANCE',
      'description': 'House Rent',
      'amount': '15000.00',
    },
  ],
  'outstanding_items': <dynamic>[],
};

/// `run-summary/`: two locations, one table.
Map<String, dynamic> payrollRunSummaryJson() => {
  'title': 'Summary of Salary',
  'subtitle': 'HO, P2 for January - 2026',
  'company_name': 'Tanvir Constructions',
  'columns': [
    {'key': 'Head Office', 'header': 'HO'},
    {'key': 'Plant 2', 'header': 'P2'},
  ],
  'tables': [
    {
      'title': 'Particulars',
      'rows': [
        {
          'label': 'Month',
          'is_text': true,
          'text': "Jan'26",
          'is_total': false,
        },
        {
          'label': 'Gross Salary',
          'is_total': false,
          'values': {'Head Office': '50000.50', 'Plant 2': '2.50'},
          'total': '50003.00',
        },
        {
          'label': 'Net Payable',
          'is_total': true,
          'values': {'Head Office': '42000', 'Plant 2': '0'},
          'total': '42000',
        },
      ],
    },
  ],
};

class FakePayrollRunRepository extends Fake implements PayrollRunRepository {
  List<PayrollRunListItem> runs;
  Map<String, dynamic> detailJson;
  ApiException? failure;
  final Set<String> failing = {};

  FakePayrollRunRepository({
    List<PayrollRunListItem>? runs,
    Map<String, dynamic>? detailJson,
  }) : runs = runs ?? defaultPayrollRuns(),
       detailJson = detailJson ?? payrollRunDetailJson();

  final List<String> calls = [];
  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> summaryQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<Map<String, dynamic>> updated = [];
  final List<int> deleted = [];
  final List<Map<String, dynamic>> calculated = [];
  final List<Map<String, dynamic>> simulated = [];
  final List<Map<String, dynamic>> savedSimulations = [];
  final List<List<int>> excludedLocationQueries = [];
  final List<String> exportUrls = [];

  List<PayrollRunCandidate> eligible = [
    candidate('EMP-001', 'Anika Rahman'),
    candidate('EMP-002', 'Babul Mia', location: 'Plant 2'),
  ];
  List<PayrollRunCandidate> excluded = [
    candidate('EMP-003', 'Chayan Das', reason: 'No salary structure'),
  ];
  PayrollRunCalculationResult calculationResult =
      const PayrollRunCalculationResult(message: 'ok');
  PayrollRunVouchers vouchers = const PayrollRunVouchers();
  List<PayrollBankAdvice> advices = const [];
  PayrollRunCoverage coverage = const PayrollRunCoverage();
  PayrollCalculationSkips skips = const PayrollCalculationSkips();
  PayrollSyncIssues syncIssues = const PayrollSyncIssues();
  PayrollEmergencyRecords emergency = const PayrollEmergencyRecords();
  PayrollErpReadiness readiness = const PayrollErpReadiness();
  List<PayrollSimulationRow> simulations = const [];
  bool saveChangesTotals = false;

  void _guard(String name) {
    calls.add(name);
    if (failing.contains(name)) {
      throw failure ?? runApiError('$name failed');
    }
  }

  @override
  Future<PayrollRunUtils> fetchUtils() async {
    _guard('fetchUtils');
    return const PayrollRunUtils(
      companies: payrollRunCompanies,
      statuses: PayrollRunStatusOption.defaults,
    );
  }

  @override
  Future<PayrollRunScopedUtils> fetchScopedUtils({
    required int companyId,
    bool location = false,
    bool payPeriod = false,
    bool payrollRun = false,
    String? locationSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    _guard('fetchScopedUtils');
    return PayrollRunScopedUtils(
      locations: location
          ? UtilsPaginatedList(
              count: payrollRunLocations.length,
              next: null,
              results: payrollRunLocations,
            )
          : null,
      payPeriods: payPeriod
          ? UtilsPaginatedList(
              count: payrollRunPayPeriods.length,
              next: null,
              results: payrollRunPayPeriods,
            )
          : null,
      runs: payrollRun
          ? const UtilsPaginatedList(
              count: 2,
              next: null,
              results: [
                PayrollRunOption(
                  id: 5,
                  runName: 'January Payroll',
                  payPeriodName: 'January 2026',
                ),
                PayrollRunOption(
                  id: 4,
                  runName: 'December Payroll',
                  payPeriodName: 'December 2025',
                ),
              ],
            )
          : null,
    );
  }

  @override
  Future<PayrollRunListResponse> fetchRuns({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? status,
    String? startDate,
    String? endDate,
    String? search,
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    _guard('fetchRuns');
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'pay_period_id': payPeriodId,
      'status': status,
      'start_date': startDate,
      'end_date': endDate,
      'search': search,
      'page': page,
    });
    final term = (search ?? '').toLowerCase();
    final rows = [
      for (final r in runs)
        if ((status == null || r.status == status) &&
            (term.isEmpty || r.runName.toLowerCase().contains(term)))
          r,
    ];
    return PayrollRunListResponse(
      runs: rows,
      page: PayrollPageInfo(count: rows.length, pageSize: pageSize),
    );
  }

  @override
  Future<PayrollRunStatusSummary> fetchStatusSummary({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
    String? search,
  }) async {
    _guard('fetchStatusSummary');
    summaryQueries.add({'company_id': companyId, 'pay_period_id': payPeriodId});
    final statuses = <String, PayrollRunStageTotal>{};
    double total = 0;
    for (final r in runs) {
      final current = statuses[r.status] ?? const PayrollRunStageTotal();
      statuses[r.status] = PayrollRunStageTotal(
        count: current.count + 1,
        net: current.net + r.totalNetPay,
      );
      total += r.totalNetPay;
    }
    return PayrollRunStatusSummary(
      statuses: statuses,
      totalCount: runs.length,
      totalNet: total,
    );
  }

  @override
  Future<PayrollRunDetail> fetchDetails(int pk) async {
    _guard('fetchDetails');
    return PayrollRunDetail.fromJson(detailJson);
  }

  @override
  Future<int?> createRun(Map<String, dynamic> data) async {
    _guard('createRun');
    created.add(data);
    return 99;
  }

  @override
  Future<void> updateRun(int pk, Map<String, dynamic> data) async {
    _guard('updateRun');
    updated.add(data);
    detailJson = {...detailJson, ...data};
  }

  @override
  Future<void> deleteRun(int pk) async {
    _guard('deleteRun');
    deleted.add(pk);
    runs = [
      for (final r in runs)
        if (r.id != pk) r,
    ];
  }

  @override
  Future<AuditHistoryByIdResponse<PayrollRunHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    _guard('fetchHistoryById');
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'PayrollRun',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: PayrollRunHistoryByIdData.fromJson,
    );
  }

  @override
  Future<List<PayrollRunCandidate>> verify({
    required int companyId,
    required int payPeriodId,
    required List<int> locationIds,
  }) async {
    _guard('verify');
    return eligible;
  }

  @override
  Future<PayrollRunExcludedPage> fetchExcluded({
    required int companyId,
    required int payPeriodId,
    required List<int> locationIds,
    int page = 1,
    String? search,
    CancelToken? cancelToken,
  }) async {
    _guard('fetchExcluded');
    excludedLocationQueries.add(locationIds);
    return PayrollRunExcludedPage(employees: excluded, count: excluded.length);
  }

  @override
  Future<PayrollRecoveryPreview> fetchRecoveryPreview(int pk) async {
    _guard('fetchRecoveryPreview');
    return PayrollRecoveryPreview.fromJson(recoveryPreviewJson());
  }

  @override
  Future<List<PayrollRunRosterEmployee>> fetchRosterEmployees(int pk) async {
    _guard('fetchRosterEmployees');
    return const [
      PayrollRunRosterEmployee(
        employeeId: 'EMP-001',
        fullName: 'Anika Rahman',
        designation: 'Officer',
        locationId: 1,
        locationName: 'Head Office',
        isPaid: true,
      ),
      PayrollRunRosterEmployee(
        employeeId: 'EMP-002',
        fullName: 'Babul Mia',
        designation: 'Storekeeper',
        locationId: 2,
        locationName: 'Plant 2',
      ),
    ];
  }

  @override
  Future<PayrollRunCalculationResult> calculate(
    int pk,
    Map<String, dynamic> data,
  ) async {
    _guard('calculate');
    calculated.add(data);
    return calculationResult;
  }

  @override
  Future<void> finalize(int pk) async {
    _guard('finalize');
    detailJson = payrollRunDetailJson(status: 'FINALIZED');
  }

  @override
  Future<PayrollRunVouchers> fetchVouchers(int pk) async {
    _guard('fetchVouchers');
    return vouchers;
  }

  @override
  Future<PayrollRetryVouchersResult> retryVouchers(int pk) async {
    _guard('retryVouchers');
    return const PayrollRetryVouchersResult(message: 'queued', queuedCount: 1);
  }

  @override
  Future<PayrollRunCoverage> fetchCoverage(int pk) async {
    _guard('fetchCoverage');
    return coverage;
  }

  @override
  Future<PayrollErpReadiness> fetchErpReadiness(int companyId) async {
    _guard('fetchErpReadiness');
    return readiness;
  }

  /// The company's active payroll groups (the records sheet's group filter);
  /// none by default, which hides the filter.
  List<PayrollGroupOption> payrollGroups = const [];
  final List<int> payrollGroupRequests = [];

  @override
  Future<List<PayrollGroupOption>> fetchPayrollGroups(int companyId) async {
    payrollGroupRequests.add(companyId);
    return payrollGroups;
  }

  @override
  Future<List<PayrollBankAdvice>> fetchAdvices(int pk) async {
    _guard('fetchAdvices');
    return advices;
  }

  @override
  Future<PayrollCalculationSkips> fetchSkips(int runId) async {
    _guard('fetchSkips');
    return skips;
  }

  @override
  Future<void> dismissSkip(int skipId, String mode) async {
    _guard('dismissSkip:$mode');
    skips = const PayrollCalculationSkips();
  }

  @override
  Future<PayrollSyncIssues> fetchSyncIssues(int runId) async {
    _guard('fetchSyncIssues');
    return syncIssues;
  }

  @override
  Future<void> dismissSyncIssue(int issueId, String mode) async {
    _guard('dismissSyncIssue:$mode');
  }

  @override
  Future<void> recalculateRecords(List<int> recordIds) async {
    _guard('recalculateRecords:${recordIds.join(',')}');
    syncIssues = const PayrollSyncIssues();
  }

  @override
  Future<PayrollEmergencyRecords> fetchEmergencyRecords(int runId) async {
    _guard('fetchEmergencyRecords');
    return emergency;
  }

  // ── The run's records ──

  PayrollRunSummary summary = PayrollRunSummary.fromJson(
    payrollRunSummaryJson(),
  );
  List<Map<String, dynamic>> sheetRows = [
    sheetRecordJson(),
    sheetRecordJson(
      id: 12,
      employeeId: 'EMP-002',
      name: 'Babul Mia',
      location: 'Plant 2',
    ),
  ];
  final List<List<Map<String, dynamic>>> sheetSaves = [];
  final List<int> deletedRecords = [];
  final List<List<String>> addedEmployees = [];
  List<PayrollAddableEmployee> addable = const [
    PayrollAddableEmployee(
      employeeId: 'EMP-009',
      name: 'Dilruba Khan',
      designation: 'Clerk',
      department: 'Accounts',
      location: 'Head Office',
    ),
  ];

  @override
  Future<PayrollRunSummary> fetchRunSummary(int runId) async {
    _guard('fetchRunSummary');
    return summary;
  }

  @override
  Future<List<PayrollSheetRecord>> fetchSheetRecords(int runId) async {
    _guard('fetchSheetRecords');
    return [
      for (final r in sheetRows) PayrollSheetRecord({...r}),
    ];
  }

  /// Answers as the server does: the row, recalculated (here: net 1234).
  @override
  Future<List<PayrollSheetRecord>> updateSheetRecords(
    List<Map<String, dynamic>> rows,
  ) async {
    _guard('updateSheetRecords');
    sheetSaves.add(rows);
    final saved = <PayrollSheetRecord>[];
    for (final row in rows) {
      final index = sheetRows.indexWhere((r) => r['id'] == row['id']);
      final next = {
        ...sheetRows[index],
        for (final key in const [
          'base_salary',
          'days_present',
          'days_absent',
          'days_late',
          'days_half_day',
          'days_on_leave',
          'allowances',
          'loan_deductions',
          'advance_deductions',
          'remarks',
          'employee_payroll_location_id',
        ])
          if (row.containsKey(key)) key: row[key],
        'net_salary': '1234.00',
      };
      sheetRows[index] = next;
      saved.add(PayrollSheetRecord(next));
    }
    return saved;
  }

  @override
  Future<void> deleteRecord(int recordId) async {
    _guard('deleteRecord');
    deletedRecords.add(recordId);
    sheetRows.removeWhere((r) => r['id'] == recordId);
  }

  @override
  Future<List<PayrollAddableEmployee>> fetchAddableEmployees(
    int runId, {
    int? locationId,
    String? search,
  }) async {
    _guard('fetchAddableEmployees');
    return addable;
  }

  @override
  Future<PayrollAddEmployeesResult> addEmployees(
    int runId,
    List<String> employeeIds,
  ) async {
    _guard('addEmployees');
    addedEmployees.add(employeeIds);
    return const PayrollAddEmployeesResult(message: '1 employee(s) added.');
  }

  @override
  Future<PayrollSimulationResult> simulate(Map<String, dynamic> data) async {
    _guard('simulate');
    simulated.add(data);
    return PayrollSimulationResult.fromJson(simulationResultJson());
  }

  @override
  Future<PayrollSimulationResult> saveSimulation(
    Map<String, dynamic> data,
  ) async {
    _guard('saveSimulation');
    savedSimulations.add(data);
    return PayrollSimulationResult.fromJson(
      simulationResultJson(
        id: 70,
        name: data['name'] as String,
        totalsChanged: saveChangesTotals,
      ),
    );
  }

  @override
  Future<PayrollSimulationPage> fetchSimulations({
    required int companyId,
    int? payPeriodId,
    String? search,
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async {
    _guard('fetchSimulations');
    return PayrollSimulationPage(rows: simulations, count: simulations.length);
  }

  @override
  Future<PayrollSimulationResult> fetchSimulation(int id) async {
    _guard('fetchSimulation');
    return PayrollSimulationResult.fromJson(
      simulationResultJson(id: id, name: 'Saved one'),
    );
  }

  @override
  Future<void> deleteSimulation(int id) async {
    _guard('deleteSimulation');
    simulations = [
      for (final s in simulations)
        if (s.id != id) s,
    ];
  }

  @override
  String buildPayPeriodSummaryUrl({
    required int companyId,
    required int payPeriodId,
    required bool systemGenerated,
    required TaxExportFormat format,
  }) =>
      'summary?company=$companyId&pay_period=$payPeriodId'
      '&system_generated=$systemGenerated&type=${format.param}';

  @override
  String buildRunExportUrl({
    required PayrollRunExportType type,
    required TaxExportFormat format,
    required int companyId,
    required int runId,
    required bool systemGenerated,
    List<int> locationIds = const [],
    List<String> employeeIds = const [],
    List<String> excludeEmployeeIds = const [],
    bool includeZeroTax = false,
    List<int> compareRunIds = const [],
    bool singleTable = false,
  }) =>
      '${type.name}?run=$runId&locations=${locationIds.join(',')}'
      '&employee_ids=${employeeIds.join(',')}'
      '&exclude=${excludeEmployeeIds.join(',')}'
      '&compare=${compareRunIds.join(',')}&type=${format.param}'
      '${singleTable ? '&group_by=none' : ''}';

  @override
  Future<DownloadResult> download({
    required String url,
    required String name,
    required TaxExportFormat format,
  }) async {
    _guard('download');
    exportUrls.add(url);
    return DownloadResult(
      fileName: '$name.${format.extension}',
      savedPath: '/downloads/$name',
    );
  }
}

class FakePayrollCostCenterRepository extends Fake
    implements PayrollCostCenterRepository {
  List<PayrollCoverageEmployee> unassigned;
  List<PayrollCostCenterAssignment> assignments;
  ApiException? failure;

  FakePayrollCostCenterRepository({
    this.unassigned = const [],
    this.assignments = const [],
  });

  static const costCenters = [
    PayrollCostCenter(id: 'cc-1', name: 'Admin', locationName: 'Head Office'),
    PayrollCostCenter(id: 'cc-2', name: 'Production'),
  ];

  final List<List<Map<String, dynamic>>> assigned = [];
  final List<String> removed = [];
  final List<(String, String)> changed = [];

  @override
  Future<PayrollCostCenterUnassigned> fetchUnassigned(int companyId) async {
    if (failure != null) throw failure!;
    return PayrollCostCenterUnassigned(
      erpCompanyId: 'erp-company-7',
      count: unassigned.length,
      employees: unassigned,
      costCenters: costCenters,
    );
  }

  @override
  Future<List<PayrollCostCenterAssignment>> fetchAssignments(
    int companyId,
  ) async => assignments;

  @override
  Future<int> bulkAssign({
    required String erpCompanyId,
    required List<Map<String, dynamic>> assignments,
  }) async {
    if (failure != null) throw failure!;
    assigned.add(assignments);
    final ids = {for (final a in assignments) a['employee']};
    unassigned = [
      for (final e in unassigned)
        if (!ids.contains(e.employeeId)) e,
    ];
    return assignments.length;
  }

  @override
  Future<void> updateAssignment(String id, String costCenterId) async {
    changed.add((id, costCenterId));
  }

  @override
  Future<void> deactivateAssignment(String id) async {
    removed.add(id);
    assignments = [
      for (final a in assignments)
        if (a.id != id) a,
    ];
  }
}

Map<String, dynamic> adviceEligibilityJson({bool canGenerate = true}) => {
  'payroll_run': {
    'id': 5,
    'can_generate': canGenerate,
    'reason': canGenerate ? '' : 'Only an approved run can be advised.',
  },
  'totals': {'selectable_count': 2},
  'locations': [
    {'id': 1, 'selectable_total': '42000.00'},
    {'id': 2, 'selectable_total': '36000.00'},
  ],
  'employees': [
    {
      'employee_id': 'EMP-001',
      'name': 'Anika Rahman',
      'location_id': 1,
      'location_name': 'Head Office',
      'net_salary': '42000.00',
      'eligible': true,
      'selectable': true,
      'flags': <dynamic>[],
      'flag_labels': <dynamic>[],
    },
    {
      'employee_id': 'EMP-002',
      'name': 'Babul Mia',
      'location_id': 2,
      'location_name': 'Plant 2',
      'net_salary': '36000.00',
      'eligible': true,
      'selectable': true,
      'flags': <dynamic>[],
      'flag_labels': <dynamic>[],
    },
    {
      'employee_id': 'EMP-003',
      'name': 'Chayan Das',
      'location_id': 2,
      'location_name': 'Plant 2',
      'net_salary': '20000.00',
      'eligible': false,
      'selectable': false,
      'flags': ['NO_ACCOUNT'],
      'flag_labels': ['No account number'],
    },
    {
      'employee_id': 'EMP-004',
      'name': 'Dipa Roy',
      'location_id': 1,
      'location_name': 'Head Office',
      'net_salary': '10000.00',
      'eligible': true,
      'selectable': false,
      'flags': ['ON_ANOTHER_ADVICE'],
      'flag_labels': ['On another letter'],
    },
  ],
};

/// [adviceEligibilityJson] with EMP-002 approved as cash with the run, so the
/// server no longer takes them on a letter.
Map<String, dynamic> adviceEligibilityWithCashJson() {
  final json = adviceEligibilityJson();
  ((json['employees'] as List)[1] as Map<String, Object>).addAll({
    'eligible': false,
    'selectable': false,
    'flags': ['APPROVED_AS_CASH'],
    'flag_labels': ['Approved as cash in this run'],
  });
  json['totals'] = {'selectable_count': 1};
  return json;
}

/// Only the calls the generate sheet makes.
class FakeBankAdviceGenerateRepository extends Fake
    implements BankAdviceRepository {
  Map<String, dynamic> eligibility = adviceEligibilityJson();
  final List<Map<String, dynamic>> generated = [];
  ApiException? failure;

  @override
  Future<BankAdviceEligibility> fetchEligibleEmployees(
    int payrollRunId,
  ) async => BankAdviceEligibility.fromJson(eligibility);

  @override
  Future<BankAdviceLayoutOptions> fetchLayoutOptions(int companyId) async =>
      const BankAdviceLayoutOptions(
        selectedId: 3,
        layouts: [
          BankAdviceLayoutOption(id: 3, name: 'Standard', isDefault: true),
        ],
      );

  @override
  Future<List<BankAdviceAccount>> fetchErpBankAccounts(
    int companyId, {
    String? search,
  }) async => const [
    BankAdviceAccount(
      id: 'acc-1',
      label: 'Trust Bank — 0011',
      bankName: 'Trust Bank Ltd',
      bankShort: 'TBL',
      branchName: 'Gulshan',
      branchCity: 'Dhaka',
      accountNumber: '0011',
      isDefault: true,
    ),
  ];

  @override
  Future<BankAdviceGenerated> generate(Map<String, dynamic> data) async {
    if (failure != null) throw failure!;
    generated.add(data);
    return const BankAdviceGenerated(id: 40, referenceNo: 'TBL/2026/01');
  }

  /// The letters `issue` was called for, and what makes it fail.
  final List<int> issued = [];
  ApiException? issueFailure;

  @override
  Future<BankAdviceActionResult> issue(int id) async {
    if (issueFailure != null) throw issueFailure!;
    issued.add(id);
    return BankAdviceActionResult.fromJson(
      adviceJson(id: id, status: 'ISSUED'),
    );
  }
}
