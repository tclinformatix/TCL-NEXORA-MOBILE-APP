import 'package:nexora/models/payroll/payroll_disbursement_models.dart'
    show PayrollChequeLeaf;
import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/loan/loan_details_models.dart';
import 'package:nexora/models/loan/loan_management_models.dart';
import 'package:nexora/models/loan/my_loan_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/loanRepositories/loan_management_repository.dart';
import 'package:nexora/repositories/loanRepositories/my_loan_repository.dart';

// Canned loan responses and the fake repositories that serve them. The shapes
// are what the backend's serializers send (EmployeeLoanSerializer,
// EmployeeLoanStatistics, schedule_payload), written down from them.

/// A company's loan types as `utils?loan_type=true` lists them. Car Loan has a
/// fixed ceiling; Salary Loan is a percentage of salary, so its ceiling is null.
Map<String, dynamic> loanTypesJson() => {
  'count': 2,
  'next': null,
  'results': [
    {
      'id': 3,
      'loan_code': 'CAR',
      'loan_name': 'Car Loan',
      'max_loan_calculation_type': 'FIXED',
      'max_loan_amount': '100000.00',
      'max_loan_percentage': null,
      'interest_rate': '5.00',
      'interest_method': 'FLAT',
      'max_repayment_period_months': 24,
      'repayment_type': 'EQUAL_INSTALLMENT',
    },
    {
      'id': 4,
      'loan_code': 'SAL',
      'loan_name': 'Salary Loan',
      'max_loan_calculation_type': 'PERCENTAGE',
      'max_loan_amount': null,
      'max_loan_percentage': '200.00',
      'interest_rate': '0.00',
      'interest_method': 'REDUCING_BALANCE',
      'max_repayment_period_months': 6,
      'repayment_type': 'EQUAL_INSTALLMENT',
    },
  ],
};

/// A row of `loan/fetch/`.
Map<String, dynamic> loanListItemJson({
  int id = 41,
  String status = 'APPROVED',
  String name = 'Ahsanul Amin Shanto',
  String employeeId = 'TCL10125',
  String amount = '60000.00',
  String paid = '0.00',
  String remaining = '60000.00',
  bool canDelete = false,
}) => {
  'id': id,
  'employee_details': {
    'employee_id': employeeId,
    'employee_full_name': name,
    'company_name': 'Tanvir Constructions Limited',
    'designation': 'Engineer',
    'department': 'SQA',
  },
  'company_id': '7',
  'loan_type_name': 'Car Loan',
  'loan_amount': amount,
  'interest_rate': '5.00',
  'loan_date': '2026-10-01',
  'repayment_start_date': '2026-11-01',
  'can_delete': canDelete,
  'total_installments': 12,
  'installment_amount': '5250.00',
  'total_paid': paid,
  'remaining_balance': remaining,
  'status': status,
  'created_at': '2026-10-01T09:00:00Z',
};

Map<String, dynamic> loanListJson(List<Map<String, dynamic>> rows) => {
  'count': rows.length,
  'total_pages': 1,
  'current_page': 1,
  'page_size': 20,
  'results': rows,
};

/// `loan/{pk}/detail/` (and `employee/{pk}/details/`).
Map<String, dynamic> loanDetailsJson({
  int id = 41,
  String status = 'DRAFT',
  int installments = 12,
  String reason = '',
}) => {
  'id': id,
  'employee': 'TCL10125',
  'employee_name': 'Ahsanul Amin Shanto',
  'company_id': '7',
  'loan_type': 3,
  'loan_type_name': 'Car Loan',
  'loan_amount': '60000.00',
  'interest_rate': '5.00',
  'loan_date': '2026-10-01',
  'repayment_start_date': '2026-11-01',
  'total_installments': installments,
  'installment_amount': '5250.00',
  'total_paid': '5250.00',
  'remaining_balance': '54750.00',
  'status': status,
  'reason': reason,
  'purpose': 'VEHICLE',
  'purpose_display': 'Vehicle',
  'remarks': 'For the commute',
  'employee_details': {
    'employee_id': 'TCL10125',
    'employee_full_name': 'Ahsanul Amin Shanto',
    'company_name': 'Tanvir Constructions Limited',
    'designation': 'Engineer',
    'department': 'SQA',
  },
  'can_submit': status == 'DRAFT',
  'can_edit': status == 'DRAFT',
  'can_delete': status == 'DRAFT',
  'created_at': '2026-10-01T09:00:00Z',
  'updated_at': '2026-10-02T09:00:00Z',
};

