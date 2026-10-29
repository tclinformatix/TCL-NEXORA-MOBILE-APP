import '../utils_paginated_list_model.dart';
import 'mess_fooding_common_models.dart';

/// One entry of the Status filter / the header's status. The API's
/// `status` field is the *display* label (`"Draft"`); the filter and the
/// workflow work off the raw value (`DRAFT`).
class MessFoodingStatusOption {
  final String value;
  final String label;

  const MessFoodingStatusOption(this.value, this.label);
}

/// What the status filter offers until the utils call (`?static=true`, which
/// sends `{DRAFT: "Draft", …}`) answers.
const List<MessFoodingStatusOption> defaultMessFoodingStatuses = [
  MessFoodingStatusOption('DRAFT', 'Draft'),
  MessFoodingStatusOption('SUBMITTED', 'Submitted'),
  MessFoodingStatusOption('FINALIZED', 'Finalized'),
  MessFoodingStatusOption('COLLECTED', 'Collected'),
];

/// A mess fooding (company + location) as the header utils `mess_fooding` list
/// sends it: `{id, company__name, location__name}`.
class MessFoodingOption {
  final int id;
  final String companyName;
  final String locationName;

  const MessFoodingOption({
    required this.id,
    required this.companyName,
    required this.locationName,
  });

  factory MessFoodingOption.fromJson(Map<String, dynamic> json) {
    return MessFoodingOption(
      id: messFoodingInt(json['id']),
      companyName: json['company__name']?.toString() ?? '',
      locationName: json['location__name']?.toString() ?? '',
    );
  }

  String get label =>
      locationName.isNotEmpty ? locationName : 'Mess Fooding #$id';
}

/// Response of `GET …/mess-fooding-header-util/`. Each part is only present
/// when its flag was asked for.
class MessFoodingHeaderUtilsResponse {
  final List<MessFoodingCompanyModel> companies;
  final List<MessFoodingStatusOption> statuses;
  final UtilsPaginatedList<MessFoodingOption>? messFoodings;
  final UtilsPaginatedList<MessFoodingPayPeriodModel>? payPeriods;

  const MessFoodingHeaderUtilsResponse({
    this.companies = const [],
    this.statuses = const [],
    this.messFoodings,
    this.payPeriods,
  });

  factory MessFoodingHeaderUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return MessFoodingHeaderUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(MessFoodingCompanyModel.fromJson)
          .toList(growable: false),
      statuses: _parseStatuses(json['status']),
      messFoodings: json['mess_fooding'] == null
          ? null
          : UtilsPaginatedList<MessFoodingOption>.fromJson(
              json['mess_fooding'],
              MessFoodingOption.fromJson,
            ),
      // The utils key really is `payperiods` (one word), unlike its flag.
      payPeriods: json['payperiods'] == null
          ? null
          : UtilsPaginatedList<MessFoodingPayPeriodModel>.fromJson(
              json['payperiods'],
              MessFoodingPayPeriodModel.fromJson,
            ),
    );
  }

  static List<MessFoodingStatusOption> _parseStatuses(dynamic raw) {
    if (raw is Map) {
      return raw.entries
          .map(
            (e) => MessFoodingStatusOption(
              e.key.toString(),
              e.value?.toString() ?? e.key.toString(),
            ),
          )
          .toList(growable: false);
    }
    return const [];
  }
}

// ── Payroll collections ─────────────────────────────────────────────────────

/// What one payroll run withheld against a header, with the accrual voucher's
/// current state. "Charged" is what the sheet asked for, "collected" what
/// payroll could actually withhold (and what the voucher credits); they differ
/// by the [shortfall].
class MessFoodingPayrollCollectionModel {
  final int collectionId;
  final int payrollRunId;
  final String payrollRunName;
  final String payrollRunStatus;
  final String payPeriod;
  final double amount;
  final double debitedAmount;
  final double shortfall;
  final int employeeCount;
  final DateTime? collectedAt;
  final String? voucherNo;
  final String? voucherStatus;

  const MessFoodingPayrollCollectionModel({
    required this.collectionId,
    required this.payrollRunId,
    required this.payrollRunName,
    required this.payrollRunStatus,
    required this.payPeriod,
    required this.amount,
    required this.debitedAmount,
    required this.shortfall,
    required this.employeeCount,
    this.collectedAt,
    this.voucherNo,
    this.voucherStatus,
  });

  factory MessFoodingPayrollCollectionModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingPayrollCollectionModel(
      collectionId: messFoodingInt(json['collection_id']),
      payrollRunId: messFoodingInt(json['payroll_run_id']),
      payrollRunName: json['payroll_run_name'] as String? ?? '',
      payrollRunStatus: json['payroll_run_status'] as String? ?? '',
      payPeriod: json['pay_period'] as String? ?? '',
      amount: messFoodingDouble(json['amount']),
      debitedAmount: messFoodingDouble(json['debited_amount']),
      shortfall: messFoodingDouble(json['shortfall']),
      employeeCount: messFoodingInt(json['employee_count']),
      collectedAt: messFoodingDate(json['collected_at']),
      voucherNo: json['voucher_no']?.toString(),
      voucherStatus: json['voucher_status']?.toString(),
    );
  }

  /// The voucher has a number or a status: the accrual was at least attempted.
  bool get hasVoucher =>
      (voucherNo != null && voucherNo!.isNotEmpty) ||
      (voucherStatus != null && voucherStatus!.isNotEmpty);

  bool get isVoucherPosted => (voucherStatus ?? '').toUpperCase() == 'POSTED';
}

List<MessFoodingPayrollCollectionModel> _parseCollections(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(MessFoodingPayrollCollectionModel.fromJson)
      .toList(growable: false);
}

// ── Header ──────────────────────────────────────────────────────────────────

/// A header as `list/` sends it: the header plus its money (one annotated query
/// for the page on the backend) and what its status still allows.
class MessFoodingHeaderModel {
  final int id;
  final String companyName;
  final String locationName;
  final String payPeriodName;

  /// The display label (`"Draft"`).
  final String status;
  final List<MessFoodingPayrollCollectionModel> payrollCollections;

  /// What the mess was disbursed (`total_disbursed`).
  final double totalDisbursed;

  /// What the collection records charge employees (`total_collectable`) — the
  /// payroll deduction due.
  final double totalCollectable;

  /// What payroll has actually withheld (`total_collected`).
  final double totalCollected;

  /// Disbursed less collectable, the figure the header's own summary calls Net
  /// Balance (`net_balance`).
  final double netBalance;

  /// A draft can be submitted, a submitted header finalized — whoever asks; the
  /// caller's permission is a separate question.
  final bool canSubmit;
  final bool canFinalize;

  const MessFoodingHeaderModel({
    required this.id,
    required this.companyName,
    required this.locationName,
    required this.payPeriodName,
    required this.status,
    required this.payrollCollections,
    this.totalDisbursed = 0,
    this.totalCollectable = 0,
    this.totalCollected = 0,
    this.netBalance = 0,
    this.canSubmit = false,
    this.canFinalize = false,
  });

  factory MessFoodingHeaderModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingHeaderModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      companyName: json['mess_fooding_company'] as String? ?? '',
      locationName: json['mess_fooding_location'] as String? ?? '',
      payPeriodName: json['pay_period_name'] as String? ?? '',
      status: json['status'] as String? ?? '',
      payrollCollections: _parseCollections(json['payroll_collections']),
      totalDisbursed: messFoodingDouble(json['total_disbursed']),
      totalCollectable: messFoodingDouble(json['total_collectable']),
      totalCollected: messFoodingDouble(json['total_collected']),
      netBalance: messFoodingDouble(json['net_balance']),
      canSubmit: json['can_submit'] as bool? ?? false,
      canFinalize: json['can_finalize'] as bool? ?? false,
    );
  }

  double get collectedByPayroll =>
      payrollCollections.fold(0, (sum, c) => sum + c.amount);

  int get unpostedVouchers =>
      payrollCollections.where((c) => !c.isVoucherPosted).length;
}

class MessFoodingHeaderListResponseModel {
  final MessFoodingPageInfo page;
  final List<MessFoodingHeaderModel> results;

  const MessFoodingHeaderListResponseModel({
    required this.page,
    required this.results,
  });

  factory MessFoodingHeaderListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingHeaderListResponseModel(
      page: MessFoodingPageInfo.fromJson(json),
      results: messFoodingResults(json, MessFoodingHeaderModel.fromJson),
    );
  }
}

/// A header as `{pk}/details/` sends it: the mess fooding and pay period it
/// belongs to, and what its status still allows.
class MessFoodingHeaderDetailModel {
  final int id;
  final int? messFoodingId;
  final String companyName;
  final String locationName;
  final MessFoodingPayPeriodModel? payPeriod;

