import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/vendor_bill_models.dart';
import '../../models/utils_company_model.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Vendor bills: a supplier's invoice matched against the purchase order and
/// the goods received, before it is posted to Accounts Payable.
class VendorBillRepository extends ErpApiRepository {
  VendorBillRepository({required super.apiService, super.backend});

  /// The bill pages have no `utils/` endpoint of their own: the companies come
  /// from the module's lookups (`{results: [{id, label}]}`) and the statuses
  /// are the web's fixed lists.
  @override
  Future<ErpStatic> fetchStatic(String utilsEndpoint) async {
    final answer = await getJson(utilsEndpoint);
    return ErpStatic(
      companies: [
        for (final row in erpRowsOf(answer['results']))
          UtilsCompanyModel(
            id: erpText(row['id']),
            referenceId: '',
            companyName: erpText(row['label']),
          ),
      ],
      lists: const {
        'status': vendorBillStatuses,
        'match_status': vendorBillMatchStatuses,
        'bill_type': vendorBillTypes,
      },
    );
  }

  /// The user's bills, of every company they may see: the server does not
  /// scope the list to one. [filters] are the API's own query parameters, such
  /// as `status`.
  Future<ErpPage<VendorBillRow>> fetchBills({
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.vendorBillList, {
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    VendorBillRow.fromJson,
  );

  Future<VendorBillRecord> fetchRecord(String id) async =>
      VendorBillRecord.fromJson(
        await getJson(ApiEndpoints.vendorBillDetails(id)),
      );

  /// The three-way match of a bill as it stands, without saving anything.
  Future<VendorBillMatchResult> fetchMatch(String id) async =>
      VendorBillMatchResult.fromJson(
        await getJson(ApiEndpoints.vendorBillMatch(id)),
      );

  /// The suppliers of [companyId] a bill can be raised against.
  Future<List<BillSupplier>> fetchSuppliers({
    required String companyId,
    String? search,
  }) async {
    final answer = await getJson(ApiEndpoints.vendorBillLookupSuppliers, {
      'company_id': companyId,
      'search': ?search,
    });
    return [
      for (final row in erpRowsOf(answer['results'] ?? answer['data']))
        BillSupplier.fromJson(row),
    ];
  }

  /// The received GRN lines of [supplierId] that can still be billed, across
  /// all the supplier's purchase orders.
  Future<List<BillableGrnLine>> fetchBillableLines({
    required String supplierId,
  }) async {
    final answer = await getJson(ApiEndpoints.vendorBillBillableGrns, {
      'supplier': supplierId,
    });
    return [
      for (final row in erpRowsOf(answer['data'] ?? answer['results']))
        BillableGrnLine.fromJson(row),
    ];
  }

  Future<VendorBillCreated> create(VendorBillDraft draft) async {
    final answer = await postJson(
      ApiEndpoints.vendorBillCreate,
      draft.toBody(),
    );
    final data = erpMapOf(answer['data']);
    return (id: erpText(data['id']), billNo: erpText(data['bill_no']));
  }

  /// Saves what changed on a draft; [body] holds only that.
  Future<void> update(String id, Map<String, dynamic> body) =>
      putJson(ApiEndpoints.vendorBillUpdate(id), body);

  /// Sends the bill to its signatories. Approving it, which posts it, is
  /// theirs to do.
  Future<void> submit(String id) =>
      postJson(ApiEndpoints.vendorBillSubmit(id), const {});

  Future<void> reject(String id, {required String reason}) =>
      postJson(ApiEndpoints.vendorBillReject(id), {'rejection_reason': reason});

  /// Posts a mirror entry and unwinds the bill. The web sends a date too,
  /// which the server does not read.
  Future<void> reverse(
    String id, {
    required String reversalDate,
    String reason = '',
  }) => postJson(ApiEndpoints.vendorBillReverse(id), {
    'reversal_date': reversalDate,
    'reason': reason,
  });

  /// Holds a posted bill back from oldest-first payments, or releases it.
  Future<void> setPaymentHold(
    String id, {
    required bool hold,
    String reason = '',
  }) => postJson(ApiEndpoints.vendorBillPaymentHold(id), {
    'hold': hold,
    'reason': reason,
  });
}
