import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_disbursement_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart'
    show PayrollEmergencyRecords;

// ── JSON, in the shapes `payroll/disbursement/` sends ───────────────────────

Map<String, dynamic> disbursementRunJson({
  int id = 11,
  String runName = 'May 2026 Payroll',
  String status = 'APPROVED',
  bool canDisburse = true,
  int recordCount = 25,
  int paidCount = 0,
  int partialCount = 0,
  int heldCount = 0,
  String netTotal = '250000.00',
  String paidTotal = '0.00',
  String heldAmount = '0.00',
  bool detail = false,
}) => {
  'id': id,
  'run_name': runName,
  'status': status,
  'status_display': status == 'APPROVED' ? 'Approved' : status,
  'company': 7,
  'company_name': 'Tanvir Constructions',
  'pay_period': 3,
  'pay_period_name': 'May 2026',
  'pay_period_start': '2026-05-01',
  'pay_period_end': '2026-05-31',
  'locations': [
    {'id': 1, 'name': 'Head Office'},
    {'id': 2, 'name': 'Site A'},
    {'id': 3, 'name': 'Site B'},
  ],
  'approved_at': '2026-06-02T10:00:00+06:00',
  'record_count': recordCount,
  'net_total': netTotal,
  'paid_total': paidTotal,
  'outstanding_total': (double.parse(netTotal) - double.parse(paidTotal))
      .toStringAsFixed(2),
  'paid_count': paidCount,
  'partial_count': partialCount,
  'unpaid_count': recordCount - paidCount - partialCount,
  'held_count': heldCount,
  'held_amount': heldAmount,
  'paid_percent': 0.0,
  if (detail) ...{
    'can_disburse': canDisburse,
    'vouchers': {
      'accrual': {
        'voucher_no': 'JV-0001',
        'status': 'POSTED',
        'amount': '250000.00',
        'source_type': 'PAYROLL_ACCRUAL',
        'batch_seq': null,
      },
      'disbursements': <Map<String, dynamic>>[],
      'total_posted': '250000.00',
      'total_awaiting_posting': '0.00',
      'awaiting_posting_count': 0,
      'has_failure': false,
    },
  },
};

Map<String, dynamic> disbursementRecordJson(
  String employeeId, {
  String name = 'Employee',
  String location = 'Head Office',
  int locationId = 1,
  String net = '10000.00',
  String paid = '0.00',
  bool isPaid = false,
  bool onHold = false,
  String preferredMethod = 'BANK',
}) {
  final outstanding = isPaid
      ? '0.00'
      : (double.parse(net) - double.parse(paid)).toStringAsFixed(2);
  return {
    'id': int.parse(employeeId.replaceAll(RegExp(r'\D'), '')),
    'employee_id': employeeId,
    'employee_full_name': name,
    'designation': 'Engineer',
    'department': 'Site',
    'location_id': locationId,
    'location_name': location,
    'net_salary': net,
    'amount_paid': isPaid ? net : paid,
    'outstanding': outstanding,
    'is_paid': isPaid,
    'payment_status': isPaid
        ? 'PAID'
        : (double.parse(paid) > 0 ? 'PARTIAL' : 'UNPAID'),
    'state': isPaid ? 'paid' : (onHold ? 'held' : 'payable'),
    'preferred_method': preferredMethod,
    'last_payment_method': isPaid ? 'BANK' : '',
    'last_payment_date': isPaid ? '2026-06-05' : null,
    'on_hold': onHold,
    'hold': onHold
        ? {
            'id': 90,
            'employee_id': employeeId,
            'status': 'ACTIVE',
            'category': 'CLEARANCE_PENDING',
            'category_display': 'Clearance pending',
            'reason': 'Form missing',
          }
        : null,
    'bank_name': 'City Bank',
    'branch_name': 'Gulshan',
    'account_number': '1234567890',
  };
}

Map<String, dynamic> salaryHoldJson(
  int id,
  String employeeId, {
  String status = 'ACTIVE',
  int run = 11,
}) => {
  'id': id,
  'employee_id': employeeId,
  'employee_full_name': 'Employee $employeeId',
  'status': status,
  'category': 'CLEARANCE_PENDING',
  'category_display': 'Clearance pending',
  'reason': 'Form missing',
  'held_by': {'employee_id': 'HR1', 'name': 'Hira Rahman'},
  'held_at': '2026-06-03T09:00:00+06:00',
  'released_by': status == 'RELEASED'
      ? {'employee_id': 'HR2', 'name': 'Rafi Khan'}
      : null,
  'released_at': status == 'RELEASED' ? '2026-06-10T09:00:00+06:00' : null,
  'release_note': status == 'RELEASED' ? 'Form received' : '',
  'payroll_run': run,
  'run_name': 'May 2026 Payroll',
  'pay_period_name': 'May 2026',
  'outstanding': '10000.00',
};