  /// The display label (`"Draft"`).
  final String status;
  final List<MessFoodingPayrollCollectionModel> payrollCollections;
  final bool canSubmit;
  final bool canFinalize;
  final bool canEdit;
  final bool canDelete;

  const MessFoodingHeaderDetailModel({
    required this.id,
    this.messFoodingId,
    required this.companyName,
    required this.locationName,
    this.payPeriod,
    required this.status,
    required this.payrollCollections,
    required this.canSubmit,
    required this.canFinalize,
    required this.canEdit,
    required this.canDelete,
  });

  factory MessFoodingHeaderDetailModel.fromJson(Map<String, dynamic> json) {
    final messRaw = json['mess_fooding_information'];
    final mess = messRaw is Map<String, dynamic> ? messRaw : null;
    final periodRaw = json['pay_period_information'];
    return MessFoodingHeaderDetailModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      messFoodingId: mess == null
          ? null
          : messFoodingInt(mess['pk'] ?? mess['id']),
      companyName: mess?['company_name'] as String? ?? '',
      locationName: mess?['location_name'] as String? ?? '',
      payPeriod: periodRaw is Map<String, dynamic>
          ? MessFoodingPayPeriodModel.fromJson(periodRaw)
          : null,
      status: json['status'] as String? ?? '',
      payrollCollections: _parseCollections(json['payroll_collections']),
      canSubmit: json['can_submit'] as bool? ?? false,
      canFinalize: json['can_finalize'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
      canDelete: json['can_delete'] as bool? ?? false,
    );
  }

  /// `"HQ — July 2026"`, the web's page title.
  String get title {
    final period = payPeriod?.periodName ?? '';
    if (locationName.isEmpty) return period;
    return period.isEmpty ? locationName : '$locationName — $period';
  }

  double get collectedByPayroll =>
      payrollCollections.fold(0, (sum, c) => sum + c.amount);

  double get shortfall =>
      payrollCollections.fold(0, (sum, c) => sum + c.shortfall);
}

// ── Bulk submit / finalize ──────────────────────────────────────────────────

/// The two moves a selection of headers can be given in one request.
enum MessFoodingBulkAction {
  submit(
    title: 'Bulk Submit',
    verb: 'submit',
    pastTense: 'submitted',
    note:
        'Submitted headers can no longer be edited, and everyone who can '
        'finalize them is notified. A header with no collection entries '
        'cannot be submitted.',
  ),
  finalize(
    title: 'Bulk Finalize',
    verb: 'finalize',
    pastTense: 'finalized',
    note:
        'Finalized headers are locked, and their collection amounts are '
        'charged in the next payroll run for the pay period. This cannot be '
        'undone from here.',
  );

  final String title;
  final String verb;
  final String pastTense;
  final String note;

  const MessFoodingBulkAction({
    required this.title,
    required this.verb,
    required this.pastTense,
    required this.note,
  });
}

/// What happened to one header of a bulk submit / finalize.
class MessFoodingBulkActionItem {
  final int id;
  final String location;
  final String payPeriod;
  final bool success;

  /// The header's status after a success (`"Submitted"`); empty on a failure.
  final String status;
  final String message;

  const MessFoodingBulkActionItem({
    required this.id,
    required this.location,
    required this.payPeriod,
    required this.success,
    required this.status,
    required this.message,
  });

  factory MessFoodingBulkActionItem.fromJson(Map<String, dynamic> json) {
    return MessFoodingBulkActionItem(
      id: messFoodingInt(json['id']),
      location: json['location']?.toString() ?? '',
      payPeriod: json['pay_period']?.toString() ?? '',
      success: json['success'] as bool? ?? false,
      status: json['status']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
    );
  }
}

/// The answer of `bulk-submit/` and `bulk-finalize/`: a report per header, never
/// all-or-nothing, so a 200 can hold failures.
class MessFoodingBulkActionResult {
  final List<MessFoodingBulkActionItem> results;
  final int successCount;
  final int failedCount;
  final String message;

  const MessFoodingBulkActionResult({
    required this.results,
    required this.successCount,
    required this.failedCount,
    required this.message,
  });

  factory MessFoodingBulkActionResult.fromJson(Map<String, dynamic> json) {
    final raw = json['results'];
    return MessFoodingBulkActionResult(
      results: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(MessFoodingBulkActionItem.fromJson)
                .toList(growable: false)
          : const [],
      successCount: messFoodingInt(json['success_count']),
      failedCount: messFoodingInt(json['failed_count']),
      message: json['message']?.toString() ?? '',
    );
  }

  bool get hasFailures => failedCount > 0;
}
