import '../utils_paginated_list_model.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

Map<String, String> _stringMapFromJson(dynamic raw) {
  if (raw is! Map) return const {};
  return raw.map(
    (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
  );
}

/// A key/label pair for the fixed `status` label map the utils endpoint
/// returns.
class SalaryAdvanceStatusOption {
  final String key;
  final String label;

  SalaryAdvanceStatusOption({required this.key, required this.label});
}

List<SalaryAdvanceStatusOption> salaryAdvanceStatusOptionsFromMap(
  Map<String, String> map,
) {
  return map.entries
      .map((e) => SalaryAdvanceStatusOption(key: e.key, label: e.value))
      .toList(growable: false);
}

// ── Utils Models ──────────────────────────────────────────────────────────────

class SalaryAdvanceCompanyModel {
  final int id;
  final String name;
  final String? shortName;
  final String? status;

  SalaryAdvanceCompanyModel({
    required this.id,
    required this.name,
    this.shortName,
    this.status,
  });

  factory SalaryAdvanceCompanyModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
      shortName: json['short_name']?.toString(),
      status: json['status']?.toString(),
    );
  }
}

List<SalaryAdvanceCompanyModel> _companiesFromJson(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(SalaryAdvanceCompanyModel.fromJson)
      .toList(growable: false);
}

/// Employee option from the utils `employee=true` flag.
///
/// These entries carry no numeric `id` — only the string `employee_id`
/// (e.g. "TCL10126"), which is also what the create payload's `employee`
/// field and the list/detail responses' `employee_id` field hold.
class SalaryAdvanceEmployeeOptionModel {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String? departmentName;
  final String? designationName;

  SalaryAdvanceEmployeeOptionModel({
    required this.employeeId,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    this.departmentName,
    this.designationName,
  });

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((p) => p.trim().isNotEmpty).join(' ');

  factory SalaryAdvanceEmployeeOptionModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceEmployeeOptionModel(
      employeeId: json['employee_id'] as String? ?? '',
      firstName: json['employee_first_name'] as String? ?? '',
      middleName: json['employee_middle_name'] as String? ?? '',
      lastName: json['employee_last_name'] as String? ?? '',
      departmentName: json['employee_department__name']?.toString(),
      designationName: json['employee_designation__title']?.toString(),
    );
  }
}

class SalaryAdvancePayPeriodModel {
  final int id;
  final String periodName;
  final DateTime? startDate;
  final DateTime? endDate;

  /// Only sent when the utils request carried an `employee_id`: the id of the
  /// employee's APPROVED (not yet paid) payroll run for this period. Non-null
  /// means salary for the period is already computed, so an advance can't be
  /// raised against it — the form says so and points to an early payout.
  final int? approvedPayrollRunId;

  SalaryAdvancePayPeriodModel({
    required this.id,
    required this.periodName,
    this.startDate,
    this.endDate,
    this.approvedPayrollRunId,
  });

  factory SalaryAdvancePayPeriodModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvancePayPeriodModel(
      id: _asInt(json['id']),
      periodName: json['period_name'] as String? ?? '',
      startDate: json['start_date'] == null
          ? null
          : DateTime.tryParse(json['start_date'].toString()),
      endDate: json['end_date'] == null
          ? null
          : DateTime.tryParse(json['end_date'].toString()),
      approvedPayrollRunId: json['approved_payroll_run_id'] == null
          ? null
          : _asInt(json['approved_payroll_run_id']),
    );
  }
}

// ── Importable Emergency Records (create modal) ───────────────────────────────

/// A `NOT_MIGRATED` Emergency Advance placeholder from
/// `GET /salary-advances/importable-emergency-records/`. Importing one sends
/// its [id] as `source_emergency_record` with the create payload; the backend
/// copies nothing from it, so the form prefill is purely a convenience.
class SalaryAdvanceEmergencyRecordModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final int payPeriodId;
  final String payPeriodName;
  final String amount;
  final String reason;
  final String remarks;

  /// Payroll for the period is already calculated, so the record is stale
  /// against it — the web picker shows a warning icon.
  final bool hasSyncIssue;
  final DateTime? createdAt;

  SalaryAdvanceEmergencyRecordModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.payPeriodId,
    required this.payPeriodName,
    required this.amount,
    required this.reason,
    required this.remarks,
    required this.hasSyncIssue,
    this.createdAt,
  });

  factory SalaryAdvanceEmergencyRecordModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryAdvanceEmergencyRecordModel(
      id: _asInt(json['id']),
      employeeId: json['employee_id']?.toString() ?? '',
      employeeName: json['employee_name']?.toString() ?? '',
      payPeriodId: _asInt(json['pay_period']),
      payPeriodName: json['pay_period_name']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0',
      reason: json['reason']?.toString() ?? '',
      remarks: json['remarks']?.toString() ?? '',
      hasSyncIssue: json['has_sync_issue'] as bool? ?? false,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
    );
  }
}

