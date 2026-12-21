// A requisition (or some of its lines) claimed into procurement: the list row,
// the list's statistics and the record in full.

import '../common/erp_json.dart';

/// Where a raise is on its way to a purchase order. The server's own keys.
abstract final class RaisedStatus {
  static const pending = 'PENDING';
  static const rfq = 'RFQ';
  static const poCreated = 'PO_CREATED';
  static const poApproved = 'PO_APPROVED';
  static const cancelled = 'CANCELLED';
}

/// One row of the list. The server sends no `can_*` flags here: only a pending
/// raise can be deleted.
class RaisedRequisitionRow {
  final String id;
  final String raiseNo;
  final String requisitionId;
  final String requisitionNo;
  final String projectName;
  final String projectCode;
  final String status;
  final String statusLabel;
  final String remarks;
  final int lineCount;
  final String createdByName;
  final String? createdAt;

  const RaisedRequisitionRow({
    required this.id,
    this.raiseNo = '',
    this.requisitionId = '',
    this.requisitionNo = '',
    this.projectName = '',
    this.projectCode = '',
    this.status = '',
    this.statusLabel = '',
    this.remarks = '',
    this.lineCount = 0,
    this.createdByName = '',
    this.createdAt,
  });

  bool get isPending => status == RaisedStatus.pending;

  factory RaisedRequisitionRow.fromJson(Map<String, dynamic> json) =>
      RaisedRequisitionRow(
        id: erpText(json['id']),
        raiseNo: erpText(json['raise_no']),
        requisitionId: erpText(json['requisition_id']),
        requisitionNo: erpText(json['requisition_no_display']),
        projectName: erpText(json['project_name']),
        projectCode: erpText(json['project_code']),
        status: erpText(json['status']),
        statusLabel: erpText(json['status_display']),
        remarks: erpText(json['remarks']),
        lineCount: erpInt(json['line_items_count']) ?? 0,
        createdByName: erpText(json['created_by_name']),
        createdAt: erpOptionalText(json['created_at']),
      );
}

/// How many raises are in each status, for the whole filtered list.
class RaisedStatusCount {
  final String status;
  final String label;
  final int count;

  const RaisedStatusCount({
    required this.status,
    required this.label,
    required this.count,
  });
}

class RaisedStatistics {
  final int total;
  final List<RaisedStatusCount> statuses;

  const RaisedStatistics({this.total = 0, this.statuses = const []});

  factory RaisedStatistics.fromJson(Map<String, dynamic> json) {
    final breakdown = erpMapOf(json['status_breakdown']);
    return RaisedStatistics(
      total: erpInt(json['total_count']) ?? 0,
      statuses: [
        for (final entry in breakdown.entries)
          RaisedStatusCount(
            status: entry.key,
            label: erpText(erpMapOf(entry.value)['label']),
            count: erpInt(erpMapOf(entry.value)['count']) ?? 0,
          ),
      ],
    );
  }
}

/// One requisition line on a raise.
class RaisedLine {
  final String id;
  final int lineNo;
  final String itemName;
  final String itemSku;
  final String itemType;
  final double quantity;
  final String unit;
  final double unitPrice;
  final double lineTotal;
  final double orderedQuantity;
  final double receivedQuantity;
  final String orderStatus;
  final String receiveStatus;
  final String remarks;
  final String specification;

  const RaisedLine({
    required this.id,
    this.lineNo = 0,
    this.itemName = '',
    this.itemSku = '',
    this.itemType = '',
    this.quantity = 0,
    this.unit = '',
    this.unitPrice = 0,
    this.lineTotal = 0,
    this.orderedQuantity = 0,
    this.receivedQuantity = 0,
    this.orderStatus = '',
    this.receiveStatus = '',
    this.remarks = '',
    this.specification = '',
  });

