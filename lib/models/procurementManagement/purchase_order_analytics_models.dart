// What sits around a purchase order beyond its own record: how it compares to
// the budget, what it was bought for before, the goods receipts and bills made
// against it, what was consumed or moved out of the stock it brought in, and
// how an employee-paid purchase is settled with the buyer.
import '../common/erp_json.dart';

// ── Budget variance ─────────────────────────────────────────────────────────

class PoBudgetLine {
  final String lineId;
  final String itemName;
  final String orderUom;
  final bool hasBudget;
  final double plannedRate;
  final double purchaseRate;
  final double variance;
  final double? variancePct;
  final bool uomMismatch;
  final String budgetUom;

  const PoBudgetLine({
    required this.lineId,
    this.itemName = '',
    this.orderUom = '',
    this.hasBudget = false,
    this.plannedRate = 0,
    this.purchaseRate = 0,
    this.variance = 0,
    this.variancePct,
    this.uomMismatch = false,
    this.budgetUom = '',
  });

  factory PoBudgetLine.fromJson(Map<String, dynamic> json) => PoBudgetLine(
    lineId: erpText(json['line_id']),
    itemName: erpText(json['item_name']),
    orderUom: erpText(json['order_uom']),
    hasBudget: json['has_budget'] == true,
    plannedRate: erpDouble(json['planned_rate']) ?? 0,
    purchaseRate: erpDouble(json['unit_price_base']) ?? 0,
    variance: erpDouble(json['variance']) ?? 0,
    variancePct: erpDouble(json['variance_pct']),
    uomMismatch: json['uom_mismatch'] == true,
    budgetUom: erpText(json['budget_uom']),
  );
}

class PoBudgetSummary {
  final double plannedValue;
  final double actualValue;
  final double variance;
  final double? variancePct;
  final int budgetedLineCount;
  final int overBudgetLineCount;
  final int unbudgetedLineCount;

  const PoBudgetSummary({
    this.plannedValue = 0,
    this.actualValue = 0,
    this.variance = 0,
    this.variancePct,
    this.budgetedLineCount = 0,
    this.overBudgetLineCount = 0,
    this.unbudgetedLineCount = 0,
  });

  bool get isOver => variance > 0;

  factory PoBudgetSummary.fromJson(Map<String, dynamic> json) =>
      PoBudgetSummary(
        plannedValue: erpDouble(json['planned_value']) ?? 0,
        actualValue: erpDouble(json['actual_value']) ?? 0,
        variance: erpDouble(json['variance']) ?? 0,
        variancePct: erpDouble(json['variance_pct']),
        budgetedLineCount: erpInt(json['budgeted_line_count']) ?? 0,
        overBudgetLineCount: erpInt(json['over_budget_line_count']) ?? 0,
        unbudgetedLineCount: erpInt(json['unbudgeted_line_count']) ?? 0,
      );
}

/// The planned BOQ rate against the rate this order pays, per line.
class PoBudgetComparison {
  final bool hasAnyBudget;
  final String currencyCode;
  final PoBudgetSummary summary;
  final List<PoBudgetLine> lines;

  const PoBudgetComparison({
    this.hasAnyBudget = false,
    this.currencyCode = '',
    this.summary = const PoBudgetSummary(),
    this.lines = const [],
  });

  List<PoBudgetLine> get budgeted => [
    for (final line in lines)
      if (line.hasBudget) line,
  ];

  bool get hasUomMismatch => lines.any((l) => l.uomMismatch);

  factory PoBudgetComparison.fromJson(Map<String, dynamic> json) =>
      PoBudgetComparison(
        hasAnyBudget: json['has_any_budget'] == true,
        currencyCode: erpText(json['currency_code']),
        summary: PoBudgetSummary.fromJson(erpMapOf(json['summary'])),
        lines: [
          for (final row in erpRowsOf(json['lines']))
            PoBudgetLine.fromJson(row),
        ],
      );
}

// ── Price intelligence ──────────────────────────────────────────────────────

class PoPricePoint {
  final String poId;
  final String poNo;
  final String supplierName;
  final String? purchasedAt;
  final double quantity;
  final String uom;
  final String currencyCode;
  final double unitPrice;
  final double unitPriceBase;

