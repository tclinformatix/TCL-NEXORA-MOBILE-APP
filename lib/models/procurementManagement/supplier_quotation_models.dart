import '../common/erp_json.dart';

/// The keys of a supplier quotation's status.
abstract final class QuotationStatus {
  static const pending = 'PENDING';
  static const viewed = 'VIEWED';
  static const submitted = 'SUBMITTED';
  static const cancelled = 'CANCELLED';
}

/// A supplier's quotation as the list shows it.
class SupplierQuotationRow {
  final String id;
  final String quotationNo;
  final String rfqNo;
  final String supplierName;
  final String supplierCode;
  final String status;
  final String statusLabel;
  final double grandTotal;
  final int lineCount;
  final String createdByName;
  final String? createdAt;

  const SupplierQuotationRow({
    required this.id,
    this.quotationNo = '',
    this.rfqNo = '',
    this.supplierName = '',
    this.supplierCode = '',
    this.status = '',
    this.statusLabel = '',
    this.grandTotal = 0,
    this.lineCount = 0,
    this.createdByName = '',
    this.createdAt,
  });

  factory SupplierQuotationRow.fromJson(Map<String, dynamic> json) =>
      SupplierQuotationRow(
        id: erpText(json['id']),
        quotationNo: erpText(json['quotation_no']),
        rfqNo: erpText(json['rfq_no']),
        supplierName: erpText(json['supplier_name']),
        supplierCode: erpText(json['supplier_code']),
        status: erpText(json['quotation_status']),
        statusLabel: erpText(json['status_display']),
        grandTotal: erpDouble(json['grand_total']) ?? 0,
        lineCount: erpInt(json['line_items_count']) ?? 0,
        createdByName: erpText(json['created_by_name']),
        createdAt: erpOptionalText(json['created_at']),
      );
}

/// The prices a supplier gives for one item.
class QuotationPrices {
  final double unitPrice;
  final double vatPercentage;
  final double aitPercentage;
  final double discount;
  final String notes;

  const QuotationPrices({
    this.unitPrice = 0,
    this.vatPercentage = 0,
    this.aitPercentage = 0,
    this.discount = 0,
    this.notes = '',
  });

  /// What a line of [quantity] comes to, the way the server adds it up: VAT
  /// and AIT are both on quantity × price, AIT and the discount come off.
  double total(double quantity) {
    final base = quantity * unitPrice;
    return base +
        base * vatPercentage / 100 -
        base * aitPercentage / 100 -
        discount;
  }
}

/// One quoted item.
class SupplierQuotationLine {
  final String id;
  final int lineNo;
  final String itemName;
  final String itemSku;
  final double quantity;
  final String unit;
  final double subtotal;
  final double vatAmount;
  final double aitAmount;
  final double total;
  final QuotationPrices prices;

  const SupplierQuotationLine({
    required this.id,
    this.lineNo = 0,
    this.itemName = '',
    this.itemSku = '',
    this.quantity = 0,
    this.unit = '',
    this.subtotal = 0,
    this.vatAmount = 0,
    this.aitAmount = 0,
    this.total = 0,
    this.prices = const QuotationPrices(),
  });

  factory SupplierQuotationLine.fromJson(Map<String, dynamic> json) =>
      SupplierQuotationLine(
        id: erpText(json['id']),
        lineNo: erpInt(json['line_no']) ?? 0,
        itemName: erpText(json['item_name']),
        itemSku: erpText(json['item_sku']),
        quantity: erpDouble(json['quoted_quantity']) ?? 0,
        unit: erpText(json['quoted_unit']),
        subtotal: erpDouble(json['line_sub_total']) ?? 0,
        vatAmount: erpDouble(json['value_added_tax_amount']) ?? 0,
        aitAmount: erpDouble(json['advance_income_tax_amount']) ?? 0,
        total: erpDouble(json['line_total']) ?? 0,
        prices: QuotationPrices(
          unitPrice: erpDouble(json['unit_price']) ?? 0,
          vatPercentage: erpDouble(json['value_added_tax_percentage']) ?? 0,
          aitPercentage: erpDouble(json['advance_income_tax_percentage']) ?? 0,
          discount: erpDouble(json['discount_amount']) ?? 0,
          notes: erpText(json['notes']),
        ),
      );
}

