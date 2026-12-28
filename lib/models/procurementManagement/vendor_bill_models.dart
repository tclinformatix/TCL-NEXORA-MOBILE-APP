import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';
import '../signatory_details_model.dart';

/// The keys of a vendor bill's status.
abstract final class VendorBillStatus {
  static const draft = 'DRAFT';
  static const pendingApproval = 'PENDING_APPROVAL';
  static const posted = 'POSTED';
  static const rejected = 'REJECTED';
  static const reversed = 'REVERSED';
}

/// How the three-way match rates a bill or one of its lines.
abstract final class VendorBillMatch {
  static const matched = 'MATCHED';
  static const variance = 'VARIANCE';
  static const exception = 'EXCEPTION';
}

/// What a bill is for: goods clear the GR-IR account, freight the landed cost.
abstract final class VendorBillType {
  static const goods = 'GOODS';
  static const freight = 'FREIGHT';
}

/// The statuses, as the web lists them (the server sends no list of them).
const vendorBillStatuses = {
  VendorBillStatus.draft: 'Draft',
  VendorBillStatus.pendingApproval: 'Pending Approval',
  VendorBillStatus.posted: 'Posted',
  VendorBillStatus.rejected: 'Rejected',
  VendorBillStatus.reversed: 'Reversed',
};

const vendorBillMatchStatuses = {
  VendorBillMatch.matched: 'Matched',
  VendorBillMatch.variance: 'Variance (within tolerance)',
  VendorBillMatch.exception: 'Exception (over tolerance)',
};

const vendorBillTypes = {
  VendorBillType.goods: 'Goods (clears GR-IR / supplier AP)',
  VendorBillType.freight: 'Freight / Landed cost',
};

/// Money is worked in whole thousandths, as the server does.
double billRound(double value) => (value * 1000).round() / 1000;

/// A vendor bill as the list shows it.
class VendorBillRow {
  final String id;
  final String billNo;
  final String billType;
  final String billTypeLabel;
  final String invoiceNo;
  final String? invoiceDate;
  final String status;
  final String statusLabel;
  final String matchStatus;
  final String matchStatusLabel;
  final String supplierId;
  final String supplierName;
  final String purchaseOrderId;
  final String poNo;
  final double totalPayable;
  final String? createdAt;

  const VendorBillRow({
    required this.id,
    this.billNo = '',
    this.billType = '',
    this.billTypeLabel = '',
    this.invoiceNo = '',
    this.invoiceDate,
    this.status = '',
    this.statusLabel = '',
    this.matchStatus = '',
    this.matchStatusLabel = '',
    this.supplierId = '',
    this.supplierName = '',
    this.purchaseOrderId = '',
    this.poNo = '',
    this.totalPayable = 0,
    this.createdAt,
  });

  bool get isDraft => status == VendorBillStatus.draft;

  factory VendorBillRow.fromJson(Map<String, dynamic> json) => VendorBillRow(
    id: erpText(json['id']),
    billNo: erpText(json['bill_no']),
    billType: erpText(json['bill_type']),
    billTypeLabel: erpText(json['bill_type_display']),
    invoiceNo: erpText(json['supplier_invoice_no']),
    invoiceDate: erpOptionalText(json['supplier_invoice_date']),
    status: erpText(json['status']),
    statusLabel: erpText(json['status_display']),
    matchStatus: erpText(json['match_status']),
    matchStatusLabel: erpText(json['match_status_display']),
    supplierId: erpText(json['supplier']),
    supplierName: erpText(json['supplier_name']),
    purchaseOrderId: erpText(json['purchase_order']),
    poNo: erpText(json['po_no']),
    totalPayable: erpDouble(json['total_payable']) ?? 0,
    createdAt: erpOptionalText(json['created_at']),
  );
}

/// One line of a bill: a GRN line billed at the supplier's price.
class VendorBillLine {
  final String id;
  final int lineNo;
  final String chargeType;
  final String chargeTypeLabel;
  final String itemName;
  final String itemSku;
  final String grnNo;
  final double receivedQuantity;
  final double billedQuantity;
  final double poUnitPrice;
  final double invoiceUnitPrice;
  final double discount;

