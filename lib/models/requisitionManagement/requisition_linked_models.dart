// What hangs off a requisition: the purchase orders, material issues and stock
// transfers raised against it, and one item's history across requisitions.
part of 'requisition_models.dart';

/// How far one requisition line has got in one step (ordered, issued, …).
class RequisitionProgressStage {
  final String label;
  final double quantity;
  final String status;
  final String statusDisplay;

  const RequisitionProgressStage({
    required this.label,
    required this.quantity,
    required this.status,
    required this.statusDisplay,
  });
}

class RequisitionLineProgress {
  final int lineNo;
  final String itemName;
  final String itemSku;
  final double requestedQuantity;
  final List<RequisitionProgressStage> stages;

  const RequisitionLineProgress({
    required this.lineNo,
    required this.itemName,
    required this.itemSku,
    required this.requestedQuantity,
    required this.stages,
  });

  /// [steps] maps a label to the `<prefix>_quantity` / `<prefix>_status`
  /// fields of one step.
  static RequisitionLineProgress _parse(
    Map<String, dynamic> json,
    Map<String, (String quantity, String status)> steps,
  ) => RequisitionLineProgress(
    lineNo: _integer(json['line_no']),
    itemName: _text(json['item_name']),
    itemSku: _text(json['item_sku']),
    requestedQuantity: _number(json['requisition_quantity']),
    stages: [
      for (final MapEntry(key: label, value: (quantity, status))
          in steps.entries)
        RequisitionProgressStage(
          label: label,
          quantity: _number(json[quantity]),
          status: _text(json[status]),
          statusDisplay: _text(json['${status}_display']),
        ),
    ],
  );

  static RequisitionLineProgress procurement(Map<String, dynamic> json) =>
      _parse(json, const {
        'Ordered': ('ordered_quantity', 'order_status'),
        'Received': ('received_quantity', 'receive_status'),
      });

  static RequisitionLineProgress issue(Map<String, dynamic> json) =>
      _parse(json, const {'Issued': ('issued_quantity', 'issue_status')});

  static RequisitionLineProgress transfer(Map<String, dynamic> json) => _parse(
    json,
    const {'Transferred': ('transferred_quantity', 'transfer_status')},
  );
}

// ── Purchase orders ─────────────────────────────────────────────────────────

class RequisitionPurchaseOrder {
  final String id;
  final String poNo;
  final String status;
  final String statusDisplay;
  final String? supplierName;
  final String? currencyCode;
  final DateTime? createdAt;
  final DateTime? expectedDeliveryDate;

  /// False while the order is a draft or awaiting approval.
  final bool countsTowardsFulfilment;
  final double orderedValue;
  final int itemCount;

  const RequisitionPurchaseOrder({
    required this.id,
    required this.poNo,
    required this.status,
    required this.statusDisplay,
    this.supplierName,
    this.currencyCode,
    this.createdAt,
    this.expectedDeliveryDate,
    required this.countsTowardsFulfilment,
    required this.orderedValue,
    required this.itemCount,
  });

  factory RequisitionPurchaseOrder.fromJson(Map<String, dynamic> json) =>
      RequisitionPurchaseOrder(
        id: _text(json['purchase_order_id']),
        poNo: _text(json['po_no']),
        status: _text(json['status']),
        statusDisplay: _text(json['status_display']),
        supplierName: _optional(json['supplier_name']),
        currencyCode: _optional(json['currency_code']),
        createdAt: _date(json['created_at']),
        expectedDeliveryDate: _date(json['expected_delivery_date']),
        countsTowardsFulfilment: json['counts_towards_fulfilment'] != false,
        orderedValue: _number(json['ordered_value']),
        itemCount: (json['lines'] as List? ?? const []).length,
      );
}

/// Lines sent to procurement, before an order is made from them.
class RequisitionRaisedRecord {
  final String id;
  final String status;
  final String statusDisplay;
  final DateTime? createdAt;
  final int lineItemCount;

  const RequisitionRaisedRecord({
    required this.id,
    required this.status,
    required this.statusDisplay,
    this.createdAt,
    required this.lineItemCount,
  });

  factory RequisitionRaisedRecord.fromJson(Map<String, dynamic> json) =>
      RequisitionRaisedRecord(
        id: _text(json['id']),
        status: _text(json['status']),
        statusDisplay: _text(json['status_display']),
        createdAt: _date(json['created_at']),
        lineItemCount: _integer(json['line_item_count']),
      );
}

class RequisitionPurchaseOrders {
  final List<RequisitionPurchaseOrder> orders;
  final List<RequisitionRaisedRecord> raised;
  final List<RequisitionLineProgress> progress;

  /// Over the orders that count towards fulfilment.
  final double orderedValue;

  const RequisitionPurchaseOrders({
    required this.orders,
    required this.raised,
    required this.progress,
    required this.orderedValue,
  });