/// `loan/employee-statistics/?loan_id=`: a disbursed loan one installment in,
/// with another loan on record.
Map<String, dynamic> loanStatisticsJson() => {
  'employee': {
    'employee_id': 'TCL10125',
    'employee_full_name': 'Ahsanul Amin Shanto',
    'company_id': 7,
    'department': 'SQA',
    'designation': 'Engineer',
    'location': 'Head Office',
  },
  'current_loan': {
    'id': 41,
    'loan_type': 'Car Loan',
    'loan_amount': '60000.00',
    'interest_rate': '5.00',
    'loan_date': '2026-10-01',
    'total_installments': 12,
    'installment_amount': '5250.00',
    'total_paid': '5250.00',
    'remaining_balance': '54750.00',
    'status': 'DISBURSED',
    'status_display': 'Disbursed',
    'loan_deduction_skipped': false,
    'period_breakdown': [
      {
        'pay_period_id': 25,
        'pay_period_name': 'October 2026',
        'status': 'past',
        'collected': '5250.00',
        'due': '0.00',
        'voucher': {
          'voucher_no': 'JV-2026-000010',
          'journal_entry_id': 'je-9',
          'status': 'POSTED',
        },
      },
      {
        'pay_period_id': 26,
        'pay_period_name': 'November 2026',
        'status': 'skipped',
        'collected': '0.00',
        'due': '0.00',
      },
      {
        'pay_period_id': 27,
        'pay_period_name': 'December 2026',
        'status': 'future',
        'collected': '0.00',
        'due': '5250.00',
        'is_estimated': true,
      },
    ],
  },
  'other_loans': [
    {
      'id': 12,
      'loan_type': 'Salary Loan',
      'loan_date': '2026-01-10',
      'loan_amount': '20000.00',
      'interest_rate': '0.00',
      'total_installments': 4,
      'installment_amount': '5000.00',
      'recovered_amount': '20000.00',
      'remaining_balance': '0.00',
      'repaid_percentage': 100.0,
      'is_settled': true,
      'status': 'COMPLETED',
      'status_display': 'Completed',
    },
  ],
  'summary': {
    'loan_count': 2,
    'total_taken': '80000.00',
    'total_recovered': '25250.00',
    'total_outstanding': '54750.00',
  },
};

/// `installment-schedule/`: empty (the normal case, interest off) or two rows.
Map<String, dynamic> amortizationJson({bool withSchedule = false}) => {
  'loan_id': 41,
  'interest_enabled': withSchedule,
  'interest_method': 'REDUCING_BALANCE',
  'interest_rate': '5.00',
  'installment_count': withSchedule ? 2 : 0,
  'totals': {
    'principal': withSchedule ? '60000.00' : '0.00',
    'interest': withSchedule ? '1500.00' : '0.00',
    'total_payable': withSchedule ? '61500.00' : '0.00',
  },
  'schedule': withSchedule
      ? [
          {
            'id': 1,
            'installment_no': 1,
            'due_date': '2026-11-01',
            'principal_component': '30000.00',
            'interest_component': '750.00',
            'total_amount': '30750.00',
            'is_paid': true,
            'paid_amount': '30750.00',
            'pay_period_name': 'November 2026',
          },
          {
            'id': 2,
            'installment_no': 2,
            'due_date': '2026-12-01',
            'principal_component': '30000.00',
            'interest_component': '750.00',
            'total_amount': '30750.00',
            'is_paid': false,
            'paid_amount': '0.00',
            'pay_period_name': null,
          },
        ]
      : <dynamic>[],
};

/// `loan/{pk}/disbursements/`.
Map<String, dynamic> loanDisbursementsJson({
  String outstanding = '60000.00',
  bool withRow = false,
}) => {
  'id': 41,
  'status': 'APPROVED',
  'approved_amount': '60000.00',
  'disbursed_total': withRow ? '60000.00' : '0.00',
  'outstanding_to_disburse': outstanding,
  'disbursements': withRow
      ? [
          {
            'id': 13,
            'disbursed_amount': '60000.00',
            'disbursement_date': '2026-10-12',
            'payment_method': 'BANK',
            'status': 'POSTED',
            'voucher': {
              'voucher_no': 'BPV-2610-0010',
              'journal_entry_id': 'je-1',
              'status': 'SUBMITTED',
            },
          },
        ]
      : <dynamic>[],
};

