import '../common/erp_json.dart';
import '../common/erp_utils_models.dart';
import '../signatory_details_model.dart';

/// The keys of a comparative statement's status.
abstract final class ComparisonStatus {
  static const draft = 'DRAFT';
  static const pendingApproval = 'PENDING_APPROVAL';
  static const approved = 'APPROVED';
  static const rejected = 'REJECTED';
  static const cancelled = 'CANCELLED';
}

/// A comparative statement as the list shows it.
class ComparisonRow {
  final String id;
  final String comparisonNo;
  final String rfqNo;
  final String status;
  final String statusLabel;
  final int quotationCount;
  final int awardedCount;
  final int unawardedCount;
  final String createdByName;
  final String? createdAt;

  const ComparisonRow({
    required this.id,
    this.comparisonNo = '',
    this.rfqNo = '',
    this.status = '',
    this.statusLabel = '',
    this.quotationCount = 0,
    this.awardedCount = 0,
    this.unawardedCount = 0,
    this.createdByName = '',
    this.createdAt,
  });

  factory ComparisonRow.fromJson(Map<String, dynamic> json) => ComparisonRow(
    id: erpText(json['id']),
    comparisonNo: erpText(json['comparison_no']),
    rfqNo: erpText(json['rfq_no']),
    status: erpText(json['comparison_status']),
    statusLabel: erpText(json['status_display']),
    quotationCount: erpInt(json['compared_quotations_count']) ?? 0,
    awardedCount: erpInt(json['awards_count']) ?? 0,
    unawardedCount: erpInt(json['unawarded_count']) ?? 0,
    createdByName: erpText(json['created_by_name']),
    createdAt: erpOptionalText(json['created_at']),
  );
}

/// A submitted supplier quotation the new statement can compare.
class ComparableQuotation extends ErpOption {
  final String quotationNo;
  final String supplierName;

  const ComparableQuotation({
    required super.id,
    required this.quotationNo,
    required this.supplierName,
  }) : super(label: supplierName);

  factory ComparableQuotation.fromJson(Map<String, dynamic> json) =>
      ComparableQuotation(
        id: erpText(json['id']),
        quotationNo: erpText(json['quotation_no']),
        supplierName: erpText(json['supplier_name']),
      );
}

/// A quotation taking part in a statement: one column of the grid.
class ComparedQuotation {
  final String id;
  final String quotationNo;
  final String supplierId;
  final String supplierName;
  final double grandTotal;

  const ComparedQuotation({
    required this.id,
    this.quotationNo = '',
    this.supplierId = '',
    this.supplierName = '',
    this.grandTotal = 0,
  });

  factory ComparedQuotation.fromJson(Map<String, dynamic> json) =>
      ComparedQuotation(
        id: erpText(json['id']),
        quotationNo: erpText(json['quotation_no']),
        supplierId: erpText(json['supplier_id']),
        supplierName: erpText(json['supplier_name']),
        grandTotal: erpDouble(json['grand_total']) ?? 0,
      );
}

/// What one supplier quoted for one item.
class ComparisonPrice {
  /// The id the server wants to award this price by.
  final String quotationLineId;
  final String quotationNo;
  final double unitPrice;
  final double lineTotal;
  final double vatPercentage;
  final double aitPercentage;
  final double discount;

  const ComparisonPrice({
    required this.quotationLineId,
    this.quotationNo = '',
    this.unitPrice = 0,
    this.lineTotal = 0,
    this.vatPercentage = 0,
    this.aitPercentage = 0,
    this.discount = 0,
  });

  factory ComparisonPrice.fromJson(Map<String, dynamic> json) =>
      ComparisonPrice(
        quotationLineId: erpText(json['quotation_line_id']),
        quotationNo: erpText(json['quotation_no']),
        unitPrice: erpDouble(json['unit_price']) ?? 0,
        lineTotal: erpDouble(json['line_total']) ?? 0,
        vatPercentage: erpDouble(json['vat_pct']) ?? 0,
        aitPercentage: erpDouble(json['ait_pct']) ?? 0,
        discount: erpDouble(json['discount']) ?? 0,
      );
}

