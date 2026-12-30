import '../../models/inventoryManagement/uom_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The units of measurement items are counted, bought and sold in.
class UomRepository extends ErpApiRepository {
  UomRepository({required super.apiService, super.backend});

  /// [search] matches the name or the symbol.
  Future<ErpPage<UomRow>> fetchUoms({
    required String companyId,
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.uomList, {
      'company_id': companyId,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    UomRow.fromJson,
  );

  Future<UomRecord> fetchRecord(String id) async =>
      UomRecord.fromJson(await getJson(ApiEndpoints.uomDetails(id)));

  /// The new unit, as the server saved it.
  Future<UomRow> create({
    required String companyId,
    required UomDraft draft,
  }) async => UomRow.fromJson(
    await postJson(ApiEndpoints.uomCreate, draft.toCreateBody(companyId)),
  );

  Future<void> update(String id, UomDraft draft) =>
      patchJson(ApiEndpoints.uomUpdate(id), draft.toBody());

  /// A unit an item is counted, bought or sold in cannot be deleted: the server
  /// refuses, and says so.
  Future<void> deleteUom(String id) => deleteAt(ApiEndpoints.uomDelete(id));
}
