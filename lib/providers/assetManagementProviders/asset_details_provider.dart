import '../../models/assetManagement/asset_record_models.dart';
import '../../models/assetManagement/asset_setup_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'asset_setup_provider.dart';

/// One asset.
class AssetDetailsProvider extends AssetSetupProvider {
  final String id;

  AssetDetailsProvider({required AssetRepository repository, required this.id})
    : super(repository);

  @override
  AssetRepository get repository => super.repository as AssetRepository;

  static const feature = PermissionFeature.asset;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(feature, action),
  ];

  bool get canView => can(feature, PermissionAction.view);
  bool get canViewHistory => can(feature, PermissionAction.auditView);

  /// The server also says which assets may still be edited or deleted.
  bool get canEdit =>
      can(feature, PermissionAction.update) && (record?.canEdit ?? false);
  bool get canDelete =>
      can(feature, PermissionAction.delete) && (record?.canDelete ?? false);

  /// The statuses the user may move this asset to.
  List<String> get statusMoves => can(feature, PermissionAction.update)
      ? assetStatusMoves[record?.status] ?? const []
      : const [];

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  AssetRecord? record;

  /// The status names, which the record does not carry for other statuses.
  AssetSetupStatic choices = const AssetSetupStatic();

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      final loaded = await repository.fetchAsset(id);
      record = loaded;
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = assetErrorText(e, 'Failed to load the asset');
    }
    notifyListeners();
    if (choices.statuses.isEmpty) await _loadChoices();
  }

  Future<void> _loadChoices() async {
    try {
      choices = await repository.fetchStatic(ApiEndpoints.assetUtils);
      notifyListeners();
    } catch (_) {
      // The keys are then spelled out instead.
    }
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
    () => repository.updateAsset(id, changes),
    done: 'Asset updated',
    failed: 'Failed to update the asset',
  );

  Future<bool> changeStatus(String status) => _change(
    () => repository.changeStatus(id, status),
    done: 'Status changed',
    failed: 'Failed to change the status',
  );

  Future<bool> delete() => save(
    () => repository.deleteAsset(id),
    done: 'Asset deleted',
    failed: 'Failed to delete the asset',
  );
}
