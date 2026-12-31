import '../../models/common/bulk_upload_models.dart';
import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_report_export.dart';
import '../selection_mode_mixin.dart';
import 'item_options.dart';

class ItemListProvider extends ErpPagedListProvider<InventoryItem>
    with ErpReportExport, SelectionModeMixin<String> {
  @override
  final ReportFileRepository reports;

  ItemListProvider(ItemRepository super.repository, {required this.reports});

  @override
  ItemRepository get repository => super.repository as ItemRepository;

  static const categoryFilter = 'category_id';
  static const subCategoryFilter = 'sub_category_id';
  static const activeFilter = 'is_active';
  static const stockFilter = 'is_stock_item';
  static const serviceFilter = 'is_service';
  static const producibleFilter = 'is_producible';
  static const toolFilter = 'is_tool';

  @override
  late final ItemOptions options = ItemOptions(repository);

  @override
  String get utilsEndpoint => ApiEndpoints.itemUtils;

  @override
  String get listFailure => 'Failed to fetch items.';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      for (final format in BulkUploadFormat.values) format.permissionAction,
    ])
      PermissionCheckRequest(PermissionFeature.item, action),
    PermissionCheckRequest(
      PermissionFeature.inventoryReports,
      PermissionAction.export,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.item, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);

  /// Cloning and changing many at once are updates to the server.
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewAllHistory => _may(PermissionAction.auditViewModel);
  bool get canExport =>
      can(PermissionFeature.inventoryReports, PermissionAction.export);

  /// The formats the user may upload in; each has its own action.
  List<BulkUploadFormat> get bulkFormats => [
    for (final format in BulkUploadFormat.values)
      if (_may(format.permissionAction)) format,
  ];

  @override
  Future<void> loadOptions() async {
    options.categoryId = filter(categoryFilter);
    await Future.wait([
      options.categories.load(),
      options.subCategories.load(),
    ]);
  }

  @override
  void onFilterChanged(String key, String? value, Map<String, String> filters) {
    if (key != categoryFilter) return;
    filters.remove(subCategoryFilter);
    options.categoryId = value;
    options.subCategories.load();
  }

  /// Another company's items cannot stay ticked.
  @override
  Future<void> selectCompany(String? id) {
    if (id != null && id != companyId) resetSelectionMode();
    return super.selectCompany(id);
  }

  @override
  Object idOf(InventoryItem row) => row.id;

  @override
  Future<ErpPage<InventoryItem>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchItems(
    companyId: companyId,
    filters: filters,
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deactivate(id),
      done: 'Item deleted successfully.',
      failed: 'Failed to delete item.',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }

  Future<bool> clone(String id, String name) async {
    final cloned = await save(
      () => repository.clone(id, name),
      done: 'Item cloned successfully.',
      failed: 'Failed to clone item.',
    );
    if (cloned) await fetch(silent: true);
    return cloned;
  }

  /// Turns every ticked item on or off.
  Future<bool> setSelectedActive(bool active) async {
    final ids = selectedIds.toList(growable: false);
    if (ids.isEmpty) return false;
    final done = await save(
      () => active
          ? repository.bulkActivate(ids)
          : repository.bulkDeactivate(ids),
      done:
          '${ids.length} items '
          '${active ? 'activated' : 'deactivated'} successfully.',
      failed: 'Failed to ${active ? 'activate' : 'deactivate'} items.',
    );
    if (done) {
      exitSelectionMode();
      await fetch(silent: true);
    }
    return done;
  }

  Future<ItemSummary> fetchSummary() => repository.fetchSummary(companyId!);

  /// The company's item master report, of the category filtered to if one is,
  /// as a PDF or an Excel workbook.
  Future<void> export(ReportFileFormat format) async {
    final company = companyId;
    if (company == null) return;
    await saveReport(
      reportsUrl: ApiEndpoints.inventoryReportsBaseUrl,
      slug: 'item-master',
      format: format,
      companyId: company,
      fileName: 'Items_${DateTime.now().millisecondsSinceEpoch}',
      params: {categoryFilter: ?filter(categoryFilter)},
    );
  }
}
