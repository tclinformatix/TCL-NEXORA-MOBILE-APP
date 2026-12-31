import '../../models/common/bulk_upload_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/common/report_file_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_paged_list_provider.dart';
import '../common/erp_report_export.dart';
import 'item_sub_category_options.dart';

class ItemSubCategoryListProvider extends ErpPagedListProvider<ItemSubCategory>
    with ErpReportExport {
  @override
  final ReportFileRepository reports;

  ItemSubCategoryListProvider(
    ItemSubCategoryRepository super.repository, {
    required this.reports,
  });

  @override
  ItemSubCategoryRepository get repository =>
      super.repository as ItemSubCategoryRepository;

  static const categoryFilter = 'category_id';

  @override
  late final ItemSubCategoryOptions options = ItemSubCategoryOptions(
    repository,
  );

  @override
  String get utilsEndpoint => ApiEndpoints.itemSubCategoryUtils;

  @override
  String get listFailure => 'Failed to fetch item subcategories.';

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
      PermissionCheckRequest(PermissionFeature.itemSubCategory, action),
    PermissionCheckRequest(
      PermissionFeature.inventoryReports,
      PermissionAction.export,
    ),
  ];

  bool _may(String action) => can(PermissionFeature.itemSubCategory, action);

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

  @override
  Future<void> loadOptions() => options.categories.load();

  @override
  Object idOf(ItemSubCategory row) => row.id;

  @override
  Future<ErpPage<ItemSubCategory>> fetchPage({
    required String companyId,
    required Map<String, String> filters,
    String? search,
    required int page,
    required int pageSize,
    required CancelToken cancel,
  }) => repository.fetchSubCategories(
    companyId: companyId,
    categoryId: filters[categoryFilter],
    search: search,
    page: page,
    pageSize: pageSize,
    cancelToken: cancel,
  );

  /// Makes a sub-category; the new one, or null when the server refused (it is
  /// said so).
  Future<ItemSubCategory?> create({
    required String categoryId,
    required String name,
  }) async {
    ItemSubCategory? created;
    final saved = await save(
      () async =>
          created = await repository.create(categoryId: categoryId, name: name),
      done: 'Item Subcategory created successfully.',
      failed: 'Failed to create item subcategory.',
    );
    if (saved) await fetch(silent: true);
    return created;
  }

  Future<bool> delete(String id) async {
    final deleted = await save(
      () => repository.deleteSubCategory(id),
      done: 'Item Sub-Category deleted successfully.',
      failed: 'Failed to delete item subcategory.',
    );
    if (deleted) await fetch(silent: true);
    return deleted;
  }

  /// The company's sub-categories report, of the category filtered to if one is,
  /// as a PDF or an Excel workbook.
  Future<void> export(ReportFileFormat format) async {
    final company = companyId;
    if (company == null) return;
    await saveReport(
      reportsUrl: ApiEndpoints.inventoryReportsBaseUrl,
      slug: 'item-subcategory',
      format: format,
      companyId: company,
      fileName: 'ItemSubCategories_${DateTime.now().millisecondsSinceEpoch}',
      params: {categoryFilter: ?filter(categoryFilter)},
    );
  }
}
