import '../../models/common/erp_json.dart';
import '../../models/common/erp_utils_models.dart';
import '../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../models/utils_company_model.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Vendor adjustments: a supplier's advances and credits used against their
/// posted bills.
class VendorAdjustmentRepository extends ErpApiRepository {
  VendorAdjustmentRepository({required super.apiService, super.backend});

  /// The page has no `utils/` endpoint of its own: the companies come from the
  /// module's lookups (`{results: [{id, label}]}`) and the statuses are the
  /// web's fixed list.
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
      lists: const {'status': vendorAdjustmentStatuses},
    );
  }

  /// The company's adjustments. [filters] are the API's own query parameters,
  /// such as `status`.
  Future<ErpPage<VendorAdjustmentRow>> fetchAdjustments({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.vendorAdjustmentList, {
      'company': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    VendorAdjustmentRow.fromJson,
  );

  Future<VendorAdjustmentRecord> fetchRecord(String id) async =>
      VendorAdjustmentRecord.fromJson(
        await getJson(ApiEndpoints.vendorAdjustmentDetails(id)),
      );

  /// The suppliers of [companyId] that hold an advance or a credit still open.
  Future<List<AdjustmentSupplier>> fetchSuppliers({
    required String companyId,
    String? search,
  }) async {
    final answer = await getJson(ApiEndpoints.vendorAdjustmentLookupSuppliers, {
      'company_id': companyId,
      'search': ?search,
    });
    return [
      for (final row in erpRowsOf(answer['results']))
        AdjustmentSupplier.fromJson(row),
    ];
  }

  /// The supplier's posted bills with something left to settle. When an
  /// adjustment is being edited, [excludeAdjustment] leaves what it holds
  /// itself out of what is taken.
  Future<List<OpenBill>> fetchOpenBills({
    required String supplierId,
    String? excludeAdjustment,
  }) async {
    final answer = await getJson(ApiEndpoints.vendorAdjustmentLookupOpenBills, {
      'supplier': supplierId,
      'exclude_adjustment': ?excludeAdjustment,
    });
    return [
      for (final row in erpRowsOf(answer['results'])) OpenBill.fromJson(row),
    ];
  }

  /// The supplier's advances and credits that can still be used, with what each
  /// can give.
  Future<List<OpenCredit>> fetchOpenCredits({
    required String supplierId,
    String? excludeAdjustment,
  }) async {
    final answer = await getJson(
      ApiEndpoints.vendorAdjustmentLookupOpenCredits,
      {'supplier': supplierId, 'exclude_adjustment': ?excludeAdjustment},
    );
    return [
      for (final row in erpRowsOf(answer['results'])) OpenCredit.fromJson(row),
    ];
  }

  /// What the server proposes to use on [billId]. Nothing is created.
  Future<List<SuggestedLine>> suggest(String billId) async {
    final answer = await getJson(ApiEndpoints.vendorAdjustmentSuggest, {
      'bill': billId,
    });
    return [
      for (final row in erpRowsOf(answer['results']))
        SuggestedLine.fromJson(row),
    ];
  }

  Future<VendorAdjustmentCreated> create(VendorAdjustmentDraft draft) async {
    final answer = await postJson(
      ApiEndpoints.vendorAdjustmentCreate,
      draft.toBody(),
    );
    return (
      id: erpText(answer['id']),
      adjustmentNo: erpText(answer['adjustment_no']),
    );
  }

  /// Saves the changes to a draft; the lines are written afresh.
  Future<void> update(String id, VendorAdjustmentDraft draft) async {
    await postJson(ApiEndpoints.vendorAdjustmentUpdate(id), draft.toBody());
  }

  /// Sends the draft for approval: to its signatories when a chain is set up,
  /// else to one checker.
  Future<void> submit(String id) async {
    await postJson(ApiEndpoints.vendorAdjustmentSubmit(id), const {});
  }

  Future<void> approve(String id) async {
    await postJson(ApiEndpoints.vendorAdjustmentApprove(id), const {});
  }

  Future<void> reject(String id, {required String reason}) async {
    await postJson(ApiEndpoints.vendorAdjustmentReject(id), {
      'rejection_reason': reason,
    });
  }

  Future<void> cancel(String id, {required String reason}) async {
    await postJson(ApiEndpoints.vendorAdjustmentCancel(id), {'reason': reason});
  }

  /// Books the approved adjustment to the ledger and settles the bills.
  Future<void> post(String id) async {
    await postJson(ApiEndpoints.vendorAdjustmentPost(id), const {});
  }

  Future<void> reverse(
    String id, {
    required String reversalDate,
    required String reason,
  }) async {
    await postJson(ApiEndpoints.vendorAdjustmentReverse(id), {
      'reversal_date': reversalDate,
      'reason': reason,
    });
  }
}