/// One loan as `my-portfolio/` lists it.
Map<String, dynamic> loanEntryJson({
  required int id,
  String type = 'Car Loan',
  String status = 'DISBURSED',
  String statusDisplay = 'Disbursed',
  String amount = '60000.00',
  String recovered = '5250.00',
  String remaining = '54750.00',
  double percentage = 8.75,
  bool settled = false,
  List<Map<String, dynamic>>? periodBreakdown,
  bool? canEdit,
  bool skipped = false,
}) => {
  'id': id,
  'loan_type': type,
  'loan_date': '2026-10-01',
  'loan_amount': amount,
  'interest_rate': '5.00',
  'total_installments': 12,
  'installment_amount': '5250.00',
  'recovered_amount': recovered,
  'remaining_balance': remaining,
  'repaid_percentage': percentage,
  'is_settled': settled,
  'status': status,
  'status_display': statusDisplay,
  'period_breakdown': ?periodBreakdown,
  if (periodBreakdown != null) 'loan_deduction_skipped': skipped,
  if (canEdit != null) ...{
    'can_edit': canEdit,
    'can_submit': canEdit,
    'can_delete': canEdit,
  },
};

/// An employee with two active loans, a Draft, a Pending request and one
/// completed loan.
Map<String, dynamic> loanPortfolioJson({
  List<Map<String, dynamic>>? active,
  List<Map<String, dynamic>>? pending,
  List<Map<String, dynamic>>? history,
}) => {
  'employee': {
    'employee_id': 'TCL10125',
    'employee_full_name': 'Ahsanul Amin Shanto',
    'company_id': 7,
    'department': 'SQA',
    'designation': 'Engineer',
    'location': 'Head Office',
  },
  'summary': {
    'loan_count': 3,
    'total_taken': '80000.00',
    'total_recovered': '25250.00',
    'total_outstanding': '54750.00',
  },
  'active':
      active ??
      [
        loanEntryJson(
          id: 41,
          periodBreakdown: [
            {
              'pay_period_id': 26,
              'pay_period_name': 'November 2026',
              'status': 'current',
              'collected': '0.00',
              'due': '5250.00',
            },
          ],
        ),
        loanEntryJson(
          id: 42,
          type: 'Salary Loan',
          amount: '20000.00',
          recovered: '0.00',
          remaining: '20000.00',
          percentage: 0,
          periodBreakdown: [
            {
              'pay_period_id': 26,
              'pay_period_name': 'November 2026',
              'status': 'current',
              'collected': '0.00',
              'due': '5000.00',
            },
          ],
        ),
      ],
  'pending':
      pending ??
      [
        loanEntryJson(
          id: 55,
          status: 'DRAFT',
          statusDisplay: 'Draft',
          canEdit: true,
        ),
        loanEntryJson(
          id: 56,
          status: 'PENDING',
          statusDisplay: 'Pending Approval',
          canEdit: false,
        ),
      ],
  'history':
      history ??
      [
        loanEntryJson(
          id: 12,
          type: 'Salary Loan',
          status: 'COMPLETED',
          statusDisplay: 'Completed',
          recovered: '20000.00',
          remaining: '0.00',
          percentage: 100,
          settled: true,
        ),
      ],
  'next_deduction': {
    'pay_period_id': 26,
    'pay_period_name': 'November 2026',
    'total_due': '10250.00',
    'per_loan': <dynamic>[],
  },
};

/// `loan/dashboard/company-summary/`: the advance dashboard's payload plus
/// `by_type`.
Map<String, dynamic> loanOverviewJson() => {
  'company': {'id': 7, 'name': 'Tanvir Constructions'},
  'as_of': '2026-10-18',
  'kpis': {
    'outstanding': '74750.00',
    'disbursed': '80000.00',
    'collected': '25250.00',
    'collection_rate': 31.6,
    'open_count': 2,
    'pending_count': 1,
    'pending_amount': '30000.00',
    'arrears_count': 1,
    'arrears_amount': '5250.00',
    'due_next_period': '10250.00',
    'next_period_name': 'November 2026',
    'borrower_count': 2,
  },
  'by_status': [
    {
      'status': 'ACTIVE',
      'label': 'Active',
      'variant': 'info',
      'count': 2,
      'value': '74750.00',
    },
  ],
  'by_department': [
    {'label': 'SQA', 'value': '54750.00'},
  ],
  'by_type': [
    {'label': 'Car Loan', 'value': '54750.00'},
    {'label': 'Salary Loan', 'value': '20000.00'},
  ],
  'by_purpose': <dynamic>[],
  'trend': <dynamic>[],
  'forward': <dynamic>[],
  'arrears': <dynamic>[],
  'pending': <dynamic>[],
};

