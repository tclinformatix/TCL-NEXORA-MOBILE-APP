import '../../models/assetManagement/asset_return_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_return_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

/// One return request, seen as its requester or as everyone's.
class AssetReturnDetailsProvider extends ErpFeatureProvider {
  final AssetReturnScope scope;
  final String id;

  AssetReturnDetailsProvider({
    required AssetReturnRepository repository,
    required this.scope,
    required this.id,
  }) : super(repository);

  @override
  AssetReturnRepository get repository =>
      super.repository as AssetReturnRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.auditView,
      if (scope.isMine) ...[PermissionAction.update, PermissionAction.delete],
    ])
      PermissionCheckRequest(scope.feature, action),
  ];

  bool get canView => can(scope.feature, PermissionAction.view);
  bool get canViewHistory => can(scope.feature, PermissionAction.auditView);

  /// The server still refuses once a signatory has acted.
  bool get canEdit =>
      scope.isMine &&
      can(scope.feature, PermissionAction.update) &&
      (record?.canEdit ?? false);
  bool get canDelete =>
      scope.isMine &&
      can(scope.feature, PermissionAction.delete) &&
      (record?.isPending ?? false);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  AssetReturnRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchReturn(scope, id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the return request');
    }
    notifyListeners();
  }

  Future<bool> update(Map<String, dynamic> changes) async {
    final saved = await save(
      () => repository.updateReturn(id, changes),
      done: 'Return request updated',
      failed: 'Failed to update the return request',
    );
    if (saved) await load();
    return saved;
  }

  Future<bool> delete() => save(
    () => repository.deleteReturn(id),
    done: 'Return request deleted',
    failed: 'Failed to delete the return request',
  );
}
