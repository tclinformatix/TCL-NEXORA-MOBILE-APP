import '../../models/assetManagement/asset_work_log_models.dart';
import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../models/common/erp_json.dart';
import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../utils/api_endpoints.dart';
import '../common/erp_api_repository.dart';

export '../common/erp_api_repository.dart';

/// The day of an ISO date or date time.
String _day(dynamic value) => erpText(value).split('T').first;

class AssetWorkLogRepository extends ErpApiRepository {
  AssetWorkLogRepository({required super.apiService, super.backend});

  /// [filters] are the API's own query parameters, such as `asset_id`.
  Future<ErpPage<WorkLogRow>> fetchWorkLogs({
    required String companyId,
    Map<String, String> filters = const {},
    String? search,
    int? page,
    int? pageSize,
    CancelToken? cancelToken,
  }) async => ErpPage.fromJson(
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
        for (final row in erpRowsOf(json['asset_meter_reading']))
          WorkLogReading(
            id: erpText(row['id']),
            label:
                '${assetMeterTypeNames[erpText(row['meter_type'])] ?? erpText(row['meter_type'])} · ${erpText(row['reading_value'])}'
                ' · ${_day(row['reading_at'])}',
          ),
      ],
      fuels: [
        for (final row in erpRowsOf(json['asset_fuel_log']))
          WorkLogReading(
            id: erpText(row['id']),
            label:
                '${assetFuelTypeNames[erpText(row['fuel_type'])] ?? erpText(row['fuel_type'])} · ${erpText(row['quantity'])} '
                '${assetFuelUnitNames[erpText(row['unit'])] ?? erpText(row['unit'])} · ${_day(row['fuel_date'])}',
          ),
      ],
    );
  }
}