Map<String, dynamic> bankAdviceJson({
  int id = 70,
  String reference = 'ADV/2026/0001',
  String status = 'ISSUED',
  String? createdAt,
}) => {
  'id': id,
  'reference_no': reference,
  'status': status,
  'status_display': status,
  'advice_date': '2026-06-03',
  'bank_name': 'City Bank',
  'branch_name': 'Gulshan',
  'total_amount': '30000.00',
  'employee_count': 3,
  'location_names': ['Head Office'],
  'created_at': ?createdAt,
};

// ── A fake repository with a run of people in it ────────────────────────────

class FakePayrollDisbursementRepository extends Fake
    implements PayrollDisbursementRepository {
  /// Everyone on the run. `E001` … `E0nn`, three sites in rotation.
  List<PayrollDisbursementRecord> records;
  List<PayrollSalaryHold> holds;
  List<PayrollBankAdvice> advices;
  PayrollDisbursementRun run;
  PayrollDisbursementSettingsModel settings;
  PayrollErpReadiness readiness;

  /// Throws on the next `disburse` / `holdSalaries` / `releaseHolds`.
  ApiException? writeFailure;

  /// The free pages every cheque book offers, and the books asked about.
  List<PayrollChequeLeaf> leaves = const [
    PayrollChequeLeaf(id: 'l1', label: '000101', numericNumber: 101),
    PayrollChequeLeaf(id: 'l2', label: '000102', numericNumber: 102),
    PayrollChequeLeaf(id: 'l3', label: '000103', numericNumber: 103),
  ];
  ApiException? leafFailure;
  final leafRequests = <({int companyId, String chequeBookId})>[];

  final disburseRequests = <Map<String, dynamic>>[];
  final holdRequests = <Map<String, dynamic>>[];
  final releaseRequests = <Map<String, dynamic>>[];
  final recordRequests = <Map<String, dynamic>>[];

  FakePayrollDisbursementRepository({
    int people = 25,
    List<PayrollDisbursementRecord>? records,
    List<PayrollSalaryHold>? holds,
    List<PayrollBankAdvice>? advices,
    PayrollDisbursementSettingsModel? settings,
    PayrollErpReadiness? readiness,
    bool canDisburse = true,
  }) : records =
           records ??
           [
             for (var i = 1; i <= people; i++)
               PayrollDisbursementRecord.fromJson(
                 disbursementRecordJson(
                   'E${i.toString().padLeft(3, '0')}',
                   name: 'Person $i',
                   location: ['Head Office', 'Site A', 'Site B'][i % 3],
                   locationId: (i % 3) + 1,
                 ),
               ),
           ],
       holds = holds ?? [],
       advices = advices ?? [],
       run = PayrollDisbursementRun.fromJson(
         disbursementRunJson(detail: true, canDisburse: canDisburse),
       ),
       settings =
           settings ??
           PayrollDisbursementSettingsModel.fromJson({
             'company': 7,
             'default_payment_method': 'PER_EMPLOYEE',
             'allow_method_override': true,
           }),
       readiness = readiness ?? const PayrollErpReadiness();

  bool _inState(PayrollDisbursementRecord r, String state) => switch (state) {
    PayrollRecordState.payable => !r.isPaid && !r.onHold,
    PayrollRecordState.unpaid => !r.isPaid && !r.onHold && r.amountPaid <= 0,
    PayrollRecordState.partial => !r.isPaid && !r.onHold && r.amountPaid > 0,
    PayrollRecordState.held => !r.isPaid && r.onHold,
    PayrollRecordState.paid => r.isPaid,
    _ => true,
  };

  PayrollPageInfo _page(int total, int? page, int pageSize) => PayrollPageInfo(
    count: total,
    totalPages: (total / pageSize).ceil().clamp(1, 1 << 20),
    currentPage: page ?? 1,
    pageSize: pageSize,
  );

  @override
  Future<PayrollDisbursementStaticUtils> fetchStaticUtils() async =>
      const PayrollDisbursementStaticUtils(
        companies: [
          PayrollDisbursementCompany(id: 7, name: 'Tanvir Constructions'),
        ],
      );

  @override
  Future<PayrollDisbursementScopedUtils> fetchScopedUtils({
    required int companyId,
    bool location = false,
    bool payPeriod = false,
    String? locationSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async => PayrollDisbursementScopedUtils.fromJson({
    if (location)
      'locations': {
        'count': 2,
        'next': null,
        'results': [
          {'id': 1, 'name': 'Head Office'},
          {'id': 2, 'name': 'Site A'},
        ],
      },
    if (payPeriod)
      'payperiods': {
        'count': 1,
        'next': null,
        'results': [
          {
            'id': 3,
            'period_name': 'May 2026',
            'start_date': '2026-05-01',
            'end_date': '2026-05-31',
          },
        ],
      },
  });

  final runListRequests = <Map<String, dynamic>>[];

  @override
  Future<PayrollRunListPage> fetchRuns({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? search,
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    runListRequests.add({
      'company': companyId,
      'location': locationId,
      'pay_period': payPeriodId,
      'search': search,
      'page': page,
    });
    final all = [
      PayrollDisbursementRun.fromJson(disbursementRunJson()),
      PayrollDisbursementRun.fromJson(
        disbursementRunJson(id: 12, runName: 'April 2026 Payroll'),
      ),
    ];
    final matching = [
      for (final r in all)
        if (search == null ||
            search.isEmpty ||
            r.runName.toLowerCase().contains(search.toLowerCase()))
          r,
    ];
    return PayrollRunListPage(
      runs: matching,
      page: _page(matching.length, page, pageSize),
    );
  }

  @override
  Future<PayrollDisbursementSummary> fetchSummary({
    required int companyId,
    int? locationId,
    int? payPeriodId,
    String? search,
  }) async => PayrollDisbursementSummary.fromJson({
    'run_count': 2,
    'record_count': 50,
    'net_total': '500000.00',
    'paid_total': '120000.00',
    'outstanding_total': '380000.00',
    'ready_total': '350000.00',
    'ready_count': 35,
    'partial_count': 4,
    'held_count': 3,
    'held_amount': '30000.00',
    'awaiting_posting_count': 2,
    'awaiting_posting_amount': '90000.00',
  });

  @override
  Future<PayrollDisbursementSettingsModel> fetchSettings({
    required int companyId,
  }) async => settings;

  @override
  Future<PayrollDisbursementRun> fetchRun(int runId) async => run;

  /// The run's open emergency requests; empty says nothing.
  PayrollEmergencyRecords emergencyRecords = const PayrollEmergencyRecords();

  @override
  Future<PayrollEmergencyRecords> fetchEmergencyRecords(int runId) async =>
      emergencyRecords;

  /// The company's active payroll groups (the records filter).
  List<PayrollGroupOption> payrollGroups = const [];

  /// Who is in each payroll group; a group not listed here filters nothing.
  Map<int, Set<String>> groupMembers = const {};

  @override
  Future<List<PayrollGroupOption>> fetchPayrollGroups(int companyId) async =>
      payrollGroups;

  @override
  Future<PayrollRecordsPage> fetchRecords(
    int runId, {
    String state = PayrollRecordState.all,
    int? locationId,
    int? payrollGroupId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    recordRequests.add({
      'state': state,
      'location': locationId,
      'group': payrollGroupId,
      'search': search,
      'page': page,
    });
    final needle = (search ?? '').toLowerCase();
    final matching = [
      for (final r in records)
        if (_inState(r, state) &&
            (locationId == null || r.locationId == locationId) &&
            (groupMembers[payrollGroupId]?.contains(r.employeeId) ?? true) &&
            (needle.isEmpty ||
                r.employeeFullName.toLowerCase().contains(needle) ||
                r.employeeId.toLowerCase().contains(needle) ||
                r.locationName.toLowerCase().contains(needle)))
          r,
    ];
    final paged = page == null
        ? matching
        : matching.skip((page - 1) * pageSize).take(pageSize).toList();
    return PayrollRecordsPage(
      records: paged,
      page: _page(matching.length, page, pageSize),
      counts: {
        for (final s in [
          PayrollRecordState.payable,
          PayrollRecordState.unpaid,
          PayrollRecordState.partial,
          PayrollRecordState.held,
          PayrollRecordState.paid,
          PayrollRecordState.all,
        ])
          s: records.where((r) => _inState(r, s)).length,
      },
    );
  }

  @override
  Future<PayrollPaymentsPage> fetchPayments(
    int runId, {
    String? search,
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async =>
      PayrollPaymentsPage(payments: const [], page: _page(0, page, pageSize));

  @override
  Future<PayrollHoldsPage> fetchHolds({
    int? runId,
    int? companyId,
    String? status,
    String? search,
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    final needle = (search ?? '').toLowerCase();
    final matching = [
      for (final h in holds)
        if ((status == null || status.isEmpty || h.status == status) &&
            (needle.isEmpty ||
                h.employeeId.toLowerCase().contains(needle) ||
                h.reason.toLowerCase().contains(needle)))
          h,
    ];
    return PayrollHoldsPage(
      holds: matching.skip((page - 1) * pageSize).take(pageSize).toList(),
      page: _page(matching.length, page, pageSize),
    );
  }

  @override
  Future<List<PayrollHoldCategory>> fetchHoldCategories() async => const [
    PayrollHoldCategory(value: 'CLEARANCE_PENDING', label: 'Clearance pending'),
    PayrollHoldCategory(value: 'OTHER', label: 'Other'),
  ];

  @override
  Future<PayrollErpReadiness> fetchErpReadiness(int companyId) async =>
      readiness;

  @override
  Future<List<PayrollBankAdvice>> fetchBankAdvices(int runId) async => advices;

  @override
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) async {
    leafRequests.add((companyId: companyId, chequeBookId: chequeBookId));
    if (leafFailure != null) throw leafFailure!;
    return leaves;
  }

  @override
  Future<List<PayrollBankAdviceLine>> fetchBankAdviceLines(
    int adviceId,
  ) async => const [
    PayrollBankAdviceLine(
      employeeId: 'E001',
      employeeName: 'Person 1',
      amount: 4000,
    ),
    PayrollBankAdviceLine(
      employeeId: 'E002',
      employeeName: 'Person 2',
      amount: 6000,
    ),
  ];

  ApiException? _takeFailure() {
    final failure = writeFailure;
    writeFailure = null;
    return failure;
  }

  @override
  Future<PayrollDisburseResult> disburse(
    int runId,
    Map<String, dynamic> body,
  ) async {
    final failure = _takeFailure();
    if (failure != null) throw failure;
    disburseRequests.add(body);
    final ids = (body['employee_ids'] as List).cast<String>();
    final amounts = (body['amounts'] as Map?)?.cast<String, String>() ?? {};
    final paid = <String>[];
    final part = <String>[];
    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (!ids.contains(r.employeeId) || !r.isPayable) continue;
      final amount = amounts[r.employeeId] == null
          ? r.outstanding
          : double.parse(amounts[r.employeeId]!);
      final isFinal = amount >= r.outstanding - 0.001;
      records[i] = PayrollDisbursementRecord.fromJson(
        disbursementRecordJson(
          r.employeeId,
          name: r.employeeFullName,
          location: r.locationName,
          locationId: r.locationId ?? 1,
          paid: (r.amountPaid + amount).toStringAsFixed(2),
          isPaid: isFinal,
        ),
      );
      (isFinal ? paid : part).add(r.employeeId);
    }
    return PayrollDisburseResult(
      message: 'Disbursed: ${paid.length} paid in full.',
      runStatus: records.every((r) => r.isPaid) ? 'PAID' : 'APPROVED',
      paid: paid,
      partPaid: part,
    );
  }

  @override
  Future<String> holdSalaries(int runId, Map<String, dynamic> body) async {
    final failure = _takeFailure();
    if (failure != null) throw failure;
    holdRequests.add(body);
    final ids = (body['employee_ids'] as List).cast<String>();
    for (var i = 0; i < records.length; i++) {
      final r = records[i];
      if (!ids.contains(r.employeeId)) continue;
      records[i] = PayrollDisbursementRecord.fromJson(
        disbursementRecordJson(
          r.employeeId,
          name: r.employeeFullName,
          location: r.locationName,
          locationId: r.locationId ?? 1,
          onHold: true,
        ),
      );
    }
    return '${ids.length} salary(ies) put on hold.';
  }

  @override
  Future<String> releaseHolds(Map<String, dynamic> body) async {
    final failure = _takeFailure();
    if (failure != null) throw failure;
    releaseRequests.add(body);
    final ids = (body['hold_ids'] as List).cast<int>();
    holds = [
      for (final h in holds)
        ids.contains(h.id)
            ? PayrollSalaryHold.fromJson(
                salaryHoldJson(h.id, h.employeeId, status: 'RELEASED'),
              )
            : h,
    ];
    return '${ids.length} salary hold(s) released.';
  }

  // The pickers' lists, for the pay form.
  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async => [
    SalaryAdvanceErpBankAccountModel.fromJson({
      'id': 'bank-1',
      'bank_name': 'City Bank',
      'account_number': '1234567890',
      'is_default': true,
    }),
  ];

  @override
  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async => [
    SalaryAdvanceErpCashAccountModel.fromJson({
      'id': 'cash-1',
      'code': '1010',
      'name': 'Petty Cash',
      'is_default': true,
    }),
  ];

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async => [
    SalaryAdvanceErpChequeBookModel.fromJson({
      'id': 'book-1',
      'cheque_book_no': 'CB-0001',
      'bank_account_id': 'bank-1',
      'bank_name': 'City Bank',
      'account_number': '1234567890',
      'available_leaves': 24,
      'next_cheque_number': '000127',
    }),
  ];
}
