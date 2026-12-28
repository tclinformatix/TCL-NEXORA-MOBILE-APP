import '../../models/common/erp_json.dart';
import '../../models/procurementManagement/raised_requisition_models.dart';
import '../../models/requisitionManagement/requisition_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// Raised requisitions for purchase. Procurement reads the ERP the way the asset
/// pages do, so it shares their repository base.
class RaisedRequisitionRepository extends ErpApiRepository {
  RaisedRequisitionRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status`. The reply
  /// carries the list's `statistics` in [ErpPage.raw].
  Future<ErpPage<RaisedRequisitionRow>> fetchRaised({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.raisedForPoList, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    RaisedRequisitionRow.fromJson,
  );

  Future<RaisedRequisitionRecord> fetchRecord(String id) async =>
      RaisedRequisitionRecord.fromJson(
        await getJson(ApiEndpoints.raisedForPoDetails(id)),
      );

  /// The lines of an approved requisition, for choosing which to raise.
  Future<List<RequisitionLine>> fetchRequisitionLines({
    required String companyId,
    required String requisitionId,
  }) async {
    final lines = (await getJson(ApiEndpoints.raisedForPoUtils, {
      'company_id': companyId,
      'requisition_lines': 'true',
      'requisition_id': requisitionId,
    }))['requisition_lines'];
    return [
      for (final line in erpRowsOf(lines)) RequisitionLine.fromJson(line),
    ];
  }

  /// Raises every line of the requisition when [lineIds] is null. A line can be
  /// raised once, and raising more of a requisition whose raise is still open
  /// adds to that raise.
  Future<RaiseResult> raise({
    required String requisitionId,
    List<String>? lineIds,
    required String remarks,
  }) async => RaiseResult.fromJson(
    await postJson(ApiEndpoints.raisedForPoRaise, {
      'requisition_id': requisitionId,
      'raise_entire': lineIds == null,
      'line_item_ids': ?lineIds,
      'remarks': remarks,
    }),
  );

  Future<void> updateRemarks(String id, String remarks) =>
      putJson(ApiEndpoints.raisedForPoUpdate(id), {'remarks': remarks});

  Future<void> deleteRaised(String id) =>
      deleteAt(ApiEndpoints.raisedForPoDelete(id));
}
