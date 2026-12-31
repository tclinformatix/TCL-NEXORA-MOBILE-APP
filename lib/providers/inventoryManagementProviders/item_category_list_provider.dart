import '../../models/common/bulk_upload_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_report_export.dart';
import 'item_category_options.dart';

class ItemCategoryListProvider extends ErpPagedListProvider<ItemCategory>
    with ErpReportExport {
  @override
  final ReportFileRepository reports;

  ItemCategoryListProvider(
    ItemCategoryRepository super.repository, {
    required this.reports,
  });

  @override
  ItemCategoryRepository get repository =>
      super.repository as ItemCategoryRepository;

  static const parentFilter = 'parent_id';
  static const valuationFilter = 'valuation_method';
  static const statusFilter = 'is_active';

  @override
  late final ItemCategoryOptions options = ItemCategoryOptions(repository);

  @override
  String get utilsEndpoint => ApiEndpoints.itemCategoryUtils;

  @override
  String get listFailure => 'Failed to fetch item categories.';

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.delete,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
      for (final format in BulkUploadFormat.values) format.permissionAction,
    ])
      PermissionCheckRequest(PermissionFeature.itemCategory, action),
    PermissionCheckRequest(
      PermissionFeature.inventoryReports,
      PermissionAction.export,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.itemCategory, action);

  bool get canView => _may(PermissionAction.view);
  bool get canCreate => _may(PermissionAction.create);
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

  /// The server's names for the methods, over the two it has always had.
  Map<String, String> get valuationMethods => {
    ...ValuationMethod.defaults,
    ...choices.choice('valuation_method'),
  };

  @override
  Future<void> loadOptions() => options.parents.load();

  @override
  Object idOf(ItemCategory row) => row.id;

  @override
  Future<ErpPage<ItemCategory>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchCategories(
    companyId: companyId,
    parentId: filters[parentFilter],
    valuationMethod: filters[valuationFilter],
    isActive: filters[statusFilter],
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  /// Reads the list and the parent filter again: a category that was added,
  /// changed or removed is a parent the filter may offer.
  Future<void> reload() async {
    await Future.wait([fetch(silent: true), loadOptions()]);
  }

  /// Makes a category for the chosen company; the new one, or null when the
  /// server refused (it is said so).
  Future<ItemCategory?> create(ItemCategoryDraft draft) async {
    ItemCategory? created;
    final saved = await save(
      () async => created = await repository.create(
        companyId: companyId!,
        draft: draft,
      ),
      done: 'Item Category created successfully.',
      failed: 'Failed to create item category.',
    );
    if (saved) await reload();
    return created;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteCategory(id),
      done: 'Item Category deleted successfully.',
      failed: 'Failed to delete item category.',
    );
    if (deleted) await reload();
    return deleted;
  }

  /// The company's categories report, as a PDF or an Excel workbook.
  Future<void> export(ReportFileFormat format) async {
    final company = companyId;
    if (company == null) return;
    await saveReport(
      reportsUrl: ApiEndpoints.inventoryReportsBaseUrl,
      slug: 'item-category',
      format: format,
      companyId: company,
      fileName: 'ItemCategories_${DateTime.now().millisecondsSinceEpoch}',
    );
  }
}