  /// What the PO's share of the discount is for this quantity; null for a
  /// freight line.
  final double? expectedDiscount;
  final double vatPercentage;
  final double vatAmount;
  final double aitPercentage;
  final double aitAmount;
  final double lineTotal;

  /// The line's payable: total plus VAT, less AIT, with its share of the
  /// charges and deductions. Absent on an old answer.
  final double? netAmount;
  final String matchStatus;
  final String matchStatusLabel;

  /// The line's share of each bill adjustment, by the adjustment's id.
  final Map<String, double> adjustmentShares;

  const VendorBillLine({
    required this.id,
    this.lineNo = 0,
    this.chargeType = '',
    this.chargeTypeLabel = '',
    this.itemName = '',
    this.itemSku = '',
    this.grnNo = '',
    this.receivedQuantity = 0,
    this.billedQuantity = 0,
    this.poUnitPrice = 0,
    this.invoiceUnitPrice = 0,
    this.discount = 0,
    this.expectedDiscount,
    this.vatPercentage = 0,
    this.vatAmount = 0,
    this.aitPercentage = 0,
    this.aitAmount = 0,
    this.lineTotal = 0,
    this.netAmount,
    this.matchStatus = '',
    this.matchStatusLabel = '',
    this.adjustmentShares = const {},
  });

  bool get isGoods => chargeType.isEmpty || chargeType == 'GOODS';

  /// What the supplier's invoice asks for the line before discount and tax.
  double get gross => billRound(billedQuantity * invoiceUnitPrice);

  /// Whether the invoiced price is not the PO's (only goods have a PO price).
  bool get priceDiffers =>
      isGoods && (invoiceUnitPrice - poUnitPrice).abs() > 0.0005;

  factory VendorBillLine.fromJson(Map<String, dynamic> json) => VendorBillLine(
    id: erpText(json['id']),
    lineNo: erpInt(json['line_no']) ?? 0,
    chargeType: erpText(json['charge_type']),
    chargeTypeLabel: erpText(json['charge_type_display']),
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    grnNo: erpText(json['grn_no']),
    receivedQuantity: erpDouble(json['received_quantity']) ?? 0,
    billedQuantity: erpDouble(json['billed_quantity']) ?? 0,
    poUnitPrice: erpDouble(json['po_unit_price']) ?? 0,
    invoiceUnitPrice: erpDouble(json['invoice_unit_price']) ?? 0,
    discount: erpDouble(json['discount_amount']) ?? 0,
    expectedDiscount: erpDouble(json['expected_discount_amount']),
    vatPercentage: erpDouble(json['vat_percentage']) ?? 0,
    vatAmount: erpDouble(json['vat_amount']) ?? 0,
    aitPercentage: erpDouble(json['ait_percentage']) ?? 0,
    aitAmount: erpDouble(json['ait_amount']) ?? 0,
    lineTotal: erpDouble(json['line_total']) ?? 0,
    netAmount: erpDouble(json['net_amount']),
    matchStatus: erpText(json['line_match_status']),
    matchStatusLabel: erpText(json['match_status_display']),
    adjustmentShares: {
      for (final entry in erpMapOf(json['adjustment_shares']).entries)
        entry.key: erpDouble(entry.value) ?? 0,
    },
  );
}

/// A charge or deduction the PO carries, as the bill has taken it.
class VendorBillAdjustment {
  final String id;
  final String poAdjustmentId;
  final String name;

  /// `ADD` or `DEDUCT`.
  final String direction;

  /// Whether it is part of the item cost (clears GR-IR) or goes to its own
  /// account.
  final bool inItemCost;
  final double expectedAmount;
  final double amount;

  /// Whether the invoiced amount was typed, not taken from the PO.
  final bool overridden;