// ── Pay Period Detail (company-statistics) ────────────────────────────────────

class SalaryAdvanceStatsEmployeeModel {
  final String employeeId;
  final String fullName;
  final String department;
  final String designation;
  final String location;

  SalaryAdvanceStatsEmployeeModel({
    required this.employeeId,
    required this.fullName,
    required this.department,
    required this.designation,
    required this.location,
  });

  factory SalaryAdvanceStatsEmployeeModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceStatsEmployeeModel(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      department: json['department']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
    );
  }
}

/// One advance's line in the Pay Period Detail table. Which pair of amounts is
/// filled depends on the period's `is_processed`: expected / remaining-after
/// before payroll is posted, recovered / balance-after once it is.
class SalaryAdvancePayPeriodStatEntry {
  final SalaryAdvanceStatsEmployeeModel employee;
  final int advanceId;
  final String amount;
  final String balance;

  SalaryAdvancePayPeriodStatEntry({
    required this.employee,
    required this.advanceId,
    required this.amount,
    required this.balance,
  });

  factory SalaryAdvancePayPeriodStatEntry.fromJson(
    Map<String, dynamic> json, {
    required bool isProcessed,
  }) {
    final employee = json['employee'];
    return SalaryAdvancePayPeriodStatEntry(
      employee: SalaryAdvanceStatsEmployeeModel.fromJson(
        employee is Map<String, dynamic> ? employee : const {},
      ),
      advanceId: _asInt(json['advance_id']),
      amount:
          (isProcessed ? json['amount_recovered'] : json['expected_amount'])
              ?.toString() ??
          '0',
      balance:
          (isProcessed ? json['balance_after'] : json['remaining_after'])
              ?.toString() ??
          '0',
    );
  }
}

class SalaryAdvancePayPeriodStatistics {
  final int id;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool isProcessed;
  final List<SalaryAdvancePayPeriodStatEntry> entries;

  SalaryAdvancePayPeriodStatistics({
    required this.id,
    required this.name,
    this.startDate,
    this.endDate,
    required this.isProcessed,
    required this.entries,
  });

  /// `null` when the response has no `pay_period` (no pay period was sent).
  static SalaryAdvancePayPeriodStatistics? tryParse(dynamic json) {
    if (json is! Map<String, dynamic>) return null;
    final isProcessed = json['is_processed'] as bool? ?? false;
    final rawEntries = json['entries'] as List<dynamic>? ?? const [];
    return SalaryAdvancePayPeriodStatistics(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      startDate: DateTime.tryParse(json['start_date']?.toString() ?? ''),
      endDate: DateTime.tryParse(json['end_date']?.toString() ?? ''),
      isProcessed: isProcessed,
      entries: rawEntries
          .whereType<Map<String, dynamic>>()
          .map(
            (e) => SalaryAdvancePayPeriodStatEntry.fromJson(
              e,
              isProcessed: isProcessed,
            ),
          )
          .toList(growable: false),
    );
  }
}

/// Response of `GET /salary-advances/utils/`. Each field is only populated
/// when its corresponding query-param flag was requested.
class SalaryAdvanceUtilsResponse {
  final List<SalaryAdvanceCompanyModel> companies;
  final Map<String, String> status;
  final UtilsPaginatedList<SalaryAdvanceEmployeeOptionModel>? employees;
  final UtilsPaginatedList<SalaryAdvancePayPeriodModel>? payPeriods;

  SalaryAdvanceUtilsResponse({
    required this.companies,
    required this.status,
    this.employees,
    this.payPeriods,
  });

  factory SalaryAdvanceUtilsResponse.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceUtilsResponse(
      companies: _companiesFromJson(json['companies']),
      status: _stringMapFromJson(json['status']),
      employees: json['employees'] != null
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              SalaryAdvanceEmployeeOptionModel.fromJson,
            )
          : null,
      payPeriods: json['payperiods'] != null
          ? UtilsPaginatedList.fromJson(
              json['payperiods'],
              SalaryAdvancePayPeriodModel.fromJson,
            )
          : null,
    );
  }
}

