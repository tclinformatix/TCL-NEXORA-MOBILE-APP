import '../../models/assetManagement/asset_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_request_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

/// One asset request, seen as its requester or as whoever hands out assets.
class AssetRequestDetailsProvider extends ErpFeatureProvider {
  final AssetRequestScope scope;
  final String id;

  AssetRequestDetailsProvider({
    required AssetRequestRepository repository,
    required this.scope,
    required this.id,
  }) : super(repository);

  @override
  AssetRequestRepository get repository =>
      super.repository as AssetRequestRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.auditView,
      PermissionAction.delete,
      if (scope.isMine) ...[
        PermissionAction.update,
        PermissionAction.submit,
        PermissionAction.resubmit,
      ] else
        PermissionAction.assign,
    ])
      PermissionCheckRequest(scope.feature, action),
    if (scope.isMine)
      PermissionCheckRequest(
        PermissionFeature.myAssetReturnRequests,
        PermissionAction.create,
      )
    else
      PermissionCheckRequest(PermissionFeature.asset, PermissionAction.view),
  ];

  bool _may(String action) => can(scope.feature, action);

  bool get canView => _may(PermissionAction.view);
  bool get canViewHistory => _may(PermissionAction.auditView);

  // The requester's own actions need the server's go-ahead and the permission.
  bool get canEdit =>
      scope.isMine &&
      _may(PermissionAction.update) &&
      (record?.canEdit ?? false);
  bool get canSubmit =>
      scope.isMine &&
      _may(PermissionAction.submit) &&
      (record?.canSubmit ?? false);
  bool get canResubmit =>
      scope.isMine &&
      _may(PermissionAction.resubmit) &&
      (record?.canResubmit ?? false);
  bool get canDelete =>
      scope.isMine &&
      _may(PermissionAction.delete) &&
      (record?.isDraft ?? false);

  /// An approved request waits for stock until an asset is given to it.
  bool get canAssign =>
      !scope.isMine &&
      _may(PermissionAction.assign) &&
      (record?.isApproved ?? false) &&
      (record?.assignment.isWaiting ?? false);

  bool get canRemoveAssignment =>
      !scope.isMine &&
      _may(PermissionAction.delete) &&
      (record?.canRemoveAssignment ?? false) &&
      record?.assignment.assignmentId != null;

  /// The requester can ask to give back the asset they were handed.
  bool get canReturnAsset =>
      scope.isMine &&
      can(PermissionFeature.myAssetReturnRequests, PermissionAction.create) &&
      (record?.assignment.isAssigned ?? false) &&
      record?.assignment.assignmentId != null;

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  AssetRequestRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRequest(scope, id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the asset request');
    }
    notifyListeners();
  }

  Future<bool> _change(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await load();
    return saved;
  }

  Future<bool> update(Map<String, dynamic> changes) => _change(
    () => repository.updateRequest(id, changes),
    done: 'Asset request updated',
    failed: 'Failed to update the asset request',
  );

  Future<bool> submit() => _change(
    () => repository.submitRequest(id),
    done: 'Asset request submitted',
    failed: 'Failed to submit the asset request',
  );

  Future<bool> resubmit() => _change(
    () => repository.resubmitRequest(id),
    done: 'Asset request resubmitted',
    failed: 'Failed to resubmit the asset request',
  );

  Future<bool> delete() => save(
    () => repository.deleteRequest(id),
    done: 'Asset request deleted',
    failed: 'Failed to delete the asset request',
  );

  Future<bool> assign(Map<String, dynamic> data) => _change(
    () => repository.assignAsset(id, data),
    done: 'Asset assigned',
    failed: 'Failed to assign the asset',
  );

  Future<bool> removeAssignment() => _change(
    () => repository.removeAssignment(record!.assignment.assignmentId!),
    done: 'Assignment removed',
    failed: 'Failed to remove the assignment',
  );
}