/// The `pay_period` of `company-statistics` for a period not yet processed,
/// with one loan due and one whose deduction payroll skipped.
Map<String, dynamic> loanPayPeriodJson() => {
  'id': 26,
  'name': 'November 2026',
  'start_date': '2026-11-01',
  'end_date': '2026-11-30',
  'is_processed': false,
  'entries': [
    {
      'employee': {
        'employee_id': 'TCL10125',
        'employee_full_name': 'Ahsanul Amin Shanto',
        'department': 'SQA',
        'designation': 'Engineer',
        'location': 'Head Office',
      },
      'loan_id': 41,
      'expected_amount': '5250.00',
      'remaining_after': '49500.00',
    },
  ],
  'total': '5250.00',
  'total_remaining': '49500.00',
  'skipped_entries': [
    {
      'employee': {
        'employee_id': 'TCL10126',
        'employee_full_name': 'Rafiq Hasan',
      },
      'loan_id': 42,
      'would_be_due': '5000.00',
      'remaining_balance': '20000.00',
    },
  ],
  'skipped_total': '5000.00',
};

/// A repayment start date to suggest that is always after the loan date a form
/// defaults to (today), whenever the tests run.
final DateTime soonAfterToday = DateTime(
  DateTime.now().year,
  DateTime.now().month,
  DateTime.now().day + 45,
);

UtilsPaginatedList<T> _page<T>(List<T> items) =>
    UtilsPaginatedList(count: items.length, next: null, results: items);

/// Serves canned responses for Loan Management and records what it was asked.
class FakeLoanManagementRepository implements LoanManagementRepository {
  Map<String, dynamic> list = loanListJson([
    loanListItemJson(id: 41, status: 'APPROVED'),
    loanListItemJson(
      id: 42,
      status: 'DRAFT',
      name: 'Rafiq Hasan',
      employeeId: 'TCL10126',
      canDelete: true,
    ),
    loanListItemJson(id: 43, status: 'PENDING', name: 'Nadia Karim'),
  ]);

  /// A list served for one status filter instead of [list] (the calculator asks
  /// for ACTIVE and DISBURSED separately).
  final Map<String, Map<String, dynamic>> listByStatus = {};
  Map<String, dynamic> details;
  Map<String, dynamic> statistics = loanStatisticsJson();
  Map<String, dynamic> amortization = amortizationJson();
  Map<String, dynamic> disbursements = loanDisbursementsJson();
  Map<String, dynamic> overview = loanOverviewJson();
  Map<String, dynamic>? payPeriodStats = loanPayPeriodJson();

  Object? detailsError;
  Object? mutationError;

  /// What each call was made with.
  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> createCalls = [];
  final List<({int id, Map<String, dynamic> data})> updateCalls = [];
  final List<int> submitCalls = [];
  final List<int> deleteCalls = [];
  final List<Map<String, dynamic>> disburseBatchCalls = [];

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async => [
    SalaryAdvanceErpChequeBookModel(
      id: 'cb-1',
      chequeBookNo: 'CB-0001',
      availableLeaves: 20,
    ),
  ];

  @override
  Future<List<PayrollChequeLeaf>> fetchErpChequeLeaves({
    required int companyId,
    required String chequeBookId,
  }) async => const [
    PayrollChequeLeaf(id: 'leaf-1', label: '000101'),
    PayrollChequeLeaf(id: 'leaf-2', label: '000102'),
  ];
  final List<({int id, Map<String, dynamic> data})> disburseCalls = [];
  final List<({int id, String reason, bool voidSiblings})> voidCalls = [];
  final List<({int loanTypeId, String employeeId})> suggestionCalls = [];

  int createdId = 77;
  DateTime? suggestedStart = soonAfterToday;