// ── List Model ────────────────────────────────────────────────────────────────

class SalaryAdvanceListItemModel {
  final int id;
  final String employeeId;
  final String employeeName;
  final String advanceAmount;
  final String installmentAmount;
  final DateTime? advanceDate;
  final String recoveryPeriodName;
  final int recoveryInstallments;
  final String totalRecovered;
  final String remainingBalance;
  final String status;
  final bool canDelete;
  final DateTime? createdAt;

  SalaryAdvanceListItemModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.advanceAmount,
    required this.installmentAmount,
    this.advanceDate,
    required this.recoveryPeriodName,
    required this.recoveryInstallments,
    required this.totalRecovered,
    required this.remainingBalance,
    required this.status,
    required this.canDelete,
    this.createdAt,
  });

  /// Recovered fraction of the advance, clamped to `0..1`, for the list
  /// card's `LinearProgressIndicator`. `0` when the advance amount is `0`.
  double get recoveredFraction {
    final total = _asDouble(advanceAmount);
    if (total <= 0) return 0;
    final recovered = _asDouble(totalRecovered);
    return (recovered / total).clamp(0, 1);
  }

  factory SalaryAdvanceListItemModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceListItemModel(
      id: _asInt(json['id']),
      employeeId: json['employee_id'] as String? ?? '',
      employeeName: json['employee_name'] as String? ?? '',
      advanceAmount: json['advance_amount']?.toString() ?? '0',
      installmentAmount: json['installment_amount']?.toString() ?? '0',
      advanceDate: json['advance_date'] == null
          ? null
          : DateTime.tryParse(json['advance_date'].toString()),
      recoveryPeriodName: json['recovery_period_name'] as String? ?? '',
      recoveryInstallments: _asInt(json['recovery_installments']),
      totalRecovered: json['total_recovered']?.toString() ?? '0',
      remainingBalance: json['remaining_balance']?.toString() ?? '0',
      status: json['status'] as String? ?? '',
      canDelete: json['can_delete'] as bool? ?? false,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'].toString()),
    );
  }
}

class SalaryAdvanceListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<SalaryAdvanceListItemModel> results;

  SalaryAdvanceListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory SalaryAdvanceListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return SalaryAdvanceListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceListItemModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Audit History Module Data ─────────────────────────────────────────────────

class SalaryAdvanceHistoryByIdData {
  final String? modelName;
  final String? name;

  SalaryAdvanceHistoryByIdData({this.modelName, this.name});

  factory SalaryAdvanceHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceHistoryByIdData(
      modelName: json['model_name']?.toString(),
      name: (json['employee_name'] ?? json['employee_full_name'])?.toString(),
    );
  }
}

// ── ERP Bank / Cash / Cheque Book (bulk disburse modal) ───────────────────────

class SalaryAdvanceErpBankAccountModel {
  final String id;
  final String bankName;
  final String? bankShort;
  final String? swiftCode;
  final String? branchName;
  final String? routingNumber;
  final String? accountName;
  final String accountNumber;
  final String? accountType;
  final String? currency;
  final String? ledgerAccountCode;
  final String? ledgerAccountName;
  final bool isDefault;

  SalaryAdvanceErpBankAccountModel({
    required this.id,
    required this.bankName,
    this.bankShort,
    this.swiftCode,
    this.branchName,
    this.routingNumber,
    this.accountName,
    required this.accountNumber,
    this.accountType,
    this.currency,
    this.ledgerAccountCode,
    this.ledgerAccountName,
    required this.isDefault,
  });

  String get displayName =>
      '$bankName  •  $accountNumber${isDefault ? ' (Default)' : ''}${ledgerAccountCode != null ? ' → $ledgerAccountCode' : ''}';

  factory SalaryAdvanceErpBankAccountModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceErpBankAccountModel(
      id: json['id']?.toString() ?? '',
      bankName: json['bank_name'] as String? ?? '',
      bankShort: json['bank_short']?.toString(),
      swiftCode: json['swift_code'] as String? ?? '',
      branchName: json['branch_name'] as String? ?? '',
      routingNumber: json['routing_number'] as String? ?? '',
      accountName: json['account_name']?.toString(),
      accountNumber: json['account_number']?.toString() ?? '',
      accountType: json['account_type'] as String? ?? '',
      currency: json['currency']?.toString(),
      ledgerAccountCode: json['ledger_account_code'] as String? ?? '',
      ledgerAccountName: json['ledger_account_name'] as String? ?? '',
      isDefault: json['is_default'] as bool? ?? false,
    );
  }
}

