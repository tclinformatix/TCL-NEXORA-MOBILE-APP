import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

enum BudgetItemsStatus { initial, loading, loaded, empty, error }

class BudgetItemsProvider extends ChangeNotifier {
  final BudgetRepository _repository;

  BudgetItemsProvider({required BudgetRepository repository}) : _repository = repository;

  // Permissions
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  // ─── FILTER STATE ────────────────────────────────────────────────────────────
  List<BudgetLineUtilsCompany> _filterCompanies = const [];
  List<BudgetLineUtilsProject>? _filterProjects;
  List<BudgetLineUtilsBoqHeaders>? _filterBoqHeaders;
  List<BudgetLineUtilsLineItem>? _filterBoqItems;
  List<BudgetLineUtilsBudgetHeader>? _filterBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? _filterVersions;

  List<BudgetLineUtilsCompany> get filterCompanies => _filterCompanies;
  List<BudgetLineUtilsProject>? get filterProjects => _filterProjects;
  List<BudgetLineUtilsBoqHeaders>? get filterBoqHeaders => _filterBoqHeaders;
  List<BudgetLineUtilsLineItem>? get filterBoqItems => _filterBoqItems;
  List<BudgetLineUtilsBudgetHeader>? get filterBudgetHeaders => _filterBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? get filterVersions => _filterVersions;