/// The supplier an item was given to.
class ComparisonAward {
  final String awardId;
  final String supplierId;
  final String supplierName;
  final String quotationLineId;

  const ComparisonAward({
    this.awardId = '',
    this.supplierId = '',
    this.supplierName = '',
    this.quotationLineId = '',
  });

  /// Null when the item has no award.
  static ComparisonAward? tryParse(dynamic value) {
    if (value is! Map) return null;
    final json = erpMapOf(value);
    return ComparisonAward(
      awardId: erpText(json['award_id']),
      supplierId: erpText(json['awarded_to_supplier_id']),
      supplierName: erpText(json['awarded_to_supplier_name']),
      quotationLineId: erpText(json['awarded_quotation_line_id']),
    );
  }
}

/// One requested item, with every supplier's price for it.
class ComparisonLine {
  /// The id an award names the item by.
  final String rfqLineId;
  final int lineNo;
  final String itemName;
  final double quantity;

  /// The prices by supplier id, in the order the server sent them.
  final Map<String, ComparisonPrice> prices;
  final ComparisonAward? award;

  const ComparisonLine({
    required this.rfqLineId,
    this.lineNo = 0,
    this.itemName = '',
    this.quantity = 0,
    this.prices = const {},
    this.award,
  });

  /// The supplier with the lowest unit price. As on the web a price of nothing
  /// is not a price, and the first of equal ones wins.
  String? get lowestSupplierId {
    String? lowest;
    var best = double.infinity;
    for (final entry in prices.entries) {
      final price = entry.value.unitPrice;
      if (price > 0 && price < best) {
        best = price;
        lowest = entry.key;
      }
    }
    return lowest;
  }

  bool isAwardedTo(String supplierId) =>
      award != null && award!.supplierId == supplierId;

  factory ComparisonLine.fromJson(Map<String, dynamic> json) => ComparisonLine(
    rfqLineId: erpText(json['rfq_line_item_id']),
    lineNo: erpInt(json['line_no']) ?? 0,
    itemName: erpText(json['item_name']),
    quantity: erpDouble(json['quantity']) ?? 0,
    prices: {
      for (final entry in erpMapOf(json['supplier_prices']).entries)
        if (entry.value is Map)
          entry.key: ComparisonPrice.fromJson(erpMapOf(entry.value)),
    },
    award: ComparisonAward.tryParse(json['current_award']),
  );
}

/// What one supplier has been given so far.
class ComparisonSupplierTotal {
  final String supplierId;
  final String supplierName;
  final int lineCount;
  final double total;

  const ComparisonSupplierTotal({
    required this.supplierId,
    this.supplierName = '',
    this.lineCount = 0,
    this.total = 0,
  });

  factory ComparisonSupplierTotal.fromJson(Map<String, dynamic> json) =>
      ComparisonSupplierTotal(
        supplierId: erpText(json['supplier_id']),
        supplierName: erpText(json['supplier_name']),
        lineCount: erpInt(json['total_awarded_lines']) ?? 0,
        total: erpDouble(json['awarded_grand_total']) ?? 0,
      );
}

/// A purchase order made from the RFQ.
class ComparisonOrder {
  final String id;
  final String poNo;

  const ComparisonOrder({required this.id, this.poNo = ''});

  factory ComparisonOrder.fromJson(Map<String, dynamic> json) =>
      ComparisonOrder(id: erpText(json['po']), poNo: erpText(json['po_no']));
}

class ComparisonRecord {
  final String id;
  final String comparisonNo;
  final String rfqId;
  final String rfqNo;
  final String requisitionId;
  final String requisitionNo;
  final String status;
  final String statusLabel;
  final String notes;
  final String rejectionReason;

  final String createdByName;
  final String? createdAt;
  final String lastUpdatedByName;
  final String? lastUpdatedAt;
  final String approvedByName;
  final String? approvedAt;
  final String rejectedByName;
  final String? rejectedAt;

