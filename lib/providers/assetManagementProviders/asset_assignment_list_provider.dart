import '../../models/assetManagement/asset_assignment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_pickers.dart';
import '../../models/common/erp_utils_models.dart';
import 'asset_options.dart';

/// What an assignment's filters and forms choose from.
class AssetAssignmentOptions extends ErpOptionSource {
  AssetAssignmentOptions(
    AssetAssignmentRepository repository, {
    super.companyId,
  }) : super(repository, ApiEndpoints.assetAssignmentUtils);

  /// Only the assets free to hand out.
  late final assets = picker<ErpOption>('assets', assetFreeOption);

  late final employees = picker<ErpOption>('employees', erpEmployeeOption);

  late final locations = picker<ErpOption>('locations', erpLocationOption);

  late final projects = picker<ErpOption>('projects', assetProjectOption);
}

class AssetAssignmentListProvider
    extends ErpPagedListProvider<AssetAssignmentRow> {
  AssetAssignmentListProvider(AssetAssignmentRepository super.repository);

  @override
  AssetAssignmentRepository get repository =>
      super.repository as AssetAssignmentRepository;

  @override
  late final AssetAssignmentOptions options = AssetAssignmentOptions(
    repository,
  );

  static const statusFilter = 'status';
  static const operatorFilter = 'operator_employee_id';
  static const locationFilter = 'location_id';
  static const projectFilter = 'project_code';
  static const fromFilter = 'assigned_from';
  static const toFilter = 'assigned_to';

  @override
  String get utilsEndpoint => ApiEndpoints.assetAssignmentUtils;

  @override
  String get listFailure => 'Failed to load asset assignments';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.assetAssignment, action),
  ];

  bool _may(String action) => can(PermissionFeature.assetAssignment, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canRemove => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  @override
  Future<void> loadOptions() => Future.wait([
    options.employees.load(),
    options.locations.load(),
    options.projects.load(),
  ]);

  @override
  Object idOf(AssetAssignmentRow row) => row.id;

  @override
  Future<ErpPage<AssetAssignmentRow>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchAssignments(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  Future<bool> remove(String id) async {
    final removed = await save(
      () => repository.removeAssignment(id),
      done: 'Assignment removed',
      failed: 'Failed to remove the assignment',
    );
    if (removed) await fetch(silent: true);
    return removed;
  }
}