  const VendorBillAdjustment({
    required this.id,
    this.poAdjustmentId = '',
    this.name = '',
    this.direction = 'ADD',
    this.inItemCost = false,
    this.expectedAmount = 0,
    this.amount = 0,
    this.overridden = false,
  });

  bool get isDeduction => direction == 'DEDUCT';

  factory VendorBillAdjustment.fromJson(Map<String, dynamic> json) =>
      VendorBillAdjustment(
        id: erpText(json['id']),
        poAdjustmentId: erpText(json['po_adjustment']),
        name: erpText(json['name']),
        direction: erpText(json['direction']),
        inItemCost: json['in_item_cost'] == true,
        expectedAmount: erpDouble(json['expected_amount']) ?? 0,
        amount: erpDouble(json['amount']) ?? 0,
        overridden: json['amount_overridden'] == true,
      );
}

/// One row of the tax breakdown: a tax code at a rate.
class VendorBillTaxLine {
  final String taxType;
  final String code;
  final bool isWithholding;
  final double rate;
  final double base;
  final double amount;

  const VendorBillTaxLine({
    this.taxType = '',
    this.code = '',
    this.isWithholding = false,
    this.rate = 0,
    this.base = 0,
    this.amount = 0,
  });

  factory VendorBillTaxLine.fromJson(Map<String, dynamic> json) =>
      VendorBillTaxLine(
        taxType: erpText(json['tax_type']),
        code: erpText(json['tax_code']),
        isWithholding: json['is_withholding'] == true,
        rate: erpDouble(json['rate']) ?? 0,
        base: erpDouble(json['base']) ?? 0,
        amount: erpDouble(json['amount']) ?? 0,
      );
}

/// What happened to a bill's balance: it was billed, paid, adjusted, credited.
class VendorBillEvent {
  /// `BILL`, `PAYMENT`, `ADJUSTMENT`, `DEBIT_NOTE` or `REVERSAL`.
  final String kind;
  final String? date;
  final String document;

  /// The record behind [document]: a payment, a vendor adjustment, a debit
  /// note. Empty for the bill's own row.
  final String documentId;
  final String description;

  /// Negative when it reduced what is owed.
  final double amount;
  final double balance;

  /// An advance adjusted against the bill, or its reversal: the web links
  /// these to the vendor adjustment page.
  bool get isAdjustment =>
      documentId.isNotEmpty &&
      (kind == 'ADJUSTMENT' ||
          (kind == 'REVERSAL' && description.startsWith('Adjustment')));

  const VendorBillEvent({
    this.kind = '',
    this.date,
    this.document = '',
    this.documentId = '',
    this.description = '',
    this.amount = 0,
    this.balance = 0,
  });

  factory VendorBillEvent.fromJson(Map<String, dynamic> json) =>
      VendorBillEvent(
        kind: erpText(json['kind']),
        date: erpOptionalText(json['date']),
        document: erpText(json['document']),
        documentId: erpText(json['document_id']),
        description: erpText(json['description']),
        amount: erpDouble(json['amount']) ?? 0,
        balance: erpDouble(json['balance']) ?? 0,
      );
}

/// A payment or adjustment that holds part of the bill but is not posted yet.
class VendorBillPending {
  final String kind;
  final String document;
  final String status;
  final double amount;

  const VendorBillPending({
    this.kind = '',
    this.document = '',
    this.status = '',
    this.amount = 0,
  });

  factory VendorBillPending.fromJson(Map<String, dynamic> json) =>
      VendorBillPending(
        kind: erpText(json['kind']),
        document: erpText(json['document']),
        status: erpText(json['status']),
        amount: erpDouble(json['amount']) ?? 0,
      );
}

/// A vendor bill with its lines, charges, taxes and settlement.
class VendorBillRecord {
  final String id;
  final String billNo;
  final String billType;
  final String billTypeLabel;
  final String invoiceNo;
  final String? invoiceDate;
  final String? invoiceReceivedDate;
  final String status;
  final String statusLabel;
  final String matchStatus;
  final String matchStatusLabel;
  final String paymentStatus;
  final String paymentStatusLabel;
  final String companyId;
  final String purchaseOrderId;
  final String poNo;
  final String supplierId;
  final String supplierName;

