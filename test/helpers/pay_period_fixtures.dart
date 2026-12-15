import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/payroll/pay_period_models.dart';
import 'package:nexora/repositories/payrollRepositories/pay_period_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException apiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<PayPeriodCompany> payPeriodCompanies = [
  PayPeriodCompany(id: 7, name: 'Tanvir Constructions', shortName: 'TCL'),
  PayPeriodCompany(id: 8, name: 'Tanvir Textiles', shortName: 'TTL'),
];

/// The utils `status` choices, as `dict(STATUS_CHOICES)` serialises.
const Map<String, String> payPeriodStatusChoices = {
  'OPEN': 'Open',
  'PROCESSING': 'Processing',
  'CLOSED': 'Closed',
  'FINALIZED': 'Finalized',
};

AuditHistoryByIdResponse<PayPeriodHistoryByIdData> emptyPayPeriodHistory(
  int pk,
) => AuditHistoryByIdResponse.fromJson(
  json: {
    'model_name': 'PayPeriod',
    'record_id': '$pk',
    'total_changes': 0,
    'history': <dynamic>[],
  },
  moduleDataParser: PayPeriodHistoryByIdData.fromJson,
);

// ── List rows ────────────────────────────────────────────────────────────────

/// One period, in the shape `fetch/` sends it.
Map<String, dynamic> payPeriodJson({
  required int id,
  String name = 'January 2026',
  String start = '2026-01-01',
  String end = '2026-01-31',
  String payment = '2026-02-05',
  String status = 'OPEN',
  int days = 31,
  bool canDelete = true,
  int companyId = 7,
  String companyName = 'Tanvir Constructions',
}) => {
  'id': id,
  'company': companyId,
  'company_name': companyName,
  'company_short_name': 'TCL',
  'period_name': name,
  'start_date': start,
  'end_date': end,
  'payment_date': payment,
  'status': status,
  'days_count': days,
  'created_at': '2026-01-01T09:30:00+06:00',
  'updated_at': '2026-01-05T14:00:00+06:00',
  'can_delete': canDelete,
};

PayPeriodModel payPeriod({
  required int id,
  String name = 'January 2026',
  String start = '2026-01-01',
  String end = '2026-01-31',
  String payment = '2026-02-05',
  String status = 'OPEN',
  int days = 31,
  bool canDelete = true,
}) => PayPeriodModel.fromJson(
  payPeriodJson(
    id: id,
    name: name,
    start: start,
    end: end,
    payment: payment,
    status: status,
    days: days,
    canDelete: canDelete,
  ),
);

/// Newest first: an open period, one being processed and a finalized one (the
/// last two can no longer be deleted).
List<PayPeriodModel> defaultPayPeriods() => [
  payPeriod(
    id: 3,
    name: 'March 2026',
    start: '2026-03-01',
    end: '2026-03-31',
    payment: '2026-04-05',
  ),
  payPeriod(
    id: 2,
    name: 'February 2026',
    start: '2026-02-01',
    end: '2026-02-28',
    payment: '2026-03-05',
    status: 'PROCESSING',
    days: 28,
    canDelete: false,
  ),
  payPeriod(id: 1, status: 'FINALIZED', canDelete: false),
];

/// The full serializer `fetch-pay-period/` answers.
Map<String, dynamic> payPeriodDetailJson({
  required int id,
  String name = 'January 2026',
  String status = 'FINALIZED',
}) => {
  ...(payPeriodJson(id: id, name: name, status: status)..remove('days_count')),
  // Midday UTC, so the calendar day is the same in every realistic time zone.
  'payroll_processed_date': '2026-02-01T12:00:00+00:00',
  'payroll_finalized_date': '2026-02-03T12:00:00+00:00',
};

// ── Dashboard ────────────────────────────────────────────────────────────────

Map<String, dynamic> payPeriodRunJson({
  required int id,
  String name = 'January Run',
  String status = 'APPROVED',
  String variant = 'primary',
  List<Map<String, dynamic>> locations = const [
    {'id': 1, 'name': 'Head Office', 'short_name': 'HO'},
  ],
  int employees = 40,
  String gross = '500000.00',
  String deductions = '60000.00',
  String net = '440000.00',
}) => {
  'id': id,
  'run_name': name,
  'status': status,
  'status_variant': variant,
  'locations': locations,
  'total_employees': employees,
  'total_gross_pay': gross,
  'total_deductions': deductions,
  'total_net_pay': net,
  'created_at': '2026-02-01T09:00:00+06:00',
  'can_calculate': false,
};

