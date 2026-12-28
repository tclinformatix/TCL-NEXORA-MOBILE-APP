import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';

/// The keys of an RFQ's status.
abstract final class RfqStatus {
  static const draft = 'DRAFT';
  static const published = 'PUBLISHED';
  static const cancelled = 'CANCELLED';
}

/// An RFQ as the list shows it.
class RfqRow {
  final String id;
  final String rfqNo;
  final String status;
  final String statusLabel;
  final String? deadline;
  final String deliveryLocation;
  final int supplierCount;
  final int lineCount;
  final int quotationCount;
  final String createdByName;

  const RfqRow({
    required this.id,
    this.rfqNo = '',
    this.status = '',
    this.statusLabel = '',
    this.deadline,
    this.deliveryLocation = '',
    this.supplierCount = 0,
    this.lineCount = 0,
    this.quotationCount = 0,
    this.createdByName = '',
  });

  factory RfqRow.fromJson(Map<String, dynamic> json) => RfqRow(
    id: erpText(json['id']),
    rfqNo: erpText(json['rfq_no']),
    status: erpText(json['status']),
    statusLabel: erpText(json['status_display']),
    deadline: erpOptionalText(json['deadline']),
    deliveryLocation: erpText(json['delivery_location']),
    supplierCount: erpInt(json['supplier_count']) ?? 0,
    lineCount: erpInt(json['line_items_count']) ?? 0,
    quotationCount: erpInt(json['quotation_count']) ?? 0,
    createdByName: erpText(json['created_by_name']),
  );
}

/// One item the suppliers are asked to quote.
class RfqLine {
  final String id;
  final int lineNo;
  final String itemName;
  final String itemSku;
  final double quantity;

  /// What the raise (or purchase order) asked for, which [quantity] started as.
  final double sourceQuantity;
  final String sourceType;
  final String description;

  const RfqLine({
    required this.id,
    this.lineNo = 0,
    this.itemName = '',
    this.itemSku = '',
    this.quantity = 0,
    this.sourceQuantity = 0,
    this.sourceType = '',
    this.description = '',
  });

  factory RfqLine.fromJson(Map<String, dynamic> json) => RfqLine(
    id: erpText(json['id']),
    lineNo: erpInt(json['line_no']) ?? 0,
    itemName: erpText(json['item_name']),
    itemSku: erpText(json['item_sku']),
    quantity: erpDouble(json['quantity']) ?? 0,
    sourceQuantity: erpDouble(json['source_quantity']) ?? 0,
    sourceType: erpText(json['source_type']),
    description: erpText(json['description']),
  );
}

/// A supplier asked to quote.
class RfqSupplier {
  final String id;
  final String name;

  /// Their quotation for this RFQ, when one has been opened.
  final String quotationId;

  const RfqSupplier({required this.id, this.name = '', this.quotationId = ''});

  factory RfqSupplier.fromJson(Map<String, dynamic> json) => RfqSupplier(
    id: erpText(json['id']),
    name: erpText(json['supplier_name']),
    quotationId: erpText(json['supplier_quotation_pk']),
  );
}

class RfqRecord {
  final String id;
  final String rfqNo;
  final String status;
  final String statusLabel;
  final String? deadline;
  final String deliveryLocation;
  final String notes;
  final String? itemRequiredBy;

  /// The terms template of an RFQ for a purchase order.
  final String termsId;

  /// The raise this RFQ came from; empty when it came from a purchase order.
  final String raisedId;
  final String raiseNo;
  final String requisitionId;
  final String requisitionNo;
  final String purchaseOrderId;
  final String purchaseOrderNo;

  final String createdByName;
  final String? createdAt;
  final String? updatedByName;
  final String? updatedAt;

  final List<RfqSupplier> suppliers;
  final int submittedQuotationCount;
  final List<RfqLine> lines;

  /// What the server allows now; the buttons need these and the permission.
  final bool canPublish;
  final bool canCancel;