class SalaryAdvanceErpCashAccountModel {
  final String id;
  final String code;
  final String name;
  final String? accountType;
  final bool isDefault;

  SalaryAdvanceErpCashAccountModel({
    required this.id,
    required this.code,
    required this.name,
    this.accountType,
    required this.isDefault,
  });

  String get displayName => '$name ($code)${isDefault ? ' (Default)' : ''}';

  factory SalaryAdvanceErpCashAccountModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceErpCashAccountModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      accountType: json['account_type']?.toString(),
      isDefault: json['is_default'] as bool? ?? false,
    );
  }
}

class SalaryAdvanceErpChequeBookModel {
  final String id;
  final String chequeBookNo;
  final String? bankAccountId;
  final String? bankName;
  final String? accountNumber;
  final int availableLeaves;
  final String? nextChequeNumber;

  SalaryAdvanceErpChequeBookModel({
    required this.id,
    required this.chequeBookNo,
    this.bankAccountId,
    this.bankName,
    this.accountNumber,
    required this.availableLeaves,
    this.nextChequeNumber,
  });

  /// `CB-0001 · Test Bank 7886680896 · 24 leaves left, next #000127` — the
  /// bank and next-number parts are dropped when the API omits them.
  String get displayName {
    final bank = [
      bankName,
      accountNumber,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
    final next = nextChequeNumber;
    final leaves =
        '$availableLeaves leaves left'
        '${next != null && next.isNotEmpty ? ', next #$next' : ''}';
    return [chequeBookNo, if (bank.isNotEmpty) bank, leaves].join(' · ');
  }

  factory SalaryAdvanceErpChequeBookModel.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceErpChequeBookModel(
      id: json['id']?.toString() ?? '',
      chequeBookNo: json['cheque_book_no']?.toString() ?? '',
      bankAccountId: json['bank_account_id']?.toString(),
      bankName: json['bank_name']?.toString(),
      accountNumber: json['account_number']?.toString(),
      availableLeaves: _asInt(json['available_leaves']),
      nextChequeNumber: json['next_cheque_number']?.toString(),
    );
  }
}

// ── Bulk Disburse ─────────────────────────────────────────────────────────────

class SalaryAdvanceDisburseResultItem {
  final String id;
  final String employeeId;
  final String amount;
  final String outcome;
  final String detail;

  SalaryAdvanceDisburseResultItem({
    required this.id,
    required this.employeeId,
    required this.amount,
    required this.outcome,
    required this.detail,
  });

  factory SalaryAdvanceDisburseResultItem.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceDisburseResultItem(
      id: json['id']?.toString() ?? '',
      employeeId: json['employee_id']?.toString() ?? '',
      amount: json['amount']?.toString() ?? '0',
      outcome: json['outcome']?.toString() ?? '',
      detail: json['detail']?.toString() ?? '',
    );
  }
}

class SalaryAdvanceDisburseBatchResult {
  final String message;
  final int count;
  final List<String> disbursementIds;
  final String? voucherNo;
  final String? voucherStatus;
  final List<SalaryAdvanceDisburseResultItem> items;

  SalaryAdvanceDisburseBatchResult({
    required this.message,
    required this.count,
    required this.disbursementIds,
    this.voucherNo,
    this.voucherStatus,
    required this.items,
  });