  factory RaisedLine.fromJson(Map<String, dynamic> json) => RaisedLine(
    id: erpText(json['id']),
    lineNo: erpInt(json['line_no']) ?? 0,
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    itemType: erpText(json['item_type_display']),
    quantity: erpDouble(json['requisition_quantity']) ?? 0,
    unit: erpText(json['unit_symbol'] ?? json['unit_name']),
    unitPrice: erpDouble(json['unit_price']) ?? 0,
    lineTotal: erpDouble(json['line_total']) ?? 0,
    orderedQuantity: erpDouble(json['ordered_quantity']) ?? 0,
    receivedQuantity: erpDouble(json['received_quantity']) ?? 0,
    orderStatus: erpText(json['order_status_display']),
    receiveStatus: erpText(json['receive_status_display']),
    remarks: erpText(json['requisition_remarks']),
    specification: erpText(json['specification']),
  );
}

class RaisedRequisitionRecord {
  final String id;
  final String raiseNo;
  final String status;
  final String statusLabel;
  final String remarks;

  final String requisitionId;
  final String requisitionNo;
  final String requisitionStatus;
  final String projectName;
  final String projectCode;
  final String? requestedBy;
  final String? requiredBy;
  final double? requisitionTotal;

  final String createdByName;
  final String createdById;
  final String? createdAt;
  final String? updatedByName;
  final String? updatedAt;
  final List<RaisedLine> lines;

  /// What the server allows now; the buttons need these and the permission.
  final bool canEdit;
  final bool canDelete;
  final bool canRaiseForRfq;

  const RaisedRequisitionRecord({
    required this.id,
    this.raiseNo = '',
    this.status = '',
    this.statusLabel = '',
    this.remarks = '',
    this.requisitionId = '',
    this.requisitionNo = '',
    this.requisitionStatus = '',
    this.projectName = '',
    this.projectCode = '',
    this.requestedBy,
    this.requiredBy,
    this.requisitionTotal,
    this.createdByName = '',
    this.createdById = '',
    this.createdAt,
    this.updatedByName,
    this.updatedAt,
    this.lines = const [],
    this.canEdit = false,
    this.canDelete = false,
    this.canRaiseForRfq = false,
  });

  /// What the lines add up to.
  double get linesTotal => lines.fold(0, (sum, line) => sum + line.lineTotal);

  factory RaisedRequisitionRecord.fromJson(Map<String, dynamic> json) {
    final requisition = erpMapOf(json['requisition_info']);
    return RaisedRequisitionRecord(
      id: erpText(json['id']),
      raiseNo: erpText(json['raise_no']),
      status: erpText(json['status']),
      statusLabel: erpText(json['status_display']),
      remarks: erpText(json['remarks']),
      requisitionId: erpText(json['requisition_id']),
      requisitionNo: erpText(json['requisition_no_display']),
      requisitionStatus: erpText(requisition['status_display']),
      projectName: erpText(requisition['project_name']),
      projectCode: erpText(requisition['project_code']),
      requestedBy: erpOptionalText(requisition['requested_by_name']),
      requiredBy: erpOptionalText(requisition['required_by_date']),
      requisitionTotal: erpDouble(requisition['total_amount']),
      createdByName: erpText(json['created_by_name']),
      createdById: erpText(json['created_by_employee_id']),
      createdAt: erpOptionalText(json['created_at']),
      updatedByName: erpOptionalText(json['last_updated_by_name']),
      updatedAt: erpOptionalText(json['last_updated_at']),
      lines: [
        for (final line in erpRowsOf(json['line_items']))
          RaisedLine.fromJson(line),
      ],
      canEdit: json['can_edit'] == true,
      canDelete: json['can_delete'] == true,
      canRaiseForRfq: json['can_raise_for_rfq'] == true,
    );
  }
}

/// What raising came to: the record, and what the server left out.
class RaiseResult {
  final String id;
  final String raiseNo;

  /// Set when lines with no quantity were not raised.
  final String? skippedMessage;

  const RaiseResult({required this.id, this.raiseNo = '', this.skippedMessage});

  factory RaiseResult.fromJson(Map<String, dynamic> json) => RaiseResult(
    id: erpText(json['id']),
    raiseNo: erpText(json['raise_no']),
    skippedMessage: erpOptionalText(json['skipped_line_items_message']),
  );
}