  final double gross;
  final double discount;
  final double vat;
  final double ait;
  final double addedByAdjustments;
  final double deductedByAdjustments;
  final double otherCharges;
  final double totalPayable;
  final double priceVariance;
  final double exchangeRate;
  final double settled;
  final double credited;
  final double advanceAdjusted;
  final double openAmount;

  final bool paymentHold;
  final String holdReason;
  final String journalEntryId;
  final String journalDocNo;
  final String journalStatus;
  final String remarks;
  final String rejectionReason;
  final String? rejectedAt;
  final String? createdAt;
  final String? lastUpdatedAt;

  final List<VendorBillLine> lines;
  final List<VendorBillAdjustment> adjustments;
  final List<VendorBillTaxLine> taxLines;
  final double totalVat;
  final double totalWithheld;
  final List<VendorBillEvent> events;
  final List<VendorBillPending> pending;

  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  const VendorBillRecord({
    required this.id,
    this.billNo = '',
    this.billType = '',
    this.billTypeLabel = '',
    this.invoiceNo = '',
    this.invoiceDate,
    this.invoiceReceivedDate,
    this.status = '',
    this.statusLabel = '',
    this.matchStatus = '',
    this.matchStatusLabel = '',
    this.paymentStatus = '',
    this.paymentStatusLabel = '',
    this.companyId = '',
    this.purchaseOrderId = '',
    this.poNo = '',
    this.supplierId = '',
    this.supplierName = '',
    this.gross = 0,
    this.discount = 0,
    this.vat = 0,
    this.ait = 0,
    this.addedByAdjustments = 0,
    this.deductedByAdjustments = 0,
    this.otherCharges = 0,
    this.totalPayable = 0,
    this.priceVariance = 0,
    this.exchangeRate = 1,
    this.settled = 0,
    this.credited = 0,
    this.advanceAdjusted = 0,
    this.openAmount = 0,
    this.paymentHold = false,
    this.holdReason = '',
    this.journalEntryId = '',
    this.journalDocNo = '',
    this.journalStatus = '',
    this.remarks = '',
    this.rejectionReason = '',
    this.rejectedAt,
    this.createdAt,
    this.lastUpdatedAt,
    this.lines = const [],
    this.adjustments = const [],
    this.taxLines = const [],
    this.totalVat = 0,
    this.totalWithheld = 0,
    this.events = const [],
    this.pending = const [],
    this.signatoryDetails = const {},
    this.signatoryHistory,
  });

  bool get isDraft => status == VendorBillStatus.draft;
  bool get isPosted => status == VendorBillStatus.posted;

  /// A draft or a bill waiting for its signatories can still be turned down.
  bool get isRejectable =>
      status == VendorBillStatus.draft ||
      status == VendorBillStatus.pendingApproval;

  /// Whether any line is over tolerance: the server will not take it for
  /// approval.
  bool get hasException =>
      lines.any((line) => line.matchStatus == VendorBillMatch.exception);

