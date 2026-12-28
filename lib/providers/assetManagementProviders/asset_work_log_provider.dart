import '../../models/assetManagement/asset_work_log_models.dart';
import '../../repositories/assetManagementRepositories/asset_work_log_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import 'asset_log_providers.dart';
import '../common/erp_pickers.dart';
import '../../models/common/erp_utils_models.dart';
import 'asset_options.dart';

/// What the work log's filters and form choose from.
class AssetWorkLogOptions extends AssetLogOptions {
  AssetWorkLogOptions(super.repository, super.endpoint, {super.companyId});

  late final projects = picker<ErpOption>('projects', assetProjectOption);

  late final costCenters = picker<ErpOption>(
    'cost_centers',
    (json) =>
        ErpOption(id: '${json['id']}', label: '${json['cost_center_name']}'),
  );

  late final operators = picker<ErpOption>('operators', erpEmployeeOption);

  /// The first page of every list.
  Future<void> load() => Future.wait([
    assets.load(),
    projects.load(),
    costCenters.load(),
    operators.load(),
  ]);
}

/// The work logs of a company.
class AssetWorkLogListProvider extends AssetLogListProvider<WorkLogRow> {
  AssetWorkLogListProvider(AssetWorkLogRepository super.repository)
    : super(feature: PermissionFeature.assetWorkLog, noun: 'work log');

  @override
  AssetWorkLogRepository get repository =>
      super.repository as AssetWorkLogRepository;

  @override
  late final AssetWorkLogOptions options = AssetWorkLogOptions(
    repository,
    utilsEndpoint,
  );

  static const projectFilter = 'project_id';
  static const operatorFilter = 'operator_id';

  /// The run hours of the company's work logs, and of those the filters keep.
  WorkTotals totals = const WorkTotals();

  @override
  String get utilsEndpoint => ApiEndpoints.assetWorkLogUtils;

  @override
  Future<void> loadOptions() => options.load();

  @override
  void onPageLoaded(ErpPage<WorkLogRow> page) =>
      totals = WorkTotals.fromJson(page.raw);

  @override
  Object idOf(WorkLogRow row) => row.id;

  @override
  Future<ErpPage<WorkLogRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchWorkLogs(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  @override
  Future<void> removeRecord(String id) => repository.deleteWorkLog(id);
}

/// One work log.
class AssetWorkLogDetailsProvider
    extends AssetLogDetailsProvider<WorkLogRecord> {
  AssetWorkLogDetailsProvider({
    required AssetWorkLogRepository repository,
    required super.id,
  }) : super(
         repository,
         feature: PermissionFeature.assetWorkLog,
         noun: 'work log',
       );

  @override
  AssetWorkLogRepository get repository =>
      super.repository as AssetWorkLogRepository;

  @override
  Future<WorkLogRecord> loadRecord() => repository.fetchWorkLog(id);

  @override
  Future<void> saveChanges(Map<String, dynamic> changes) =>
      repository.updateWorkLog(id, changes);

  @override
  Future<void> removeRecord() => repository.deleteWorkLog(id);
}
