import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';
import '../signatory_details_model.dart';

/// The keys of a purchase order's status.
abstract final class PurchaseOrderStatus {
  static const draft = 'DRAFT';
  static const pendingApproval = 'PENDING_APPROVAL';
  static const approved = 'APPROVED';
  static const sentToVendor = 'SENT_TO_VENDOR';
  static const partiallyReceived = 'PARTIALLY_RECEIVED';
  static const fullyReceived = 'FULLY_RECEIVED';
  static const partiallyBilled = 'PARTIALLY_BILLED';
  static const fullyBilled = 'FULLY_BILLED';
  static const closed = 'CLOSED';
  static const rejected = 'REJECTED';
  static const cancelled = 'CANCELLED';
}

/// How an order came to be: the three modes the create form offers.
abstract final class PurchaseOrderMode {
  static const direct = 'direct';
  static const fromRequisition = 'from_requisition';
  static const fromRaisedOrder = 'from_raised_po';

  /// The words the web has for each.
  static const labels = {
    direct: 'Direct Purchase',
    fromRequisition: 'From Requisition',
    fromRaisedOrder: 'From Raised PO',
  };

  /// The modes that start from a document whose items are ordered.
  static bool isFromSource(String mode) =>
      mode == fromRequisition || mode == fromRaisedOrder;
}

/// Who an order is settled with. Only a supplier is built here; an order an
/// employee paid for at local shops is shown, not made (see the guide).
abstract final class PurchaseOrderSettlement {
  static const supplier = 'SUPPLIER';
  static const employee = 'EMPLOYEE';
}

// ── Arithmetic ──────────────────────────────────────────────────────────────
//
// The server adds an order up in 3-decimal fixed point, rounding each part of
// each line half up before summing; the figures here do the same, in whole
// thousandths, so a preview agrees with what is stored.

int _milli(num value) => (value * 1000).round();
double _fromMilli(int milli) => milli / 1000;

/// [a] / [b] rounded half up (away from zero), for [b] above zero.
int _divHalfUp(int a, int b) {
  final quotient = (a.abs() * 2 + b) ~/ (2 * b);
  return a < 0 ? -quotient : quotient;
}

/// A figure rounded to three decimals.
double poRound(num value) => _fromMilli(_milli(value));

/// What one line comes to.
class PoLineFigures {
  final double gross;
  final double taxable;
  final double vat;
  final double ait;
  final double discount;
  final double total;

  const PoLineFigures({
    this.gross = 0,
    this.taxable = 0,
    this.vat = 0,
    this.ait = 0,
    this.discount = 0,
    this.total = 0,
  });

  /// gross = quantity × price; the discount comes off it; VAT is added and AIT
  /// withheld, each at the line's own rate on what is left.
  factory PoLineFigures.of({
    required double quantity,
    required double unitPrice,
    double vatPercentage = 0,
    double aitPercentage = 0,
    double discount = 0,
  }) {
    final gross = _divHalfUp(_milli(quantity) * _milli(unitPrice), 1000);
    final off = _milli(discount);
    final taxable = gross - off;
    final vat = _divHalfUp(taxable * _milli(vatPercentage), 100000);
    final ait = _divHalfUp(taxable * _milli(aitPercentage), 100000);
    return PoLineFigures(
      gross: _fromMilli(gross),
      taxable: _fromMilli(taxable),
      vat: _fromMilli(vat),
      ait: _fromMilli(ait),
      discount: _fromMilli(off),
      total: _fromMilli(taxable + vat - ait),
    );
  }
}

/// A charge or deduction on the whole order, applied once to the grand total.
class PoAdjustment {
  static const add = 'ADD';
  static const deduct = 'DEDUCT';

  final String id;
  final String name;

  /// [add] or [deduct].
  final String direction;
  final double amount;

  /// Whether it is spread over the lines into the cost of the stock received
  /// (freight, insurance) or kept out of it (an installation fee). Rows saved
  /// before the flag existed are in it.
  final bool inItemCost;

  const PoAdjustment({
    this.id = '',
    this.name = '',
    this.direction = add,
    this.amount = 0,
    this.inItemCost = true,
  });

  bool get isDeduction => direction == deduct;

  factory PoAdjustment.fromJson(Map<String, dynamic> json) => PoAdjustment(
    id: erpText(json['id']),
    name: erpText(json['name']),
    direction: erpText(json['direction']) == deduct ? deduct : add,
    amount: erpDouble(json['amount']) ?? 0,
    inItemCost: json['in_item_cost'] != false,
  );