/// What `pay-periods/{pk}/dashboard/` sends for a period with two live runs, a
/// draft one and money partly out.
Map<String, dynamic> payPeriodDashboardJson({
  int id = 3,
  String name = 'March 2026',
  String status = 'PROCESSING',
  List<Map<String, dynamic>>? runs,
  List<Map<String, dynamic>>? alerts,
  List<Map<String, dynamic>>? disbursement,
}) => {
  'pay_period': {
    'id': id,
    'name': name,
    'start_date': '2026-03-01',
    'end_date': '2026-03-31',
    'payment_date': '2026-04-05',
    'status': status,
    'status_variant': 'secondary',
    'payroll_processed_date': '2026-04-01T12:00:00+00:00',
    'payroll_finalized_date': null,
    'company': {'id': 7, 'name': 'Tanvir Constructions'},
  },
  'as_of': '2026-04-10',
  'kpis': {
    'employee_count': 60,
    'run_count': 3,
    'gross_pay': '750000.00',
    'total_deductions': '90000.00',
    'net_pay': '660000.00',
    'paid_count': 25,
    'paid_amount': '250000.00',
    'unpaid_count': 35,
    'unpaid_amount': '410000.00',
    'disbursement_rate': 37.9,
    'outstanding_raised': '12000.00',
    'outstanding_recovered': '3500.00',
  },
  'runs':
      runs ??
      [
        payPeriodRunJson(id: 10, name: 'March HO Run'),
        payPeriodRunJson(
          id: 11,
          name: 'March Plant Run',
          status: 'CALCULATED',
          variant: 'info',
          locations: const [
            {'id': 2, 'name': 'Plant Two', 'short_name': null},
          ],
          employees: 20,
          gross: '250000.00',
          deductions: '30000.00',
          net: '220000.00',
        ),
        payPeriodRunJson(
          id: 12,
          name: 'March Draft',
          status: 'DRAFT',
          variant: 'secondary',
          locations: const [],
          employees: 0,
          gross: '0.00',
          deductions: '0.00',
          net: '0.00',
        ),
      ],
  'deductions': [
    {
      'family': 'tax_deductions',
      'label': 'Tax',
      'total': '40000.00',
      'items': [
        {'label': 'Income Tax', 'value': '40000.00'},
      ],
    },
    {
      'family': 'loan_deductions',
      'label': 'Loan Recovery',
      'total': '50000.00',
      'items': <dynamic>[],
    },
  ],
  'earnings': [
    {'label': 'Base Salary', 'value': '600000.00'},
    {'label': 'Allowances', 'value': '100000.00'},
    {'label': 'Overtime', 'value': '30000.00'},
    {'label': 'Bonuses', 'value': '20000.00'},
  ],
  'by_location': [
    {'label': 'HO', 'count': 40, 'value': '440000.00', 'gross': '500000.00'},
    {
      'label': 'Plant Two',
      'count': 20,
      'value': '220000.00',
      'gross': '250000.00',
    },
  ],
  'by_department': [
    {
      'label': 'Accounts',
      'count': 10,
      'value': '150000.00',
      'gross': '170000.00',
    },
  ],
  'disbursement':
      disbursement ??
      [
        {
          'label': 'HO',
          'paid': 25,
          'unpaid': 15,
          'paid_amount': '250000.00',
          'unpaid_amount': '190000.00',
        },
        {
          'label': 'Plant Two',
          'paid': 0,
          'unpaid': 20,
          'paid_amount': '0.00',
          'unpaid_amount': '220000.00',
        },
      ],
  'recovery': {
    'loan_due': '18000.00',
    'loan_count': 4,
    'advance_due': '7500.00',
    'advance_count': 2,
  },
  'alerts':
      alerts ??
      [
        {
          'level': 'warning',
          'message':
              '1 run(s) in this period have not been calculated: March Draft.',
          'action': 'calculate',
        },
        {
          'level': 'danger',
          'message': 'No future pay periods exist for this company.',
          'action': 'generate_periods',
        },
      ],
};

