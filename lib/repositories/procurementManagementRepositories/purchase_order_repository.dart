import '../../models/common/erp_json.dart';
import '../../models/procurementManagement/purchase_order_analytics_models.dart';
import '../../models/procurementManagement/purchase_order_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// What the server answers a new order with.
typedef PurchaseOrderCreated = ({String id, String poNo});

/// A local shop just added; [reused] when one of that name was already there.
typedef PoShopCreated = ({String id, String name, bool reused});

/// One item to order, for a new order or a line added to a draft.
class PoLineInput {
  final String itemId;
  final String unitId;
  final double quantity;
  final double unitPrice;
  final String description;
  final double vatPercentage;
  final double aitPercentage;
  final double discount;

  /// The requisition line it is for, when the order is made from a source.
  final String? taggedRequisitionLineId;

  /// The shop bill an employee-paid item was bought under: while the order is
  /// being made, the bill's own handle ([PoShopBillInput.ref]); afterwards, the
  /// saved bill's id ([challanId]).
  final String? shopBillRef;
  final String? challanId;

  const PoLineInput({
    required this.itemId,
    required this.unitId,
    required this.quantity,
    required this.unitPrice,
    this.description = '',
    this.vatPercentage = 0,
    this.aitPercentage = 0,
    this.discount = 0,
    this.taggedRequisitionLineId,
    this.shopBillRef,
    this.challanId,
  });

  /// What an order's `line_items` take.
  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'order_unit_id': unitId,
    'ordered_quantity': quantity.toStringAsFixed(3),
    'unit_price': unitPrice.toStringAsFixed(3),
    'description': description.isEmpty ? null : description,
    'value_added_tax_percentage': vatPercentage.toStringAsFixed(3),
    'advance_income_tax_percentage': aitPercentage.toStringAsFixed(3),
    'discount_amount': discount.toStringAsFixed(3),
    if (taggedRequisitionLineId != null)
      'tagged_requisition_line_id': _id(taggedRequisitionLineId!),
    'shop_bill_ref': ?shopBillRef,
    'challan_id': ?challanId,
  };
}

/// One shop's bill on a new employee-paid purchase.
class PoShopBillInput {
  /// What the lines point at until the bill is saved.
  final String ref;
  final String shopId;
  final String challanNo;
  final String invoiceNo;
  final String challanDate;

  const PoShopBillInput({
    required this.ref,
    required this.shopId,
    this.challanNo = '',
    this.invoiceNo = '',
    this.challanDate = '',
  });

  Map<String, dynamic> toJson() => {
    'ref': ref,
    'supplier_id': shopId,
    'challan_no': challanNo.trim().isEmpty ? null : challanNo.trim(),
    'invoice_no': invoiceNo.trim().isEmpty ? null : invoiceNo.trim(),
    'challan_date': challanDate.isEmpty ? null : challanDate,
  };
}

/// An id the server holds as a number is sent as one.
Object _id(String id) => int.tryParse(id) ?? id;

/// What the new-order form sends.
class PurchaseOrderDraft {
  final String companyId;

  /// One of [PurchaseOrderMode]'s.
  final String mode;

  /// The raise or requisition the items come from; null for a direct purchase.
  final String? sourceId;
  final String supplierId;
  final String purchaseCurrencyId;
  final String exchangeCurrencyId;
  final double exchangeRate;
  final double defaultVatPercentage;
  final double defaultAitPercentage;
  final List<PoAdjustment> adjustments;
  final String expectedDeliveryDate;
  final String deliveryAddress;
  final String? deliveryContactPersonId;
  final String deliveryContactNo;
  final String termsId;
  final String termsText;
  final String remarks;

  /// The share of each bill taken from the supplier's open advances; null for
  /// as much as they allow.
  final double? advanceRecoveryPercent;
  final List<PoLineInput> lines;

  /// An employee-paid purchase has the buyer and the shops' bills in place of a
  /// supplier.
  final String settlementMode;
  final String? settlementEmployeeId;
  final List<PoShopBillInput> shopBills;