  /// What the server takes.
  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'direction': direction,
    'amount': amount.toStringAsFixed(3),
    'in_item_cost': inItemCost,
  };
}

/// What an order's lines and adjustments add up to.
class PoTotals {
  final PoLineFigures lines;
  final double added;
  final double deducted;

  const PoTotals(this.lines, {this.added = 0, this.deducted = 0});

  factory PoTotals.of(
    Iterable<PoLineFigures> lines, [
    Iterable<PoAdjustment> adjustments = const [],
  ]) {
    var gross = 0, taxable = 0, vat = 0, ait = 0, discount = 0, total = 0;
    for (final line in lines) {
      gross += _milli(line.gross);
      taxable += _milli(line.taxable);
      vat += _milli(line.vat);
      ait += _milli(line.ait);
      discount += _milli(line.discount);
      total += _milli(line.total);
    }
    var added = 0, deducted = 0;
    for (final adjustment in adjustments) {
      if (adjustment.isDeduction) {
        deducted += _milli(adjustment.amount);
      } else {
        added += _milli(adjustment.amount);
      }
    }
    return PoTotals(
      PoLineFigures(
        gross: _fromMilli(gross),
        taxable: _fromMilli(taxable),
        vat: _fromMilli(vat),
        ait: _fromMilli(ait),
        discount: _fromMilli(discount),
        total: _fromMilli(total),
      ),
      added: _fromMilli(added),
      deducted: _fromMilli(deducted),
    );
  }

  /// The lines, before any adjustment.
  double get linesTotal => lines.total;

  double get grandTotal => poRound(linesTotal + added - deducted);
}

/// What is wrong with [adjustments], in the web's words; empty when nothing is.
/// [linesTotal] and [taxableTotal] (gross less line discounts) switch on the
/// two rules about deductions the server enforces.
List<String> poAdjustmentProblems(
  List<PoAdjustment> adjustments, {
  double? linesTotal,
  double? taxableTotal,
}) {
  final problems = <String>[];
  for (final (index, adjustment) in adjustments.indexed) {
    final name = adjustment.name.trim();
    final label = name.isEmpty ? 'Adjustment ${index + 1}' : name;
    if (name.isEmpty) {
      problems.add('Adjustment ${index + 1}: name is required.');
    }
    if (!(adjustment.amount > 0)) {
      problems.add('$label: enter an amount above 0.');
    }
  }
  // The rules below are about what deductions take away.
  if (adjustments.isEmpty) return problems;
  if (linesTotal != null) {
    final totals = PoTotals.of(const [], adjustments);
    if (poRound(linesTotal + totals.added - totals.deducted) < 0) {
      problems.add(
        'Deductions exceed the lines total — the grand total cannot be '
        'negative.',
      );
    }
  }
  if (taxableTotal != null) {
    final inCost = adjustments.where((a) => a.inItemCost);
    final net = PoTotals.of(const [], inCost);
    final deficit = net.deducted - net.added;
    if (deficit > 0 && deficit > taxableTotal + 0.0005) {
      problems.add(
        'Deductions marked as part of item cost exceed the goods value after '
        'line discounts — the received stock cost would be negative.',
      );
    }
  }
  return problems;
}

// ── The list ────────────────────────────────────────────────────────────────

/// A purchase order as the list shows it.
class PurchaseOrderRow {
  final String id;
  final String poNo;
  final String status;
  final String statusLabel;
  final String requisitionNo;
  final String rfqNo;

  /// An order an employee paid for has no supplier: the server names its shops
  /// here instead.
  final String supplierName;
  final String supplierCode;
  final String settlementMode;
  final String settlementEmployeeName;
  final int lineCount;
  final double subtotal;
  final double grandTotal;
  final String currencyCode;
  final String? expectedDeliveryDate;
  final String? createdAt;

  const PurchaseOrderRow({
    required this.id,
    this.poNo = '',
    this.status = '',
    this.statusLabel = '',
    this.requisitionNo = '',
    this.rfqNo = '',
    this.supplierName = '',
    this.supplierCode = '',
    this.settlementMode = PurchaseOrderSettlement.supplier,
    this.settlementEmployeeName = '',
    this.lineCount = 0,
    this.subtotal = 0,
    this.grandTotal = 0,
    this.currencyCode = '',
    this.expectedDeliveryDate,
    this.createdAt,
  });

  bool get isEmployeeSettled =>
      settlementMode == PurchaseOrderSettlement.employee;

