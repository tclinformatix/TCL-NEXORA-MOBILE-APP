import '../../models/inventoryManagement/item_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/inventoryManagementRepositories/item_repository.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../common/erp_feature_provider.dart';
import '../common/paged_list.dart';

/// One item: what it is, where it is stocked and who supplies it.
class ItemDetailsProvider extends ErpFeatureProvider {
  final String id;

  ItemDetailsProvider({required ItemRepository repository, required this.id})
    : super(repository);

  @override
  ItemRepository get repository => super.repository as ItemRepository;

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in [
      PermissionAction.view,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.auditView,
    ])
      PermissionCheckRequest(PermissionFeature.item, action),
    // The other pages' records shown in tabs of this one.
    for (final feature in [
      PermissionFeature.unitOfMeasurement,
      PermissionFeature.uomConversion,
      PermissionFeature.serial,
      PermissionFeature.batch,
    ])
      PermissionCheckRequest(feature, PermissionAction.view),
  ];

  bool _may(String action) => can(PermissionFeature.item, action);
  bool _sees(String feature) => can(feature, PermissionAction.view);

  bool get canView => _may(PermissionAction.view);
  bool get canEdit => _may(PermissionAction.update);
  bool get canDelete => _may(PermissionAction.delete);
  bool get canViewHistory => _may(PermissionAction.auditView);
  bool get canViewUnits => _sees(PermissionFeature.unitOfMeasurement);
  bool get canViewConversions => _sees(PermissionFeature.uomConversion);

  /// Only an item followed by serial number has any.
  bool get showsSerials =>
      _sees(PermissionFeature.serial) && (record?.isSerialTracked ?? false);
  bool get showsBatches =>
      _sees(PermissionFeature.batch) && (record?.isBatchTracked ?? false);
  bool get showsStock => record?.isStockItem ?? false;

  DataUiStatus status = DataUiStatus.initial;
  String? error;
  ItemDetail? record;

  /// Keys to names, for the record's valuation method.
  Map<String, String> valuationMethods = const {};

  DataUiStatus stockStatus = DataUiStatus.initial;
  String? stockError;
  ItemStockPosition stock = const ItemStockPosition();

  String? _supplierSearch;
  String? get supplierSearch => _supplierSearch;

  late final suppliers = PagedList<ItemSupplier>(
    fetch: (page, pageSize, cancel) async {
      final result = await repository.fetchSuppliers(
        itemId: id,
        search: _supplierSearch,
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
    failure: 'Failed to fetch linked suppliers.',
  );

  @override
  void dispose() {
    suppliers.reset();
    super.dispose();
  }

  /// The record, then what its tabs show. What is on screen stays there while
  /// it is read again.
  Future<void> load() async {
    status = DataUiStatus.loading;
    error = null;
    notifyListeners();
    try {
      record = await repository.fetchItem(id);
      status = DataUiStatus.loaded;
    } catch (e) {
      status = DataUiStatus.error;
      error = erpErrorText(e, 'Failed to load item details.');
      notifyListeners();
      return;
    }
    notifyListeners();
    await Future.wait([
      suppliers.refresh(silent: true),
      if (showsStock) loadStock(),
      if (valuationMethods.isEmpty) _loadChoices(),
    ]);
  }

  /// Without them the method is shown by its key.
  Future<void> _loadChoices() async {
    try {
      valuationMethods = (await repository.fetchStatic(
        ApiEndpoints.itemUtils,
      )).choice('valuation_method');
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadStock() async {
    stockStatus = DataUiStatus.loading;
    stockError = null;
    notifyListeners();
    try {
      stock = await repository.fetchStock(
        companyId: record!.companyId,
        itemId: id,
      );
      stockStatus = DataUiStatus.loaded;
    } catch (e) {
      stock = const ItemStockPosition();
      stockStatus = DataUiStatus.error;
      stockError = erpErrorText(e, 'Failed to load item stock position.');
    }
    notifyListeners();
  }

  Future<void> searchSuppliers(String query) async {
    final next = query.trim().isEmpty ? null : query.trim();
    if (next == _supplierSearch) return;
    _supplierSearch = next;
    await suppliers.refresh();
  }

  Future<bool> update(ItemDraft draft) async {
    final saved = await save(
      () => repository.update(id, draft),
      done: 'Item details updated successfully.',
      failed: 'Failed to update item details.',
    );
    if (saved) await load();
    return saved;
  }

  /// Whether it was deleted; the page is then left.
  Future<bool> delete() => save(
    () => repository.deactivate(id),
    done: 'Item deleted successfully.',
    failed: 'Failed to delete item.',
  );

  // ── Suppliers ─────────────────────────────────────────────────────────────

  /// A link changes the record's preferred supplier too, so both are read
  /// again.
  Future<bool> _saveSupplier(
    Future<void> Function() write, {
    required String done,
    required String failed,
  }) async {
    final saved = await save(write, done: done, failed: failed);
    if (saved) await load();
    return saved;
  }

  Future<bool> linkSupplier(String supplierId, ItemSupplierDraft draft) =>
      _saveSupplier(
        () => repository.addSupplier(
          itemId: id,
          supplierId: supplierId,
          draft: draft,
        ),
        done: 'Supplier linked successfully.',
        failed: 'Failed to save supplier link.',
      );

  Future<bool> updateSupplier(String linkId, ItemSupplierDraft draft) =>
      _saveSupplier(
        () =>
            repository.updateSupplier(itemId: id, linkId: linkId, draft: draft),
        done: 'Supplier link updated successfully.',
        failed: 'Failed to save supplier link.',
      );

  Future<bool> preferSupplier(ItemSupplier link) => _saveSupplier(
    () => repository.setPreferredSupplier(itemId: id, linkId: link.id),
    done: 'Set ${link.supplierName} as preferred supplier.',
    failed: 'Failed to update preferred supplier.',
  );

  Future<bool> unlinkSupplier(ItemSupplier link) => _saveSupplier(
    () => repository.removeSupplier(itemId: id, linkId: link.id),
    done: 'Supplier unlinked successfully.',
    failed: 'Failed to remove supplier link.',
  );
}