  const RfqRecord({
    required this.id,
    this.rfqNo = '',
    this.status = '',
    this.statusLabel = '',
    this.deadline,
    this.deliveryLocation = '',
    this.notes = '',
    this.itemRequiredBy,
    this.termsId = '',
    this.raisedId = '',
    this.raiseNo = '',
    this.requisitionId = '',
    this.requisitionNo = '',
    this.purchaseOrderId = '',
    this.purchaseOrderNo = '',
    this.createdByName = '',
    this.createdAt,
    this.updatedByName,
    this.updatedAt,
    this.suppliers = const [],
    this.submittedQuotationCount = 0,
    this.lines = const [],
    this.canPublish = false,
    this.canCancel = false,
  });

  bool get isDraft => status == RfqStatus.draft;
  bool get isFromOrder => purchaseOrderId.isNotEmpty;

  factory RfqRecord.fromJson(Map<String, dynamic> response) {
    // The detail answer is wrapped in `data`.
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    return RfqRecord(
      id: erpText(json['id']),
      rfqNo: erpText(json['rfq_no']),
      status: erpText(json['status']),
      statusLabel: erpText(json['status_display']),
      deadline: erpOptionalText(json['deadline']),
      deliveryLocation: erpText(json['delivery_location']),
      notes: erpText(json['notes']),
      itemRequiredBy: erpOptionalText(json['item_required_delivery_date']),
      termsId: erpText(json['terms_and_conditions_id']),
      raisedId: erpText(
        json['raised_requisition_for_po_pk'] ??
            json['raised_requisition_for_po_id'],
      ),
      raiseNo: erpText(json['raised_requisition_for_po_code']),
      requisitionId: erpText(json['requisition_pk']),
      requisitionNo: erpText(json['requisition_no']),
      purchaseOrderId: erpText(json['po_id']),
      purchaseOrderNo: erpText(json['po_no']),
      createdByName: erpText(json['created_by_name']),
      createdAt: erpOptionalText(json['created_at']),
      updatedByName: erpOptionalText(json['last_updated_by_name']),
      updatedAt: erpOptionalText(json['last_updated_at']),
      suppliers: [
        for (final row in erpRowsOf(json['selected_suppliers_info']))
          RfqSupplier.fromJson(row),
      ],
      submittedQuotationCount: erpInt(json['submitted_quotation_count']) ?? 0,
      lines: [
        for (final row in erpRowsOf(json['line_items'])) RfqLine.fromJson(row),
      ],
      canPublish: json['can_publish'] == true,
      canCancel: json['can_cancel'] == true,
    );
  }
}

/// A supplier to pick. With a source chosen, the server also says how much of
/// it this one can deliver.
class RfqVendor extends ErpOption {
  /// Null when nothing was matched.
  final int? matched;
  final int total;

  /// The names of the wanted items this one can deliver.
  final List<String> matchedItems;

  const RfqVendor({
    required super.id,
    required super.label,
    this.matched,
    this.total = 0,
    this.matchedItems = const [],
  });

  bool get canDeliver => (matched ?? 0) > 0;

  /// A row of the plain supplier list.
  factory RfqVendor.fromJson(Map<String, dynamic> json) => RfqVendor(
    id: erpText(json['id']),
    label: erpText(json['supplier_name'] ?? json['vendor_name']),
  );

  /// A row of the capable-vendors answer.
  factory RfqVendor.fromMatch(Map<String, dynamic> json) => RfqVendor(
    id: erpText(json['id']),
    label: erpText(json['vendor_name'] ?? json['supplier_name']),
    matched: erpInt(json['matched_count']) ?? 0,
    total: erpInt(json['total_items']) ?? 0,
    matchedItems: [
      for (final item in erpRowsOf(json['matched_items']))
        erpText(item['label']),
    ],
  );
}

/// What raising an RFQ came to.
class RfqRaiseResult {
  final String id;
  final String rfqNo;

  const RfqRaiseResult({required this.id, this.rfqNo = ''});

  factory RfqRaiseResult.fromJson(Map<String, dynamic> response) {
    final json = erpMapOf(response['data']);
    return RfqRaiseResult(
      id: erpText(json['id']),
      rfqNo: erpText(json['rfq_no']),
    );
  }
}