  factory PurchaseOrderRow.fromJson(Map<String, dynamic> json) =>
      PurchaseOrderRow(
        id: erpText(json['id']),
        poNo: erpText(json['po_no']),
        status: erpText(json['status']),
        statusLabel: erpText(json['status_display']),
        requisitionNo: erpText(json['requisition_no']),
        rfqNo: erpText(json['source_rfq_no']),
        supplierName: erpText(json['supplier_name']),
        supplierCode: erpText(json['supplier_code']),
        settlementMode: erpText(json['settlement_mode']).isEmpty
            ? PurchaseOrderSettlement.supplier
            : erpText(json['settlement_mode']),
        settlementEmployeeName: erpText(json['settlement_employee_name']),
        lineCount: erpInt(json['line_items_count']) ?? 0,
        subtotal: erpDouble(json['subtotal']) ?? 0,
        grandTotal: erpDouble(json['grand_total']) ?? 0,
        currencyCode: erpText(json['purchase_currency_code']),
        expectedDeliveryDate: erpOptionalText(json['expected_delivery_date']),
        createdAt: erpOptionalText(json['created_at']),
      );
}

// ── The record ──────────────────────────────────────────────────────────────

/// One item of an order.
class PoLine {
  final String id;
  final int lineNo;
  final String itemId;
  final String itemName;
  final String itemSku;
  final String unitId;
  final String unitName;
  final String unitSymbol;
  final String description;
  final double quantity;
  final double unitPrice;
  final double vatPercentage;
  final double vatAmount;

  /// The tax code a rate came from, when it did; the server keeps that rate.
  final String vatCode;
  final double aitPercentage;
  final double aitAmount;
  final String aitCode;
  final double discount;
  final double total;

  /// What the receiving and billing of the goods have reached; only those
  /// documents change them.
  final double receivedQuantity;
  final double billedQuantity;

  /// Set when the item came from a requisition's line or a statement's award:
  /// the item itself cannot then be swapped.
  final String taggedRequisitionLineId;
  final String sourceAwardId;

  /// The shop an employee-paid item was bought at, and the bill it is on.
  final String shopName;
  final String challanId;
  final String challanDocumentNo;

  const PoLine({
    required this.id,
    this.lineNo = 0,
    this.itemId = '',
    this.itemName = '',
    this.itemSku = '',
    this.unitId = '',
    this.unitName = '',
    this.unitSymbol = '',
    this.description = '',
    this.quantity = 0,
    this.unitPrice = 0,
    this.vatPercentage = 0,
    this.vatAmount = 0,
    this.vatCode = '',
    this.aitPercentage = 0,
    this.aitAmount = 0,
    this.aitCode = '',
    this.discount = 0,
    this.total = 0,
    this.receivedQuantity = 0,
    this.billedQuantity = 0,
    this.taggedRequisitionLineId = '',
    this.sourceAwardId = '',
    this.shopName = '',
    this.challanId = '',
    this.challanDocumentNo = '',
  });

  /// The unit as the lines show it.
  String get unit => unitSymbol.isEmpty ? unitName : unitSymbol;

  bool get isFromSource =>
      taggedRequisitionLineId.isNotEmpty || sourceAwardId.isNotEmpty;

  PoLineFigures get figures => PoLineFigures.of(
    quantity: quantity,
    unitPrice: unitPrice,
    vatPercentage: vatPercentage,
    aitPercentage: aitPercentage,
    discount: discount,
  );

  factory PoLine.fromJson(Map<String, dynamic> json) => PoLine(
    id: erpText(json['id']),
    lineNo: erpInt(json['line_no']) ?? 0,
    itemId: erpText(json['item']),
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    unitId: erpText(json['order_unit']),
    unitName: erpText(json['unit_name']),
    unitSymbol: erpText(json['unit_symbol']),
    description: erpText(json['description']),
    quantity: erpDouble(json['ordered_quantity']) ?? 0,
    unitPrice: erpDouble(json['unit_price']) ?? 0,
    vatPercentage: erpDouble(json['value_added_tax_percentage']) ?? 0,
    vatAmount: erpDouble(json['value_added_tax_amount']) ?? 0,
    vatCode: erpText(json['vat_code']),
    aitPercentage: erpDouble(json['advance_income_tax_percentage']) ?? 0,
    aitAmount: erpDouble(json['advance_income_tax_amount']) ?? 0,
    aitCode: erpText(json['ait_code']),
    discount: erpDouble(json['discount_amount']) ?? 0,
    total: erpDouble(json['line_total']) ?? 0,
    receivedQuantity: erpDouble(json['received_quantity']) ?? 0,
    billedQuantity: erpDouble(json['billed_quantity']) ?? 0,
    taggedRequisitionLineId: erpText(json['tagged_requisition_line']),
    sourceAwardId: erpText(json['source_comparison_award']),
    shopName: erpText(json['shop_name']),
    challanId: erpText(json['challan']),
    challanDocumentNo: erpText(json['challan_document_no']),
  );
}