  bool get isEmpty => orders.isEmpty && raised.isEmpty;

  factory RequisitionPurchaseOrders.fromJson(Map<String, dynamic> json) =>
      RequisitionPurchaseOrders(
        orders: _list(
          json['purchase_orders'],
          RequisitionPurchaseOrder.fromJson,
        ),
        raised: _list(json['raised_for_po'], RequisitionRaisedRecord.fromJson),
        progress: _list(
          json['line_procurement'],
          RequisitionLineProgress.procurement,
        ),
        orderedValue: _number(_map(json['totals'])['ordered_value']),
      );
}

// ── Material issues ─────────────────────────────────────────────────────────

class RequisitionMaterialIssue {
  final String id;
  final String issueNo;
  final String status;
  final String statusDisplay;
  final DateTime? issueDate;
  final String? warehouseName;
  final String? costCenterName;
  final String? purchaseOrderNo;
  final String? journalDocNo;
  final double value;
  final bool isReversed;
  final bool countsTowardsFulfilment;

  const RequisitionMaterialIssue({
    required this.id,
    required this.issueNo,
    required this.status,
    required this.statusDisplay,
    this.issueDate,
    this.warehouseName,
    this.costCenterName,
    this.purchaseOrderNo,
    this.journalDocNo,
    required this.value,
    required this.isReversed,
    required this.countsTowardsFulfilment,
  });

  factory RequisitionMaterialIssue.fromJson(Map<String, dynamic> json) =>
      RequisitionMaterialIssue(
        id: _text(json['material_issue_id']),
        issueNo: _text(json['issue_no']),
        status: _text(json['status']),
        statusDisplay:
            _optional(json['status_display']) ?? _text(json['status']),
        issueDate: _date(json['issue_date']),
        warehouseName: _optional(json['warehouse_name']),
        costCenterName: _optional(json['cost_center_name']),
        purchaseOrderNo: _optional(json['purchase_order_no']),
        journalDocNo: _optional(json['journal_doc_no']),
        value: _number(json['issue_value_base']),
        isReversed: json['is_reversed'] == true,
        countsTowardsFulfilment: json['counts_towards_fulfilment'] != false,
      );
}

class RequisitionMaterialIssues {
  final List<RequisitionMaterialIssue> issues;
  final List<RequisitionLineProgress> progress;
  final double totalValue;

  const RequisitionMaterialIssues({
    required this.issues,
    required this.progress,
    required this.totalValue,
  });

  bool get isEmpty => issues.isEmpty;

  factory RequisitionMaterialIssues.fromJson(Map<String, dynamic> json) =>
      RequisitionMaterialIssues(
        issues: _list(json['rows'], RequisitionMaterialIssue.fromJson),
        progress: _list(json['line_fulfilment'], RequisitionLineProgress.issue),
        totalValue: _number(_map(json['totals'])['total_value']),
      );
}

// ── Stock transfers ─────────────────────────────────────────────────────────

class RequisitionStockTransfer {
  final String id;
  final String transferNo;
  final String status;
  final String statusDisplay;
  final DateTime? transferDate;
  final String? sourceName;
  final String? destinationName;
  final bool isReversed;
  final bool countsTowardsFulfilment;

  /// What this transfer carries for this requisition.
  final double quantity;

  const RequisitionStockTransfer({
    required this.id,
    required this.transferNo,
    required this.status,
    required this.statusDisplay,
    this.transferDate,
    this.sourceName,
    this.destinationName,
    required this.isReversed,
    required this.countsTowardsFulfilment,
    required this.quantity,
  });

  factory RequisitionStockTransfer.fromJson(Map<String, dynamic> json) =>
      RequisitionStockTransfer(
        id: _text(json['id']),
        transferNo: _text(json['transfer_no']),
        status: _text(json['status']),
        statusDisplay:
            _optional(json['status_display']) ?? _text(json['status']),
        transferDate: _date(json['transfer_date']),
        sourceName: _optional(json['source_warehouse_name']),
        destinationName: _optional(json['destination_warehouse_name']),
        isReversed: json['is_reversed'] == true,
        countsTowardsFulfilment: json['counts_towards_fulfilment'] != false,
        quantity: _list(
          json['served_lines'],
          (line) => _number(line['quantity']),
        ).fold(0, (sum, q) => sum + q),
      );
}

class RequisitionStockTransfers {
  final List<RequisitionStockTransfer> transfers;
  final List<RequisitionLineProgress> progress;

  const RequisitionStockTransfers({
    required this.transfers,
    required this.progress,
  });

  bool get isEmpty => transfers.isEmpty;

  factory RequisitionStockTransfers.fromJson(Map<String, dynamic> json) =>
      RequisitionStockTransfers(
        transfers: _list(json['transfers'], RequisitionStockTransfer.fromJson),
        progress: _list(
          json['line_fulfilment'],
          RequisitionLineProgress.transfer,
        ),
      );
}

