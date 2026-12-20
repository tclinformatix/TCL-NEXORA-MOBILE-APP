import '../../models/assetManagement/asset_meter_reading_models.dart';
import '../../repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'asset_log_providers.dart';

/// The meter readings of a company.
class AssetMeterReadingListProvider
    extends AssetLogListProvider<MeterReadingRow> {
  AssetMeterReadingListProvider(AssetMeterReadingRepository super.repository)
    : super(
        feature: PermissionFeature.assetMeterReading,
        noun: 'meter reading',
      );

  @override
  AssetMeterReadingRepository get repository =>
      super.repository as AssetMeterReadingRepository;

  @override
  late final AssetLogOptions options = AssetLogOptions(
    repository,
    utilsEndpoint,
  );

  static const meterTypeFilter = 'meter_type';

  @override
  String get utilsEndpoint => ApiEndpoints.assetMeterReadingUtils;

  @override
  Future<void> loadOptions() => options.assets.load();

  @override
  Object idOf(MeterReadingRow row) => row.id;

  @override
  Future<AssetPage<MeterReadingRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchMeterReadings(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  @override
  Future<void> removeRecord(String id) => repository.deleteMeterReading(id);
}

/// One meter reading.
class AssetMeterReadingDetailsProvider
    extends AssetLogDetailsProvider<MeterReadingRecord> {
  AssetMeterReadingDetailsProvider({
    required AssetMeterReadingRepository repository,
    required super.id,
  }) : super(
         repository,
         feature: PermissionFeature.assetMeterReading,
         noun: 'meter reading',
       );

  @override
  AssetMeterReadingRepository get repository =>
      super.repository as AssetMeterReadingRepository;

  /// A work log that uses it keeps it.
  @override
  bool allowsDelete(MeterReadingRecord record) => record.canDelete;

  @override
  Future<MeterReadingRecord> loadRecord() => repository.fetchMeterReading(id);

  @override
  Future<void> saveChanges(Map<String, dynamic> changes) =>
      repository.updateMeterReading(id, changes);

  @override
  Future<void> removeRecord() => repository.deleteMeterReading(id);
}