  factory SalaryAdvanceDisburseBatchResult.fromJson(Map<String, dynamic> json) {
    final idsRaw = json['disbursement_ids'] as List<dynamic>? ?? const [];
    final itemsRaw = json['items'] as List<dynamic>? ?? const [];
    return SalaryAdvanceDisburseBatchResult(
      message: json['message']?.toString() ?? '',
      count: _asInt(json['count']),
      disbursementIds: idsRaw.map((e) => e.toString()).toList(growable: false),
      voucherNo: json['voucher_no']?.toString(),
      voucherStatus: json['voucher_status']?.toString(),
      items: itemsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceDisburseResultItem.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Advance Overview (dashboard/company-summary) ──────────────────────────────

class SalaryAdvanceOverviewCompanyModel {
  final int id;
  final String name;

  SalaryAdvanceOverviewCompanyModel({required this.id, required this.name});

  factory SalaryAdvanceOverviewCompanyModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryAdvanceOverviewCompanyModel(
      id: _asInt(json['id']),
      name: json['name'] as String? ?? '',
    );
  }
}

class SalaryAdvanceOverviewKpis {
  final String outstanding;
  final String disbursed;
  final String collected;
  final double collectionRate;
  final int openCount;
  final int pendingCount;
  final String pendingAmount;
  final int arrearsCount;
  final String arrearsAmount;
  final String dueNextPeriod;
  final String nextPeriodName;
  final int borrowerCount;

  SalaryAdvanceOverviewKpis({
    required this.outstanding,
    required this.disbursed,
    required this.collected,
    required this.collectionRate,
    required this.openCount,
    required this.pendingCount,
    required this.pendingAmount,
    required this.arrearsCount,
    required this.arrearsAmount,
    required this.dueNextPeriod,
    required this.nextPeriodName,
    required this.borrowerCount,
  });

  factory SalaryAdvanceOverviewKpis.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewKpis(
      outstanding: json['outstanding']?.toString() ?? '0',
      disbursed: json['disbursed']?.toString() ?? '0',
      collected: json['collected']?.toString() ?? '0',
      collectionRate: _asDouble(json['collection_rate']),
      openCount: _asInt(json['open_count']),
      pendingCount: _asInt(json['pending_count']),
      pendingAmount: json['pending_amount']?.toString() ?? '0',
      arrearsCount: _asInt(json['arrears_count']),
      arrearsAmount: json['arrears_amount']?.toString() ?? '0',
      dueNextPeriod: json['due_next_period']?.toString() ?? '0',
      nextPeriodName: json['next_period_name'] as String? ?? '',
      borrowerCount: _asInt(json['borrower_count']),
    );
  }
}

class SalaryAdvanceOverviewStatusSlice {
  final String status;
  final String label;
  final String variant;
  final int count;
  final String value;

  SalaryAdvanceOverviewStatusSlice({
    required this.status,
    required this.label,
    required this.variant,
    required this.count,
    required this.value,
  });

  factory SalaryAdvanceOverviewStatusSlice.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewStatusSlice(
      status: json['status'] as String? ?? '',
      label: json['label'] as String? ?? '',
      variant: json['variant'] as String? ?? '',
      count: _asInt(json['count']),
      value: json['value']?.toString() ?? '0',
    );
  }
}

/// `by_department` / `by_purpose` entries — `count` is only present on some
/// (e.g. `by_purpose`), so it stays nullable.
class SalaryAdvanceOverviewLabelValue {
  final String label;
  final String value;
  final int? count;

  SalaryAdvanceOverviewLabelValue({
    required this.label,
    required this.value,
    this.count,
  });

  factory SalaryAdvanceOverviewLabelValue.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewLabelValue(
      label: json['label'] as String? ?? '',
      value: json['value']?.toString() ?? '0',
      count: json['count'] == null ? null : _asInt(json['count']),
    );
  }
}

class SalaryAdvanceOverviewTrendPoint {
  final String period;
  final String disbursed;
  final String collected;

  SalaryAdvanceOverviewTrendPoint({
    required this.period,
    required this.disbursed,
    required this.collected,
  });

  factory SalaryAdvanceOverviewTrendPoint.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewTrendPoint(
      period: json['period'] as String? ?? '',
      disbursed: json['disbursed']?.toString() ?? '0',
      collected: json['collected']?.toString() ?? '0',
    );
  }
}

class SalaryAdvanceOverviewForwardPoint {
  final String period;
  final String amount;
  final int count;

  SalaryAdvanceOverviewForwardPoint({
    required this.period,
    required this.amount,
    required this.count,
  });

  factory SalaryAdvanceOverviewForwardPoint.fromJson(
    Map<String, dynamic> json,
  ) {
    return SalaryAdvanceOverviewForwardPoint(
      period: json['period'] as String? ?? '',
      amount: json['amount']?.toString() ?? '0',
      count: _asInt(json['count']),
    );
  }
}

class SalaryAdvanceOverviewArrearsItem {
  final int id;
  final String employee;
  final String employeeId;
  final String shortfall;
  final int periodsBehind;
  final String ageingBucket;
  final String outstanding;

  SalaryAdvanceOverviewArrearsItem({
    required this.id,
    required this.employee,
    required this.employeeId,
    required this.shortfall,
    required this.periodsBehind,
    required this.ageingBucket,
    required this.outstanding,
  });