// ── One item's history across requisitions ──────────────────────────────────

/// A requisition line that asked for the item.
class RequisitionItemHistoryRow {
  final String lineId;
  final String requisitionId;
  final String requisitionNo;
  final String? projectName;
  final String? projectWorkName;
  final String? boqTitle;
  final String? budgetTitle;
  final double quantity;
  final String unitSymbol;
  final double unitPrice;
  final double lineTotal;
  final String status;
  final String statusDisplay;
  final DateTime? createdAt;

  const RequisitionItemHistoryRow({
    required this.lineId,
    required this.requisitionId,
    required this.requisitionNo,
    this.projectName,
    this.projectWorkName,
    this.boqTitle,
    this.budgetTitle,
    required this.quantity,
    required this.unitSymbol,
    required this.unitPrice,
    required this.lineTotal,
    required this.status,
    required this.statusDisplay,
    this.createdAt,
  });

  factory RequisitionItemHistoryRow.fromJson(Map<String, dynamic> json) =>
      RequisitionItemHistoryRow(
        lineId: _text(json['id']),
        requisitionId: _text(json['requisition']),
        requisitionNo: _text(json['requisition_no']),
        projectName: _optional(json['project_name']),
        projectWorkName: _optional(json['project_work_name']),
        boqTitle: _optional(json['boq_title']),
        budgetTitle: _optional(json['budget_title']),
        quantity: _number(json['requisition_quantity']),
        unitSymbol: _text(json['unit_symbol']),
        unitPrice: _number(json['unit_price']),
        lineTotal: _number(json['line_total']),
        status: _text(json['requisition_status_code']),
        statusDisplay: _text(json['requisition_status']),
        createdAt: _date(json['requisition_created_at']),
      );
}

class RequisitionItemHistoryPage {
  final List<RequisitionItemHistoryRow> results;
  final int currentPage;
  final int totalPages;

  const RequisitionItemHistoryPage({
    required this.results,
    required this.currentPage,
    required this.totalPages,
  });

  factory RequisitionItemHistoryPage.fromJson(Map<String, dynamic> json) {
    final pagination = _map(json['pagination']);
    return RequisitionItemHistoryPage(
      results: _list(json['results'], RequisitionItemHistoryRow.fromJson),
      currentPage: pagination.isEmpty
          ? 1
          : _integer(pagination['current_page']),
      totalPages: pagination.isEmpty ? 1 : _integer(pagination['total_pages']),
    );
  }
}

class RequisitionHistoryBreakdown {
  final String label;
  final int count;
  final double quantity;
  final double amount;

  const RequisitionHistoryBreakdown({
    required this.label,
    required this.count,
    required this.quantity,
    required this.amount,
  });
}

class RequisitionItemHistorySummary {
  final String unitSymbol;
  final double totalQuantity;
  final double totalAmount;
  final int requisitionCount;
  final List<RequisitionHistoryBreakdown> byStatus;
  final List<RequisitionHistoryBreakdown> byProjectWork;

  // Filter choices, value → label.
  final Map<String, String> statuses;
  final Map<String, String> projectWorks;
  final Map<String, String> boqItems;
  final Map<String, String> budgetItems;

  const RequisitionItemHistorySummary({
    required this.unitSymbol,
    required this.totalQuantity,
    required this.totalAmount,
    required this.requisitionCount,
    required this.byStatus,
    required this.byProjectWork,
    required this.statuses,
    required this.projectWorks,
    required this.boqItems,
    required this.budgetItems,
  });

  factory RequisitionItemHistorySummary.fromJson(Map<String, dynamic> json) {
    final summary = _map(json['summary']);
    final facets = _map(json['facets']);
    List<RequisitionHistoryBreakdown> breakdown(String key, String label) =>
        _list(
          summary[key],
          (row) => RequisitionHistoryBreakdown(
            label: _text(row[label]),
            count: _integer(row['count']),
            quantity: _number(row['quantity']),
            amount: _number(row['amount']),
          ),
        );
    Map<String, String> choices(String key) => {
      for (final choice in _list(facets[key], (c) => c))
        _text(choice['value']): _text(choice['label']),
    };

    return RequisitionItemHistorySummary(
      unitSymbol: _text(summary['unit_symbol']),
      totalQuantity: _number(summary['total_quantity']),
      totalAmount: _number(summary['total_amount']),
      requisitionCount: _integer(summary['requisition_count']),
      byStatus: breakdown('by_status', 'label'),
      byProjectWork: breakdown('by_project_work', 'name'),
      statuses: choices('statuses'),
      projectWorks: choices('project_works'),
      boqItems: choices('boq_items'),
      budgetItems: choices('budget_items'),
    );
  }
}