/// One shop's bill (challan or cash memo) on an employee-paid purchase.
class PoShopBill {
  final String id;
  final String shopId;
  final String shopName;
  final bool isLocalShop;
  final String challanNo;
  final String invoiceNo;
  final String documentNo;
  final String? challanDate;
  final int lineCount;

  const PoShopBill({
    required this.id,
    this.shopId = '',
    this.shopName = '',
    this.isLocalShop = false,
    this.challanNo = '',
    this.invoiceNo = '',
    this.documentNo = '',
    this.challanDate,
    this.lineCount = 0,
  });

  /// "Shop - 114", as the line forms name a bill.
  String get label {
    final shop = shopName.isEmpty ? 'Shop' : shopName;
    final document = documentNo.isNotEmpty
        ? documentNo
        : (challanNo.isNotEmpty ? challanNo : invoiceNo);
    return '$shop — ${document.isEmpty ? 'No challan' : document}';
  }

  factory PoShopBill.fromJson(Map<String, dynamic> json) => PoShopBill(
    id: erpText(json['id']),
    shopId: erpText(json['supplier']),
    shopName: erpText(json['shop_name']),
    isLocalShop: json['is_local_shop'] == true,
    challanNo: erpText(json['challan_no']),
    invoiceNo: erpText(json['invoice_no']),
    documentNo: erpText(json['document_no']),
    challanDate: erpOptionalText(json['challan_date']),
    lineCount: erpInt(json['line_count']) ?? 0,
  );
}

/// How one line's money reaches stock on receipt: its discounted value plus its
/// share of the adjustments marked part of item cost.
class PoCostAllocation {
  final double taxable;
  final double itemCost;
  final double unitItemCost;
  final List<PoAdjustment> adjustments;

  const PoCostAllocation({
    this.taxable = 0,
    this.itemCost = 0,
    this.unitItemCost = 0,
    this.adjustments = const [],
  });

  /// The item cost differs from the discounted value: adjustments were shared in.
  bool get differs => (itemCost - taxable).abs() > 0.0005;

  factory PoCostAllocation.fromJson(Map<String, dynamic> json) =>
      PoCostAllocation(
        taxable: erpDouble(json['taxable']) ?? 0,
        itemCost: erpDouble(json['item_cost']) ?? 0,
        unitItemCost: erpDouble(json['unit_item_cost']) ?? 0,
        adjustments: [
          for (final row in erpRowsOf(json['adjustments']))
            PoAdjustment.fromJson(row),
        ],
      );
}

/// The mirrored document in the sister company of an inter-company order.
class PoIntercompany {
  final String kind;
  final String number;
  final String status;
  final String linkStatus;
  final String message;
  final String seller;
  final String buyer;

  const PoIntercompany({
    this.kind = '',
    this.number = '',
    this.status = '',
    this.linkStatus = '',
    this.message = '',
    this.seller = '',
    this.buyer = '',
  });

  /// What the other side's document is called.
  String get label => switch (kind) {
    'sales_order' => 'Inter-company Sales Order',
    'purchase_order' => 'Buyer Purchase Order',
    'grn' => 'Buyer Goods Receipt',
    'vendor_bill' => 'Buyer Vendor Bill',
    'debit_note' => 'Buyer Debit Note',
    'sales_return' => 'Seller Sales Return',
    'credit_note' => 'Seller Credit Note',
    _ => 'Inter-company Document',
  };

  String get company =>
      const ['sales_order', 'sales_return', 'credit_note'].contains(kind)
      ? seller
      : buyer;

  /// The status worth showing: the link's own when it needs saying.
  String get shownStatus =>
      const ['AWAITING_GRN', 'CANCELLED', 'EXCEPTION'].contains(linkStatus)
      ? linkStatus
      : status;

  static PoIntercompany? tryParse(dynamic value) {
    final json = erpMapOf(value);
    if (erpText(json['kind']).isEmpty) return null;
    return PoIntercompany(
      kind: erpText(json['kind']),
      number: erpText(json['number']),
      status: erpText(json['status']),
      linkStatus: erpText(json['link_status']),
      message: erpText(json['message']),
      seller: erpText(json['seller']),
      buyer: erpText(json['buyer']),
    );
  }
}

