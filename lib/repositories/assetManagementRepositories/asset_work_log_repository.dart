import '../../models/assetManagement/asset_work_log_models.dart';
import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../models/assetManagement/asset_json.dart';
import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../utils/api_endpoints.dart';
import 'asset_api_repository.dart';

export 'asset_api_repository.dart';

/// The day of an ISO date or date time.
String _day(dynamic value) => assetText(value).split('T').first;

class AssetWorkLogRepository extends AssetApiRepository {
  AssetWorkLogRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `asset_id`.
  Future<AssetPage<WorkLogRow>> fetchWorkLogs({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => AssetPage.fromJson(
    await getJson(ApiEndpoints.assetWorkLogFetch, {
      'company_id': companyId,
      ...filters,
      'search': ?search,
      'page': ?page,
      'page_size': ?pageSize,
    }, cancelToken),
    WorkLogRow.fromJson,
  );

  Future<WorkLogRecord> fetchWorkLog(String id) async => WorkLogRecord.fromJson(
    await getJson(ApiEndpoints.assetWorkLogFetchById(id)),
  );

  /// Returns the new work log's id.
  Future<String> createWorkLog(Map<String, dynamic> data) async =>
      (await postJson(
        ApiEndpoints.assetWorkLogCreate,
        data,
      ))['id']?.toString() ??
      '';

  Future<void> updateWorkLog(String id, Map<String, dynamic> data) =>
      patchJson(ApiEndpoints.assetWorkLogUpdate(id), data);

  Future<void> deleteWorkLog(String id) =>
      deleteAt(ApiEndpoints.assetWorkLogDelete(id));

  /// The meter readings and fuel logs [assetId] already has, which a work log
  /// is booked against. The server sends them whole, not in pages.
  Future<({List<WorkLogReading> meters, List<WorkLogReading> fuels})>
  fetchReadings({required String companyId, required String assetId}) async {
    final json = await getJson(ApiEndpoints.assetWorkLogUtils, {
      'company_id': companyId,
      'asset_id': assetId,
      'asset_meter_reading': 'true',
      'asset_fuel_log': 'true',
    });
    return (
      meters: [
        for (final row in assetRowsOf(json['asset_meter_reading']))
          WorkLogReading(
            id: assetText(row['id']),
            label:
                '${assetMeterTypeNames[assetText(row['meter_type'])] ?? assetText(row['meter_type'])} · ${assetText(row['reading_value'])}'
                ' · ${_day(row['reading_at'])}',
          ),
      ],
      fuels: [
        for (final row in assetRowsOf(json['asset_fuel_log']))
          WorkLogReading(
            id: assetText(row['id']),
            label:
                '${assetFuelTypeNames[assetText(row['fuel_type'])] ?? assetText(row['fuel_type'])} · ${assetText(row['quantity'])} '
                '${assetFuelUnitNames[assetText(row['unit'])] ?? assetText(row['unit'])} · ${_day(row['fuel_date'])}',
          ),
      ],
    );
  }
}