  factory VendorBillRecord.fromJson(Map<String, dynamic> response) {
    // The detail answer is wrapped in `data`.
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    final history = erpMapOf(json['settlement_history']);
    final tax = erpMapOf(json['tax_summary']);
    return VendorBillRecord(
      id: erpText(json['id']),
      billNo: erpText(json['bill_no']),
      billType: erpText(json['bill_type']),
      billTypeLabel: erpText(json['bill_type_display']),
      invoiceNo: erpText(json['supplier_invoice_no']),
      invoiceDate: erpOptionalText(json['supplier_invoice_date']),
      invoiceReceivedDate: erpOptionalText(
        json['supplier_invoice_received_date'],
      ),
      status: erpText(json['status']),
      statusLabel: erpText(json['status_display']),
      matchStatus: erpText(json['match_status']),
      matchStatusLabel: erpText(json['match_status_display']),
      paymentStatus: erpText(json['payment_status']),
      paymentStatusLabel: erpText(json['payment_status_display']),
      companyId: erpText(json['company']),
      purchaseOrderId: erpText(json['purchase_order']),
      poNo: erpText(json['po_no']),
      supplierId: erpText(json['supplier']),
      supplierName: erpText(json['supplier_name']),
      gross: erpDouble(json['gross_amount']) ?? 0,
      discount: erpDouble(json['discount_amount']) ?? 0,
      vat: erpDouble(json['vat_amount']) ?? 0,
      ait: erpDouble(json['ait_amount']) ?? 0,
      addedByAdjustments: erpDouble(json['adjustment_added_amount']) ?? 0,
      deductedByAdjustments: erpDouble(json['adjustment_deducted_amount']) ?? 0,
      otherCharges: erpDouble(json['other_charges']) ?? 0,
      totalPayable: erpDouble(json['total_payable']) ?? 0,
      priceVariance: erpDouble(json['price_variance_amount']) ?? 0,
      exchangeRate: erpDouble(json['exchange_rate']) ?? 1,
      settled: erpDouble(json['settled_amount']) ?? 0,
      credited: erpDouble(json['credited_amount']) ?? 0,
      advanceAdjusted: erpDouble(json['advance_adjusted_amount']) ?? 0,
      openAmount: erpDouble(json['open_amount']) ?? 0,
      paymentHold: json['payment_hold'] == true,
      holdReason: erpText(json['hold_reason']),
      journalEntryId: erpText(json['journal_entry']),
      journalDocNo: erpText(json['journal_doc_no']),
      journalStatus: erpText(json['journal_entry_status']),
      remarks: erpText(json['remarks']),
      rejectionReason: erpText(json['rejection_reason']),
      rejectedAt: erpOptionalText(json['rejected_at']),
      createdAt: erpOptionalText(json['created_at']),
      lastUpdatedAt: erpOptionalText(json['last_updated_at']),
      lines: [
        for (final row in erpRowsOf(json['line_items']))
          VendorBillLine.fromJson(row),
      ],
      adjustments: [
        for (final row in erpRowsOf(json['adjustments']))
          VendorBillAdjustment.fromJson(row),
      ],
      taxLines: [
        for (final row in erpRowsOf(tax['lines']))
          VendorBillTaxLine.fromJson(row),
      ],
      totalVat: erpDouble(tax['total_tax_added']) ?? 0,
      totalWithheld: erpDouble(tax['total_tax_withheld']) ?? 0,
      events: [
        for (final row in erpRowsOf(history['events']))
          VendorBillEvent.fromJson(row),
      ],
      pending: [
        for (final row in erpRowsOf(history['pending']))
          VendorBillPending.fromJson(row),
      ],
      signatoryDetails: erpSignatoryLayers(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
    );
  }
}

/// The three-way match of a bill, computed by the server before submitting.
class VendorBillMatchResult {
  final String matchStatus;
  final double? tolerancePercentage;
  final double poValue;
  final double receivedValue;
  final double invoiceValue;
  final double priceVariance;

  /// Where the variance comes from; null when the server did not break it down.
  final ({
    double unitPrice,
    double discount,
    double adjustments,
    double otherCharges,
    double fxAndRounding,
    double ppvBase,
  })?
  breakdown;

  /// What the PO's terms make of the billed goods; null for a freight bill.
  final double? poExpectedPayable;
  final double differenceFromPo;
  final int matchedLines;
  final int varianceLines;
  final int exceptionLines;
  final int totalLines;

  const VendorBillMatchResult({
    this.matchStatus = '',
    this.tolerancePercentage,
    this.poValue = 0,
    this.receivedValue = 0,
    this.invoiceValue = 0,
    this.priceVariance = 0,
    this.breakdown,
    this.poExpectedPayable,
    this.differenceFromPo = 0,
    this.matchedLines = 0,
    this.varianceLines = 0,
    this.exceptionLines = 0,
    this.totalLines = 0,
  });