  FakeLoanManagementRepository({Map<String, dynamic>? details})
    : details = details ?? loanDetailsJson();

  @override
  Future<LoanUtilsResponse> fetchUtils({
    bool static_ = false,
    int? companyId,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? employeePageParams,
    bool payPeriod = false,
    String? payPeriodSearch,
    Map<String, dynamic>? payPeriodPageParams,
    bool loanType = false,
    String? loanTypeSearch,
  }) async {
    return LoanUtilsResponse(
      companies: static_
          ? [SalaryAdvanceCompanyModel(id: 7, name: 'Tanvir Constructions')]
          : const [],
      status: static_
          ? const {
              'DRAFT': 'Draft',
              'PENDING': 'Pending Approval',
              'APPROVED': 'Approved',
            }
          : const {},
      employees: employee
          ? _page([
              SalaryAdvanceEmployeeOptionModel(
                employeeId: 'TCL10125',
                firstName: 'Ahsanul',
                middleName: '',
                lastName: 'Amin Shanto',
              ),
            ])
          : null,
      payPeriods: payPeriod
          ? _page([
              SalaryAdvancePayPeriodModel(id: 26, periodName: 'November 2026'),
            ])
          : null,
      loanTypes: loanType
          ? UtilsPaginatedList.fromJson(
              loanTypesJson(),
              LoanTypeOptionModel.fromJson,
            )
          : null,
    );
  }

