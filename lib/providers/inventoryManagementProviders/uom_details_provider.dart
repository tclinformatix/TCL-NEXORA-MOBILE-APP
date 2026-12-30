import '../../models/inventoryManagement/uom_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/uom_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class UomDetailsProvider extends ErpFeatureProvider {
  final String id;

  UomDetailsProvider({required UomRepository repository, required this.id})
    : super(repository);

  @override
  UomRepository get repository => super.repository as UomRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.unitOfMeasurement, action),
  ];

  bool _may(String action) => can(PermissionFeature.unitOfMeasurement, action);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  UomRecord? record;

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchRecord(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load the UOM');
    }
    notifyListeners();
  }

  Future<bool> update(UomDraft draft) async {
    final saved = await save(
      () => repository.update(id, draft),
      done: 'UOM updated successfully',
      failed: 'Failed to update UOM',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteUom(id),
    done: 'UOM deleted successfully',
    failed: 'Failed to delete UOM',
  );
}