/// A line of the source requisition the order did not take: it can still be
/// added while the order is a draft.
class PoSourceLine {
  /// The requisition line's id, which the order's line is tagged with.
  final String id;
  final String itemId;
  final String itemName;
  final String itemSku;
  final String unitId;
  final String unitName;
  final String unitSymbol;
  final double requisitionQuantity;

  /// What is already on orders.
  final double orderedQuantity;

  /// What is left to order, when the server says (it does for a raise).
  final double? remainingQuantity;
  final double unitPrice;
  final String specification;

  const PoSourceLine({
    required this.id,
    this.itemId = '',
    this.itemName = '',
    this.itemSku = '',
    this.unitId = '',
    this.unitName = '',
    this.unitSymbol = '',
    this.requisitionQuantity = 0,
    this.orderedQuantity = 0,
    this.remainingQuantity,
    this.unitPrice = 0,
    this.specification = '',
  });

  String get unit => unitSymbol.isEmpty ? unitName : unitSymbol;

  /// What a new line starts at: what is left to order.
  double get suggestedQuantity {
    final left = remainingQuantity ?? requisitionQuantity - orderedQuantity;
    return left > 0 ? left : requisitionQuantity;
  }

  factory PoSourceLine.fromJson(Map<String, dynamic> json) => PoSourceLine(
    id: erpText(json['id']),
    itemId: erpText(json['item_id']),
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    unitId: erpText(json['uom_id']),
    unitName: erpText(json['unit_name']),
    unitSymbol: erpText(json['unit_symbol']),
    requisitionQuantity: erpDouble(json['requisition_quantity']) ?? 0,
    orderedQuantity: erpDouble(json['ordered_quantity']) ?? 0,
    remainingQuantity: erpDouble(json['remaining_po_quantity']),
    unitPrice: erpDouble(json['unit_price']) ?? 0,
    specification: erpText(json['specification']),
  );
}

/// The requisition an order was made from.
class PoRequisition {
  final String requisitionId;
  final String requisitionNo;

  const PoRequisition({this.requisitionId = '', this.requisitionNo = ''});

  static PoRequisition? tryParse(dynamic value) => value is Map
      ? PoRequisition(
          requisitionId: erpText(value['requisition_id']),
          requisitionNo: erpText(value['requisition_no']),
        )
      : null;
}

/// A purchase order in full.
class PurchaseOrderRecord {
  final String id;
  final String poNo;
  final String status;
  final String statusLabel;
  final String mode;
  final String requisitionNo;
  final PoRequisition? requisition;
  final String rfqId;
  final String rfqNo;
  final String settlementMode;
  final String settlementEmployeeId;
  final String settlementEmployeeName;
  final List<PoShopBill> shopBills;
  final PoIntercompany? intercompany;
  final String createdById;

  final String supplierId;
  final String supplierName;
  final String supplierCode;

  final String purchaserName;
  final String createdByName;
  final String? createdAt;
  final String approvedByName;
  final String? approvedAt;
  final String lastUpdatedByName;
  final String? lastUpdatedAt;

  final String purchaseCurrencyId;
  final String purchaseCurrencyCode;
  final String exchangeCurrencyId;
  final String exchangeCurrencyCode;
  final double exchangeRate;

  /// The header rates only pre-fill new lines; a line is taxed at its own.
  final double defaultVatPercentage;
  final double defaultAitPercentage;
  final double? advanceRecoveryPercent;

  final double subtotal;
  final double vatAmount;
  final double aitAmount;
  final double discountAmount;
  final double linesTotal;
  final double subtotalAfterVat;
  final double grandTotal;
  final List<PoAdjustment> adjustments;

  final String? expectedDeliveryDate;
  final String deliveryAddress;
  final String deliveryContactPersonId;
  final String deliveryContactPersonName;
  final String deliveryContactNo;
  final String remarks;

  final String termsId;
  final String termsTitle;

  /// What the order carries: HTML, as the web's editor saves it.
  final String termsText;

  /// The template as it is now, to tell whether the order's copy was changed.
  final String termsTemplateText;

  final List<PoLine> lines;
  final List<PoSourceLine> excludedLines;

  /// How each line's money reaches stock, by line id; empty when the server
  /// could not work it out.
  final Map<String, PoCostAllocation> costAllocation;

  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  /// What the server allows now; the buttons need these and the permission.
  final bool canSubmit;
  final bool canResubmit;
  final bool canCancel;
  final bool canRaiseRfq;

