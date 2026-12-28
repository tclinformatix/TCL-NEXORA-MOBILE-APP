import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

class AssetFuelLogRepository extends ErpApiRepository {
  AssetFuelLogRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `asset_id`.
  Future<ErpPage<FuelLogRow>> fetchFuelLogs({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetFuelLogFetch, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    FuelLogRow.fromJson,
  );

  Future<FuelLogRecord> fetchFuelLog(String id) async => FuelLogRecord.fromJson(
    await getJson(ApiEndpoints.assetFuelLogFetchById(id)),
  );

  /// Returns the new fuel log's id.
  Future<String> createFuelLog(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetFuelLogCreate,
        data,
      ))['id']?.toString() ??
      '';

  Future<void> updateFuelLog(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetFuelLogUpdate(id), data);

  Future<void> deleteFuelLog(String id) =>
      deleteAt(ApiEndpoints.assetFuelLogDelete(id));
}