// ── Fake repository ──────────────────────────────────────────────────────────

class FakePayPeriodRepository extends Fake implements PayPeriodRepository {
  List<PayPeriodModel> periods;
  List<PayPeriodCompany> companies;
  Map<String, dynamic> dashboardJson;

  FakePayPeriodRepository({
    List<PayPeriodModel>? periods,
    this.companies = payPeriodCompanies,
    Map<String, dynamic>? dashboardJson,
  }) : periods = periods ?? defaultPayPeriods(),
       dashboardJson = dashboardJson ?? payPeriodDashboardJson();

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> created = [];
  final List<({int id, Map<String, dynamic> data})> updated = [];
  final List<int> deleted = [];
  final List<Map<String, dynamic>> generated = [];
  final List<({List<int> ids, String status})> bulkUpdates = [];
  final List<int> detailRequests = [];
  final List<int> dashboardRequests = [];
  final List<int> historyRequests = [];

  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailError;
  ApiException? dashboardError;

  /// How many periods `generatePeriods` reports as created.
  int generateCreates = 12;

  /// When true, a list call waits for the test to complete it (see [pending]),
  /// so answers can be delivered out of order.
  bool deferList = false;
  final List<Completer<PayPeriodListResponse>> pending = [];

  PayPeriodListResponse page(int page, int pageSize) {
    final totalPages = periods.isEmpty ? 1 : (periods.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    return PayPeriodListResponse(
      count: periods.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: start >= periods.length
          ? <PayPeriodModel>[]
          : periods.skip(start).take(pageSize).toList(),
    );
  }

  @override
  Future<PayPeriodUtils> fetchUtils() async {
    final error = utilsError;
    if (error != null) throw error;
    return PayPeriodUtils.fromJson({
      'companies': [
        for (final c in companies)
          {'id': c.id, 'name': c.name, 'short_name': c.shortName},
      ],
      'status': payPeriodStatusChoices,
    });
  }

  @override
  Future<PayPeriodListResponse> fetchPayPeriods({
    required int companyId,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    if (deferList) {
      final completer = Completer<PayPeriodListResponse>();
      pending.add(completer);
      return completer.future;
    }
    return Future.value(this.page(page ?? 1, pageSize));
  }

  @override
  Future<PayPeriodDetail> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailError;
    if (error != null) throw error;
    return PayPeriodDetail.fromJson(payPeriodDetailJson(id: pk));
  }

  @override
  Future<PayPeriodDashboard> fetchDashboard(int pk) async {
    dashboardRequests.add(pk);
    final error = dashboardError;
    if (error != null) throw error;
    return PayPeriodDashboard.fromJson(dashboardJson);
  }

  @override
  Future<PayPeriodDetail> createPayPeriod(Map<String, dynamic> data) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return PayPeriodDetail.fromJson(
      payPeriodDetailJson(id: 100 + created.length),
    );
  }

  @override
  Future<PayPeriodDetail> updatePayPeriod(
    int pk,
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return PayPeriodDetail.fromJson(payPeriodDetailJson(id: pk));
  }

  @override
  Future<void> deletePayPeriod(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    periods = periods.where((p) => p.id != pk).toList();
  }

  @override
  Future<PayPeriodGenerateResult> generatePeriods(
    Map<String, dynamic> data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    generated.add(data);
    return PayPeriodGenerateResult(
      message: 'Generated $generateCreates pay periods',
      createdCount: generateCreates,
    );
  }

  @override
  Future<PayPeriodBulkStatusResult> bulkStatusUpdate({
    required List<int> periodIds,
    required String status,
  }) async {
    final error = mutationError;
    if (error != null) throw error;
    bulkUpdates.add((ids: periodIds, status: status));
    return PayPeriodBulkStatusResult(
      message: 'Updated ${periodIds.length} pay periods',
      updatedCount: periodIds.length,
    );
  }

  @override
  Future<AuditHistoryByIdResponse<PayPeriodHistoryByIdData>> fetchHistoryById(
    int pk,
  ) async {
    historyRequests.add(pk);
    return emptyPayPeriodHistory(pk);
  }
}
