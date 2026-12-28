import '../../models/common/erp_json.dart';
import '../../models/procurementManagement/rfq_models.dart';
import '../../models/procurementManagement/supplier_quotation_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Suppliers' quotations for the RFQs sent to them. The server makes one for
/// each supplier of an RFQ; none is created here.
class SupplierQuotationRepository extends ErpApiRepository {
  SupplierQuotationRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`.
  Future<ErpPage<SupplierQuotationRow>> fetchQuotations({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.supplierQuotationList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    SupplierQuotationRow.fromJson,
  );

  /// Reading a pending quotation marks it viewed on the server.
  Future<SupplierQuotationRecord> fetchRecord(String id) async =>
      SupplierQuotationRecord.fromJson(
        await getJson(ApiEndpoints.supplierQuotationDetails(id)),
      );

  Future<void> updateTaxes(
    String id, {
    required double vatPercentage,
    required double aitPercentage,
    required double discount,
  }) => patchJson(ApiEndpoints.supplierQuotationUpdate(id), {
    'vat_percentage': vatPercentage.toStringAsFixed(3),
    'ait_percentage': aitPercentage.toStringAsFixed(3),
    'discount': discount.toStringAsFixed(3),
  });

  Future<void> submit(String id) async =>
      postJson(ApiEndpoints.supplierQuotationSubmit(id), const {});

  Future<void> cancel(String id) async =>
      postJson(ApiEndpoints.supplierQuotationCancel(id), const {});

  /// The RFQ's items this quotation has no price for yet.
  Future<List<RfqLine>> fetchUnquotedLines({
    required String companyId,
    required String rfqId,
    required String quotationId,
  }) async {
    final answer = await getJson(ApiEndpoints.supplierQuotationLineUtils, {
      'company_id': companyId,
      'rfq_lines': 'true',
      'rfq_id': rfqId,
      'supplier_quotation_id': quotationId,
    });
    return [
      for (final row in erpRowsOf(answer['rfq_lines'])) RfqLine.fromJson(row),
    ];
  }

  Map<String, dynamic> _prices(QuotationPrices prices) => {
    'unit_price': prices.unitPrice.toStringAsFixed(3),
    'value_added_tax_percentage': prices.vatPercentage.toStringAsFixed(3),
    'advance_income_tax_percentage': prices.aitPercentage.toStringAsFixed(3),
    'discount_amount': prices.discount.toStringAsFixed(3),
    'notes': prices.notes,
  };

  Future<void> createLine(
    String quotationId, {
    required String rfqLineId,
    required QuotationPrices prices,
  }) async => postJson(ApiEndpoints.supplierQuotationLineCreate, {
    'supplier_quotation_id': quotationId,
    // A line's id is a number, which the utils list sends as one.
    'rfq_line_item_id': int.tryParse(rfqLineId) ?? rfqLineId,
    ..._prices(prices),
  });

  Future<void> updateLine(String lineId, QuotationPrices prices) => patchJson(
    ApiEndpoints.supplierQuotationLineUpdate(lineId),
    _prices(prices),
  );

  Future<void> deleteLine(String lineId) =>
      deleteAt(ApiEndpoints.supplierQuotationLineDelete(lineId));
}
