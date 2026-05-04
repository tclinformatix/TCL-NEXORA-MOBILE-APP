import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum BudgetItemsFromHeaderStatus { initial, loading, loaded, empty, error }

class BudgetItemsFromHeaderProvider extends ChangeNotifier {
  final BudgetRepository _repository;
  final ErpSignatoryApprovalsRepository _signatoryRepository;

  BudgetItemsFromHeaderProvider({required BudgetRepository repository, required ErpSignatoryApprovalsRepository signatoryRepository}) : _signatoryRepository = signatoryRepository, _repository = repository;

  // Permissions
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;
  bool _hasApprovePermission = false;
  bool _hasRejectPermission = false;
  bool _hasOverridePermission = false;
  bool _hasSubmitPermission = false;
  bool _hasResubmitPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;
  bool get hasApprovePermission => _hasApprovePermission;
  bool get hasRejectPermission => _hasRejectPermission;
  bool get hasOverridePermission => _hasOverridePermission;
  bool get hasSubmitPermission => _hasSubmitPermission;
  bool get hasResubmitPermission => _hasResubmitPermission;

  // ─── FILTER STATE ────────────────────────────────────────────────────────────
  int? _selectedVersionPk;
  int? get selectedVersionPk => _selectedVersionPk;
  List<BudgetVersionDetail>? _filterVersions;
  List<BudgetVersionDetail>? get filterVersions => _filterVersions;
  BudgetVersionDetail? get selectedFilterVersion {
    return _filterVersions?.where((v) => v.id == _selectedVersionPk).firstOrNull;
  }

  void selectFilterVersion(int? versionId) {
    if (_selectedVersionPk == versionId) return;
    _selectedVersionPk = versionId;
    notifyListeners();
    fetchItems();
  }

  // ─── SUBMIT / RESUBMIT ───────────────────────────────────────────────────────
  BudgetItemsFromHeaderStatus _submitStatus = BudgetItemsFromHeaderStatus.initial;
  bool _canResubmit = false;
  String? _submitError;
  bool _canResubmitLoading = false;
  bool get canResubmitLoading => _canResubmitLoading;

  BudgetItemsFromHeaderStatus get submitStatus => _submitStatus;
  bool get canResubmit => _canResubmit;
  String? get submitError => _submitError;

  // ─── DATA ────────────────────────────────────────────────────────────────────
  String? _selectedCompanyId;
  String? get selectedCompanyId => _selectedCompanyId;
  String? _budgetHeaderPk;
  String? get budgetHeaderPk => _budgetHeaderPk;

  BudgetHeaderDetail? _selectedBudgetHeader;
  BudgetHeaderDetail? get selectedBudgetHeader => _selectedBudgetHeader;

  BudgetLineFetchResponse? _items;
  BudgetLineFetchResponse? get items => _items;

  // Collapsible item type sections
  final Set<String> _expandedItemTypes = {};
  bool isItemTypeExpanded(String name) => _expandedItemTypes.contains(name);
  void toggleItemType(String name) {
    if (_expandedItemTypes.contains(name)) {
      _expandedItemTypes.remove(name);
    } else {
      _expandedItemTypes.add(name);
    }
    notifyListeners();
  }

  String? _searchQuery;
  String? get searchQuery => _searchQuery;

  // ─── STATUS ──────────────────────────────────────────────────────────────────
  BudgetItemsFromHeaderStatus _budgetHeaderStatus = BudgetItemsFromHeaderStatus.initial;
  BudgetItemsFromHeaderStatus _itemsStatus = BudgetItemsFromHeaderStatus.initial;
  BudgetItemsFromHeaderStatus _modelHistoryStatus = BudgetItemsFromHeaderStatus.initial;
  BudgetItemsFromHeaderStatus _historyByIdStatus = BudgetItemsFromHeaderStatus.initial;

  BudgetItemsFromHeaderStatus get budgetHeaderStatus => _budgetHeaderStatus;
  BudgetItemsFromHeaderStatus get itemsStatus => _itemsStatus;
  BudgetItemsFromHeaderStatus get modelHistoryStatus => _modelHistoryStatus;
  BudgetItemsFromHeaderStatus get historyByIdStatus => _historyByIdStatus;