  factory VendorBillMatchResult.fromJson(Map<String, dynamic> response) {
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    final summary = erpMapOf(json['summary']);
    final split = erpMapOf(summary['variance_breakdown']);
    double figure(String key) => erpDouble(split[key]) ?? 0;
    return VendorBillMatchResult(
      matchStatus: erpText(json['match_status']),
      tolerancePercentage: erpDouble(json['tolerance_percentage']),
      poValue: erpDouble(summary['po_value']) ?? 0,
      receivedValue: erpDouble(summary['received_value']) ?? 0,
      invoiceValue: erpDouble(summary['invoice_value']) ?? 0,
      priceVariance: erpDouble(summary['price_variance_amount']) ?? 0,
      breakdown: split.isEmpty
          ? null
          : (
              unitPrice: figure('unit_price'),
              discount: figure('discount'),
              adjustments: figure('adjustments'),
              otherCharges: figure('other_charges'),
              fxAndRounding: figure('fx_and_rounding_base'),
              ppvBase: figure('ppv_base'),
            ),
      poExpectedPayable: erpDouble(summary['po_expected_payable']),
      differenceFromPo: erpDouble(summary['difference_from_po']) ?? 0,
      matchedLines: erpInt(summary['matched_lines']) ?? 0,
      varianceLines: erpInt(summary['variance_lines']) ?? 0,
      exceptionLines: erpInt(summary['exception_lines']) ?? 0,
      totalLines: erpInt(summary['total_lines']) ?? 0,
    );
  }
}

/// What the PO says one adjustment should come to for a received line.
class ExpectedAdjustment {
  final String poAdjustmentId;
  final String name;
  final String direction;
  final bool inItemCost;
  final double amount;

  const ExpectedAdjustment({
    required this.poAdjustmentId,
    this.name = '',
    this.direction = 'ADD',
    this.inItemCost = false,
    this.amount = 0,
  });

  bool get isDeduction => direction == 'DEDUCT';

  factory ExpectedAdjustment.fromJson(Map<String, dynamic> json) =>
      ExpectedAdjustment(
        poAdjustmentId: erpText(json['po_adjustment']),
        name: erpText(json['name']),
        direction: erpText(json['direction']),
        inItemCost: json['in_item_cost'] == true,
        amount: erpDouble(json['amount']) ?? 0,
      );
}

/// A received GRN line that can still be billed.
class BillableGrnLine {
  final String grnLineId;
  final String grnNo;
  final String purchaseOrderId;
  final String poNo;
  final String itemName;
  final double poUnitPrice;
  final double receivedQuantity;
  final double availableToBill;

  /// The PO's discount for billing all of [availableToBill].
  final double expectedDiscount;
  final List<ExpectedAdjustment> expectedAdjustments;

  /// The PO line's rates, which the bill line follows unless typed over.
  final double? vatPercentage;
  final double? aitPercentage;

  const BillableGrnLine({
    required this.grnLineId,
    this.grnNo = '',
    this.purchaseOrderId = '',
    this.poNo = '',
    this.itemName = '',
    this.poUnitPrice = 0,
    this.receivedQuantity = 0,
    this.availableToBill = 0,
    this.expectedDiscount = 0,
    this.expectedAdjustments = const [],
    this.vatPercentage,
    this.aitPercentage,
  });

  /// The part of [amount] that billing [quantity] of the available quantity
  /// carries.
  double shareOf(double amount, double quantity) =>
      availableToBill > 0 ? amount * quantity / availableToBill : 0;

