import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

class AssetMeterReadingRepository extends ErpApiRepository {
  AssetMeterReadingRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `asset_id`.
  Future<ErpPage<MeterReadingRow>> fetchMeterReadings({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
    await getJson(ApiEndpoints.assetMeterReadingFetch, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    MeterReadingRow.fromJson,
  );

  Future<MeterReadingRecord> fetchMeterReading(String id) async =>
      MeterReadingRecord.fromJson(
        await getJson(ApiEndpoints.assetMeterReadingFetchById(id)),
      );

  /// Returns the new meter reading's id.
  Future<String> createMeterReading(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetMeterReadingCreate,
        data,
      ))['id']?.toString() ??
      '';

  Future<void> updateMeterReading(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetMeterReadingUpdate(id), data);

  Future<void> deleteMeterReading(String id) =>
      deleteAt(ApiEndpoints.assetMeterReadingDelete(id));
}
