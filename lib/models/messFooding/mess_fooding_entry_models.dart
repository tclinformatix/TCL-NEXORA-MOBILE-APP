import '../utils_paginated_list_model.dart';
import 'mess_fooding_common_models.dart';

// ── Disbursements (`mess-fooding-credited`) ─────────────────────────────────

/// A disbursement: money the company advanced to the mess on a date. The list
/// row is all there is — edit works off it, there is no details call.
class MessFoodingDisbursementModel {
  final int id;
  final String companyName;
  final String locationName;
  final String payPeriodName;
  final DateTime? date;
  final double amount;

  /// The header's display status (`"Draft"`).
  final String headerStatus;

  const MessFoodingDisbursementModel({
    required this.id,
    required this.companyName,
    required this.locationName,
    required this.payPeriodName,
    this.date,
    required this.amount,
    required this.headerStatus,
  });

  factory MessFoodingDisbursementModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingDisbursementModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      companyName: json['mess_fooding_company'] as String? ?? '',
      locationName: json['mess_fooding_location'] as String? ?? '',
      payPeriodName: json['pay_period_name'] as String? ?? '',
      date: messFoodingDate(json['date']),
      amount: messFoodingDouble(json['amount']),
      headerStatus: json['header_status'] as String? ?? '',
    );
  }
}

class MessFoodingDisbursementListResponseModel {
  final MessFoodingPageInfo page;
  final List<MessFoodingDisbursementModel> results;

  /// Total of every disbursement under the filtered headers, not just the page.
  ///
  /// The response also has a `can_update`, but it is false for an empty list —
  /// exactly when the first entry has to be added — so whether the header can
  /// be edited is taken from the header's own `can_edit` instead.
  final double grandTotalCredited;

  const MessFoodingDisbursementListResponseModel({
    required this.page,
    required this.results,
    required this.grandTotalCredited,
  });

  factory MessFoodingDisbursementListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingDisbursementListResponseModel(
      page: MessFoodingPageInfo.fromJson(json),
      results: messFoodingResults(json, MessFoodingDisbursementModel.fromJson),
      grandTotalCredited: messFoodingDouble(json['grand_total_credited']),
    );
  }
}

// ── Collections (`mess-fooding-debited`) ────────────────────────────────────

/// A collection record: what one employee owes the mess for a day, to be
/// withheld from their salary.
class MessFoodingCollectionModel {
  final int id;
  final String employeeName;
  final String employeeId;
  final String payPeriodName;
  final DateTime? date;
  final double amount;

  const MessFoodingCollectionModel({
    required this.id,
    required this.employeeName,
    required this.employeeId,
    required this.payPeriodName,
    this.date,
    required this.amount,
  });

  factory MessFoodingCollectionModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingCollectionModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      employeeName: json['employee_name'] as String? ?? '',
      employeeId: json['employee_id_display']?.toString() ?? '',
      payPeriodName: json['pay_period_name'] as String? ?? '',
      date: messFoodingDate(json['date']),
      amount: messFoodingDouble(json['amount']),
    );
  }
}

class MessFoodingCollectionListResponseModel {
  final MessFoodingPageInfo page;
  final List<MessFoodingCollectionModel> results;
  final MessFoodingTotals totals;

  const MessFoodingCollectionListResponseModel({
    required this.page,
    required this.results,
    required this.totals,
  });

  factory MessFoodingCollectionListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingCollectionListResponseModel(
      page: MessFoodingPageInfo.fromJson(json),
      results: messFoodingResults(json, MessFoodingCollectionModel.fromJson),
      totals: MessFoodingTotals.fromJson(json),
    );
  }
}

/// The three figures the details page's summary shows, taken from the
/// collection list's aggregates: what was disbursed, what the sheet charges the
/// employees ("collectable") and what payroll actually withheld.
class MessFoodingTotals {
  final double credited;
  final double debited;
  final double collectedByPayroll;

  const MessFoodingTotals({
    this.credited = 0,
    this.debited = 0,
    this.collectedByPayroll = 0,
  });

  factory MessFoodingTotals.fromJson(Map<String, dynamic> json) {
    return MessFoodingTotals(
      credited: messFoodingDouble(json['grand_total_credited']),
      debited: messFoodingDouble(json['grand_total_debited']),
      collectedByPayroll: messFoodingDouble(
        json['grand_total_collected_by_payroll'],
      ),
    );
  }

  /// What is left of the disbursements after the charges.
  double get netBalance => credited - debited;

  /// Charged but not withheld by payroll (a salary could not cover it).
  double get outstanding => debited - collectedByPayroll;
}

/// Response of `GET …/mess-fooding-debited-util/?employee=true&company_id=X`.
class MessFoodingCollectionUtilsResponse {
  final UtilsPaginatedList<MessFoodingEmployeeOption>? employees;

  const MessFoodingCollectionUtilsResponse({this.employees});

  factory MessFoodingCollectionUtilsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingCollectionUtilsResponse(
      employees: json['employees'] == null
          ? null
          : UtilsPaginatedList<MessFoodingEmployeeOption>.fromJson(
              json['employees'],
              MessFoodingEmployeeOption.fromJson,
            ),
    );
  }
}

// ── Bulk upload ─────────────────────────────────────────────────────────────

class MessFoodingBulkUploadResult {
  final int created;
  final int updated;
  final String? message;

  const MessFoodingBulkUploadResult({
    required this.created,
    required this.updated,
    this.message,
  });

  factory MessFoodingBulkUploadResult.fromJson(Map<String, dynamic> json) {
    return MessFoodingBulkUploadResult(
      created: messFoodingInt(json['created']),
      updated: messFoodingInt(json['updated']),
      message: json['message']?.toString(),
    );
  }
}

/// One row the bulk upload refused, as `Row 7: Employee 'X' not found…`.
class MessFoodingBulkRowError {
  final String row;
  final String error;

  const MessFoodingBulkRowError(this.row, this.error);
}

/// The backend reports a refused upload as `400 {"error": "<python repr of
/// {'row_errors': [{'row': 'Row 7', 'error': '…'}, …]}>"}` — a stringified
/// dict, because the util raises `ValueError(dict)`. Pulls the rows back out;
/// empty when [message] is anything else (the caller then shows it as is).
List<MessFoodingBulkRowError> parseMessFoodingBulkRowErrors(String? message) {
  if (message == null || message.isEmpty) return const [];
  // Python's repr double-quotes a string that holds a single quote.
  final pattern = RegExp(
    r"""'row': '([^']*)', 'error': (?:'([^']*)'|"([^"]*)")""",
  );
  return pattern
      .allMatches(message)
      .map(
        (m) => MessFoodingBulkRowError(
          m.group(1) ?? '',
          m.group(2) ?? m.group(3) ?? '',
        ),
      )
      .toList(growable: false);
}
