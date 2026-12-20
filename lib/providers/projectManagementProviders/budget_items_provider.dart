import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/projectManagement/budget/budget_items_models.dart';
import '../../models/projectManagement/budget/budget_utils_models.dart';
import '../../models/utils_company_model.dart';
import '../../utils/api_exception.dart';
import '../../utils/error_message.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class BudgetItemsProvider extends SafeChangeNotifier {
  final BudgetRepository _repository;

  BudgetItemsProvider({required BudgetRepository repository})
    : _repository = repository;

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
  List<UtilsCompanyModel> _filterCompanies = const [];
  List<BudgetLineUtilsProject>? _filterProjects;
  List<BudgetLineUtilsBoqHeaders>? _filterBoqHeaders;
  List<BudgetLineUtilsLineItem>? _filterBoqItems;
  List<BudgetLineUtilsBudgetHeader>? _filterBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? _filterVersions;

  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
  List<BudgetLineUtilsProject>? get filterProjects => _filterProjects;
  List<BudgetLineUtilsBoqHeaders>? get filterBoqHeaders => _filterBoqHeaders;
  List<BudgetLineUtilsLineItem>? get filterBoqItems => _filterBoqItems;
  List<BudgetLineUtilsBudgetHeader>? get filterBudgetHeaders =>
      _filterBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? get filterVersions => _filterVersions;

  String? _selectedCompanyId;
  String? get selectedCompanyId => _selectedCompanyId;
  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _filterCompanies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  String? _selectedProjectCode;
  String? get selectedProjectCode => _selectedProjectCode;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedBoqHeaderPk != null ? 1 : 0) +
      (_selectedBoqItemPk != null ? 1 : 0) +
      (_selectedBudgetHeaderPk != null ? 1 : 0) +
      (_selectedVersionPk != null ? 1 : 0);
  BudgetLineUtilsProject? get selectedProject {
    final code = _selectedProjectCode;
    if (code == null) return null;
    try {
      return _filterProjects?.firstWhere((p) => p.code == code);
    } catch (_) {
      return null;
    }
  }

  int? _selectedBoqHeaderPk;
  int? get selectedBoqHeaderPk => _selectedBoqHeaderPk;
  BudgetLineUtilsBoqHeaders? get selectedBoqHeader {
    final pk = _selectedBoqHeaderPk;
    if (pk == null) return null;
    try {
      return _filterBoqHeaders?.firstWhere((h) => h.pk == pk);
    } catch (_) {
      return null;
    }
  }

  int? _selectedBoqItemPk;
  int? get selectedBoqItemPk => _selectedBoqItemPk;
  BudgetLineUtilsLineItem? get selectedBoqItem {
    final pk = _selectedBoqItemPk;
    if (pk == null) return null;
    try {
      return _filterBoqItems?.firstWhere((i) => i.pk == pk);
    } catch (_) {
      return null;
    }
  }

  String? _selectedBudgetHeaderPk;
  String? get selectedBudgetHeaderPk => _selectedBudgetHeaderPk;
  BudgetLineUtilsBudgetHeader? get selectedBudgetHeader {
    final pk = _selectedBudgetHeaderPk;
    if (pk == null) return null;
    try {
      return _filterBudgetHeaders?.firstWhere((h) => h.pk == pk);
    } catch (_) {
      return null;
    }
  }

  int? _selectedVersionPk;
  int? get selectedVersionPk => _selectedVersionPk;
  BudgetLineUtilsBudgetVersion? get selectedVersion {
    final pk = _selectedVersionPk;
    if (pk == null) return null;
    try {
      return _filterVersions?.firstWhere((v) => v.pk == pk);
    } catch (_) {
      return null;
    }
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
      list.reset();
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
  late final list = PagedList<BudgetLineListDetail>(
    fetch: _fetchPage,
    idOf: (item) => item.uuid,
    notify: notifyListeners,
    failure: 'Failed to load budget items',
  );

  /// The loaded lines by item type and category.
  List<BudgetLineItemType> get itemTypes =>
      BudgetLineFetchResponse.group(list.items);

  /// Over every line of the list, loaded or not. The server sends it.
  BudgetLineGrandTotal? _grandTotal;
  BudgetLineGrandTotal? get grandTotal => _grandTotal;

  String? _searchQuery;
  String? get searchQuery => _searchQuery;

  // ─── STATUS ──────────────────────────────────────────────────────────────────
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get itemsStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get itemsError => list.error;
  String? get historyByIdError => _historyByIdError;

  // ─── HISTORY ─────────────────────────────────────────────────────────────────
  AuditHistoryByIdResponse<BudgetLineHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<BudgetLineHistoryByIdData>? get historyById =>
      _historyById;

  // ─── MODAL STATE ─────────────────────────────────────────────────────────────
  DataUiStatus _modalUtilsStatus = DataUiStatus.initial;
  DataUiStatus get modalUtilsStatus => _modalUtilsStatus;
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
  List<BudgetLineUtilsBudgetHeader>? get modalBudgetHeaders =>
      _modalBudgetHeaders;
  List<BudgetLineUtilsBudgetVersion>? get modalVersions => _modalVersions;
  List<BudgetLineUtilsItemCategory>? get modalItemCategories =>
      _modalItemCategories;
  List<BudgetLineUtilsItemSubCategory>? get modalItemSubCategories =>
      _modalItemSubCategories;
  List<BudgetLineBoqItem>? get modalBoqItemsList => _modalBoqItemsList;
  List<BudgetLineUnitDetail>? get modalUnits => _modalUnits;
  List<BudgetLineUtilsItemType>? get modalItemTypes => _modalItemTypes;

  // Modal selections — Budget Context
  String? _modalProjectCode;
  String? get modalProjectCode => _modalProjectCode;
  BudgetLineUtilsProject? get modalSelectedProject {
    final code = _modalProjectCode;
    if (code == null) return null;
    try {
      return _modalProjects?.firstWhere((p) => p.code == code);
    } catch (_) {
      return null;
    }
  }

  int? _modalBoqHeaderPk;
  int? get modalBoqHeaderPk => _modalBoqHeaderPk;
  BudgetLineUtilsBoqHeaders? get modalSelectedBoqHeader {
    final pk = _modalBoqHeaderPk;
    if (pk == null) return null;
    try {
      return _modalBoqHeaders?.firstWhere((h) => h.pk == pk);
    } catch (_) {
      return null;
    }
  }

  int? _modalBoqItemPk;
  int? get modalBoqItemPk => _modalBoqItemPk;
  BudgetLineUtilsLineItem? get modalSelectedBoqItem {
    final pk = _modalBoqItemPk;
    if (pk == null) return null;
    try {
      return _modalBoqItems?.firstWhere((i) => i.pk == pk);
    } catch (_) {
      return null;
    }
  }

  String? _modalBudgetHeaderPk;
  String? get modalBudgetHeaderPk => _modalBudgetHeaderPk;
  BudgetLineUtilsBudgetHeader? get modalSelectedBudgetHeader {
    final pk = _modalBudgetHeaderPk;
    if (pk == null) return null;
    try {
      return _modalBudgetHeaders?.firstWhere((h) => h.pk == pk);
    } catch (_) {
      return null;
    }
  }

  int? _modalVersionPk;
  int? get modalVersionPk => _modalVersionPk;
  BudgetLineUtilsBudgetVersion? get modalSelectedVersion {
    final pk = _modalVersionPk;
    if (pk == null) return null;
    try {
      return _modalVersions?.firstWhere((v) => v.pk == pk);
    } catch (_) {
      return null;
    }
  }

  // Modal selections — Item Details
  String? _modalItemCategoryId;
  String? get modalItemCategoryId => _modalItemCategoryId;
  BudgetLineUtilsItemCategory? get modalSelectedItemCategory {
    final id = _modalItemCategoryId;
    if (id == null) return null;
    try {
      return _modalItemCategories?.firstWhere((c) => c.uuid == id);
    } catch (_) {
      return null;
    }
  }

  String? _modalItemSubCategoryId;
  String? get modalItemSubCategoryId => _modalItemSubCategoryId;
  BudgetLineUtilsItemSubCategory? get modalSelectedItemSubCategory {
    final id = _modalItemSubCategoryId;
    if (id == null) return null;
    try {
      return _modalItemSubCategories?.firstWhere((c) => c.uuid == id);
    } catch (_) {
      return null;
    }
  }

  String? _modalItemId;
  String? get modalItemId => _modalItemId;
  BudgetLineBoqItem? get modalSelectedBoqItemDetail {
    final id = _modalItemId;
    if (id == null) return null;
    try {
      return _modalBoqItemsList?.firstWhere((i) => i.uuid == id);
    } catch (_) {
      return null;
    }
  }

  // Current editing item detail (for unit pre-fill in edit mode)
  BudgetLineDetail? _editingDetail;
  DataUiStatus _editingDetailStatus = DataUiStatus.initial;
  BudgetLineDetail? get editingDetail => _editingDetail;
  DataUiStatus get editingDetailStatus => _editingDetailStatus;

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
    _editingDetailStatus = DataUiStatus.initial;
    notifyListeners();
    fetchModalUtils();
  }

  void initModalForEdit(BudgetLineListDetail item) {
    _modalItemCategoryId = item.boqItemCategory.uuid;
    _modalItemSubCategoryId = item.boqItemSubCategory.uuid;
    _modalItemId = item.boqItem.uuid;
    _editingDetail = null;
    _editingDetailStatus = DataUiStatus.initial;
    notifyListeners();
    fetchModalUtils();
    fetchEditingDetail(item.uuid);
  }

  Future<void> fetchEditingDetail(String id) async {
    _editingDetailStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final detail = await _repository.fetchBudgetLineById(id);
      _editingDetail = detail;
      _editingDetailStatus = DataUiStatus.loaded;
      notifyListeners();
    } catch (_) {
      _editingDetailStatus = DataUiStatus.error;
      notifyListeners();
    }
  }

  // ─── PERMISSIONS ─────────────────────────────────────────────────────────────
  Future<void> checkActionPermissions({
    bool? forceRefresh,
    required BuildContext context,
  }) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.update,
        ),
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.delete,
        ),
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.budgetItems,
          PermissionAction.auditViewModel,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (var result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
          break;
        case PermissionAction.update:
          _hasEditPermission = result.allowed;
          break;
        case PermissionAction.delete:
          _hasDeletePermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    notifyListeners();
  }

  // ─── FETCH UTILS ─────────────────────────────────────────────────────────────
  Future<void> fetchUtils({bool force = false}) async {
    if (!force && _utilsStatus == DataUiStatus.loading) return;

    _utilsStatus = DataUiStatus.loading;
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

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load utils',
        name: 'BudgetItemsProvider.fetchUtils.ApiException',
      );
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = describeError(e);
      notifyListeners();
    }
  }

  Future<void> fetchModalUtils() async {
    if (_modalUtilsStatus == DataUiStatus.loading || _selectedCompanyId == null) {
      return;
    }

    _modalUtilsStatus = DataUiStatus.loading;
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

      _modalUtilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _modalUtilsStatus = DataUiStatus.error;
      _modalUtilsError = e.message ?? 'Failed to load form data';
      notifyListeners();
    } catch (e) {
      _modalUtilsStatus = DataUiStatus.error;
      _modalUtilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // ─── FETCH ITEMS ─────────────────────────────────────────────────────────────
  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchItems({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<BudgetLineListDetail>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchBudgetLinesGeneric(
      companyId: _selectedCompanyId!,
      projectCode: _selectedProjectCode,
      boqHeaderPk: _selectedBoqHeaderPk?.toString(),
      boqLineItemPk: _selectedBoqItemPk?.toString(),
      budgetHeaderId: _selectedBudgetHeaderPk,
      versionId: _selectedVersionPk?.toString(),
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) _grandTotal = response.grandTotal;
    return (
      items: response.lines,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchItems();
  }

  void clearSearch() {
    _searchQuery = null;
    fetchItems();
  }

  // ─── CRUD ────────────────────────────────────────────────────────────────────
  Future<void> createBudgetItem({required Map<String, dynamic> data}) async {
    list.isSaving = true;
    try {
      await _repository.createBudgetLine(data: data);
      CustomToast.showToast(
        'Budget item created successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchItems();
    } on ApiException catch (e) {
      list.isSaving = false;
      log(
        e.message ?? 'Failed to create budget item',
        name: 'BudgetItemsProvider.createBudgetItem.ApiException',
      );
      CustomToast.showToast(
        e.message ?? 'Failed to create budget item',
        type: ToastType.error,
      );
      notifyListeners();
    } catch (_) {
      log(
        'Network error. Please check your connection and try again.',
        name: 'BudgetItemsProvider.createBudgetItem.Exception',
      );
      list.isSaving = false;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  Future<void> updateBudgetItem({
    required String id,
    required Map<String, dynamic> data,
  }) async {
    list.isSaving = true;
    try {
      await _repository.updateBudgetLine(id: id, data: data);
      CustomToast.showToast(
        'Budget item updated successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchItems(silent: true);
    } on ApiException catch (e) {
      list.isSaving = false;
      CustomToast.showToast(
        e.message ?? 'Failed to update budget item',
        type: ToastType.error,
      );
    } catch (_) {
      list.isSaving = false;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  Future<void> deleteBudgetItem({required String id}) async {
    list.isSaving = true;
    try {
      final message = await _repository.deleteBudgetLine(id: id);
      CustomToast.showToast(
        message.isNotEmpty ? message : 'Budget item deleted successfully',
        type: ToastType.success,
      );
      list.isSaving = false;
      await fetchItems(silent: true);
    } on ApiException catch (e) {
      list.isSaving = false;
      CustomToast.showToast(
        e.message ?? 'Failed to delete budget item',
        type: ToastType.error,
      );
    } catch (_) {
      list.isSaving = false;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  // ─── HISTORY ─────────────────────────────────────────────────────────────────
  Future<void> fetchHistoryById({
    required String id,
    bool force = false,
  }) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchBudgetLineHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(
        e.message ?? 'Failed to load history',
        name: 'BudgetItemsProvider.fetchHistoryById.ApiException',
      );
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'BudgetItemsProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetStateAndData() {
    _utilsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;

    _utilsError = null;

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

    list.reset();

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