  factory BillableGrnLine.fromJson(Map<String, dynamic> json) =>
      BillableGrnLine(
        grnLineId: erpText(json['grn_line']),
        grnNo: erpText(json['grn_no']),
        purchaseOrderId: erpText(json['purchase_order']),
        poNo: erpText(json['po_no']),
        itemName: erpText(json['item_name']),
        poUnitPrice: erpDouble(json['po_unit_price']) ?? 0,
        receivedQuantity: erpDouble(json['received_quantity']) ?? 0,
        availableToBill: erpDouble(json['available_to_bill']) ?? 0,
        expectedDiscount: erpDouble(json['expected_discount']) ?? 0,
        expectedAdjustments: [
          for (final row in erpRowsOf(json['expected_adjustments']))
            ExpectedAdjustment.fromJson(row),
        ],
        vatPercentage: erpDouble(json['vat_percentage']),
        aitPercentage: erpDouble(json['ait_percentage']),
      );
}

/// A supplier the bill can be raised against.
class BillSupplier extends ErpOption {
  const BillSupplier({required super.id, required super.label});

  factory BillSupplier.fromJson(Map<String, dynamic> json) =>
      BillSupplier(id: erpText(json['id']), label: erpText(json['label']));
}

/// What the server answers a new bill with.
typedef VendorBillCreated = ({String id, String billNo});

/// What the form holds for one GRN line the user billed.
class BillLineEntry {
  final String grnLineId;
  final double billedQuantity;
  final double invoiceUnitPrice;

  /// Null where the user left it blank: the server follows the PO.
  final double? vatPercentage;
  final double? aitPercentage;
  final double? discount;

  const BillLineEntry({
    required this.grnLineId,
    required this.billedQuantity,
    required this.invoiceUnitPrice,
    this.vatPercentage,
    this.aitPercentage,
    this.discount,
  });

  Map<String, dynamic> toBody() => {
    'grn_line': grnLineId,
    'billed_quantity': billedQuantity,
    'invoice_unit_price': invoiceUnitPrice,
    'vat_percentage': ?vatPercentage,
    'ait_percentage': ?aitPercentage,
    'discount_amount': ?discount,
  };
}

/// A new bill, as the form sends it.
class VendorBillDraft {
  final String supplierId;
  final String purchaseOrderId;
  final String billType;
  final String invoiceNo;
  final String invoiceDate;
  final String? invoiceReceivedDate;
  final double? exchangeRate;
  final double otherCharges;
  final String remarks;
  final List<BillLineEntry> lines;

  /// The invoiced amount of each PO adjustment the user typed, by its id.
  final Map<String, double> adjustmentAmounts;

  const VendorBillDraft({
    required this.supplierId,
    required this.purchaseOrderId,
    required this.billType,
    required this.invoiceNo,
    required this.invoiceDate,
    this.invoiceReceivedDate,
    this.exchangeRate,
    this.otherCharges = 0,
    this.remarks = '',
    this.lines = const [],
    this.adjustmentAmounts = const {},
  });