  const PoPricePoint({
    this.poId = '',
    this.poNo = '',
    this.supplierName = '',
    this.purchasedAt,
    this.quantity = 0,
    this.uom = '',
    this.currencyCode = '',
    this.unitPrice = 0,
    this.unitPriceBase = 0,
  });

  factory PoPricePoint.fromJson(Map<String, dynamic> json) => PoPricePoint(
    poId: erpText(json['po_id']),
    poNo: erpText(json['po_no']),
    supplierName: erpText(json['supplier_name']),
    purchasedAt: erpOptionalText(json['purchased_at']),
    quantity: erpDouble(json['quantity']) ?? 0,
    uom: erpText(json['uom']),
    currencyCode: erpText(json['currency_code']),
    unitPrice: erpDouble(json['unit_price']) ?? 0,
    unitPriceBase: erpDouble(json['unit_price_base']) ?? 0,
  );
}

class PoSupplierPrice {
  final String supplierName;
  final double lastPriceBase;

  const PoSupplierPrice({this.supplierName = '', this.lastPriceBase = 0});

  factory PoSupplierPrice.fromJson(Map<String, dynamic> json) =>
      PoSupplierPrice(
        supplierName: erpText(json['supplier_name']),
        lastPriceBase: erpDouble(json['last_price_base']) ?? 0,
      );
}

/// What suppliers charged for one item before, and how that moved.
class PoPriceHistory {
  final double best;
  final double average;
  final double worst;
  final int purchaseCount;
  final int supplierCount;
  final List<PoSupplierPrice> bySupplier;
  final List<PoPricePoint> points;

  const PoPriceHistory({
    this.best = 0,
    this.average = 0,
    this.worst = 0,
    this.purchaseCount = 0,
    this.supplierCount = 0,
    this.bySupplier = const [],
    this.points = const [],
  });

  bool get hasHistory => points.isNotEmpty;

  factory PoPriceHistory.fromJson(Map<String, dynamic> json) {
    final summary = erpMapOf(json['summary']);
    return PoPriceHistory(
      best: erpDouble(summary['best_price_base']) ?? 0,
      average: erpDouble(summary['avg_price_base']) ?? 0,
      worst: erpDouble(summary['worst_price_base']) ?? 0,
      purchaseCount: erpInt(summary['purchase_count']) ?? 0,
      supplierCount: erpInt(summary['supplier_count']) ?? 0,
      bySupplier: [
        for (final row in erpRowsOf(json['by_supplier']))
          PoSupplierPrice.fromJson(row),
      ],
      points: [
        for (final row in erpRowsOf(json['points'])) PoPricePoint.fromJson(row),
      ],
    );
  }
}

// ── Accounting ──────────────────────────────────────────────────────────────

class PoPaymentProgress {
  final double totalPayable;
  final double billed;
  final double settled;
  final double outstanding;

  const PoPaymentProgress({
    this.totalPayable = 0,
    this.billed = 0,
    this.settled = 0,
    this.outstanding = 0,
  });

  factory PoPaymentProgress.fromJson(Map<String, dynamic> json) =>
      PoPaymentProgress(
        totalPayable: erpDouble(json['total_payable_base']) ?? 0,
        billed: erpDouble(json['billed_amount']) ?? 0,
        settled: erpDouble(json['settled_amount']) ?? 0,
        outstanding: erpDouble(json['outstanding']) ?? 0,
      );
}

/// A voucher a document was posted to.
class PoVoucherRef {
  final String id;
  final String docNo;
  final String status;

  const PoVoucherRef({this.id = '', this.docNo = '', this.status = ''});

  bool get exists => id.isNotEmpty;

  /// What to call it: its number, or "Draft voucher" before it has one.
  String get label => docNo.isNotEmpty ? docNo : 'Draft voucher';
}

class PoGoodsReceipt {
  final String id;
  final String grnNo;
  final String status;
  final double value;
  final PoVoucherRef voucher;

