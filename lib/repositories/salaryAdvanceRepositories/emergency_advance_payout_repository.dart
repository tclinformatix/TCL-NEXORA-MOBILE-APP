import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'salary_advance_repository_base.dart';

/// HTTP client for Emergency Advance & Early Payouts
/// (`/api/service_payroll/emergency-advance-payouts/`, HRM backend).
///
/// A request is recorded first (`create/`, which moves no money) and resolved
/// afterwards, from its own page, through payroll disbursement
/// (`{id}/resolve/payroll/`) or a salary advance (`{id}/resolve/advance/`). The
/// backend answers every write with the saved record through its detail
/// serializer, so create / update / both resolve actions return an
/// [EmergencyAdvancePayoutDetail]. Refusals are 400s whose `error` text says what
/// to fix, thrown as [ApiException].
class EmergencyAdvancePayoutRepository extends SalaryAdvanceRepositoryBase {
  EmergencyAdvancePayoutRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  static String _amountParam(double amount) => amount.toStringAsFixed(2);

  /// `utils/?static=true` — companies, and the status / route / next-step
  /// choices the list filters offer.
  Future<EmergencyAdvanceStaticUtils> fetchStaticUtils() async {
    return EmergencyAdvanceStaticUtils.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutUtils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch emergency advance filters',
      ),
    );
  }

  /// `utils/?company_id=…&employee=true&pay_period=true` — page one of both
  /// company-scoped lists in a single call, for the filter drawer.
  Future<EmergencyAdvanceScopedOptions> fetchScopedOptions({
    required int companyId,
  }) async {
    return EmergencyAdvanceScopedOptions.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutUtils,
        queryParams: {
          'company_id': companyId,
          'employee': true,
          'pay_period': true,
        },
        failureMessage: 'Failed to fetch employees and pay periods',
      ),
    );
  }

  /// `utils/?company_id=…&employee=true` — one page of the company's active
  /// employees. [pageParams] is the previous page's
  /// `UtilsPaginatedList.nextPageQueryParams`, merged in verbatim.
  Future<UtilsPaginatedList<EmergencyAdvanceEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.emergencyAdvancePayoutUtils,
      queryParams: {
        'company_id': companyId,
        'employee': true,
        if (search != null && search.isNotEmpty) 'employee_search': search,
        ...?pageParams,
      },
      failureMessage: 'Failed to fetch employees',
    );
    return parseEmergencyAdvanceEmployees(json) ?? UtilsPaginatedList.initial();
  }

  /// `utils/?company_id=…&pay_period=true` — one page of the company's pay
  /// periods, newest first.
  ///
  /// With [employeeId] the create form's variant is asked for
  /// (`scope=create&employee_id=…`): only periods a record can still be raised
  /// against, each carrying that employee's payroll status for it. Without it,
  /// every period is returned (the list filter filters history).
  Future<UtilsPaginatedList<EmergencyAdvancePayPeriodOption>> fetchPayPeriods({
    required int companyId,
    String? employeeId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.emergencyAdvancePayoutUtils,
      queryParams: {
        'company_id': companyId,
        'pay_period': true,
        if (employeeId != null) ...{
          'employee_id': employeeId,
          'scope': 'create',
        },
        if (search != null && search.isNotEmpty) 'pay_period_search': search,
        ...?pageParams,
      },
      failureMessage: 'Failed to fetch pay periods',
    );
    return parseEmergencyAdvancePayPeriods(json) ??
        UtilsPaginatedList.initial();
  }

  /// `employee-context/` — the employee's last salary payment, last advance and
  /// open requests.
  Future<EmergencyAdvanceEmployeeContext> fetchEmployeeContext({
    required int companyId,
    required String employeeId,
  }) async {
    return EmergencyAdvanceEmployeeContext.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutEmployeeContext,
        queryParams: {'company_id': companyId, 'employee_id': employeeId},
        failureMessage: 'Failed to fetch the employee summary',
      ),
    );
  }

  /// `creation-state/` — what may be recorded for this employee and pay period:
  /// which flow will resolve it, how much that flow can pay, and why nothing can
  /// be recorded when that is so. [recordId] is the record being edited, so that
  /// it does not block the period itself.
  Future<EmergencyAdvanceCreationState> fetchCreationState({
    required int companyId,
    required String employeeId,
    required int payPeriodId,
    int? recordId,
  }) async {
    return EmergencyAdvanceCreationState.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutCreationState,
        queryParams: {
          'company_id': companyId,
          'employee_id': employeeId,
          'pay_period_id': payPeriodId,
          'record_id': ?recordId,
        },
        failureMessage: 'Failed to read the payroll for this period',
      ),
    );
  }

  /// `fetch-all/` — newest first. [status] and [nextAction] are exact keys;
  /// [route] is a `resolution_route` key.
  Future<EmergencyAdvancePayoutListResponse> fetchRecords({
    required int companyId,
    String? employeeId,
    int? payPeriodId,
    String? status,
    String? route,
    String? nextAction,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return EmergencyAdvancePayoutListResponse.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutFetch,
        queryParams: {
          'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          'pay_period_id': ?payPeriodId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (route != null && route.isNotEmpty) 'route': route,
          if (nextAction != null && nextAction.isNotEmpty)
            'next_action': nextAction,
          if (search != null && search.isNotEmpty) 'search': search,
          'page': ?page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch emergency advances',
        cancelToken: cancelToken,
      ),
    );
  }

  /// `summary/` — the KPI counts across the list's filters. The server ignores
  /// the status and next-step filters here, so only the others are taken.
  Future<EmergencyAdvanceSummary> fetchSummary({
    required int companyId,
    String? employeeId,
    int? payPeriodId,
    String? route,
    String? search,
  }) async {
    return EmergencyAdvanceSummary.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutSummary,
        queryParams: {
          'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          'pay_period_id': ?payPeriodId,
          if (route != null && route.isNotEmpty) 'route': route,
          if (search != null && search.isNotEmpty) 'search': search,
        },
        failureMessage: 'Failed to fetch the emergency advance summary',
      ),
    );
  }

  /// `{id}/fetch/` — the record, its resolution (where it stands and the next
  /// step) and its event trail. The server also brings the record up to date
  /// with the payroll / advance it is linked to on every open.
  Future<EmergencyAdvancePayoutDetail> fetchDetail(int id) async {
    return EmergencyAdvancePayoutDetail.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutDetail(id.toString()),
        failureMessage: 'Failed to fetch emergency advance details',
      ),
    );
  }

  /// `create/` — records the request. Nothing is paid or posted: it starts
  /// `UNRESOLVED`, and the flow that will resolve it is the server's choice (see
  /// [fetchCreationState]). The amount is held to that flow's maximum.
  Future<EmergencyAdvancePayoutDetail> create({
    required int companyId,
    required String employeeId,
    required int payPeriodId,
    required double amount,
    required String reason,
    String remarks = '',
    bool acknowledgeOverCap = false,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutCreate,
      data: {
        'company_id': companyId,
        'employee': employeeId,
        'pay_period': payPeriodId,
        'amount': _amountParam(amount),
        'reason': reason,
        'remarks': remarks,
        // An amount above the predicted maximum is refused without it.
        if (acknowledgeOverCap) 'acknowledge_over_cap': true,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvancePayoutDetail.fromJson(
      decodeOrThrow(response, 'Failed to record the emergency advance'),
    );
  }

  /// `bulk-create/?preview=true` — checks every row and answers what each would
  /// become (route, suggested amount, predicted maximum, warnings, or why it
  /// cannot be recorded) without saving anything.
  Future<EmergencyAdvanceBulkPreview> previewBulkCreate({
    required int companyId,
    required String reason,
    required List<EmergencyAdvanceBulkRow> rows,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutBulkCreate,
      queryParams: const {'preview': 'true'},
      data: _bulkBody(companyId, reason, rows),
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvanceBulkPreview.fromJson(
      decodeOrThrow(response, 'Failed to check the requests'),
    );
  }

  /// `bulk-create/` — records every row, or none: any row that fails is named by
  /// index in the refusal's `details['rows']` (see
  /// [EmergencyAdvanceBulkRowError.byIndexFrom]) and nothing is saved.
  Future<EmergencyAdvanceBulkResult> bulkCreate({
    required int companyId,
    required String reason,
    required List<EmergencyAdvanceBulkRow> rows,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutBulkCreate,
      data: _bulkBody(companyId, reason, rows),
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvanceBulkResult.fromJson(
      decodeOrThrow(response, 'Failed to record the requests'),
    );
  }

  Map<String, dynamic> _bulkBody(
    int companyId,
    String reason,
    List<EmergencyAdvanceBulkRow> rows,
  ) => {
    'company_id': companyId,
    'reason': reason,
    'rows': [for (final row in rows) row.toJson()],
  };

  /// `{id}/resolve/payroll/` — pays the record from the employee's approved
  /// payroll (the amount the resolution's `pay_amount` names), through payroll's
  /// own mark-as-paid, which posts the accounting voucher first.
  ///
  /// [payment] is the pay window's `{payment_date, disbursement}`. Without it
  /// the company's disbursement settings decide the method and accounts and
  /// the payment is dated today; the payslip e-mail defaults to on. Nothing is
  /// paid when this throws.
  Future<EmergencyAdvancePayoutDetail> resolveViaPayroll(
    int id, {
    Map<String, dynamic>? payment,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutResolvePayroll(id.toString()),
      data: payment ?? const <String, dynamic>{},
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvancePayoutDetail.fromJson(
      decodeOrThrow(response, 'Failed to pay from payroll'),
    );
  }

  /// `{id}/resolve/advance/` — raises the salary advance that will resolve the
  /// record, repaid in full from the record's pay period. With [submitNow] it is
  /// also sent for approval; if that step alone fails the advance stays as a
  /// linked draft and the answer's `submitError` says why.
  Future<EmergencyAdvancePayoutDetail> startAdvance(
    int id, {
    required double amount,
    String remarks = '',
    bool submitNow = true,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutResolveAdvance(id.toString()),
      data: {
        'amount': _amountParam(amount),
        'remarks': remarks,
        'submit_now': submitNow,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvancePayoutDetail.fromJson(
      decodeOrThrow(response, 'Failed to raise the salary advance'),
    );
  }

  /// `bulk-resolution/` — each record's live state, brought up to date: what a
  /// bulk action on the list acts on, so it never works from a stale row.
  Future<EmergencyAdvanceBulkResolution> fetchBulkResolution({
    required int companyId,
    required List<int> ids,
  }) async {
    return EmergencyAdvanceBulkResolution.fromJson(
      await getJson(
        ApiEndpoints.emergencyAdvancePayoutBulkResolution,
        queryParams: {'company_id': companyId, 'ids': ids.join(',')},
        failureMessage: 'Could not load the selected requests.',
      ),
    );
  }

  /// `bulk-resolve/payroll/` — pays several records of **one** payroll run on
  /// one voucher. [payment] is the pay window's `{payment_date, amounts,
  /// disbursement}`. All or nothing: a refusal pays nobody, and names the
  /// records at fault in its `details['rows']` (`[{id, error}]`).
  Future<EmergencyAdvanceBulkPayment> bulkResolveViaPayroll({
    required List<int> ids,
    required Map<String, dynamic> payment,
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutBulkResolvePayroll,
      data: {...payment, 'ids': ids},
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvanceBulkPayment.fromJson(
      decodeOrThrow(
        response,
        'The payment did not go through. Nothing was paid.',
      ),
    );
  }

  /// `bulk-resolve/advance/` — raises (and approves) the advances of several
  /// records. Each is raised or refused on its own.
  Future<EmergencyAdvanceBulkRaiseResult> bulkStartAdvance({
    required List<({int id, double amount})> items,
    String remarks = '',
  }) async {
    final response = await apiService.post(
      ApiEndpoints.emergencyAdvancePayoutBulkResolveAdvance,
      data: {
        'items': [
          for (final item in items)
            {'id': item.id, 'amount': _amountParam(item.amount)},
        ],
        'remarks': remarks,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvanceBulkRaiseResult.fromJson(
      decodeOrThrow(
        response,
        'Could not raise the advances. Nothing was raised.',
      ),
    );
  }

  /// `{id}/update/` — only an unresolved record with no advance in progress can
  /// be edited. Fields left out are untouched, so send only what changed: a sent
  /// amount is re-checked against what the record's flow can pay today.
  ///
  /// [payPeriodId] moves the record to another period, where it is checked as a
  /// new one would be. Send [amount] with it: without one the server takes that
  /// period's suggested amount.
  Future<EmergencyAdvancePayoutDetail> update(
    int id, {
    int? payPeriodId,
    double? amount,
    String? reason,
    String? remarks,
    bool acknowledgeOverCap = false,
  }) async {
    final response = await apiService.patch(
      ApiEndpoints.emergencyAdvancePayoutUpdate(id.toString()),
      data: {
        'pay_period': ?payPeriodId,
        if (amount != null) 'amount': _amountParam(amount),
        // Needed for an amount above the predicted maximum.
        if (amount != null && acknowledgeOverCap) 'acknowledge_over_cap': true,
        'reason': ?reason,
        'remarks': ?remarks,
      },
      requiresAuth: true,
      backend: backend,
    );
    return EmergencyAdvancePayoutDetail.fromJson(
      decodeOrThrow(response, 'Failed to update the emergency advance'),
    );
  }

  /// `{id}/delete/` — only an unresolved record with no advance in progress can
  /// be deleted. Answers 200 with `{"id": <deleted id>}`.
  Future<void> delete(int id) async {
    final response = await apiService.delete(
      ApiEndpoints.emergencyAdvancePayoutDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decodeOrThrow(response, 'Failed to delete the emergency advance');
  }

  /// `{id}/history/` — the audit trail of one record. The module data reuses the
  /// early-payout parser: it only needs the model name and an employee name.
  Future<AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    final response = await apiService.get(
      ApiEndpoints.emergencyAdvancePayoutHistoryById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: status,
          message: 'Invalid emergency advance history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: EarlyPayoutHistoryByIdData.fromJson,
      );
    }
    throw ApiException(
      statusCode: status,
      message:
          apiService.extractMessage(decoded) ??
          'Failed to fetch emergency advance history',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
