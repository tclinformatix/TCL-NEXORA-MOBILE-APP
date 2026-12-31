import '../../models/inventoryManagement/inventory_item_models.dart';
import '../../models/inventoryManagement/item_sub_category_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/item_sub_category_repository.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import '../common/paged_list.dart';

/// One sub-category, with its items as they are scrolled to.
class ItemSubCategoryDetailsProvider extends ErpFeatureProvider {
  final String id;

  ItemSubCategoryDetailsProvider({
    required ItemSubCategoryRepository repository,
    required this.id,
  }) : super(repository);

  @override
  ItemSubCategoryRepository get repository =>
      super.repository as ItemSubCategoryRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.itemSubCategory, action),
    PermissionCheckRequest(PermissionFeature.item, PermissionAction.create),
  ];

  bool _may(String action) => can(PermissionFeature.itemSubCategory, action);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canCreateItem =>
      can(PermissionFeature.item, PermissionAction.create);

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  ItemSubCategory? record;

  String? _itemSearch;
  String? get itemSearch => _itemSearch;

  late final items = PagedList<InventoryItem>(
    fetch: (page, pageSize, cancel) async {
      final result = await repository.fetchItems(
        companyId: record!.companyId,
        subCategoryId: id,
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
    items.reset();
    super.dispose();
  }

  /// The record, then its items. Those on screen stay there while they are read
  /// again.
  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchSubCategory(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load item subcategory details.');
      notifyListeners();
      return;
    }
    notifyListeners();
    await items.refresh(silent: true);
  }

  Future<void> searchItems(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _itemSearch || record == null) return;
    _itemSearch = next;
    await items.refresh();
  }

  Future<bool> rename(String name) async {
    final saved = await save(
      () => repository.rename(id, name),
      done: 'Item Subcategory updated successfully.',
      failed: 'Failed to update item subcategory.',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page then has nothing left to show.
  Future<bool> delete() => save(
    () => repository.deleteSubCategory(id),
    done: 'Item Sub-Category deleted successfully.',
    failed: 'Failed to delete item subcategory.',
  );
}
