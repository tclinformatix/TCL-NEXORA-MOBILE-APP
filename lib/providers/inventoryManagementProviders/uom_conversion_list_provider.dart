import '../../models/inventoryManagement/uom_conversion_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/uom_conversion_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import 'uom_conversion_options.dart';

class UomConversionListProvider extends ErpPagedListProvider<UomConversion> {
  UomConversionListProvider(UomConversionRepository super.repository);

  @override
  UomConversionRepository get repository =>
      super.repository as UomConversionRepository;

  static const fromFilter = 'from_uom';
  static const toFilter = 'to_uom';

  @override
  late final UomConversionOptions options = UomConversionOptions(repository);

  @override
  String get utilsEndpoint => ApiEndpoints.uomConversionUtils;

  @override
  String get listFailure => 'Failed to fetch UOM conversions.';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.uomConversion, action),
  ];

  bool _may(String action) => can(PermissionFeature.uomConversion, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);

  UomConversionChoices get conversionChoices =>
      UomConversionChoices.of(choices);

  @override
  Future<void> loadOptions() => options.load();

  @override
  Object idOf(UomConversion row) => row.id;

  @override
  Future<ErpPage<UomConversion>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchConversions(
    companyId: companyId,
    fromId: filters[fromFilter],
    toId: filters[toFilter],
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  /// Makes a rule for the chosen company; the new one, or null when the server
  /// refused (it is said so).
  Future<UomConversion?> create({
    required String fromId,
    required String toId,
    required UomConversionDraft draft,
  }) async {
    UomConversion? created;
    final saved = await save(
      () async => created = await repository.create(
        companyId: companyId!,
        fromId: fromId,
        toId: toId,
        draft: draft,
      ),
      done: 'UOM Conversion created successfully.',
      failed: 'Failed to create UOM conversion.',
    );
    if (saved) await fetch(silent: true);
    return created;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteConversion(id),
      done: 'UOM Conversion deleted successfully.',
      failed: 'Failed to delete UOM conversion.',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }
}