  factory SalaryAdvanceOverviewArrearsItem.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewArrearsItem(
      id: _asInt(json['id']),
      employee: json['employee'] as String? ?? '',
      employeeId: json['employee_id'] as String? ?? '',
      shortfall: json['shortfall']?.toString() ?? '0',
      periodsBehind: _asInt(json['periods_behind']),
      ageingBucket: json['ageing_bucket'] as String? ?? '',
      outstanding: json['outstanding']?.toString() ?? '0',
    );
  }
}

class SalaryAdvanceOverviewPendingItem {
  final int id;
  final String employee;
  final String employeeId;
  final String amount;
  final DateTime? raisedOn;
  final int daysWaiting;
  final String stage;

  SalaryAdvanceOverviewPendingItem({
    required this.id,
    required this.employee,
    required this.employeeId,
    required this.amount,
    this.raisedOn,
    required this.daysWaiting,
    required this.stage,
  });

  factory SalaryAdvanceOverviewPendingItem.fromJson(Map<String, dynamic> json) {
    return SalaryAdvanceOverviewPendingItem(
      id: _asInt(json['id']),
      employee: json['employee'] as String? ?? '',
      employeeId: json['employee_id'] as String? ?? '',
      amount: json['amount']?.toString() ?? '0',
      raisedOn: json['raised_on'] == null
          ? null
          : DateTime.tryParse(json['raised_on'].toString()),
      daysWaiting: _asInt(json['days_waiting']),
      stage: json['stage'] as String? ?? '',
    );
  }
}

class SalaryAdvanceOverviewResponse {
  final SalaryAdvanceOverviewCompanyModel? company;
  final DateTime? asOf;
  final SalaryAdvanceOverviewKpis kpis;
  final List<SalaryAdvanceOverviewStatusSlice> byStatus;
  final List<SalaryAdvanceOverviewLabelValue> byDepartment;
  final List<SalaryAdvanceOverviewLabelValue> byPurpose;
  final List<SalaryAdvanceOverviewTrendPoint> trend;
  final List<SalaryAdvanceOverviewForwardPoint> forward;
  final List<SalaryAdvanceOverviewArrearsItem> arrears;
  final List<SalaryAdvanceOverviewPendingItem> pending;

  SalaryAdvanceOverviewResponse({
    this.company,
    this.asOf,
    required this.kpis,
    required this.byStatus,
    required this.byDepartment,
    required this.byPurpose,
    required this.trend,
    required this.forward,
    required this.arrears,
    required this.pending,
  });

  factory SalaryAdvanceOverviewResponse.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company'];
    final byStatusRaw = json['by_status'] as List<dynamic>? ?? const [];
    final byDepartmentRaw = json['by_department'] as List<dynamic>? ?? const [];
    final byPurposeRaw = json['by_purpose'] as List<dynamic>? ?? const [];
    final trendRaw = json['trend'] as List<dynamic>? ?? const [];
    final forwardRaw = json['forward'] as List<dynamic>? ?? const [];
    final arrearsRaw = json['arrears'] as List<dynamic>? ?? const [];
    final pendingRaw = json['pending'] as List<dynamic>? ?? const [];

    return SalaryAdvanceOverviewResponse(
      company: companyRaw is Map<String, dynamic>
          ? SalaryAdvanceOverviewCompanyModel.fromJson(companyRaw)
          : null,
      asOf: json['as_of'] == null
          ? null
          : DateTime.tryParse(json['as_of'].toString()),
      kpis: SalaryAdvanceOverviewKpis.fromJson(
        json['kpis'] is Map<String, dynamic> ? json['kpis'] : const {},
      ),
      byStatus: byStatusRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewStatusSlice.fromJson)
          .toList(growable: false),
      byDepartment: byDepartmentRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewLabelValue.fromJson)
          .toList(growable: false),
      byPurpose: byPurposeRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewLabelValue.fromJson)
          .toList(growable: false),
      trend: trendRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewTrendPoint.fromJson)
          .toList(growable: false),
      forward: forwardRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewForwardPoint.fromJson)
          .toList(growable: false),
      arrears: arrearsRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewArrearsItem.fromJson)
          .toList(growable: false),
      pending: pendingRaw
          .whereType<Map<String, dynamic>>()
          .map(SalaryAdvanceOverviewPendingItem.fromJson)
          .toList(growable: false),
    );
  }
}