  const PurchaseOrderRecord({
    required this.id,
    this.poNo = '',
    this.status = '',
    this.statusLabel = '',
    this.mode = '',
    this.requisitionNo = '',
    this.requisition,
    this.rfqId = '',
    this.rfqNo = '',
    this.settlementMode = PurchaseOrderSettlement.supplier,
    this.settlementEmployeeId = '',
    this.settlementEmployeeName = '',
    this.shopBills = const [],
    this.intercompany,
    this.createdById = '',
    this.supplierId = '',
    this.supplierName = '',
    this.supplierCode = '',
    this.purchaserName = '',
    this.createdByName = '',
    this.createdAt,
    this.approvedByName = '',
    this.approvedAt,
    this.lastUpdatedByName = '',
    this.lastUpdatedAt,
    this.purchaseCurrencyId = '',
    this.purchaseCurrencyCode = '',
    this.exchangeCurrencyId = '',
    this.exchangeCurrencyCode = '',
    this.exchangeRate = 1,
    this.defaultVatPercentage = 0,
    this.defaultAitPercentage = 0,
    this.advanceRecoveryPercent,
    this.subtotal = 0,
    this.vatAmount = 0,
    this.aitAmount = 0,
    this.discountAmount = 0,
    this.linesTotal = 0,
    this.subtotalAfterVat = 0,
    this.grandTotal = 0,
    this.adjustments = const [],
    this.expectedDeliveryDate,
    this.deliveryAddress = '',
    this.deliveryContactPersonId = '',
    this.deliveryContactPersonName = '',
    this.deliveryContactNo = '',
    this.remarks = '',
    this.termsId = '',
    this.termsTitle = '',
    this.termsText = '',
    this.termsTemplateText = '',
    this.lines = const [],
    this.excludedLines = const [],
    this.costAllocation = const {},
    this.signatoryDetails = const {},
    this.signatoryHistory,
    this.canSubmit = false,
    this.canResubmit = false,
    this.canCancel = false,
    this.canRaiseRfq = false,
  });

  bool get isDraft => status == PurchaseOrderStatus.draft;

  /// The header can be changed on a draft and on a rejected order.
  bool get isEditable =>
      status == PurchaseOrderStatus.draft ||
      status == PurchaseOrderStatus.rejected;

  /// The lines only on a draft.
  bool get linesEditable => isDraft;

  bool get isDirect => mode == PurchaseOrderMode.direct;

  bool get isEmployeeSettled =>
      settlementMode == PurchaseOrderSettlement.employee;

  /// An order that came from a statement has no supplier until one is given.
  bool get needsSupplier =>
      status == PurchaseOrderStatus.pendingApproval &&
      supplierId.isEmpty &&
      rfqId.isNotEmpty &&
      !isEmployeeSettled;

  /// Whether any goods were received or billed yet.
  bool get hasFulfilment =>
      lines.any((line) => line.receivedQuantity > 0 || line.billedQuantity > 0);

  int get shopBillCount => shopBills.length;

  /// What each line's stock cost comes to, by line id.
  Map<String, double> get stockCosts => {
    for (final entry in costAllocation.entries) entry.key: entry.value.itemCost,
  };

  /// Σ the lines' stock cost; null when the server sent none.
  double? get stockCostTotal => costAllocation.isEmpty
      ? null
      : poRound(stockCosts.values.fold<double>(0, (a, b) => a + b));

  double? get taxableAmount => poRound(subtotal - discountAmount);

  double get adjustmentsAdded => PoTotals.of(const [], adjustments).added;
  double get adjustmentsDeducted => PoTotals.of(const [], adjustments).deducted;

  /// The terms were changed from what the template says now.
  bool get termsModified =>
      termsTitle.isNotEmpty &&
      termsTemplateText.isNotEmpty &&
      termsText.isNotEmpty &&
      termsTemplateText != termsText;