class SupplierQuotationRecord {
  final String id;
  final String quotationNo;
  final String rfqId;
  final String rfqNo;
  final String supplierName;
  final String supplierCode;
  final String status;
  final String statusLabel;

  final String currencyCode;
  final String exchangeRate;
  final String? quotationDate;
  final String? validityDate;
  final String? proposedDeliveryDate;
  final String deliveryTerms;
  final String paymentTerms;
  final String notes;

  final String createdByName;
  final String? createdAt;
  final String? submittedByName;
  final String? submittedAt;

  /// The rates set on the whole quotation.
  final double vatPercentage;
  final double aitPercentage;
  final double discount;

  final double subtotal;
  final double vatAmount;
  final double aitAmount;
  final double grandTotal;

  final List<SupplierQuotationLine> lines;

  /// What the server allows now; the buttons need these and the permission.
  final bool canSubmit;
  final bool canCancel;

  const SupplierQuotationRecord({
    required this.id,
    this.quotationNo = '',
    this.rfqId = '',
    this.rfqNo = '',
    this.supplierName = '',
    this.supplierCode = '',
    this.status = '',
    this.statusLabel = '',
    this.currencyCode = '',
    this.exchangeRate = '',
    this.quotationDate,
    this.validityDate,
    this.proposedDeliveryDate,
    this.deliveryTerms = '',
    this.paymentTerms = '',
    this.notes = '',
    this.createdByName = '',
    this.createdAt,
    this.submittedByName,
    this.submittedAt,
    this.vatPercentage = 0,
    this.aitPercentage = 0,
    this.discount = 0,
    this.subtotal = 0,
    this.vatAmount = 0,
    this.aitAmount = 0,
    this.grandTotal = 0,
    this.lines = const [],
    this.canSubmit = false,
    this.canCancel = false,
  });

  /// Still being priced: its figures and items can change.
  bool get isOpen =>
      status == QuotationStatus.pending || status == QuotationStatus.viewed;

  factory SupplierQuotationRecord.fromJson(Map<String, dynamic> response) {
    // The detail answer is wrapped in `data`.
    final json = response['data'] is Map
        ? erpMapOf(response['data'])
        : response;
    return SupplierQuotationRecord(
      id: erpText(json['id']),
      quotationNo: erpText(json['quotation_no']),
      rfqId: erpText(json['rfq']),
      rfqNo: erpText(json['rfq_no']),
      supplierName: erpText(json['supplier_name']),
      supplierCode: erpText(json['supplier_code']),
      status: erpText(json['quotation_status']),
      statusLabel: erpText(json['status_display']),
      currencyCode: erpText(json['quotation_currency_code']),
      exchangeRate: erpText(json['exchange_rate']),
      quotationDate: erpOptionalText(json['quotation_date']),
      validityDate: erpOptionalText(json['validity_date']),
      proposedDeliveryDate: erpOptionalText(json['proposed_delivery_date']),
      deliveryTerms: erpText(json['delivery_terms']),
      paymentTerms: erpText(json['payment_terms']),
      notes: erpText(json['notes']),
      createdByName: erpText(json['created_by_name']),
      createdAt: erpOptionalText(json['created_at']),
      submittedByName: erpOptionalText(json['submitted_by_name']),
      submittedAt: erpOptionalText(json['submitted_at']),
      vatPercentage: erpDouble(json['value_added_tax_percentage']) ?? 0,
      aitPercentage: erpDouble(json['advance_income_tax_percentage']) ?? 0,
      discount: erpDouble(json['discount_amount']) ?? 0,
      subtotal: erpDouble(json['subtotal']) ?? 0,
      vatAmount: erpDouble(json['value_added_tax_amount']) ?? 0,
      aitAmount: erpDouble(json['advance_income_tax_amount']) ?? 0,
      grandTotal: erpDouble(json['grand_total']) ?? 0,
      lines: [
        for (final row in erpRowsOf(json['line_items']))
          SupplierQuotationLine.fromJson(row),
      ],
      canSubmit: json['can_submit'] == true,
      canCancel: json['can_cancel'] == true,
    );
  }
}
