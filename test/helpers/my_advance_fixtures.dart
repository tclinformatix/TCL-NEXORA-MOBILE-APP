import 'package:flutter/foundation.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/models/salaryAdvance/my_advance_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

/// One portfolio row, in the shape `my-portfolio/` sends.
Map<String, dynamic> advanceEntryJson({
  required int id,
  String date = '2026-10-08',
  String status = 'DISBURSED',
  String statusDisplay = 'Disbursed',
  String amount = '5000.00',
  String recovered = '0.00',
  String remaining = '5000.00',
  double percentage = 0,
  bool settled = false,
  List<Map<String, dynamic>>? periodBreakdown,
  bool? canEdit,
}) => {
  'id': id,
  'advance_date': date,
  'advance_amount': amount,
  'recovery_installments': 2,
  'installment_amount': '2500.00',
  'recovered_amount': recovered,
  'remaining_balance': remaining,
  'recovered_percentage': percentage,
  'is_settled': settled,
  'status': status,
  'status_display': statusDisplay,
  'period_breakdown': ?periodBreakdown,
  if (canEdit != null) ...{
    'can_edit': canEdit,
    'can_submit': canEdit,
    'can_delete': canEdit,
  },
};

/// An employee holding two active advances, a Draft, a Pending request and one
/// closed advance.
Map<String, dynamic> portfolioJson({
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
    'advance_count': 3,
    'total_taken': '30000.00',
    'total_recovered': '2500.00',
    'total_outstanding': '27500.00',
  },
  'active':
      active ??
      [
        advanceEntryJson(
          id: 98,
          amount: '25000.00',
          remaining: '25000.00',
          periodBreakdown: [
            {
              'pay_period_id': 26,
              'pay_period_name': 'November 2026',
              'status': 'current',
              'collected': '0.00',
              'due': '25000.00',
            },
          ],
        ),
        advanceEntryJson(
          id: 99,
          date: '2026-09-15',
          amount: '5000.00',
          recovered: '2500.00',
          remaining: '2500.00',
          percentage: 50,
          periodBreakdown: [
            {
              'pay_period_id': 25,
              'pay_period_name': 'October 2026',
              'status': 'past',
              'collected': '2500.00',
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
              'status': 'future',
              'collected': '0.00',
              'due': '2500.00',
              'is_estimated': true,
            },
          ],
        ),
      ],
  'pending':
      pending ??
      [
        advanceEntryJson(
          id: 105,
          status: 'DRAFT',
          statusDisplay: 'Draft',
          canEdit: true,
        ),
        advanceEntryJson(
          id: 106,
          status: 'PENDING',
          statusDisplay: 'Pending Approval',
          canEdit: false,
        ),
      ],
  'history':
      history ??
      [
        advanceEntryJson(
          id: 50,
          status: 'RECOVERED',
          statusDisplay: 'Recovered',
          recovered: '5000.00',
          remaining: '0.00',
          percentage: 100,
          settled: true,
        ),
      ],
  'next_deduction': {
    'pay_period_id': 26,
    'pay_period_name': 'November 2026',
    'total_due': '27500.00',
    'per_advance': <dynamic>[],
  },
};

/// The `fetch_advance` response for the employee's own Draft (or other status).
Map<String, dynamic> myAdvanceDetailsJson({
  int id = 105,
  String status = 'DRAFT',
}) => {
  'id': id,
  'employee': 'TCL10125',
  'employee_name': 'Ahsanul',
  'employee_full_name': 'Ahsanul Amin Shanto',
  'advance_amount': '5000.00',
  'advance_date': '2026-10-12',
  'recovery_start_period': 26,
  'recovery_period_name': 'November 2026',
  'recovery_installments': 2,
  'installment_amount': '2500.00',
  'total_recovered': '0.00',
  'remaining_balance': '5000.00',
  'status': status,
  'reason': 'Personal financial requirements',
  'remarks': '',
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
  'can_mark_as_paid': false,
};