  const PoGoodsReceipt({
    this.id = '',
    this.grnNo = '',
    this.status = '',
    this.value = 0,
    this.voucher = const PoVoucherRef(),
  });

  factory PoGoodsReceipt.fromJson(Map<String, dynamic> json) => PoGoodsReceipt(
    id: erpText(json['grn_id']),
    grnNo: erpText(json['grn_no']),
    status: erpText(json['status']),
    value: erpDouble(json['grn_value_base']) ?? 0,
    voucher: PoVoucherRef(
      id: erpText(json['journal_entry_id']),
      docNo: erpText(json['journal_doc_no']),
      status: erpText(json['journal_status']),
    ),
  );
}

class PoVendorBill {
  final String id;
  final String billNo;
  final String invoiceNo;
  final String paymentStatus;
  final double payable;
  final double settled;
  final PoVoucherRef voucher;

  const PoVendorBill({
    this.id = '',
    this.billNo = '',
    this.invoiceNo = '',
    this.paymentStatus = '',
    this.payable = 0,
    this.settled = 0,
    this.voucher = const PoVoucherRef(),
  });

  factory PoVendorBill.fromJson(Map<String, dynamic> json) => PoVendorBill(
    id: erpText(json['bill_id']),
    billNo: erpText(json['bill_no']),
    invoiceNo: erpText(json['supplier_invoice_no']),
    paymentStatus: erpText(json['payment_status']),
    payable: erpDouble(json['total_payable_base']) ?? 0,
    settled: erpDouble(json['settled_amount']) ?? 0,
    // A bill's voucher is always posted.
    voucher: PoVoucherRef(
      id: erpText(json['journal_entry_id']),
      docNo: erpText(json['journal_doc_no']),
      status: 'POSTED',
    ),
  );
}

/// The procurement-to-accounting trail of one order.
class PoAccountingSummary {
  final PoPaymentProgress? progress;
  final List<PoGoodsReceipt> receipts;
  final List<PoVendorBill> bills;

  const PoAccountingSummary({
    this.progress,
    this.receipts = const [],
    this.bills = const [],
  });

  factory PoAccountingSummary.fromJson(Map<String, dynamic> json) =>
      PoAccountingSummary(
        progress: json['payment_progress'] is Map
            ? PoPaymentProgress.fromJson(erpMapOf(json['payment_progress']))
            : null,
        receipts: [
          for (final row in erpRowsOf(json['grns']))
            PoGoodsReceipt.fromJson(row),
        ],
        bills: [
          for (final row in erpRowsOf(json['vendor_bills']))
            PoVendorBill.fromJson(row),
        ],
      );
}

// ── Stock consumed and moved ────────────────────────────────────────────────

/// One consumption of stock received on the order (a material issue's line).
class PoConsumptionRow {
  final String issueId;
  final String issueNo;
  final String? issueDate;
  final String status;
  final String warehouse;
  final String costCenter;
  final String itemName;
  final String itemSku;
  final String grnNo;
  final double quantity;
  final double totalCost;
  final PoVoucherRef voucher;

  const PoConsumptionRow({
    this.issueId = '',
    this.issueNo = '',
    this.issueDate,
    this.status = '',
    this.warehouse = '',
    this.costCenter = '',
    this.itemName = '',
    this.itemSku = '',
    this.grnNo = '',
    this.quantity = 0,
    this.totalCost = 0,
    this.voucher = const PoVoucherRef(),
  });

  factory PoConsumptionRow.fromJson(Map<String, dynamic> json) =>
      PoConsumptionRow(
        issueId: erpText(json['material_issue_id']),
        issueNo: erpText(json['issue_no']),
        issueDate: erpOptionalText(json['issue_date']),
        status: erpText(json['status']),
        warehouse: erpText(json['warehouse_name']),
        costCenter: erpText(json['cost_center_name']),
        itemName: erpText(json['item_name']),
        itemSku: erpText(json['item_sku']),
        grnNo: erpText(json['grn_no']),
        quantity: erpDouble(json['quantity']) ?? 0,
        totalCost: erpDouble(json['total_cost']) ?? 0,
        voucher: PoVoucherRef(
          id: erpText(json['journal_entry']),
          docNo: erpText(json['journal_doc_no']),
          status: erpText(json['journal_entry_status']),
        ),
      );
}

