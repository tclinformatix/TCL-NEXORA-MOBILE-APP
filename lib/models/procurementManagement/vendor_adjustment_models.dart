import 'package:intl/intl.dart';

import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';
import '../signatory_details_model.dart';

/// The keys of a vendor adjustment's status.
abstract final class VendorAdjustmentStatus {
  static const draft = 'DRAFT';
  static const submitted = 'SUBMITTED';
  static const approved = 'APPROVED';
  static const posted = 'POSTED';
  static const reversed = 'REVERSED';
  static const rejected = 'REJECTED';
  static const cancelled = 'CANCELLED';
}

/// The statuses, as the web lists them (the server sends no list of them).
const vendorAdjustmentStatuses = {
  VendorAdjustmentStatus.draft: 'Draft',
  VendorAdjustmentStatus.submitted: 'Submitted',
  VendorAdjustmentStatus.approved: 'Approved',
  VendorAdjustmentStatus.posted: 'Posted',
  VendorAdjustmentStatus.reversed: 'Reversed',
  VendorAdjustmentStatus.rejected: 'Rejected',
  VendorAdjustmentStatus.cancelled: 'Cancelled',
};

/// What kind of credit an adjustment uses.
abstract final class VendorCreditKind {
  static const advance = 'ADVANCE';
  static const apCredit = 'AP_CREDIT';
}

/// The words for a credit's kind.
String vendorCreditKindLabel(String kind) =>
    kind == VendorCreditKind.apCredit ? 'AP credit' : 'Advance';

/// Three decimals, as the server keeps money.
double adjustmentRound(double value) => (value * 1000).round() / 1000;

/// A vendor adjustment as the list shows it.
class VendorAdjustmentRow {
  final String id;
  final String adjustmentNo;
  final String companyId;
  final String supplierId;
  final String supplierName;
  final String? date;
  final String status;
  final String statusLabel;
  final double totalAmount;
  final bool isSystemSuggested;
  final String? createdAt;

  const VendorAdjustmentRow({
    required this.id,
    this.adjustmentNo = '',
    this.companyId = '',
    this.supplierId = '',
    this.supplierName = '',
    this.date,
    this.status = '',
    this.statusLabel = '',
    this.totalAmount = 0,
    this.isSystemSuggested = false,
    this.createdAt,
  });

  bool get isDraft => status == VendorAdjustmentStatus.draft;

  factory VendorAdjustmentRow.fromJson(Map<String, dynamic> json) =>
      VendorAdjustmentRow(
        id: erpText(json['id']),
        adjustmentNo: erpText(json['adjustment_no']),
        companyId: erpText(json['company']),
        supplierId: erpText(json['supplier']),
        supplierName: erpText(json['supplier_name']),
        date: erpOptionalText(json['adjustment_date']),
        status: erpText(json['status']),
        statusLabel: erpText(json['status_display']),
        totalAmount: erpDouble(json['total_amount']) ?? 0,
        isSystemSuggested: json['is_system_suggested'] == true,
        createdAt: erpOptionalText(json['created_at']),
      );
}

/// One use of a credit against a bill.
class VendorAdjustmentLine {
  final String id;
  final int sequence;
  final String advanceId;
  final String advanceNo;
  final String advanceKind;
  final String billId;
  final String billNo;
  final String invoiceNo;
  final String poNo;

  /// What was used of the credit.
  final double amount;

  /// The part of it that covers the bill's AIT, already withheld on the
  /// advance.
  final double aitReleased;

  /// The part that settles the bill's payable.
  final double apSettled;

  const VendorAdjustmentLine({
    required this.id,
    this.sequence = 0,
    this.advanceId = '',
    this.advanceNo = '',
    this.advanceKind = '',
    this.billId = '',
    this.billNo = '',
    this.invoiceNo = '',
    this.poNo = '',
    this.amount = 0,
    this.aitReleased = 0,
    this.apSettled = 0,
  });

  factory VendorAdjustmentLine.fromJson(Map<String, dynamic> json) =>
      VendorAdjustmentLine(
        id: erpText(json['id']),
        sequence: erpInt(json['sequence']) ?? 0,
        advanceId: erpText(json['advance']),
        advanceNo: erpText(json['advance_no']),
        advanceKind: erpText(json['advance_kind']),
        billId: erpText(json['vendor_bill']),
        billNo: erpText(json['bill_no']),
        invoiceNo: erpText(json['supplier_invoice_no']),
        poNo: erpText(json['po_no']),
        amount: erpDouble(json['amount']) ?? 0,
        aitReleased: erpDouble(json['ait_released']) ?? 0,
        apSettled: erpDouble(json['ap_settled']) ?? 0,
      );
}