  factory PurchaseOrderRecord.fromJson(Map<String, dynamic> json) {
    final costs = erpMapOf(json['cost_allocation']);
    final mode = erpText(json['po_creation_mode']);
    return PurchaseOrderRecord(
      id: erpText(json['id']),
      poNo: erpText(json['po_no']),
      status: erpText(json['status']),
      statusLabel: erpText(json['status_display']),
      mode: mode,
      requisitionNo: erpText(json['requisition_no']),
      requisition: PoRequisition.tryParse(json['requisition_detail']),
      rfqId: erpText(json['source_rfq']),
      rfqNo: erpText(json['source_rfq_no']),
      settlementMode: erpText(json['settlement_mode']).isEmpty
          ? PurchaseOrderSettlement.supplier
          : erpText(json['settlement_mode']),
      settlementEmployeeId: erpText(json['settlement_employee']),
      settlementEmployeeName: erpText(json['settlement_employee_name']),
      shopBills: [
        for (final row in erpRowsOf(json['shop_bills']))
          PoShopBill.fromJson(row),
      ],
      intercompany: PoIntercompany.tryParse(json['intercompany']),
      createdById: erpText(json['created_by']),
      supplierId: erpText(json['supplier']),
      supplierName: erpText(json['supplier_name']),
      supplierCode: erpText(json['supplier_code']),
      purchaserName: erpText(json['purchaser_name']),
      createdByName: erpText(json['created_by_name']),
      createdAt: erpOptionalText(json['created_at']),
      approvedByName: erpText(json['approved_by_name']),
      approvedAt: erpOptionalText(json['approved_at']),
      lastUpdatedByName: erpText(json['last_updated_by_name']),
      lastUpdatedAt: erpOptionalText(json['last_updated_at']),
      purchaseCurrencyId: erpText(json['purchase_currency']),
      purchaseCurrencyCode: erpText(json['purchase_currency_code']),
      exchangeCurrencyId: erpText(json['exchange_currency']),
      exchangeCurrencyCode: erpText(json['exchange_currency_code']),
      exchangeRate: erpDouble(json['exchange_rate']) ?? 1,
      defaultVatPercentage:
          erpDouble(json['default_value_added_tax_percentage']) ?? 0,
      defaultAitPercentage:
          erpDouble(json['default_advance_income_tax_percentage']) ?? 0,
      advanceRecoveryPercent: erpDouble(json['advance_recovery_percent']),
      subtotal: erpDouble(json['subtotal']) ?? 0,
      vatAmount: erpDouble(json['value_added_tax_amount']) ?? 0,
      aitAmount: erpDouble(json['advance_income_tax_amount']) ?? 0,
      discountAmount: erpDouble(json['discount_amount']) ?? 0,
      linesTotal: erpDouble(json['lines_total']) ?? 0,
      subtotalAfterVat: erpDouble(json['subtotal_after_vat']) ?? 0,
      grandTotal: erpDouble(json['grand_total']) ?? 0,
      adjustments: [
        for (final row in erpRowsOf(json['adjustments']))
          PoAdjustment.fromJson(row),
      ],
      expectedDeliveryDate: erpOptionalText(json['expected_delivery_date']),
      deliveryAddress: erpText(json['delivery_address']),
      deliveryContactPersonId: erpText(json['delivery_contact_person']),
      deliveryContactPersonName: erpText(json['delivery_contact_person_name']),
      deliveryContactNo: erpText(json['delivery_contact_person_contact_no']),
      remarks: erpText(json['remarks']),
      termsId: erpText(json['terms_and_conditions_id']),
      termsTitle: erpText(json['terms_and_conditions_title']),
      termsText: erpText(json['terms_and_conditions_text']),
      termsTemplateText: erpText(json['terms_and_conditions_template_text']),
      lines: [
        for (final row in erpRowsOf(json['line_items'])) PoLine.fromJson(row),
      ],
      excludedLines: [
        for (final row in erpRowsOf(json['excluded_lines']))
          PoSourceLine.fromJson(row),
      ],
      costAllocation: {
        for (final entry in costs.entries)
          entry.key: PoCostAllocation.fromJson(erpMapOf(entry.value)),
      },
      signatoryDetails: erpSignatoryLayers(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canSubmit: json['can_submit'] == true,
      canResubmit: json['can_resubmit'] == true,
      canCancel: json['can_cancel'] == true,
      canRaiseRfq: json['can_raise_for_rfq'] == true,
    );
  }
}

// ── Choosing ────────────────────────────────────────────────────────────────

/// A currency to choose.
class PoCurrency extends ErpOption {
  final String code;

  const PoCurrency({required super.id, required super.label, this.code = ''});

  factory PoCurrency.fromJson(Map<String, dynamic> json) {
    final code = erpText(json['code']);
    final name = erpText(json['name']);
    return PoCurrency(
      id: erpText(json['id']),
      code: code,
      label: code.isEmpty
          ? name
          : name.isEmpty
          ? code
          : '$name ($code)',
    );
  }
}

/// A terms and conditions template: its text goes onto a new order.
class PoTermsTemplate extends ErpOption {
  final String text;

  const PoTermsTemplate({
    required super.id,
    required super.label,
    this.text = '',
  });

