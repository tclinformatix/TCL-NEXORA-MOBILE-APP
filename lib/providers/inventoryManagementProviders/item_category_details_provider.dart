import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_category_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/item_category_repository.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import '../common/paged_list.dart';

/// One category, with its sub-categories and items as they are scrolled to.
class ItemCategoryDetailsProvider extends ErpFeatureProvider {
  final String id;

  /// Where the category's new sub-categories are made.
  final ItemSubCategoryRepository subCategoryRepository;

  ItemCategoryDetailsProvider({
    required ItemCategoryRepository repository,
    required this.subCategoryRepository,
    required this.id,
  }) : super(repository);

  @override
  ItemCategoryRepository get repository =>
      super.repository as ItemCategoryRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.itemCategory, action),
  ];

  bool _may(String action) => can(PermissionFeature.itemCategory, action);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  ItemCategory? record;

  /// The form's list. The server's own until the utils answer.
  Map<String, String> valuationMethods = ValuationMethod.defaults;

  String? _subSearch;
  String? _itemSearch;
  String? get subCategorySearch => _subSearch;
  String? get itemSearch => _itemSearch;

  late final subCategories = PagedList<ItemSubCategory>(
    fetch: (page, pageSize, cancel) async {
      final result = await repository.fetchSubCategories(
        companyId: record!.companyId,
        categoryId: id,
        search: _subSearch,
        page: page,
        pageSize: pageSize,
        cancelToken: cancel,
      );
      return (
        items: result.results,
        count: result.count,
        totalPages: result.totalPages,
      );
    },
    idOf: (row) => row.id,
    notify: notifyListeners,
    failure: 'Failed to load subcategories.',
  );

  late final items = PagedList<InventoryItem>(
    fetch: (page, pageSize, cancel) async {
      final result = await repository.fetchItems(
        companyId: record!.companyId,
        categoryId: id,
        search: _itemSearch,
        page: page,
        pageSize: pageSize,
        cancelToken: cancel,
      );
      return (
        items: result.results,
        count: result.count,
        totalPages: result.totalPages,
      );
    },
    idOf: (row) => row.id,
    notify: notifyListeners,
    failure: 'Failed to load items.',
  );

  @override
  void dispose() {
    subCategories.reset();
    items.reset();
    super.dispose();
  }

  /// The record, then its two lists. Those on screen stay there while they are
  /// read again.
  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchCategory(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load item category details.');
      notifyListeners();
      return;
    }
    notifyListeners();
    await Future.wait([
      subCategories.refresh(silent: true),
      items.refresh(silent: true),
      _loadChoices(),
    ]);
  }

  /// Only the edit form needs them, and it can do with the built-in list.
  Future<void> _loadChoices() async {
    try {
      final sent = await repository.fetchStatic(ApiEndpoints.itemCategoryUtils);
      valuationMethods = {
        ...ValuationMethod.defaults,
        ...sent.choice('valuation_method'),
      };
      notifyListeners();
    } catch (_) {}
  }

  Future<void> searchSubCategories(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _subSearch || record == null) return;
    _subSearch = next;
    await subCategories.refresh();
  }

  Future<void> searchItems(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _itemSearch || record == null) return;
    _itemSearch = next;
    await items.refresh();
  }

  /// Makes a sub-category of a category; the new one, or null when the server
  /// refused (it is said so).
  Future<ItemSubCategory?> createSubCategory({
    required String categoryId,
    required String name,
  }) async {
    ItemSubCategory? created;
    final saved = await save(
      () async => created = await subCategoryRepository.create(
        categoryId: categoryId,
        name: name,
      ),
      done: 'Item Subcategory created successfully.',
      failed: 'Failed to create item subcategory.',
    );
    if (saved) await load();
    return created;
  }

  Future<bool> update(ItemCategoryDraft draft) async {
    final saved = await save(
      () => repository.update(id, draft),
      done: 'Item Category updated successfully.',
      failed: 'Failed to update item category.',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteCategory(id),
    done: 'Item Category deleted successfully.',
    failed: 'Failed to delete item category.',
  );
}