  Map<String, dynamic> toBody() => {
    'purchase_order': purchaseOrderId,
    'bill_type': billType,
    'supplier': supplierId,
    'supplier_invoice_no': invoiceNo.trim(),
    'supplier_invoice_date': invoiceDate,
    'supplier_invoice_received_date': invoiceReceivedDate,
    'exchange_rate': exchangeRate,
    'other_charges': otherCharges,
    'remarks': remarks,
    'line_items': [for (final line in lines) line.toBody()],
    'adjustments': [
      for (final entry in adjustmentAmounts.entries)
        {'po_adjustment': entry.key, 'amount': entry.value},
    ],
  };
}

// ── Editing a draft ─────────────────────────────────────────────────────────

/// A figure as a field holds it: no trailing zeros, up to [digits] decimals.
String billEditable(double value, {int digits = 3}) {
  final text = value.toStringAsFixed(digits);
  return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

/// What an edit form holds for one bill line, as typed.
class BillLineEdit {
  String billedQuantity;
  String invoiceUnitPrice;
  String discount;
  String vatPercentage;
  String aitPercentage;

  BillLineEdit({
    this.billedQuantity = '',
    this.invoiceUnitPrice = '',
    this.discount = '',
    this.vatPercentage = '',
    this.aitPercentage = '',
  });

  /// The line as it is saved.
  factory BillLineEdit.of(VendorBillLine line) => BillLineEdit(
    billedQuantity: billEditable(line.billedQuantity),
    invoiceUnitPrice: billEditable(line.invoiceUnitPrice, digits: 6),
    discount: billEditable(line.discount),
    vatPercentage: billEditable(line.vatPercentage, digits: 2),
    aitPercentage: billEditable(line.aitPercentage, digits: 2),
  );
}

bool _same(String typed, double original) {
  final value = double.tryParse(typed.trim());
  return value != null && (value - original).abs() < 1e-9;
}

/// What the edit of [record] sends: only what the user changed, as the web
/// does. Empty when nothing changed.
///
/// A line's blank field is left alone. A blank adjustment amount goes back to
/// following the PO, which is only said when it had been typed over.
Map<String, dynamic> vendorBillEditBody({
  required VendorBillRecord record,
  required String invoiceNo,
  required String invoiceDate,
  required String receivedDate,
  required String exchangeRate,
  required String otherCharges,
  required String remarks,
  required Map<String, BillLineEdit> lines,
  required Map<String, String> adjustments,
}) {
  final body = <String, dynamic>{};
  if (invoiceNo.trim() != record.invoiceNo) {
    body['supplier_invoice_no'] = invoiceNo.trim();
  }
  if (invoiceDate != (record.invoiceDate ?? '')) {
    body['supplier_invoice_date'] = invoiceDate;
  }
  if (receivedDate != (record.invoiceReceivedDate ?? '')) {
    body['supplier_invoice_received_date'] = receivedDate.isEmpty
        ? null
        : receivedDate;
  }
  if (exchangeRate.trim().isEmpty ||
      !_same(exchangeRate, record.exchangeRate)) {
    // A blank rate is no rate: the server takes the PO's.
    body['exchange_rate'] = double.tryParse(exchangeRate.trim());
  }
  if (!_same(
    otherCharges.trim().isEmpty ? '0' : otherCharges,
    record.otherCharges,
  )) {
    body['other_charges'] = double.tryParse(otherCharges.trim()) ?? 0;
  }
  if (remarks.trim() != record.remarks) body['remarks'] = remarks.trim();

  final changedLines = <Map<String, dynamic>>[];
  for (final line in record.lines) {
    final edit = lines[line.id];
    if (edit == null) continue;
    final changed = <String, dynamic>{};
    void field(String key, String typed, double original) {
      if (typed.trim().isEmpty || _same(typed, original)) return;
      final value = double.tryParse(typed.trim());
      if (value != null) changed[key] = value;
    }

    field('billed_quantity', edit.billedQuantity, line.billedQuantity);
    field('invoice_unit_price', edit.invoiceUnitPrice, line.invoiceUnitPrice);
    field('discount_amount', edit.discount, line.discount);
    field('vat_percentage', edit.vatPercentage, line.vatPercentage);
    field('ait_percentage', edit.aitPercentage, line.aitPercentage);
    if (changed.isNotEmpty) changedLines.add({'id': line.id, ...changed});
  }
  if (changedLines.isNotEmpty) body['line_items'] = changedLines;

  final changedAdjustments = <Map<String, dynamic>>[];
  for (final adjustment in record.adjustments) {
    final typed = adjustments[adjustment.id] ?? '';
    if (typed.trim().isEmpty) {
      if (adjustment.overridden) {
        changedAdjustments.add({
          'id': adjustment.id,
          'po_adjustment': adjustment.poAdjustmentId,
          'reset': true,
        });
      }
    } else if (!_same(typed, adjustment.amount)) {
      changedAdjustments.add({
        'id': adjustment.id,
        'po_adjustment': adjustment.poAdjustmentId,
        'amount': double.tryParse(typed.trim()),
      });
    }
  }
  if (changedAdjustments.isNotEmpty) body['adjustments'] = changedAdjustments;
  return body;
}
