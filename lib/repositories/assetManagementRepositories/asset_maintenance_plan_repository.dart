import '../../models/assetManagement/asset_maintenance_plan_models.dart';
import '../../utils/api_endpoints.dart';
import 'asset_api_repository.dart';

export 'asset_api_repository.dart';

class AssetMaintenancePlanRepository extends AssetApiRepository {
  AssetMaintenancePlanRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `asset_id`.
  Future<AssetPage<MaintenancePlanRow>> fetchMaintenancePlans({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => AssetPage.fromJson(
    await getJson(ApiEndpoints.assetMaintenancePlanFetch, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    MaintenancePlanRow.fromJson,
  );

  Future<MaintenancePlanRecord> fetchMaintenancePlan(String id) async =>
      MaintenancePlanRecord.fromJson(
        await getJson(ApiEndpoints.assetMaintenancePlanFetchById(id)),
      );

  /// Returns the new maintenance plan's id.
  Future<String> createMaintenancePlan(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetMaintenancePlanCreate,
        data,
      ))['id']?.toString() ??
      '';

  Future<void> updateMaintenancePlan(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetMaintenancePlanUpdate(id), data);

  Future<void> deleteMaintenancePlan(String id) =>
      deleteAt(ApiEndpoints.assetMaintenancePlanDelete(id));
}
