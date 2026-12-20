import '../../models/assetManagement/asset_maintenance_plan_models.dart';
import '../../repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'asset_log_providers.dart';

/// The maintenance plans of a company.
class AssetMaintenancePlanListProvider
    extends AssetLogListProvider<MaintenancePlanRow> {
  AssetMaintenancePlanListProvider(
    AssetMaintenancePlanRepository super.repository,
  ) : super(
        feature: PermissionFeature.assetMaintenancePlan,
        noun: 'maintenance plan',
      );

  @override
  AssetMaintenancePlanRepository get repository =>
      super.repository as AssetMaintenancePlanRepository;

  @override
  late final AssetLogOptions options = AssetLogOptions(
    repository,
    utilsEndpoint,
  );

  static const statusFilter = 'status';
  static const activeFilter = 'active';

  @override
  String get utilsEndpoint => ApiEndpoints.assetMaintenancePlanUtils;

  @override
  Future<void> loadOptions() => options.assets.load();

  @override
  Object idOf(MaintenancePlanRow row) => row.id;

  @override
  Future<AssetPage<MaintenancePlanRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchMaintenancePlans(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  @override
  Future<void> removeRecord(String id) => repository.deleteMaintenancePlan(id);
}

/// One maintenance plan.
class AssetMaintenancePlanDetailsProvider
    extends AssetLogDetailsProvider<MaintenancePlanRecord> {
  AssetMaintenancePlanDetailsProvider({
    required AssetMaintenancePlanRepository repository,
    required super.id,
  }) : super(
         repository,
         feature: PermissionFeature.assetMaintenancePlan,
         noun: 'maintenance plan',
       );

  @override
  AssetMaintenancePlanRepository get repository =>
      super.repository as AssetMaintenancePlanRepository;

  @override
  Future<MaintenancePlanRecord> loadRecord() =>
      repository.fetchMaintenancePlan(id);

  @override
  Future<void> saveChanges(Map<String, dynamic> changes) =>
      repository.updateMaintenancePlan(id, changes);

  @override
  Future<void> removeRecord() => repository.deleteMaintenancePlan(id);
}