/// One step of an adjustment's life.
class VendorAdjustmentStep {
  final String from;
  final String to;
  final String note;
  final String? at;

  const VendorAdjustmentStep({
    this.from = '',
    this.to = '',
    this.note = '',
    this.at,
  });

  factory VendorAdjustmentStep.fromJson(Map<String, dynamic> json) =>
      VendorAdjustmentStep(
        from: erpText(json['from_status']),
        to: erpText(json['to_status']),
        note: erpText(json['action_note']),
        at: erpOptionalText(json['acted_at']),
      );
}

/// A vendor adjustment with its lines and its steps.
class VendorAdjustmentRecord {
  final String id;
  final String adjustmentNo;
  final String companyId;
  final String supplierId;
  final String supplierName;
  final String? date;
  final String status;
  final String statusLabel;
  final String narration;
  final bool isSystemSuggested;
  final String journalEntryId;
  final String journalEntryNo;
  final String rejectionReason;
  final String? postedAt;
  final String? reversedAt;
  final String? createdAt;

  final List<VendorAdjustmentLine> lines;
  final List<VendorAdjustmentStep> steps;

  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  const VendorAdjustmentRecord({
    required this.id,
    this.adjustmentNo = '',
    this.companyId = '',
    this.supplierId = '',
    this.supplierName = '',
    this.date,
    this.status = '',
    this.statusLabel = '',
    this.narration = '',
    this.isSystemSuggested = false,
    this.journalEntryId = '',
    this.journalEntryNo = '',
    this.rejectionReason = '',
    this.postedAt,
    this.reversedAt,
    this.createdAt,
    this.lines = const [],
    this.steps = const [],
    this.signatoryDetails = const {},
    this.signatoryHistory,
  });

  bool get isDraft => status == VendorAdjustmentStatus.draft;
  bool get isSubmitted => status == VendorAdjustmentStatus.submitted;
  bool get isApproved => status == VendorAdjustmentStatus.approved;
  bool get isPosted => status == VendorAdjustmentStatus.posted;

  /// Whether the signatories, not one checker, decide this adjustment.
  bool get hasSignatoryChain => signatoryDetails.isNotEmpty;

  /// Only a draft can be cancelled before it is decided; an approved one too,
  /// until it is posted.
  bool get isCancellable => isDraft || isSubmitted || isApproved;

  /// What was used of the credits, in all.
  double get usedTotal =>
      adjustmentRound(lines.fold(0.0, (sum, line) => sum + line.amount));

  /// The bills' AIT the credits covered.
  double get aitTotal =>
      adjustmentRound(lines.fold(0.0, (sum, line) => sum + line.aitReleased));

  /// What the bills' payables came down by.
  double get apTotal =>
      adjustmentRound(lines.fold(0.0, (sum, line) => sum + line.apSettled));

  factory VendorAdjustmentRecord.fromJson(Map<String, dynamic> response) {
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    return VendorAdjustmentRecord(
      id: erpText(json['id']),
      adjustmentNo: erpText(json['adjustment_no']),
      companyId: erpText(json['company']),
      supplierId: erpText(json['supplier']),
      supplierName: erpText(json['supplier_name']),
      date: erpOptionalText(json['adjustment_date']),
      status: erpText(json['status']),
      statusLabel: erpText(json['status_display']),
      narration: erpText(json['narration']),
      isSystemSuggested: json['is_system_suggested'] == true,
      journalEntryId: erpText(json['journal_entry']),
      journalEntryNo: erpText(json['journal_entry_no']),
      rejectionReason: erpText(json['rejection_reason']),
      postedAt: erpOptionalText(json['posted_at']),
      reversedAt: erpOptionalText(json['reversed_at']),
      createdAt: erpOptionalText(json['created_at']),
      lines: [
        for (final row in erpRowsOf(json['lines']))
          VendorAdjustmentLine.fromJson(row),
      ],
      steps: [
        for (final row in erpRowsOf(json['status_history']))
          VendorAdjustmentStep.fromJson(row),
      ],
      signatoryDetails: erpSignatoryLayers(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
    );
  }
}

// ── What the form chooses from ──────────────────────────────────────────────

/// An advance or a credit the supplier holds, with what can still be used.
class OpenCredit {
  final String id;
  final String advanceNo;
  final String kind;
  final String poNo;
  final String projectName;
  final String? date;
  final double available;