  const PurchaseOrderDraft({
    required this.companyId,
    required this.mode,
    this.sourceId,
    required this.supplierId,
    required this.purchaseCurrencyId,
    required this.exchangeCurrencyId,
    required this.exchangeRate,
    required this.defaultVatPercentage,
    required this.defaultAitPercentage,
    this.adjustments = const [],
    required this.expectedDeliveryDate,
    required this.deliveryAddress,
    this.deliveryContactPersonId,
    this.deliveryContactNo = '',
    required this.termsId,
    required this.termsText,
    this.remarks = '',
    this.advanceRecoveryPercent,
    required this.lines,
    this.settlementMode = PurchaseOrderSettlement.supplier,
    this.settlementEmployeeId,
    this.shopBills = const [],
  });

  bool get isEmployeePaid => settlementMode == PurchaseOrderSettlement.employee;

  Map<String, dynamic> toJson() {
    final fromRaise = mode == PurchaseOrderMode.fromRaisedOrder;
    final fromRequisition = mode == PurchaseOrderMode.fromRequisition;
    return {
      'company_id': companyId,
      'po_creation_type': mode,
      'raised_for_po_id': fromRaise ? _id(sourceId!) : null,
      'requisition_id': fromRequisition ? sourceId : null,
      'requisition_pk': fromRequisition ? sourceId : null,
      'supplier_id': isEmployeePaid ? null : supplierId,
      'settlement_mode': settlementMode,
      if (isEmployeePaid) ...{
        'settlement_employee_id': settlementEmployeeId,
        'shop_bills': [for (final bill in shopBills) bill.toJson()],
      },
      'purchase_currency_id': _id(purchaseCurrencyId),
      'exchange_currency_id': _id(exchangeCurrencyId),
      'exchange_rate': exchangeRate.toStringAsFixed(3),
      'default_value_added_tax_percentage': defaultVatPercentage
          .toStringAsFixed(3),
      'default_advance_income_tax_percentage': defaultAitPercentage
          .toStringAsFixed(3),
      'adjustments': [for (final a in adjustments) a.toJson()],
      'expected_delivery_date': expectedDeliveryDate,
      'delivery_address': deliveryAddress,
      'delivery_contact_person': deliveryContactPersonId,
      'delivery_contact_person_contact_no': deliveryContactNo.isEmpty
          ? null
          : deliveryContactNo,
      'terms_and_conditions_id': _id(termsId),
      'terms_and_conditions_text': termsText,
      'remarks': remarks.isEmpty ? null : remarks,
      'advance_recovery_percent': advanceRecoveryPercent?.toStringAsFixed(3),
      'line_items': [for (final line in lines) line.toJson()],
    };
  }
}

/// What the header edit sends: a draft's or a rejected order's own fields.
class PurchaseOrderHeaderInput {
  final String? supplierId;
  final String termsId;
  final String termsText;
  final String expectedDeliveryDate;
  final String deliveryAddress;
  final String? deliveryContactPersonId;
  final String deliveryContactNo;
  final String remarks;
  final double? advanceRecoveryPercent;
  final double exchangeRate;
  final String purchaseCurrencyId;
  final String exchangeCurrencyId;
  final double defaultVatPercentage;
  final double defaultAitPercentage;
  final List<PoAdjustment> adjustments;

  /// Who an employee-paid purchase is settled with.
  final String? settlementEmployeeId;

  const PurchaseOrderHeaderInput({
    this.supplierId,
    this.settlementEmployeeId,
    required this.termsId,
    required this.termsText,
    required this.expectedDeliveryDate,
    this.deliveryAddress = '',
    this.deliveryContactPersonId,
    this.deliveryContactNo = '',
    this.remarks = '',
    this.advanceRecoveryPercent,
    required this.exchangeRate,
    required this.purchaseCurrencyId,
    required this.exchangeCurrencyId,
    required this.defaultVatPercentage,
    required this.defaultAitPercentage,
    this.adjustments = const [],
  });

