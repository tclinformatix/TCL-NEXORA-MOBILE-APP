import '../../models/assetManagement/asset_assignment_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_assignment_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../common/erp_feature_provider.dart';

class AssetAssignmentDetailsProvider extends ErpFeatureProvider {
  final String id;

  AssetAssignmentDetailsProvider({
    required AssetAssignmentRepository repository,
    required this.id,
  }) : super(repository);

  @override
  AssetAssignmentRepository get repository =>
      super.repository as AssetAssignmentRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.assetAssignment, action),
    PermissionCheckRequest(PermissionFeature.asset, PermissionAction.view),
  ];

  bool _may(String action) => can(PermissionFeature.assetAssignment, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAsset =>
      can(PermissionFeature.asset, PermissionAction.view) &&
      (record?.assetId.isNotEmpty ?? false);

  // Both need the server's go-ahead as well as the permission.
  bool get canEdit =>
      _may(PermissionAction.update) && (record?.canEdit ?? false);
  bool get canRemove =>
      _may(PermissionAction.delete) && (record?.canRemove ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  AssetAssignmentRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchAssignment(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the assignment');
    }
    notifyListeners();
  }

  /// The company whose locations and projects the edit form offers. An
  /// assignment does not name it, so it is its asset's, else the user's own.
  /// Null, having said why, when neither can be found.
  Future<String?> findCompany() async {
    try {
      final company = await repository.fetchAssetCompany(record!.assetId);
      if (company != null) return company;
    } catch (_) {
      // Seeing assignments does not mean being allowed to see assets.
    }
    try {
      final companies = (await repository.fetchStatic(
        ApiEndpoints.assetAssignmentUtils,
      )).companies;
      final own =
          companies
              .where((c) => c.referenceId == ownCompanyReference)
              .firstOrNull ??
          companies.firstOrNull;
      if (own != null) return own.id;
      CustomToast.showToast(
        'No company is available to you.',
        type: ToastType.error,
      );
    } catch (e) {
      CustomToast.showToast(
        erpErrorText(e, 'Failed to open the form'),
        type: ToastType.error,
      );
    }
    return null;
  }

  Future<bool> update(Map<String, dynamic> changes) async {
    final saved = await save(
      () => repository.updateAssignment(id, changes),
      done: 'Assignment updated',
      failed: 'Failed to update the assignment',
    );
    if (saved) await load();
    return saved;
  }

  Future<bool> remove() async {
    final removed = await save(
      () => repository.removeAssignment(id),
      done: 'Assignment removed',
      failed: 'Failed to remove the assignment',
    );
    if (removed) await load();
    return removed;
  }
}