class PoConsumption {
  final List<PoConsumptionRow> rows;
  final double totalQuantity;
  final double totalValue;

  const PoConsumption({
    this.rows = const [],
    this.totalQuantity = 0,
    this.totalValue = 0,
  });

  factory PoConsumption.fromJson(Map<String, dynamic> json) {
    final totals = erpMapOf(json['totals']);
    return PoConsumption(
      rows: [
        for (final row in erpRowsOf(json['rows']))
          PoConsumptionRow.fromJson(row),
      ],
      totalQuantity: erpDouble(totals['total_quantity']) ?? 0,
      totalValue: erpDouble(totals['total_value']) ?? 0,
    );
  }
}

/// One movement of stock received on the order to another warehouse.
class PoMovementRow {
  final String transferId;
  final String transferNo;
  final String? transferDate;
  final String status;
  final String statusLabel;
  final String source;
  final String destination;
  final String itemName;
  final String itemSku;
  final String grnNo;
  final double quantity;
  final double totalCost;
  final bool isReversed;
  final PoVoucherRef voucher;

  const PoMovementRow({
    this.transferId = '',
    this.transferNo = '',
    this.transferDate,
    this.status = '',
    this.statusLabel = '',
    this.source = '',
    this.destination = '',
    this.itemName = '',
    this.itemSku = '',
    this.grnNo = '',
    this.quantity = 0,
    this.totalCost = 0,
    this.isReversed = false,
    this.voucher = const PoVoucherRef(),
  });

  factory PoMovementRow.fromJson(Map<String, dynamic> json) => PoMovementRow(
    transferId: erpText(json['stock_transfer_id']),
    transferNo: erpText(json['transfer_no']),
    transferDate: erpOptionalText(json['transfer_date']),
    status: erpText(json['status']),
    statusLabel: erpText(json['status_display']),
    source: erpText(json['source_warehouse_name']),
    destination: erpText(json['destination_warehouse_name']),
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    grnNo: erpText(json['grn_no']),
    quantity: erpDouble(json['quantity']) ?? 0,
    totalCost: erpDouble(json['total_cost']) ?? 0,
    isReversed: json['is_reversed'] == true,
    voucher: PoVoucherRef(
      id: erpText(json['journal_entry']),
      docNo: erpText(json['journal_doc_no']),
      status: erpText(json['journal_entry_status']),
    ),
  );
}

class PoMovement {
  final List<PoMovementRow> rows;
  final double totalQuantity;
  final double totalValue;

  const PoMovement({
    this.rows = const [],
    this.totalQuantity = 0,
    this.totalValue = 0,
  });

  factory PoMovement.fromJson(Map<String, dynamic> json) {
    final totals = erpMapOf(json['totals']);
    return PoMovement(
      rows: [
        for (final row in erpRowsOf(json['rows'])) PoMovementRow.fromJson(row),
      ],
      totalQuantity: erpDouble(totals['total_quantity']) ?? 0,
      totalValue: erpDouble(totals['total_value']) ?? 0,
    );
  }
}

// ── Employee-paid settlement ────────────────────────────────────────────────

/// Where the settlement with the buyer stands.
class PoSettlementBalance {
  final double amountToSettle;
  final bool companyOwesEmployee;
  final bool employeeHoldsAdvance;
  final double totalDebit;
  final double totalCredit;

  const PoSettlementBalance({
    this.amountToSettle = 0,
    this.companyOwesEmployee = false,
    this.employeeHoldsAdvance = false,
    this.totalDebit = 0,
    this.totalCredit = 0,
  });

  factory PoSettlementBalance.fromJson(Map<String, dynamic> json) =>
      PoSettlementBalance(
        amountToSettle: erpDouble(json['amount_to_settle']) ?? 0,
        companyOwesEmployee: json['company_owes_employee'] == true,
        employeeHoldsAdvance: json['employee_holds_advance'] == true,
        totalDebit: erpDouble(json['total_debit']) ?? 0,
        totalCredit: erpDouble(json['total_credit']) ?? 0,
      );
}

