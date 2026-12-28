import '../../models/assetManagement/asset_record_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The assets themselves.
class AssetRepository extends ErpApiRepository {
  AssetRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `status` or
  /// `custodian_employee_id`.
  Future<ErpPage<AssetRow>> fetchAssets({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetFetch(companyId), {
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    AssetRow.fromJson,
  );

  Future<AssetRecord> fetchAsset(String id) async =>
      AssetRecord.fromJson(await getJson(ApiEndpoints.assetFetchById(id)));

  /// Returns the new asset's id.
  Future<String> createAsset(Map<String, dynamic> data) async =>
      (await postJson(ApiEndpoints.assetCreate, data))['id']?.toString() ?? '';

  Future<void> updateAsset(String id, Map<String, dynamic> data) =>
      putJson(ApiEndpoints.assetUpdate(id), data);

  Future<void> changeStatus(String id, String status) =>
      patchJson(ApiEndpoints.assetChangeStatus(id), {'status': status});

  Future<void> deleteAsset(String id) => deleteAt(ApiEndpoints.assetDelete(id));
}