  const OpenCredit({
    required this.id,
    this.advanceNo = '',
    this.kind = '',
    this.poNo = '',
    this.projectName = '',
    this.date,
    this.available = 0,
  });

  /// How a dropdown names it.
  String get label => [
    advanceNo.isEmpty ? id : advanceNo,
    vendorCreditKindLabel(kind),
    if (poNo.isNotEmpty) 'PO $poNo',
    'available ${erpAmountText(available)}',
  ].join(' · ');

  factory OpenCredit.fromJson(Map<String, dynamic> json) => OpenCredit(
    id: erpText(json['id']),
    advanceNo: erpText(json['advance_no']),
    kind: erpText(json['kind']),
    poNo: erpText(json['po_no']),
    projectName: erpText(json['project_name']),
    date: erpOptionalText(json['advance_date']),
    available: erpDouble(json['available']) ?? 0,
  );
}

/// A posted bill of the supplier with something left to settle.
class OpenBill {
  final String id;
  final String billNo;
  final String invoiceNo;
  final String? invoiceDate;
  final String poNo;
  final double remaining;
  final double available;
  final bool onHold;

  const OpenBill({
    required this.id,
    this.billNo = '',
    this.invoiceNo = '',
    this.invoiceDate,
    this.poNo = '',
    this.remaining = 0,
    this.available = 0,
    this.onHold = false,
  });

  /// How a dropdown names it.
  String get label => [
    billNo.isEmpty ? id : billNo,
    ?invoiceDate,
    'available ${erpAmountText(available)}',
  ].join(' · ');

  factory OpenBill.fromJson(Map<String, dynamic> json) => OpenBill(
    id: erpText(json['id']),
    billNo: erpText(json['bill_no']),
    invoiceNo: erpText(json['supplier_invoice_no']),
    invoiceDate: erpOptionalText(json['supplier_invoice_date']),
    poNo: erpText(json['po_no']),
    remaining: erpDouble(json['remaining']) ?? 0,
    available: erpDouble(json['available']) ?? 0,
    onHold: json['payment_hold'] == true,
  );
}

/// A figure as the dropdowns write it: no trailing zeros, thousands apart.
String erpAmountText(double value) => NumberFormat('#,##0.##').format(value);

/// The supplier as the lookup names it.
class AdjustmentSupplier extends ErpOption {
  const AdjustmentSupplier({required super.id, required super.label});

  factory AdjustmentSupplier.fromJson(Map<String, dynamic> json) =>
      AdjustmentSupplier(
        id: erpText(json['id']),
        label: erpText(json['label']),
      );
}

/// What the form holds for one line: a credit used against a bill.
class AdjustmentLineEntry {
  final String advanceId;
  final String billId;
  final double amount;

  const AdjustmentLineEntry({
    required this.advanceId,
    required this.billId,
    required this.amount,
  });

  Map<String, dynamic> toBody() => {
    'advance': advanceId,
    'vendor_bill': billId,
    'amount': amount,
  };
}

/// A new adjustment, or the changes to a draft, as the form sends it.
class VendorAdjustmentDraft {
  final String supplierId;
  final String date;
  final String narration;
  final List<AdjustmentLineEntry> lines;

  const VendorAdjustmentDraft({
    required this.supplierId,
    required this.date,
    this.narration = '',
    this.lines = const [],
  });

  Map<String, dynamic> toBody() => {
    'supplier': supplierId,
    'adjustment_date': date,
    'narration': narration,
    'lines': [for (final line in lines) line.toBody()],
  };
}

/// What the server proposes to use of a credit on a bill.
class SuggestedLine {
  final String advanceId;
  final String billId;
  final double amount;

  const SuggestedLine({
    required this.advanceId,
    required this.billId,
    required this.amount,
  });

  factory SuggestedLine.fromJson(Map<String, dynamic> json) => SuggestedLine(
    advanceId: erpText(json['advance']),
    billId: erpText(json['vendor_bill']),
    amount: erpDouble(json['amount']) ?? 0,
  );
}

/// What the server answers a new adjustment with.
typedef VendorAdjustmentCreated = ({String id, String adjustmentNo});
