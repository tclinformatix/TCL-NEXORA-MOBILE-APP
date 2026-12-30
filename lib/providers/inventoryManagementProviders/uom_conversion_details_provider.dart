import '../../models/common/erp_utils_models.dart';
import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';

class UomConversionDetailsProvider extends ErpFeatureProvider {
  final String id;

  UomConversionDetailsProvider({
    required UomConversionRepository repository,
    required this.id,
  }) : super(repository);

  @override
  UomConversionRepository get repository =>
      super.repository as UomConversionRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.uomConversion, action),
  ];

  bool _may(String action) => can(PermissionFeature.uomConversion, action);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  UomConversion? record;

  /// The form's lists. The server's own until the utils answer.
  UomConversionChoices choices = const UomConversionChoices();

  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchConversion(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load UOM conversion details.');
      notifyListeners();
      return;
    }
    notifyListeners();
    await _loadChoices();
  }

  /// Only the edit form needs them, and it can do with the built-in lists.
  Future<void> _loadChoices() async {
    try {
      final ErpStatic sent = await repository.fetchStatic(
        ApiEndpoints.uomConversionUtils,
      );
      choices = UomConversionChoices.of(sent);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> update(UomConversionDraft draft) async {
    final saved = await save(
      () => repository.update(id, draft),
      done: 'UOM Conversion updated successfully.',
      failed: 'Failed to update UOM conversion.',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteConversion(id),
    done: 'UOM Conversion deleted successfully.',
    failed: 'Failed to delete UOM conversion.',
  );
}