/// Serves canned responses and records what it was asked.
class FakeMyAdvanceRepository implements MyAdvanceRepository {
  Map<String, dynamic> portfolio;
  Map<String, dynamic> details;

  Object? portfolioError;
  Object? detailsError;
  Object? mutationError;

  int portfolioCalls = 0;
  int detailsCalls = 0;
  final List<Map<String, dynamic>> createCalls = [];
  final List<({int id, Map<String, dynamic> data})> updateCalls = [];
  final List<int> submitCalls = [];
  final List<int> deleteCalls = [];

  /// The employee ids / company ids the pay periods were requested with.
  final List<int> payPeriodCompanyIds = [];

  /// Pay periods served by [fetchPayPeriods]; id 38 has an approved payroll.
  List<SalaryAdvancePayPeriodModel> payPeriods = [
    SalaryAdvancePayPeriodModel(id: 37, periodName: 'July 2027'),
    SalaryAdvancePayPeriodModel(
      id: 38,
      periodName: 'August 2027',
      approvedPayrollRunId: 14,
    ),
  ];

  int createdId = 205;

  FakeMyAdvanceRepository({
    Map<String, dynamic>? portfolio,
    Map<String, dynamic>? details,
  }) : portfolio = portfolio ?? portfolioJson(),
       details = details ?? myAdvanceDetailsJson();

  @override
  Future<MyAdvancePortfolio> fetchPortfolio() async {
    portfolioCalls++;
    if (portfolioError != null) throw portfolioError!;
    return MyAdvancePortfolio.fromJson(portfolio);
  }

  @override
  Future<SalaryAdvanceUtilsResponse> fetchPayPeriods({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    payPeriodCompanyIds.add(companyId);
    return SalaryAdvanceUtilsResponse(
      companies: const [],
      status: const {},
      payPeriods: UtilsPaginatedList(
        count: payPeriods.length,
        next: null,
        results: payPeriods,
      ),
    );
  }

  @override
  Future<SalaryAdvanceDetailModel> fetchDetails(int id) async {
    detailsCalls++;
    if (detailsError != null) throw detailsError!;
    return SalaryAdvanceDetailModel.fromJson(details);
  }

  @override
  Future<SalaryAdvanceDetailModel> createAdvance(
    Map<String, dynamic> data,
  ) async {
    createCalls.add(data);
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceDetailModel.fromJson(
      myAdvanceDetailsJson(id: createdId),
    );
  }

  @override
  Future<SalaryAdvanceDetailModel> updateAdvance(
    int id,
    Map<String, dynamic> data,
  ) async {
    updateCalls.add((id: id, data: data));
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceDetailModel.fromJson(details);
  }

  @override
  Future<SalaryAdvanceDetailModel> submitAdvance(int id) async {
    submitCalls.add(id);
    if (mutationError != null) throw mutationError!;
    return SalaryAdvanceDetailModel.fromJson(details);
  }

  @override
  Future<void> deleteAdvance(int id) async {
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

ApiException apiError(String message, {int status = 400}) =>
    ApiException(statusCode: status, message: message);

class _FakePermissionsRepository implements PermissionsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Answers every permission check from [denied]: anything not named is allowed.
/// The feature data counts as loaded so `AppShell` renders its child.
class FakePermissionsProvider extends PermissionsProvider {
  final Set<String> denied;

  FakePermissionsProvider({this.denied = const {}})
    : super(repository: _FakePermissionsRepository());

  @override
  String? get loadedUserId => 'tester';

  @override
  DataUiStatus get featureDataUiStatus => DataUiStatus.loaded;

  @override
  Future<void> ensureLoaded({
    required bool isSuperUser,
    required String userId,
    bool force = false,
  }) async {}

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed: !denied.contains(request.action),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

/// Enough of [AuthProvider] for `AppShell`, which only reads the current user.
class FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