  factory PoTermsTemplate.fromJson(Map<String, dynamic> json) {
    final id = erpText(json['id']);
    final title = erpText(json['title'] ?? json['name']);
    return PoTermsTemplate(
      id: id,
      label: title.isEmpty ? id : title,
      text: erpText(json['terms_and_conditions']),
    );
  }
}

/// A requisition or raise an order can be made from.
class PoSource extends ErpOption {
  const PoSource({required super.id, required super.label});

  /// A raise shows its requisition too, so it is found by either number.
  factory PoSource.fromJson(Map<String, dynamic> json) {
    final raised = erpText(json['raised_no']);
    final requisition = erpText(json['requisition_no']);
    final main = raised.isNotEmpty ? raised : requisition;
    return PoSource(
      id: erpText(json['id']),
      label: raised.isNotEmpty && requisition.isNotEmpty
          ? '$raised · $requisition'
          : (main.isEmpty ? erpText(json['id']) : main),
    );
  }
}

/// One entry of an order's status log.
class PoStatusLogEntry {
  final String performedAt;
  final String transaction;
  final String description;
  final String performedBy;

  const PoStatusLogEntry({
    this.performedAt = '',
    this.transaction = '',
    this.description = '',
    this.performedBy = '',
  });

  factory PoStatusLogEntry.fromJson(Map<String, dynamic> json) =>
      PoStatusLogEntry(
        performedAt: erpText(json['performed_at']),
        transaction: erpText(
          json['transaction_type_display'] ?? json['transaction_type'],
        ),
        description: erpText(json['description']),
        performedBy: erpText(json['performed_by_name'] ?? json['performed_by']),
      );
}

/// An order's status log.
class PoStatusLog {
  final String poNo;
  final String currentStatus;
  final List<PoStatusLogEntry> entries;

  const PoStatusLog({
    this.poNo = '',
    this.currentStatus = '',
    this.entries = const [],
  });

  factory PoStatusLog.fromJson(Map<String, dynamic> json) => PoStatusLog(
    poNo: erpText(json['po_no']),
    currentStatus: erpText(json['current_status']),
    entries: [
      for (final row in erpRowsOf(json['transaction_log']))
        PoStatusLogEntry.fromJson(row),
    ],
  );
}

// ── Terms and conditions ────────────────────────────────────────────────────
//
// An order's terms are HTML, as the web's editor writes them. The app edits
// them as plain text: [poTermsPlainText] shows the HTML, and [poTermsHtml]
// writes text back. A text the user left alone is sent back as it came (see
// [poTermsForSaving]), so what the editor cannot show is not lost.

String _decodeEntities(String text) => text
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

String _escapeHtml(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// The text of terms written as HTML, lists kept as lines.
String poTermsPlainText(String html) {
  final out = StringBuffer();
  // One entry per open list: -1 for a bulleted one, else the last number used.
  final lists = <int>[];
  var last = 0;
  for (final tag in RegExp(r'<(/?)([a-zA-Z0-9]+)[^>]*>').allMatches(html)) {
    out.write(_decodeEntities(html.substring(last, tag.start)));
    last = tag.end;
    final closing = tag.group(1) == '/';
    switch (tag.group(2)!.toLowerCase()) {
      case 'br':
        out.write('\n');
      case 'ol' || 'ul':
        if (closing) {
          if (lists.isNotEmpty) lists.removeLast();
          out.write('\n');
        } else {
          lists.add(tag.group(2)!.toLowerCase() == 'ol' ? 0 : -1);
        }
      case 'li':
        if (closing) {
          out.write('\n');
        } else if (lists.isEmpty || lists.last < 0) {
          out.write('• ');
        } else {
          out.write('${++lists[lists.length - 1]}. ');
        }
      case 'p' || 'div' || 'blockquote' || 'h1' || 'h2' || 'h3':
        if (closing) out.write('\n');
    }
  }
  out.write(_decodeEntities(html.substring(last)));
  return out
      .toString()
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// [text] as paragraphs, one to a line.
String poTermsHtml(String text) => text.trim().split('\n').map((line) {
  final trimmed = line.trimRight();
  return trimmed.isEmpty ? '<p><br></p>' : '<p>${_escapeHtml(trimmed)}</p>';
}).join();

/// What to send for the terms [text] the user ended up with: [original], the
/// HTML they started from, when the text was not changed.
String poTermsForSaving(String text, String original) =>
    text.trim() == poTermsPlainText(original) ? original : poTermsHtml(text);