  @override
  Future<LoanListResponseModel> fetchLoans({
    int? companyId,
    String? employeeId,
    String? status,
    int? loanTypeId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'employee_id': employeeId,
      'status': status,
      'loan_type_id': loanTypeId,
      'pay_period_id': payPeriodId,
      'start_date': startDate,
      'end_date': endDate,
      'search': search,
      'page': page,
    });
    return LoanListResponseModel.fromJson(listByStatus[status] ?? list);
  }

  @override
  Future<LoanSuggestedStart?> fetchSuggestedStart({
    required int loanTypeId,
    required String employeeId,
  }) async {
    suggestionCalls.add((loanTypeId: loanTypeId, employeeId: employeeId));
    final start = suggestedStart;
    if (start == null) return null;
    return LoanSuggestedStart(
      startDate: start,
      allowMultiple: true,
      referenceLoanId: null,
    );
  }

  @override
  Future<LoanDetailModel> createLoan(Map<String, dynamic> data) async {
    createCalls.add(data);
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(loanDetailsJson(id: createdId));
  }

  @override
  Future<LoanDetailModel> updateLoan(int id, Map<String, dynamic> data) async {
    updateCalls.add((id: id, data: data));
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<LoanDetailModel> submitLoan(int id) async {
    submitCalls.add(id);
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<void> deleteLoan(int id) async {
    deleteCalls.add(id);
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<LoanDetailModel> fetchDetails(int id) async {
    if (detailsError != null) throw detailsError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<LoanEmployeeStatistics> fetchEmployeeStatistics(int loanId) async =>
      LoanEmployeeStatistics.fromJson(statistics);

  @override
  Future<LoanAmortization> fetchInstallmentSchedule(int loanId) async =>
      LoanAmortization.fromJson(amortization);

  @override
  Future<SalaryAdvanceDisbursementsModel> fetchDisbursements(
    int loanId,
  ) async => SalaryAdvanceDisbursementsModel.fromJson(disbursements);

  @override
  Future<SalaryAdvanceDisburseResult> disburseLoan(
    int id,
    Map<String, dynamic> data,
  ) async {
    disburseCalls.add((id: id, data: data));
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceDisburseResult.fromJson({
      'message': 'Loan disbursed successfully',
      'disbursement_id': 13,
      'disbursed_amount': '60000.00',
      'voucher_no': 'BPV-2610-0010',
    });
  }

  @override
  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    disburseBatchCalls.add(data);
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceDisburseBatchResult.fromJson({
      'message': '1 loan(s) disbursed on one voucher.',
      'count': 1,
    });
  }

  @override
  Future<SalaryAdvanceVoidResult> voidDisbursement(
    int disbursementId, {
    String reason = '',
    bool voidSiblings = false,
  }) async {
    voidCalls.add((
      id: disbursementId,
      reason: reason,
      voidSiblings: voidSiblings,
    ));
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceVoidResult.fromJson({'outcome': 'REVERSED'});
  }

  @override
  Future<AuditHistoryByIdResponse<SalaryAdvanceHistoryByIdData>>
  fetchHistoryById(int id) async => AuditHistoryByIdResponse(
    moduleData: SalaryAdvanceHistoryByIdData(name: 'Loan'),
    totalChanges: 0,
    history: const [],
    createdAt: null,
    createdBy: null,
    createdByType: null,
  );

  @override
  Future<LoanPayPeriodStatistics?> fetchPayPeriodStatistics({
    required int companyId,
    int? payPeriodId,
    String? startDate,
    String? endDate,
  }) async => LoanPayPeriodStatistics.tryParse(payPeriodStats);

  @override
  Future<SalaryAdvanceOverviewResponse> fetchOverview({
    required int companyId,
  }) async => SalaryAdvanceOverviewResponse.fromJson(overview);

  @override
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async => SalaryAdvanceApplicationTemplates.fromJson({
    'enforce_default': false,
    'templates': [
      {'id': 3, 'name': 'Standard', 'is_default': true},
      {'id': 5, 'name': 'Short Form', 'is_default': false},
    ],
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Serves canned responses for My Loans and records what it was asked.
class FakeMyLoanRepository implements MyLoanRepository {
  Map<String, dynamic> portfolio;
  Map<String, dynamic> details;
  Map<String, dynamic> amortization = amortizationJson();

  Object? portfolioError;
  Object? detailsError;
  Object? mutationError;

  int portfolioCalls = 0;
  final List<Map<String, dynamic>> createCalls = [];
  final List<({int id, Map<String, dynamic> data})> updateCalls = [];
  final List<int> submitCalls = [];
  final List<int> deleteCalls = [];
  final List<int> suggestionCalls = [];
  final List<int> loanTypeCompanyIds = [];

  int createdId = 205;
  DateTime? suggestedStart = soonAfterToday;

  FakeMyLoanRepository({
    Map<String, dynamic>? portfolio,
    Map<String, dynamic>? details,
  }) : portfolio = portfolio ?? loanPortfolioJson(),
       details = details ?? loanDetailsJson(id: 55);

  @override
  Future<MyLoanPortfolio> fetchPortfolio() async {
    portfolioCalls++;
    if (portfolioError != null) throw portfolioError!;
    return MyLoanPortfolio.fromJson(portfolio);
  }

  @override
  Future<LoanUtilsResponse> fetchLoanTypes({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    loanTypeCompanyIds.add(companyId);
    return LoanUtilsResponse(
      companies: const [],
      status: const {},
      loanTypes: UtilsPaginatedList.fromJson(
        loanTypesJson(),
        LoanTypeOptionModel.fromJson,
      ),
    );
  }

  @override
  Future<LoanSuggestedStart?> fetchSuggestedStart(int loanTypeId) async {
    suggestionCalls.add(loanTypeId);
    final start = suggestedStart;
    if (start == null) return null;
    return LoanSuggestedStart(
      startDate: start,
      allowMultiple: true,
      referenceLoanId: null,
    );
  }

  @override
  Future<LoanDetailModel> fetchDetails(int id) async {
    if (detailsError != null) throw detailsError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<LoanAmortization> fetchInstallmentSchedule(int id) async =>
      LoanAmortization.fromJson(amortization);

  @override
  Future<LoanDetailModel> createLoan(Map<String, dynamic> data) async {
    createCalls.add(data);
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(loanDetailsJson(id: createdId));
  }

  @override
  Future<LoanDetailModel> updateLoan(int id, Map<String, dynamic> data) async {
    updateCalls.add((id: id, data: data));
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<LoanDetailModel> submitLoan(int id) async {
    submitCalls.add(id);
    if (mutationError != null) throw mutationError!;
    return LoanDetailModel.fromJson(details);
  }

  @override
  Future<void> deleteLoan(int id) async {
    deleteCalls.add(id);
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<SalaryAdvanceApplicationTemplates?> fetchApplicationTemplates(
    int id,
  ) async => SalaryAdvanceApplicationTemplates.fromJson({
    'enforce_default': false,
    'templates': [
      {'id': 3, 'name': 'Standard', 'is_default': true},
      {'id': 5, 'name': 'Short Form', 'is_default': false},
    ],
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
