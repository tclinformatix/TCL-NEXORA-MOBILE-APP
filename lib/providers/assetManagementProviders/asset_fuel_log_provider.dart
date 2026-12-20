import '../../models/assetManagement/asset_fuel_log_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'asset_log_providers.dart';

/// What the fuel log's filters and form choose from.
class AssetFuelLogOptions extends AssetLogOptions {
  AssetFuelLogOptions(super.repository, super.endpoint, {super.companyId});

  late final suppliers = picker<AssetOption>(
    'suppliers',
    (json) =>
        AssetOption(id: '${json['id']}', label: '${json['supplier_name']}'),
  );
}

/// The fuel logs of a company.
class AssetFuelLogListProvider extends AssetLogListProvider<FuelLogRow> {
  AssetFuelLogListProvider(AssetFuelLogRepository super.repository)
    : super(feature: PermissionFeature.assetFuelLog, noun: 'fuel log');

  @override
  AssetFuelLogRepository get repository =>
      super.repository as AssetFuelLogRepository;

  @override
  late final AssetFuelLogOptions options = AssetFuelLogOptions(
    repository,
    utilsEndpoint,
  );

  static const fuelTypeFilter = 'fuel_type';

  /// What the company has spent on fuel, and what the filters keep of it.
  FuelTotals totals = const FuelTotals();

  @override
  String get utilsEndpoint => ApiEndpoints.assetFuelLogUtils;

  @override
  Future<void> loadOptions() => options.assets.load();

  @override
  void onPageLoaded(AssetPage<FuelLogRow> page) =>
      totals = FuelTotals.fromJson(page.raw);

  @override
  Object idOf(FuelLogRow row) => row.id;

  @override
  Future<AssetPage<FuelLogRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchFuelLogs(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  @override
  Future<void> removeRecord(String id) => repository.deleteFuelLog(id);
}

/// One fuel log.
class AssetFuelLogDetailsProvider
    extends AssetLogDetailsProvider<FuelLogRecord> {
  AssetFuelLogDetailsProvider({
    required AssetFuelLogRepository repository,
    required super.id,
  }) : super(
         repository,
         feature: PermissionFeature.assetFuelLog,
         noun: 'fuel log',
       );

  @override
  AssetFuelLogRepository get repository =>
      super.repository as AssetFuelLogRepository;

  /// A work log that uses it keeps it.
  @override
  bool allowsDelete(FuelLogRecord record) => record.canDelete;

  @override
  Future<FuelLogRecord> loadRecord() => repository.fetchFuelLog(id);

  @override
  Future<void> saveChanges(Map<String, dynamic> changes) =>
      repository.updateFuelLog(id, changes);

  @override
  Future<void> removeRecord() => repository.deleteFuelLog(id);
}