  final int awardedCount;
  final int unawardedCount;

  final List<ComparedQuotation> quotations;
  final List<ComparisonLine> lines;
  final List<ComparisonSupplierTotal> supplierTotals;
  final List<ComparisonOrder> orders;

  final Map<int, List<SignatoryDetailModel>> signatoryDetails;
  final SignatoryHistory? signatoryHistory;

  /// What the server allows now; the buttons need these and the permission.
  final bool canSubmit;
  final bool canReDraft;

  const ComparisonRecord({
    required this.id,
    this.comparisonNo = '',
    this.rfqId = '',
    this.rfqNo = '',
    this.requisitionId = '',
    this.requisitionNo = '',
    this.status = '',
    this.statusLabel = '',
    this.notes = '',
    this.rejectionReason = '',
    this.createdByName = '',
    this.createdAt,
    this.lastUpdatedByName = '',
    this.lastUpdatedAt,
    this.approvedByName = '',
    this.approvedAt,
    this.rejectedByName = '',
    this.rejectedAt,
    this.awardedCount = 0,
    this.unawardedCount = 0,
    this.quotations = const [],
    this.lines = const [],
    this.supplierTotals = const [],
    this.orders = const [],
    this.signatoryDetails = const {},
    this.signatoryHistory,
    this.canSubmit = false,
    this.canReDraft = false,
  });

  /// Awards can be given and changed only on a draft.
  bool get isDraft => status == ComparisonStatus.draft;

  /// A statement being drafted or approved can still be called off.
  bool get isCancellable =>
      status == ComparisonStatus.draft ||
      status == ComparisonStatus.pendingApproval;

  /// The numbers of the items nobody has been given yet.
  List<int> get unawardedLineNumbers => [
    for (final line in lines)
      if (line.award == null) line.lineNo,
  ];

  /// The quotation of [supplierId], which a "give everything" names.
  ComparedQuotation? quotationOf(String supplierId) =>
      quotations.where((q) => q.supplierId == supplierId).firstOrNull;

  factory ComparisonRecord.fromJson(Map<String, dynamic> response) {
    // The detail answer is wrapped in `data`.
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    return ComparisonRecord(
      id: erpText(json['id']),
      comparisonNo: erpText(json['comparison_no']),
      rfqId: erpText(json['rfq']),
      rfqNo: erpText(json['rfq_no']),
      requisitionId: erpText(json['requisition']),
      requisitionNo: erpText(json['requisition_no']),
      status: erpText(json['comparison_status']),
      statusLabel: erpText(json['status_display']),
      notes: erpText(json['recommendation_notes']),
      rejectionReason: erpText(json['rejection_reason']),
      createdByName: erpText(json['created_by_name']),
      createdAt: erpOptionalText(json['created_at']),
      lastUpdatedByName: erpText(json['last_updated_by_name']),
      lastUpdatedAt: erpOptionalText(json['last_updated_at']),
      approvedByName: erpText(json['approved_by_name']),
      approvedAt: erpOptionalText(json['approved_at']),
      rejectedByName: erpText(json['rejected_by_name']),
      rejectedAt: erpOptionalText(json['rejected_at']),
      awardedCount: erpInt(json['awards_count']) ?? 0,
      unawardedCount: erpInt(json['unawarded_count']) ?? 0,
      quotations: [
        for (final row in erpRowsOf(json['compared_quotations_info']))
          ComparedQuotation.fromJson(row),
      ],
      lines: [
        for (final row in erpRowsOf(json['comparison_grid']))
          ComparisonLine.fromJson(row),
      ],
      supplierTotals: [
        for (final row in erpRowsOf(json['supplier_summary']))
          ComparisonSupplierTotal.fromJson(row),
      ],
      orders: [
        for (final row in erpRowsOf(json['po'])) ComparisonOrder.fromJson(row),
      ],
      signatoryDetails: erpSignatoryLayers(json['signatory_details']),
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canSubmit: json['can_submit'] == true,
      canReDraft: json['can_re_draft'] == true,
    );
  }
}
