import '../../models/common/erp_json.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Requests for quotation.
class RfqRepository extends ErpApiRepository {
  RfqRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<RfqRow>> fetchRfqs({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.rfqList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    RfqRow.fromJson,
  );

  Future<RfqRecord> fetchRecord(String id) async =>
      RfqRecord.fromJson(await getJson(ApiEndpoints.rfqDetails(id)));

  /// Every supplier of the company, those who can deliver most of the source
  /// first. The source is a raise, a purchase order or an RFQ already made.
  Future<List<RfqVendor>> fetchCapableVendors({
    required String companyId,
    String? raisedId,
    String? purchaseOrderId,
    String? rfqId,
  }) async {
    final answer = await getJson(ApiEndpoints.rfqCapableVendors, {
      'company_id': companyId,
      'raised_for_po_id': ?raisedId,
      'po_id': ?purchaseOrderId,
      'rfq_id': ?rfqId,
    });
    return [
      for (final row in erpRowsOf(answer['suppliers']))
        RfqVendor.fromMatch(row),
    ];
  }

  /// A draft RFQ for a raise, its lines copied from the raise's items (when
  /// [copyLines]) and a pending quotation opened for each supplier.
  Future<RfqRaiseResult> raiseFromRequisition({
    required String raisedId,
    required List<String> supplierIds,
    required String deadline,
    required String deliveryLocation,
    required String notes,
    bool copyLines = true,
  }) async => RfqRaiseResult.fromJson(
    await postJson(ApiEndpoints.rfqRaiseFromRequisition, {
      // The raise's id is a number, which the utils list sends as one.
      'raised_for_po_id': int.tryParse(raisedId) ?? raisedId,
      'selected_supplier_ids': supplierIds,
      'deadline': deadline,
      'delivery_location': deliveryLocation,
      'notes': notes.isEmpty ? null : notes,
      'auto_populate_lines': copyLines,
    }),
  );

  /// A draft RFQ for a purchase order waiting for approval.
  Future<RfqRaiseResult> raiseFromPurchaseOrder({
    required String purchaseOrderId,
    required List<String> supplierIds,
    required String deadline,
    required String deliveryLocation,
    required String notes,
    required String itemRequiredBy,
    required String termsId,
    bool copyLines = true,
  }) async => RfqRaiseResult.fromJson(
    await postJson(ApiEndpoints.rfqRaiseFromPo, {
      'po_id': purchaseOrderId,
      'selected_supplier_ids': supplierIds,
      'deadline': deadline,
      'delivery_location': deliveryLocation,
      'notes': notes.isEmpty ? null : notes,
      'item_required_delivery_date': itemRequiredBy,
      'terms_and_conditions_id': int.tryParse(termsId) ?? termsId,
      'auto_populate_lines': copyLines,
    }),
  );

  /// Changes a draft. [itemRequiredBy] and [termsId] belong to an RFQ for a
  /// purchase order and are sent empty for any other.
  Future<void> updateRfq(
    String id, {
    required List<String> supplierIds,
    required String deadline,
    required String deliveryLocation,
    required String notes,
    String? itemRequiredBy,
    String? termsId,
  }) => patchJson(ApiEndpoints.rfqUpdate(id), {
    'selected_supplier_ids': supplierIds,
    'deadline': deadline,
    'delivery_location': deliveryLocation,
    'notes': notes.isEmpty ? null : notes,
    'item_required_delivery_date': itemRequiredBy,
    'terms_and_conditions_id': termsId == null
        ? null
        : int.tryParse(termsId) ?? termsId,
  });

  Future<void> publish(String id) async =>
      postJson(ApiEndpoints.rfqPublish(id), const {});

  Future<void> cancel(String id) async =>
      postJson(ApiEndpoints.rfqCancel(id), const {});

  Future<void> updateLine(
    String lineId, {
    required double quantity,
    required String description,
  }) => patchJson(ApiEndpoints.rfqLineUpdate(lineId), {
    'quantity': quantity.toStringAsFixed(3),
    'description': description,
  });
}