  String? _budgetHeaderError;
  String? _itemsError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get budgetHeaderError => _budgetHeaderError;
  String? get itemsError => _itemsError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // ─── PAGINATION ──────────────────────────────────────────────────────────────
  int? _currentPage;
  int? _totalPages;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  Future<void> goToFirstPage() => fetchItems(page: 1);
  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchItems(page: _currentPage! - 1);
  }
  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchItems(page: _currentPage! + 1);
  }
  Future<void> goToLastPage() => fetchItems(page: _totalPages);
  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchItems(page: page);
  }

  // ─── HISTORY ─────────────────────────────────────────────────────────────────
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<BudgetLineHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<BudgetLineHistoryByIdData>? get historyById => _historyById;

  // ─── MODAL STATE ─────────────────────────────────────────────────────────────
  BudgetItemsFromHeaderStatus _modalUtilsStatus = BudgetItemsFromHeaderStatus.initial;
  BudgetItemsFromHeaderStatus get modalUtilsStatus => _modalUtilsStatus;
  String? _modalUtilsError;
  String? get modalUtilsError => _modalUtilsError;

  List<BudgetLineUtilsItemCategory>? _modalItemCategories;
  List<BudgetLineUtilsItemSubCategory>? _modalItemSubCategories;
  List<BudgetLineBoqItem>? _modalBoqItemsList;
  List<BudgetLineUnitDetail>? _modalUnits;
  List<BudgetLineUtilsItemType>? _modalItemTypes;

  List<BudgetLineUtilsItemCategory>? get modalItemCategories => _modalItemCategories;
  List<BudgetLineUtilsItemSubCategory>? get modalItemSubCategories => _modalItemSubCategories;
  List<BudgetLineBoqItem>? get modalBoqItemsList => _modalBoqItemsList;
  List<BudgetLineUnitDetail>? get modalUnits => _modalUnits;
  List<BudgetLineUtilsItemType>? get modalItemTypes => _modalItemTypes;

  // Modal selections — Item Details
  String? _modalItemCategoryId;
  String? get modalItemCategoryId => _modalItemCategoryId;
  BudgetLineUtilsItemCategory? get modalSelectedItemCategory {
    final id = _modalItemCategoryId;
    if (id == null) return null;
    try { return _modalItemCategories?.firstWhere((c) => c.uuid == id); } catch (_) { return null; }
  }

  String? _modalItemSubCategoryId;
  String? get modalItemSubCategoryId => _modalItemSubCategoryId;
  BudgetLineUtilsItemSubCategory? get modalSelectedItemSubCategory {
    final id = _modalItemSubCategoryId;
    if (id == null) return null;
    try { return _modalItemSubCategories?.firstWhere((c) => c.uuid == id); } catch (_) { return null; }
  }

  String? _modalItemId;
  String? get modalItemId => _modalItemId;
  BudgetLineBoqItem? get modalSelectedBoqItemDetail {
    final id = _modalItemId;
    if (id == null) return null;
    try { return _modalBoqItemsList?.firstWhere((i) => i.uuid == id); } catch (_) { return null; }
  }

  // Current editing item detail (for unit pre-fill in edit mode)
  BudgetLineDetail? _editingDetail;
  BudgetItemsFromHeaderStatus _editingDetailStatus = BudgetItemsFromHeaderStatus.initial;
  BudgetLineDetail? get editingDetail => _editingDetail;
  BudgetItemsFromHeaderStatus get editingDetailStatus => _editingDetailStatus;

  // ─── MODAL SELECT METHODS ─────────────────────────────────────────────────────

  Future<void> modalSelectItemCategory(String? id) async {
    if (id == _modalItemCategoryId) return;
    _modalItemCategoryId = id;
    _modalItemSubCategoryId = null;
    _modalItemId = null;
    _modalItemSubCategories = null;
    _modalBoqItemsList = null;
    notifyListeners();
    await fetchModalUtils();
  }

  Future<void> modalSelectItemSubCategory(String? id) async {
    if (id == _modalItemSubCategoryId) return;
    _modalItemSubCategoryId = id;
    _modalItemId = null;
    _modalBoqItemsList = null;
    notifyListeners();
    await fetchModalUtils();
  }

  void modalSelectItem(String? id) {
    if (id == _modalItemId) return;
    _modalItemId = id;
    notifyListeners();
  }

  void clearModalState() {
    _modalItemCategoryId = null;
    _modalItemSubCategoryId = null;
    _modalItemId = null;
    _modalItemCategories = null;
    _modalItemSubCategories = null;
    _modalBoqItemsList = null;
    _editingDetail = null;
    _editingDetailStatus = BudgetItemsFromHeaderStatus.initial;
    notifyListeners();
    fetchModalUtils();
  }

  void initModalForEdit(BudgetLineListDetail item) {
    _modalItemCategoryId = item.boqItemCategory.uuid;
    _modalItemSubCategoryId = item.boqItemSubCategory.uuid;
    _modalItemId = item.boqItem.uuid;
    _editingDetail = null;
    _editingDetailStatus = BudgetItemsFromHeaderStatus.initial;
    notifyListeners();
    fetchModalUtils();
    fetchEditingDetail(item.uuid);
  }

  Future<void> fetchEditingDetail(String id) async {
    _editingDetailStatus = BudgetItemsFromHeaderStatus.loading;
    notifyListeners();
    try {
      final detail = await _repository.fetchBudgetLineById(id);
      _editingDetail = detail;
      _editingDetailStatus = BudgetItemsFromHeaderStatus.loaded;
      notifyListeners();
    } catch (_) {
      _editingDetailStatus = BudgetItemsFromHeaderStatus.error;
      notifyListeners();
    }
  }

  // ─── PERMISSIONS ─────────────────────────────────────────────────────────────
  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.auditViewModel),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.approve),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.reject),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.override),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.submit),
        PermissionCheckRequest(PermissionFeature.budgetItems, PermissionAction.resubmit),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (var result in results) {
      switch (result.action) {
        case PermissionAction.view: _hasViewPermission = result.allowed; break;
        case PermissionAction.create: _hasCreatePermission = result.allowed; break;
        case PermissionAction.update: _hasEditPermission = result.allowed; break;
        case PermissionAction.delete: _hasDeletePermission = result.allowed; break;
        case PermissionAction.auditView: _hasAuditViewPermission = result.allowed; break;
        case PermissionAction.auditViewModel: _hasAuditViewModelPermission = result.allowed; break;
        case PermissionAction.approve: _hasApprovePermission = result.allowed; break;
        case PermissionAction.reject: _hasRejectPermission = result.allowed; break;
        case PermissionAction.override: _hasOverridePermission = result.allowed; break;
        case PermissionAction.submit: _hasSubmitPermission = result.allowed; break;
        case PermissionAction.resubmit: _hasResubmitPermission = result.allowed; break;
      }
    }
    notifyListeners();
  }


  // ─── FETCH UTILS ─────────────────────────────────────────────────────────────

  Future<void> fetchModalUtils() async {
    if (_modalUtilsStatus == BudgetItemsFromHeaderStatus.loading || _selectedCompanyId == null) return;

    _modalUtilsStatus = BudgetItemsFromHeaderStatus.loading;
    _modalUtilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBudgetLineUtils(
        companyId: _selectedCompanyId,
        itemCategoryPk: _modalItemCategoryId,
        itemSubcategoryPk: _modalItemSubCategoryId,
      );

      _modalItemCategories = utils.itemCategories;
      _modalItemSubCategories = utils.itemSubCategories;
      _modalBoqItemsList = utils.items;
      _modalUnits = utils.units;
      _modalItemTypes = utils.boqItemTypes;

      _modalUtilsStatus = BudgetItemsFromHeaderStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _modalUtilsStatus = BudgetItemsFromHeaderStatus.error;
      _modalUtilsError = e.message ?? 'Failed to load form data';
      notifyListeners();
    } catch (e) {
      _modalUtilsStatus = BudgetItemsFromHeaderStatus.error;
      _modalUtilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // ─── FETCH HEADER ─────────────────────────────────────────────────────────────
  Future<void> fetchBudgetHeader({bool force = false}) async {
    if (!force && _budgetHeaderStatus == BudgetItemsFromHeaderStatus.loading) return;
    if (_budgetHeaderPk == null) return;

    _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loading;
    _budgetHeaderError = null;
    notifyListeners();

    try {
      final header = await _repository.fetchBudgetHeaderById(_budgetHeaderPk!);
      _selectedBudgetHeader = header;
      _filterVersions = header.boqBudgetVersions;
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load budget header', name: 'BudgetItemsProvider.fetchBudgetHeader.ApiException');
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.error;
      _budgetHeaderError = e.message ?? 'Failed to load budget header';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchBudgetHeader.Exception');
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.error;
      _budgetHeaderError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateBudgetHeader({required String id, required String title}) async {
    _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loading;
    notifyListeners();

    try {
      await _repository.updateBudgetHeader(
          id: id,
          data: {'title': title,}
      );

      CustomToast.showToast('Budget header updated successfully', type: ToastType.success);
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchBudgetHeader();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update budget header', name: 'BudgetItemsProvider.updateBudgetHeader.ApiException');
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update budget header', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.updateBudgetHeader.Exception');
      _budgetHeaderStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      notifyListeners();
    }
  }

  // ─── FETCH ITEMS ─────────────────────────────────────────────────────────────
  Future<void> fetchItems({String? searchQuery, int? page}) async {
    if (_itemsStatus == BudgetItemsFromHeaderStatus.loading) return;
    if (_selectedCompanyId == null || _budgetHeaderPk == null) return;

    _itemsStatus = BudgetItemsFromHeaderStatus.loading;
    _itemsError = null;
    notifyListeners();

    try {
      BudgetLineFetchResponse response;

      response = await _repository.fetchBudgetLines(
        budgetHeaderId: _budgetHeaderPk!,
        versionId: _selectedVersionPk?.toString(),
        search: searchQuery ?? _searchQuery,
        page: page,
      );

      _items = response;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _itemsStatus = response.count == 0 ? BudgetItemsFromHeaderStatus.empty : BudgetItemsFromHeaderStatus.loaded;

      // Auto-expand all item types on fresh load
      _expandedItemTypes.clear();
      _expandedItemTypes.addAll(response.itemTypes.map((t) => t.name));

      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load items', name: 'BudgetItemsProvider.fetchItems.ApiException');
      _itemsStatus = BudgetItemsFromHeaderStatus.error;
      _itemsError = e.message ?? 'Failed to load budget items';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchItems.Exception');
      _itemsStatus = BudgetItemsFromHeaderStatus.error;
      _itemsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;
    _searchQuery = query.isEmpty ? null : query;
    notifyListeners();
    await fetchItems(searchQuery: _searchQuery);
  }

  void clearSearch() {
    _searchQuery = null;
    notifyListeners();
    fetchItems();
  }

  // ─── CRUD ────────────────────────────────────────────────────────────────────
  Future<void> createBudgetItem({required Map<String, dynamic> data}) async {
    _itemsStatus = BudgetItemsFromHeaderStatus.loading;
    notifyListeners();
    try {
      await _repository.createBudgetLine(data: data);
      CustomToast.showToast('Budget item created successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      log(e.message ?? 'Failed to create budget item', name: 'BudgetItemsProvider.createBudgetItem.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to create budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      log('Network error. Please check your connection and try again.', name: 'BudgetItemsProvider.createBudgetItem.Exception');
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateBudgetItem({required String id, required Map<String, dynamic> data}) async {
    _itemsStatus = BudgetItemsFromHeaderStatus.loading;
    notifyListeners();
    try {
      await _repository.updateBudgetLine(id: id, data: data);
      CustomToast.showToast('Budget item updated successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteBudgetItem({required String id}) async {
    _itemsStatus = BudgetItemsFromHeaderStatus.loading;
    notifyListeners();
    try {
      final message = await _repository.deleteBudgetLine(id: id);
      CustomToast.showToast(message.isNotEmpty ? message : 'Budget item deleted successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      _itemsStatus = BudgetItemsFromHeaderStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // ─── HISTORY ─────────────────────────────────────────────────────────────────
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && _modelHistoryStatus == BudgetItemsFromHeaderStatus.loading) return;

    _modelHistoryStatus = BudgetItemsFromHeaderStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchBudgetLineModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? BudgetItemsFromHeaderStatus.loaded : BudgetItemsFromHeaderStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetItemsFromHeaderStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetItemsFromHeaderStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  List<String> historyYears() =>
      _modelHistory?.history.map((y) => y.year).toList(growable: false) ?? const [];

  int historyCountForYear(String year) {
    try { return _modelHistory!.history.firstWhere((y) => y.year == year).totalEntries; } catch (_) { return 0; }
  }

  List<String> historyMonths(String year) {
    try { return _modelHistory!.history.firstWhere((y) => y.year == year).months.map((m) => m.month).toList(growable: false); } catch (_) { return const []; }
  }

  int historyCountForMonth({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((m) => m.month == month).totalEntries;
    } catch (_) { return 0; }
  }

  List<String> historyDates({required String year, required String month}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      return y.months.firstWhere((mm) => mm.month == month).dates.map((d) => d.date).toList(growable: false);
    } catch (_) { return const []; }
  }

  int historyCountForDate({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries.length;
    } catch (_) { return 0; }
  }

  List<AuditHistoryEntry> historyEntries({required String year, required String month, required String date}) {
    try {
      final y = _modelHistory!.history.firstWhere((yy) => yy.year == year);
      final m = y.months.firstWhere((mm) => mm.month == month);
      return m.dates.firstWhere((dd) => dd.date == date).entries;
    } catch (_) { return const []; }
  }

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == BudgetItemsFromHeaderStatus.loading ||
        (_historyByIdStatus == BudgetItemsFromHeaderStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = BudgetItemsFromHeaderStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBudgetLineHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? BudgetItemsFromHeaderStatus.empty : BudgetItemsFromHeaderStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'BudgetItemsProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = BudgetItemsFromHeaderStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = BudgetItemsFromHeaderStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
  
  // ─── SIGNATORY ──────────────────────────────────────────────────────────
  BudgetItemsFromHeaderStatus _signatoryActionStatus = BudgetItemsFromHeaderStatus.initial;
  String? _signatoryActionError;

  BudgetItemsFromHeaderStatus get signatoryActionStatus => _signatoryActionStatus;
  String? get signatoryActionError => _signatoryActionError;

  BudgetItemsFromHeaderStatus _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.initial;
  String? _signatoryEntryAuditHistoryError;

  AuditHistoryByIdResponse? _signatoryEntryAuditHistoryById;
  AuditHistoryByIdResponse? get signatoryEntryAuditHistoryById => _signatoryEntryAuditHistoryById;

  BudgetItemsFromHeaderStatus get signatoryEntryAuditHistoryStatus => _signatoryEntryAuditHistoryStatus;
  String? get signatoryEntryAuditHistoryError => _signatoryEntryAuditHistoryError;


  Future<void> signatoryApprove(String signatoryLayerId, String comments) async {
    _signatoryActionStatus = BudgetItemsFromHeaderStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.approve(signatoryLayerId, comments);
      CustomToast.showToast('Signatory approved', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryReject(String signatoryLayerId, String comments) async {
    _signatoryActionStatus = BudgetItemsFromHeaderStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.reject(signatoryLayerId, comments);
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError =
      'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryOverrideApprove(String voucherEntryUuid, String comments) async {
    _signatoryActionStatus = BudgetItemsFromHeaderStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.overrideApprove("journalentry", voucherEntryUuid, comments);
      CustomToast.showToast('Signatory approved', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> signatoryOverrideReject(String voucherEntryUuid, String comments) async {
    _signatoryActionStatus = BudgetItemsFromHeaderStatus.loading;
    _signatoryActionError = null;
    notifyListeners();
    try {
      await _signatoryRepository.overrideReject("journalentry", voucherEntryUuid, comments);
      CustomToast.showToast('Signatory rejected', type: ToastType.success);
    } on ApiException catch (e) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = e.message ?? 'Failed to update voucher';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } catch (_) {
      _signatoryActionStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryActionError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryActionError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> fetchSignatoryEntryHistoryById({required String signatoryLayerEntryPk}) async {
    _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.loading;
    _signatoryEntryAuditHistoryError = null;
    _signatoryEntryAuditHistoryById = null;

    notifyListeners();

    try {
      _signatoryEntryAuditHistoryById = await _signatoryRepository.getApprovalHistoryById(signatoryLayerEntryPk);
      _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryEntryAuditHistoryError = e.message ?? 'Failed to fetch signatory entry history';
      CustomToast.showToast(_signatoryEntryAuditHistoryError!, type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.error;
      _signatoryEntryAuditHistoryError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_signatoryEntryAuditHistoryError!, type: ToastType.error);
      notifyListeners();
    }
  }
  
  // ─── INIT ────────────────────────────────────────────────────────────────────
  void initWithHeader({required String budgetHeaderPk, required String companyId}) {
    _budgetHeaderPk = budgetHeaderPk;
    _selectedCompanyId = companyId;
    notifyListeners();
  }

  // ─── SUBMIT / RESUBMIT METHODS ───────────────────────────────────────────────
  Future<void> fetchCanResubmit() async {
    if (_budgetHeaderPk == null) return;
    _canResubmitLoading = true;
    notifyListeners();
    try {
      _canResubmit = await _repository.canResubmitBudgetHeader(id: _budgetHeaderPk!);
      _canResubmitLoading = false;
      notifyListeners();
    } catch (_) {
      _canResubmit = false;
      _canResubmitLoading = false;
      notifyListeners();
    }
  }

  Future<void> submitBudgetHeader() async {
    if (_budgetHeaderPk == null) return;
    _submitStatus = BudgetItemsFromHeaderStatus.loading;
    _submitError = null;
    notifyListeners();
    try {
      await _repository.submitBudgetHeader(id: _budgetHeaderPk!);
      CustomToast.showToast('Budget submitted successfully', type: ToastType.success);
      _submitStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchBudgetHeader();
      await fetchCanResubmit();
    } on ApiException catch (e) {
      _submitStatus = BudgetItemsFromHeaderStatus.error;
      _submitError = e.message ?? 'Failed to submit budget';
      CustomToast.showToast(_submitError!, type: ToastType.error);
    } catch (_) {
      _submitStatus = BudgetItemsFromHeaderStatus.error;
      _submitError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_submitError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> resubmitBudgetHeader() async {
    if (_budgetHeaderPk == null) return;
    _submitStatus = BudgetItemsFromHeaderStatus.loading;
    _submitError = null;
    notifyListeners();
    try {
      await _repository.resubmitBudgetHeader(id: _budgetHeaderPk!);
      CustomToast.showToast('Budget resubmitted successfully', type: ToastType.success);
      _submitStatus = BudgetItemsFromHeaderStatus.loaded;
      await fetchBudgetHeader();
      await fetchCanResubmit();
    } on ApiException catch (e) {
      _submitStatus = BudgetItemsFromHeaderStatus.error;
      _submitError = e.message ?? 'Failed to resubmit budget';
      CustomToast.showToast(_submitError!, type: ToastType.error);
    } catch (_) {
      _submitStatus = BudgetItemsFromHeaderStatus.error;
      _submitError = 'Network error. Please check your connection and try again.';
      CustomToast.showToast(_submitError!, type: ToastType.error);
    } finally {
      notifyListeners();
    }
  }

  // ─── RESET STATE ──────────────────────────────────────────────────────────

  void resetStateAndData() {
    _budgetHeaderStatus = BudgetItemsFromHeaderStatus.initial;
    _budgetHeaderError = null;
    _selectedBudgetHeader = null;

    _itemsStatus = BudgetItemsFromHeaderStatus.initial;
    _modelHistoryStatus = BudgetItemsFromHeaderStatus.initial;
    _historyByIdStatus = BudgetItemsFromHeaderStatus.initial;

    _itemsError = null;
    _modelHistoryError = null;

    _currentPage = null;
    _totalPages = null;

    _selectedCompanyId = null;
    _budgetHeaderPk = null;
    _selectedVersionPk = null;

    _filterVersions = null;

    _searchQuery = null;

    _expandedItemTypes.clear();

    _items = null;

    _modelHistory = null;
    _historyById = null;
    _lastHistoryByIdId = null;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasApprovePermission = false;
    _hasRejectPermission = false;
    _hasOverridePermission = false;
    _hasSubmitPermission = false;
    _hasResubmitPermission = false;

    _submitStatus = BudgetItemsFromHeaderStatus.initial;
    _canResubmit = false;
    _submitError = null;

    _modalUtilsStatus = BudgetItemsFromHeaderStatus.initial;
    _modalUtilsError = null;
    _signatoryActionStatus = BudgetItemsFromHeaderStatus.initial;
    _signatoryActionError = null;
    _signatoryEntryAuditHistoryStatus = BudgetItemsFromHeaderStatus.initial;
    _signatoryEntryAuditHistoryError = null;
    _signatoryEntryAuditHistoryById = null;

    _modalItemCategories = null;
    _modalItemSubCategories = null;
    _modalBoqItemsList = null;
    _modalUnits = null;
    _modalItemTypes = null;
    _modalItemCategoryId = null;
    _modalItemSubCategoryId = null;
    _modalItemId = null;
    _editingDetail = null;
    _editingDetailStatus = BudgetItemsFromHeaderStatus.initial;


    notifyListeners();
  }
}