  String? _selectedCompanyId;
  String? get selectedCompanyId => _selectedCompanyId;
  BudgetLineUtilsCompany? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try { return _filterCompanies.firstWhere((c) => c.id == id); } catch (_) { return null; }
  }

  String? _selectedProjectCode;
  String? get selectedProjectCode => _selectedProjectCode;
  BudgetLineUtilsProject? get selectedProject {
    final code = _selectedProjectCode;
    if (code == null) return null;
    try { return _filterProjects?.firstWhere((p) => p.code == code); } catch (_) { return null; }
  }

  int? _selectedBoqHeaderPk;
  int? get selectedBoqHeaderPk => _selectedBoqHeaderPk;
  BudgetLineUtilsBoqHeaders? get selectedBoqHeader {
    final pk = _selectedBoqHeaderPk;
    if (pk == null) return null;
    try { return _filterBoqHeaders?.firstWhere((h) => h.pk == pk); } catch (_) { return null; }
  }

  int? _selectedBoqItemPk;
  int? get selectedBoqItemPk => _selectedBoqItemPk;
  BudgetLineUtilsLineItem? get selectedBoqItem {
    final pk = _selectedBoqItemPk;
    if (pk == null) return null;
    try { return _filterBoqItems?.firstWhere((i) => i.pk == pk); } catch (_) { return null; }
  }

  String? _selectedBudgetHeaderPk;
  String? get selectedBudgetHeaderPk => _selectedBudgetHeaderPk;
  BudgetLineUtilsBudgetHeader? get selectedBudgetHeader {
    final pk = _selectedBudgetHeaderPk;
    if (pk == null) return null;
    try { return _filterBudgetHeaders?.firstWhere((h) => h.pk == pk); } catch (_) { return null; }
  }

  int? _selectedVersionPk;
  int? get selectedVersionPk => _selectedVersionPk;
  BudgetLineUtilsBudgetVersion? get selectedVersion {
    final pk = _selectedVersionPk;
    if (pk == null) return null;
    try { return _filterVersions?.firstWhere((v) => v.pk == pk); } catch (_) { return null; }
  }

  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedProjectCode = null;
    _selectedBoqHeaderPk = null;
    _selectedBoqItemPk = null;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;
    _filterProjects = null;
    _filterBoqHeaders = null;
    _filterBoqItems = null;
    _filterBudgetHeaders = null;
    _filterVersions = null;
    notifyListeners();
    if (id == null) {
      _items = null;
      _itemsStatus = BudgetItemsStatus.empty;
      notifyListeners();
      return;
    }
    await Future.wait([fetchUtils(force: true), fetchItems()]);
  }

  Future<void> selectProject(String? code) async {
    if (code == _selectedProjectCode) return;
    _selectedProjectCode = code;
    _selectedBoqHeaderPk = null;
    _selectedBoqItemPk = null;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;
    _filterBoqHeaders = null;
    _filterBoqItems = null;
    _filterBudgetHeaders = null;
    _filterVersions = null;
    notifyListeners();
    await Future.wait([fetchUtils(force: true), fetchItems()]);
  }

  Future<void> selectBoqHeader(int? pk) async {
    if (pk == _selectedBoqHeaderPk) return;
    _selectedBoqHeaderPk = pk;
    _selectedBoqItemPk = null;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;
    _filterBoqItems = null;
    _filterBudgetHeaders = null;
    _filterVersions = null;
    notifyListeners();
    await Future.wait([fetchUtils(force: true), fetchItems()]);
  }

  Future<void> selectBoqItem(int? pk) async {
    if (pk == _selectedBoqItemPk) return;
    _selectedBoqItemPk = pk;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;
    _filterBudgetHeaders = null;
    _filterVersions = null;
    notifyListeners();
    await Future.wait([fetchUtils(force: true), fetchItems()]);
  }

  Future<void> selectBudgetHeader(String? pk) async {
    if (pk == _selectedBudgetHeaderPk) return;
    _selectedBudgetHeaderPk = pk;
    _selectedVersionPk = null;
    _filterVersions = null;
    notifyListeners();
    await Future.wait([fetchUtils(force: true), fetchItems()]);
  }

  Future<void> selectVersion(int? pk) async {
    if (pk == _selectedVersionPk) return;
    _selectedVersionPk = pk;
    notifyListeners();
    await fetchItems();
  }

  void clearFilters() {
    _selectedProjectCode = null;
    _selectedBoqHeaderPk = null;
    _selectedBoqItemPk = null;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;
    notifyListeners();
    fetchItems();
  }

  // ─── DATA ────────────────────────────────────────────────────────────────────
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
  BudgetItemsStatus _utilsStatus = BudgetItemsStatus.initial;
  BudgetItemsStatus _itemsStatus = BudgetItemsStatus.initial;
  BudgetItemsStatus _modelHistoryStatus = BudgetItemsStatus.initial;
  BudgetItemsStatus _historyByIdStatus = BudgetItemsStatus.initial;

  BudgetItemsStatus get utilsStatus => _utilsStatus;
  BudgetItemsStatus get itemsStatus => _itemsStatus;
  BudgetItemsStatus get modelHistoryStatus => _modelHistoryStatus;
  BudgetItemsStatus get historyByIdStatus => _historyByIdStatus;

  String? _utilsError;
  String? _itemsError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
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
  BudgetItemsStatus _modalUtilsStatus = BudgetItemsStatus.initial;
  BudgetItemsStatus get modalUtilsStatus => _modalUtilsStatus;
  String? _modalUtilsError;
  String? get modalUtilsError => _modalUtilsError;

  List<BudgetLineUtilsProject>? _modalProjects;
  List<BudgetLineUtilsBoqHeaders>? _modalBoqHeaders;
  List<BudgetLineUtilsLineItem>? _modalBoqItems;
  List<BudgetLineUtilsBudgetHeader>? _modalBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? _modalVersions;
  List<BudgetLineUtilsItemCategory>? _modalItemCategories;
  List<BudgetLineUtilsItemSubCategory>? _modalItemSubCategories;
  List<BudgetLineBoqItem>? _modalBoqItemsList;
  List<BudgetLineUnitDetail>? _modalUnits;
  List<BudgetLineUtilsItemType>? _modalItemTypes;

  List<BudgetLineUtilsProject>? get modalProjects => _modalProjects;
  List<BudgetLineUtilsBoqHeaders>? get modalBoqHeaders => _modalBoqHeaders;
  List<BudgetLineUtilsLineItem>? get modalBoqItems => _modalBoqItems;
  List<BudgetLineUtilsBudgetHeader>? get modalBudgetHeaders => _modalBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? get modalVersions => _modalVersions;
  List<BudgetLineUtilsItemCategory>? get modalItemCategories => _modalItemCategories;
  List<BudgetLineUtilsItemSubCategory>? get modalItemSubCategories => _modalItemSubCategories;
  List<BudgetLineBoqItem>? get modalBoqItemsList => _modalBoqItemsList;
  List<BudgetLineUnitDetail>? get modalUnits => _modalUnits;
  List<BudgetLineUtilsItemType>? get modalItemTypes => _modalItemTypes;

  // Modal selections — Budget Context
  String? _modalProjectCode;
  String? get modalProjectCode => _modalProjectCode;
  BudgetLineUtilsProject? get modalSelectedProject {
    final code = _modalProjectCode;
    if (code == null) return null;
    try { return _modalProjects?.firstWhere((p) => p.code == code); } catch (_) { return null; }
  }

  int? _modalBoqHeaderPk;
  int? get modalBoqHeaderPk => _modalBoqHeaderPk;
  BudgetLineUtilsBoqHeaders? get modalSelectedBoqHeader {
    final pk = _modalBoqHeaderPk;
    if (pk == null) return null;
    try { return _modalBoqHeaders?.firstWhere((h) => h.pk == pk); } catch (_) { return null; }
  }

  int? _modalBoqItemPk;
  int? get modalBoqItemPk => _modalBoqItemPk;
  BudgetLineUtilsLineItem? get modalSelectedBoqItem {
    final pk = _modalBoqItemPk;
    if (pk == null) return null;
    try { return _modalBoqItems?.firstWhere((i) => i.pk == pk); } catch (_) { return null; }
  }

  String? _modalBudgetHeaderPk;
  String? get modalBudgetHeaderPk => _modalBudgetHeaderPk;
  BudgetLineUtilsBudgetHeader? get modalSelectedBudgetHeader {
    final pk = _modalBudgetHeaderPk;
    if (pk == null) return null;
    try { return _modalBudgetHeaders?.firstWhere((h) => h.pk == pk); } catch (_) { return null; }
  }

  int? _modalVersionPk;
  int? get modalVersionPk => _modalVersionPk;
  BudgetLineUtilsBudgetVersion? get modalSelectedVersion {
    final pk = _modalVersionPk;
    if (pk == null) return null;
    try { return _modalVersions?.firstWhere((v) => v.pk == pk); } catch (_) { return null; }
  }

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
  BudgetItemsStatus _editingDetailStatus = BudgetItemsStatus.initial;
  BudgetLineDetail? get editingDetail => _editingDetail;
  BudgetItemsStatus get editingDetailStatus => _editingDetailStatus;

  // ─── MODAL SELECT METHODS ─────────────────────────────────────────────────────
  Future<void> modalSelectProject(String? code) async {
    if (code == _modalProjectCode) return;
    _modalProjectCode = code;
    _modalBoqHeaderPk = null;
    _modalBoqItemPk = null;
    _modalBudgetHeaderPk = null;
    _modalVersionPk = null;
    _modalBoqHeaders = null;
    _modalBoqItems = null;
    _modalBudgetHeaders = null;
    _modalVersions = null;
    notifyListeners();
    await fetchModalUtils();
  }

  Future<void> modalSelectBoqHeader(int? pk) async {
    if (pk == _modalBoqHeaderPk) return;
    _modalBoqHeaderPk = pk;
    _modalBoqItemPk = null;
    _modalBoqItems = null;
    _modalBudgetHeaderPk = null;
    _modalBudgetHeaders = null;
    _modalVersionPk = null;
    _modalVersions = null;
    notifyListeners();
    await fetchModalUtils();
  }

  Future<void> modalSelectBoqItem(int? pk) async {
    if (pk == _modalBoqItemPk) return;
    _modalBoqItemPk = pk;
    _modalBudgetHeaderPk = null;
    _modalBudgetHeaders = null;
    _modalVersionPk = null;
    _modalVersions = null;
    notifyListeners();
    await fetchModalUtils();
  }

  Future<void> modalSelectBudgetHeader(String? pk) async {
    if (pk == _modalBudgetHeaderPk) return;
    _modalBudgetHeaderPk = pk;
    _modalVersionPk = null;
    _modalVersions = null;
    notifyListeners();
    await fetchModalUtils();
  }

  void modalSelectVersion(int? pk) {
    if (pk == _modalVersionPk) return;
    _modalVersionPk = pk;
    notifyListeners();
  }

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
    _modalProjectCode = null;
    _modalBoqHeaderPk = null;
    _modalBoqItemPk = null;
    _modalBudgetHeaderPk = null;
    _modalVersionPk = null;
    _modalItemCategoryId = null;
    _modalItemSubCategoryId = null;
    _modalItemId = null;
    _modalProjects = null;
    _modalBoqHeaders = null;
    _modalBoqItems = null;
    _modalBudgetHeaders = null;
    _modalVersions = null;
    _modalItemCategories = null;
    _modalItemSubCategories = null;
    _modalBoqItemsList = null;
    _editingDetail = null;
    _editingDetailStatus = BudgetItemsStatus.initial;
    notifyListeners();
    fetchModalUtils();
  }

  void initModalForEdit(BudgetLineListDetail item) {
    _modalItemCategoryId = item.boqItemCategory.uuid;
    _modalItemSubCategoryId = item.boqItemSubCategory.uuid;
    _modalItemId = item.boqItem.uuid;
    _editingDetail = null;
    _editingDetailStatus = BudgetItemsStatus.initial;
    notifyListeners();
    fetchModalUtils();
    fetchEditingDetail(item.uuid);
  }

  Future<void> fetchEditingDetail(String id) async {
    _editingDetailStatus = BudgetItemsStatus.loading;
    notifyListeners();
    try {
      final detail = await _repository.fetchBudgetLineById(id);
      _editingDetail = detail;
      _editingDetailStatus = BudgetItemsStatus.loaded;
      notifyListeners();
    } catch (_) {
      _editingDetailStatus = BudgetItemsStatus.error;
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
      }
    }
    notifyListeners();
  }

  // ─── FETCH UTILS ─────────────────────────────────────────────────────────────
  Future<void> fetchUtils({bool force = false}) async {
    if (!force && _utilsStatus == BudgetItemsStatus.loading) return;

    _utilsStatus = BudgetItemsStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      BudgetLineUtilsResponse utils = await _repository.fetchBudgetLineUtils(
        companyId: _selectedCompanyId,
        projectCode: _selectedProjectCode,
        boqHeaderPk: _selectedBoqHeaderPk?.toString(),
        boqItemPk: _selectedBoqItemPk?.toString(),
        budgetHeaderPk: _selectedBudgetHeaderPk,
      );

      _filterCompanies = utils.companies;
      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
        utils = await _repository.fetchBudgetLineUtils(
          companyId: _selectedCompanyId,
          projectCode: _selectedProjectCode,
          boqHeaderPk: _selectedBoqHeaderPk?.toString(),
          boqItemPk: _selectedBoqItemPk?.toString(),
          budgetHeaderPk: _selectedBudgetHeaderPk,
        );
      }

      _filterProjects = utils.projects ?? const [];
      _filterBoqHeaders = utils.boqHeaders ?? const [];
      _filterBoqItems = utils.boqItems ?? const [];
      _filterBudgetHeaders = utils.budgetHeaders ?? const [];
      _filterVersions = utils.budgetVersions ?? const [];

      _utilsStatus = BudgetItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'BudgetItemsProvider.fetchUtils.ApiException');
      _utilsStatus = BudgetItemsStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    }
    // catch (e) {
    //   log(e.toString(), name: 'BudgetItemsProvider.fetchUtils.Exception');
    //   _utilsStatus = BudgetItemsStatus.error;
    //   _utilsError = 'Network error. Please check your connection and try again.';
    //   notifyListeners();
    // }
  }

  Future<void> fetchModalUtils() async {
    if (_modalUtilsStatus == BudgetItemsStatus.loading || _selectedCompanyId == null) return;

    _modalUtilsStatus = BudgetItemsStatus.loading;
    _modalUtilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchBudgetLineUtils(
        companyId: _selectedCompanyId,
        projectCode: _modalProjectCode,
        boqHeaderPk: _modalBoqHeaderPk?.toString(),
        boqItemPk: _modalBoqItemPk?.toString(),
        budgetHeaderPk: _modalBudgetHeaderPk,
        itemCategoryPk: _modalItemCategoryId,
        itemSubcategoryPk: _modalItemSubCategoryId,
      );

      _modalProjects = utils.projects;
      _modalBoqHeaders = utils.boqHeaders;
      _modalBoqItems = utils.boqItems;
      _modalBudgetHeaders = utils.budgetHeaders;
      _modalVersions = utils.budgetVersions;
      _modalItemCategories = utils.itemCategories;
      _modalItemSubCategories = utils.itemSubCategories;
      _modalBoqItemsList = utils.items;
      _modalUnits = utils.units;
      _modalItemTypes = utils.boqItemTypes;

      _modalUtilsStatus = BudgetItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _modalUtilsStatus = BudgetItemsStatus.error;
      _modalUtilsError = e.message ?? 'Failed to load form data';
      notifyListeners();
    } catch (e) {
      _modalUtilsStatus = BudgetItemsStatus.error;
      _modalUtilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // ─── FETCH ITEMS ─────────────────────────────────────────────────────────────
  Future<void> fetchItems({String? searchQuery, int? page}) async {
    if (_itemsStatus == BudgetItemsStatus.loading) return;
    if (_selectedCompanyId == null) return;

    _itemsStatus = BudgetItemsStatus.loading;
    _itemsError = null;
    notifyListeners();

    try {
      BudgetLineFetchResponse response;

      response = await _repository.fetchBudgetLinesGeneric(
        companyId: _selectedCompanyId!,
        projectCode: _selectedProjectCode,
        boqHeaderPk: _selectedBoqHeaderPk?.toString(),
        boqLineItemPk: _selectedBoqItemPk?.toString(),
        budgetHeaderId: _selectedBudgetHeaderPk,
        versionId: _selectedVersionPk?.toString(),
        search: searchQuery ?? _searchQuery,
        page: page,
      );

      _items = response;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _itemsStatus = response.count == 0 ? BudgetItemsStatus.empty : BudgetItemsStatus.loaded;

      // Auto-expand all item types on fresh load
      _expandedItemTypes.clear();
      _expandedItemTypes.addAll(response.itemTypes.map((t) => t.name));

      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load items', name: 'BudgetItemsProvider.fetchItems.ApiException');
      _itemsStatus = BudgetItemsStatus.error;
      _itemsError = e.message ?? 'Failed to load budget items';
      notifyListeners();
    }
    // catch (e) {
    //   log(e.toString(), name: 'BudgetItemsProvider.fetchItems.Exception');
    //   _itemsStatus = BudgetItemsStatus.error;
    //   _itemsError = 'Network error. Please check your connection and try again.';
    //   notifyListeners();
    // }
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
    _itemsStatus = BudgetItemsStatus.loading;
    notifyListeners();
    try {
      await _repository.createBudgetLine(data: data);
      CustomToast.showToast('Budget item created successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsStatus.loaded;
      log(e.message ?? 'Failed to create budget item', name: 'BudgetItemsProvider.createBudgetItem.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to create budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      log('Network error. Please check your connection and try again.', name: 'BudgetItemsProvider.createBudgetItem.Exception');
      _itemsStatus = BudgetItemsStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateBudgetItem({required String id, required Map<String, dynamic> data}) async {
    _itemsStatus = BudgetItemsStatus.loading;
    notifyListeners();
    try {
      await _repository.updateBudgetLine(id: id, data: data);
      CustomToast.showToast('Budget item updated successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      _itemsStatus = BudgetItemsStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteBudgetItem({required String id}) async {
    _itemsStatus = BudgetItemsStatus.loading;
    notifyListeners();
    try {
      final message = await _repository.deleteBudgetLine(id: id);
      CustomToast.showToast(message.isNotEmpty ? message : 'Budget item deleted successfully', type: ToastType.success);
      _itemsStatus = BudgetItemsStatus.loaded;
      await fetchItems();
    } on ApiException catch (e) {
      _itemsStatus = BudgetItemsStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete budget item', type: ToastType.error);
      notifyListeners();
    } catch (_) {
      _itemsStatus = BudgetItemsStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // ─── HISTORY ─────────────────────────────────────────────────────────────────
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && _modelHistoryStatus == BudgetItemsStatus.loading) return;

    _modelHistoryStatus = BudgetItemsStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchBudgetLineModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? BudgetItemsStatus.loaded : BudgetItemsStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetItemsStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _modelHistory = null;
      _modelHistoryStatus = BudgetItemsStatus.error;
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
    if (!force && (_historyByIdStatus == BudgetItemsStatus.loading ||
        (_historyByIdStatus == BudgetItemsStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = BudgetItemsStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBudgetLineHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? BudgetItemsStatus.empty : BudgetItemsStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'BudgetItemsProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = BudgetItemsStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = BudgetItemsStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetStateAndData() {
    _utilsStatus = BudgetItemsStatus.initial;
    _itemsStatus = BudgetItemsStatus.initial;
    _modelHistoryStatus = BudgetItemsStatus.initial;
    _historyByIdStatus = BudgetItemsStatus.initial;

    _utilsError = null;
    _itemsError = null;
    _modelHistoryError = null;

    _currentPage = null;
    _totalPages = null;

    _selectedCompanyId = null;
    _selectedProjectCode = null;
    _selectedBoqHeaderPk = null;
    _selectedBoqItemPk = null;
    _selectedBudgetHeaderPk = null;
    _selectedVersionPk = null;

    _filterCompanies = const [];
    _filterProjects = null;
    _filterBoqHeaders = null;
    _filterBoqItems = null;
    _filterBudgetHeaders = null;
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

    notifyListeners();
  }
}