  Map<String, dynamic> toJson() => {
    'supplier_id': supplierId,
    'settlement_employee_id': ?settlementEmployeeId,
    'terms_and_conditions_id': termsId.isEmpty ? null : _id(termsId),
    'terms_and_conditions_text': termsText,
    'expected_delivery_date': expectedDeliveryDate,
    'delivery_address': deliveryAddress.isEmpty ? null : deliveryAddress,
    'delivery_contact_person': deliveryContactPersonId,
    'delivery_contact_person_contact_no': deliveryContactNo.isEmpty
        ? null
        : deliveryContactNo,
    'remarks': remarks.isEmpty ? null : remarks,
    'advance_recovery_percent': advanceRecoveryPercent?.toStringAsFixed(3),
    'exchange_rate': exchangeRate.toStringAsFixed(3),
    'purchase_currency_id': _id(purchaseCurrencyId),
    'exchange_currency_id': _id(exchangeCurrencyId),
    'adjustments': [for (final a in adjustments) a.toJson()],
    'default_value_added_tax_percentage': defaultVatPercentage.toStringAsFixed(
      3,
    ),
    'default_advance_income_tax_percentage': defaultAitPercentage
        .toStringAsFixed(3),
  };
}

/// Purchase orders: what the company buys, from whom and at what price.
class PurchaseOrderRepository extends ErpApiRepository {
  PurchaseOrderRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<PurchaseOrderRow>> fetchOrders({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.purchaseOrderList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    PurchaseOrderRow.fromJson,
  );

  Future<PurchaseOrderRecord> fetchRecord(String id) async {
    final answer = await getJson(ApiEndpoints.purchaseOrderDetails(id));
    final data = erpMapOf(answer['data']);
    return PurchaseOrderRecord.fromJson(data.isEmpty ? answer : data);
  }

  /// The items of the requisition or raise a new order is made from. A raise
  /// lists only what is not yet fully on an order.
  Future<List<PoSourceLine>> fetchSourceLines({
    required String companyId,
    required String mode,
    required String sourceId,
  }) async {
    final fromRequisition = mode == PurchaseOrderMode.fromRequisition;
    final answer = await getJson(ApiEndpoints.purchaseOrderUtils, {
      'company_id': companyId,
      'requisition_lines': 'true',
      'po_creation_type': mode,
      if (fromRequisition) 'requisition_pk': sourceId,
      if (!fromRequisition) 'raised_for_po_id': sourceId,
    });
    return [
      for (final row in erpRowsOf(answer['requisition_lines']))
        PoSourceLine.fromJson(row),
    ];
  }

  Future<PurchaseOrderCreated> create(PurchaseOrderDraft draft) async {
    final answer = await postJson(
      ApiEndpoints.purchaseOrderCreate,
      draft.toJson(),
    );
    final json = erpMapOf(answer['data']);
    final source = json.isEmpty ? answer : json;
    return (id: erpText(source['id']), poNo: erpText(source['po_no']));
  }

  Future<void> update(String id, PurchaseOrderHeaderInput input) =>
      patchJson(ApiEndpoints.purchaseOrderUpdate(id), input.toJson());

  /// Sends a draft, or resubmits a rejected order, to its signatories. The
  /// server refuses when the amounts or the requisition's quantities do not
  /// hold; its words say which.
  Future<void> submit(String id) =>
      postJson(ApiEndpoints.purchaseOrderSubmit(id), const {});

  Future<void> cancel(String id) =>
      postJson(ApiEndpoints.purchaseOrderCancel(id), const {});

  /// Gives the supplier to an order a statement made without one.
  Future<void> assignSupplier(String id, String supplierId) => postJson(
    ApiEndpoints.purchaseOrderAssignSupplier(id),
    {'supplier_id': supplierId},
  );

  Future<PoStatusLog> fetchStatusLog(String id) async => PoStatusLog.fromJson(
    await getJson(ApiEndpoints.purchaseOrderStatusHistory(id)),
  );

  // ── Around the order ──────────────────────────────────────────────────────

  /// What the answer holds: the server wraps most of these in `data`.
  Map<String, dynamic> _data(Map<String, dynamic> answer) {
    final data = erpMapOf(answer['data']);
    return data.isEmpty ? answer : data;
  }

  Future<PoBudgetComparison> fetchBudgetComparison(String id) async =>
      PoBudgetComparison.fromJson(
        _data(await getJson(ApiEndpoints.purchaseOrderBudgetComparison(id))),
      );

  Future<PoAccountingSummary> fetchAccountingSummary(String id) async =>
      PoAccountingSummary.fromJson(
        _data(await getJson(ApiEndpoints.purchaseOrderAccountingSummary(id))),
      );

  Future<PoEmployeeSettlement> fetchEmployeeSettlement(String id) async =>
      PoEmployeeSettlement.fromJson(
        _data(await getJson(ApiEndpoints.purchaseOrderEmployeeSettlement(id))),
      );

  Future<PoConsumption> fetchConsumption(String id) async =>
      PoConsumption.fromJson(
        _data(await getJson(ApiEndpoints.purchaseOrderMaterialIssues(id))),
      );

  Future<PoMovement> fetchMovement(String id) async => PoMovement.fromJson(
    _data(await getJson(ApiEndpoints.purchaseOrderStockTransfers(id))),
  );

  /// What an item cost on earlier committed purchases, leaving [excludeOrderId]
  /// out.
  Future<PoPriceHistory> fetchItemPriceHistory(
    String itemId, {
    String? excludeOrderId,
  }) async => PoPriceHistory.fromJson(
    _data(
      await getJson(ApiEndpoints.purchaseOrderItemPriceHistory, {
        'item_id': itemId,
        'exclude_po_id': ?excludeOrderId,
        'limit': 20,
      }),
    ),
  );

  /// Adds a local shop by its name, or finds the one already there.
  Future<PoShopCreated> createLocalShop({
    required String name,
    String phone = '',
    String address = '',
  }) async {
    final answer = await postJson(ApiEndpoints.vendorQuickCreateLocalShop, {
      'vendor_name': name,
      'contact_no': phone.isEmpty ? null : phone,
      'address': address.isEmpty ? null : address,
    });
    final json = _data(answer);
    return (
      id: erpText(json['id']),
      name: erpText(json['vendor_name']).isEmpty
          ? name
          : erpText(json['vendor_name']),
      reused: json['reused'] == true,
    );
  }

  // ── Lines ─────────────────────────────────────────────────────────────────

  Future<void> createLine(String orderId, PoLineInput line) =>
      postJson(ApiEndpoints.purchaseOrderLineCreate, _lineBody(orderId, line));

  /// Adds the requisition lines the order did not take.
  Future<void> createLines(String orderId, List<PoLineInput> lines) =>
      postJson(ApiEndpoints.purchaseOrderLineBulkCreate, {
        'purchase_order_id': orderId,
        'line_items': [for (final line in lines) line.toJson()],
      });

  Future<void> updateLine(String orderId, String lineId, PoLineInput line) =>
      patchJson(
        ApiEndpoints.purchaseOrderLineUpdate(lineId),
        _lineBody(orderId, line),
      );

  /// Changes only a line's rates, as the header's "apply to lines" does.
  Future<void> updateLineRates(
    String lineId, {
    double? vatPercentage,
    double? aitPercentage,
  }) => patchJson(ApiEndpoints.purchaseOrderLineUpdate(lineId), {
    'value_added_tax_percentage': ?vatPercentage?.toStringAsFixed(3),
    'advance_income_tax_percentage': ?aitPercentage?.toStringAsFixed(3),
  });

  Future<void> deleteLine(String lineId) =>
      deleteAt(ApiEndpoints.purchaseOrderLineDelete(lineId));

  Map<String, dynamic> _lineBody(String orderId, PoLineInput line) => {
    'purchase_order_id': orderId,
    ...line.toJson(),
    // The web sends the discount under both of its names.
    'discount': line.discount.toStringAsFixed(3),
  };

  // ── Files ─────────────────────────────────────────────────────────────────

  String exportPdfUrl(String id) => absoluteUrl(
    Uri(
      path: ApiEndpoints.purchaseOrderExportPdf,
      queryParameters: {'purchase_order_id': id},
    ).toString(),
  );

  String exportExcelUrl(String id) => absoluteUrl(
    Uri(
      path: ApiEndpoints.purchaseOrderExportExcel,
      queryParameters: {'purchase_order_id': id},
    ).toString(),
  );
}