class PoSettlementShop {
  final String shop;
  final bool isLocalShop;
  final String document;
  final String date;
  final int lineCount;
  final double orderedTotal;
  final double vat;
  final double receivedTotal;
  final bool fullyReceived;

  const PoSettlementShop({
    this.shop = '',
    this.isLocalShop = false,
    this.document = '',
    this.date = '',
    this.lineCount = 0,
    this.orderedTotal = 0,
    this.vat = 0,
    this.receivedTotal = 0,
    this.fullyReceived = false,
  });

  factory PoSettlementShop.fromJson(Map<String, dynamic> json) {
    final challan = erpText(json['challan_no']);
    return PoSettlementShop(
      shop: erpText(json['shop']),
      isLocalShop: json['is_local_shop'] == true,
      document: challan.isNotEmpty ? challan : erpText(json['invoice_no']),
      date: erpText(json['challan_date']),
      lineCount: erpInt(json['line_count']) ?? 0,
      orderedTotal: erpDouble(json['ordered_total']) ?? 0,
      vat: erpDouble(json['value_added_tax_amount']) ?? 0,
      receivedTotal: erpDouble(json['received_total']) ?? 0,
      fullyReceived: json['fully_received'] == true,
    );
  }
}

class PoSettlementReceipt {
  final String grnNo;
  final String status;
  final String date;
  final PoVoucherRef voucher;

  const PoSettlementReceipt({
    this.grnNo = '',
    this.status = '',
    this.date = '',
    this.voucher = const PoVoucherRef(),
  });

  factory PoSettlementReceipt.fromJson(Map<String, dynamic> json) =>
      PoSettlementReceipt(
        grnNo: erpText(json['grn_no']),
        status: erpText(json['grn_status']),
        date: erpText(json['voucher_date']),
        voucher: PoVoucherRef(
          id: erpText(json['journal_entry_id']),
          docNo: erpText(json['voucher_no']),
          status: erpText(json['voucher_status']),
        ),
      );
}

class PoSettlementPayment {
  final String paymentNo;
  final String date;
  final String method;
  final String status;
  final double amount;

  const PoSettlementPayment({
    this.paymentNo = '',
    this.date = '',
    this.method = '',
    this.status = '',
    this.amount = 0,
  });

  factory PoSettlementPayment.fromJson(Map<String, dynamic> json) =>
      PoSettlementPayment(
        paymentNo: erpText(json['payment_no']),
        date: erpText(json['payment_date']),
        method: erpText(json['payment_method']),
        status: erpText(json['status']),
        amount: erpDouble(json['amount']) ?? 0,
      );
}

/// How an employee-paid purchase stands with the buyer: per shop bill, the
/// receipts and their vouchers, the payments, and the balance.
class PoEmployeeSettlement {
  final String employeeName;
  final double grandTotal;

  /// Null when the company has no employee purchase account set up.
  final PoSettlementBalance? balance;
  final List<PoSettlementShop> shops;
  final List<PoSettlementReceipt> receipts;
  final List<PoSettlementPayment> payments;

  const PoEmployeeSettlement({
    this.employeeName = '',
    this.grandTotal = 0,
    this.balance,
    this.shops = const [],
    this.receipts = const [],
    this.payments = const [],
  });

  factory PoEmployeeSettlement.fromJson(Map<String, dynamic> json) =>
      PoEmployeeSettlement(
        employeeName: erpText(
          erpMapOf(json['settlement_employee'])['employee_full_name'],
        ),
        grandTotal: erpDouble(json['grand_total']) ?? 0,
        balance: json['employee_balance'] is Map
            ? PoSettlementBalance.fromJson(erpMapOf(json['employee_balance']))
            : null,
        shops: [
          for (final row in erpRowsOf(json['shop_bills']))
            PoSettlementShop.fromJson(row),
        ],
        receipts: [
          for (final row in erpRowsOf(json['vouchers']))
            PoSettlementReceipt.fromJson(row),
        ],
        payments: [
          for (final row in erpRowsOf(json['payments']))
            PoSettlementPayment.fromJson(row),
        ],
      );
}
