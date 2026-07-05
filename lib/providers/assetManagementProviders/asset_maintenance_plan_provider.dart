import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetMaintenancePlanProvider extends ChangeNotifier {
  final AssetMaintenancePlanRepository _repository;

  AssetMaintenancePlanProvider({required AssetMaintenancePlanRepository repository})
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

  Future<void> checkActionPermissions(
      {bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.view),
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.create),
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.update),
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.delete),
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.auditView),
        PermissionCheckRequest(
            PermissionFeature.assetMaintenancePlan, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (final result in results) {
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

  // Utils state
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  Map<String, String> _statuses = const {};
  List<UtilsCompanyModel> _companies = const [];
  List<AssetMaintenancePlanUtilsAsset> _assets = const [];

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  Map<String, String> get statuses => _statuses;
  List<UtilsCompanyModel> get companies => _companies;
  List<AssetMaintenancePlanUtilsAsset> get assets => _assets;

  // Filter selections
  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedStatus;
  bool? _selectedActive; // null = all, true = active only, false = inactive only

  String? get selectedCompanyId => _selectedCompanyId;
  int? get selectedAssetId => _selectedAssetId;
  String? get selectedStatus => _selectedStatus;
  bool? get selectedActive => _selectedActive;

  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  // List state
  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<AssetMaintenancePlanListItem> _items = const [];
  List<AssetMaintenancePlanListItem>? _localSearchResults;
  int? _currentPage;
  int? _totalPages;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<AssetMaintenancePlanListItem> get items => _localSearchResults ?? _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // History state
  DataUiStatus _modelHistoryStatus = DataUiStatus.initial;
  String? _modelHistoryError;
  AuditHistoryResponse? _modelHistory;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? _historyById;
  String? _lastHistoryByIdId;

  DataUiStatus get modelHistoryStatus => _modelHistoryStatus;
  String? get modelHistoryError => _modelHistoryError;
  AuditHistoryResponse? get modelHistory => _modelHistory;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? get historyById =>
      _historyById;

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      if (_selectedCompanyId != null) {
        final withData = await _repository.fetchUtils(companyId: _selectedCompanyId);
        _assets = withData.assets;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils',
          name: 'AssetMaintenancePlanProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetMaintenancePlanUtils> fetchUtilsForModal({String? companyId}) {
    return _repository.fetchUtils(companyId: companyId);
  }

  Future<AssetMaintenancePlanDetail> fetchDetailById(int pk) {
    return _repository.fetchById(pk.toString());
  }

  // Filter selections
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedAssetId = null;
    _assets = const [];
    notifyListeners();

    if (id == null) {
      _items = const [];
      _listStatus = DataUiStatus.empty;
      notifyListeners();
      return;
    }

    _utilsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils(companyId: id);
      _assets = utils.assets;
    } catch (_) {}

    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchList();
  }

  Future<void> selectAsset(int? id) async {
    if (id == _selectedAssetId) return;
    _selectedAssetId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectActive(bool? active) async {
    if (active == _selectedActive) return;
    _selectedActive = active;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  // Pagination
  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchList(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchList(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchList(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchList(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchList(page: page);
  }

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _localSearchResults = null;
      notifyListeners();
      await fetchList();
      return;
    }
    final lower = query.toLowerCase();
    final local = _items
        .where((item) =>
            item.name.toLowerCase().contains(lower) ||
            item.assetCode.toLowerCase().contains(lower))
        .toList();
    if (local.isNotEmpty) {
      _localSearchResults = local;
      notifyListeners();
      return;
    }
    _localSearchResults = null;
    notifyListeners();
    await fetchList(searchQuery: query);
  }

  void clearSearch() {
    _localSearchResults = null;
    notifyListeners();
  }

  // CRUD
  Future<void> fetchList({int? page, String? searchQuery}) async {
    if (_selectedCompanyId == null) return;
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;

    try {
      final response = await _repository.fetchList(
        companyId: _selectedCompanyId,
        assetId: _selectedAssetId,
        status: _selectedStatus,
        active: _selectedActive,
        search: searchQuery,
        page: page,
      );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load maintenance plans',
          name: 'AssetMaintenancePlanProvider.fetchList.ApiException');
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load maintenance plans';
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.fetchList.Exception');
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createPlan(Map<String, dynamic> data) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.create(data);
      CustomToast.showToast('Maintenance plan created successfully',
          type: ToastType.success);
      _listStatus = DataUiStatus.loaded;
      await fetchList();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create maintenance plan',
          name: 'AssetMaintenancePlanProvider.createPlan.ApiException');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(
          e.message ?? 'Failed to create maintenance plan',
          type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.createPlan.Exception');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      notifyListeners();
    }
  }

  Future<AssetMaintenancePlanDetail?> updatePlan(
      String pk, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.update(pk, data);
      CustomToast.showToast('Maintenance plan updated successfully',
          type: ToastType.success);
      await fetchList();
      return updated;
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update maintenance plan',
          name: 'AssetMaintenancePlanProvider.updatePlan.ApiException');
      CustomToast.showToast(
          e.message ?? 'Failed to update maintenance plan',
          type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.updatePlan.Exception');
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      return null;
    }
  }

  Future<void> deletePlan(String pk) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _listStatus = DataUiStatus.loaded;
      await fetchList();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete maintenance plan',
          name: 'AssetMaintenancePlanProvider.deletePlan.ApiException');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(
          e.message ?? 'Failed to delete maintenance plan',
          type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.deletePlan.Exception');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(
          'Network error. Please check your connection and try again.',
          type: ToastType.error);
      notifyListeners();
    }
  }

  // History
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && _modelHistoryStatus == DataUiStatus.loading) return;
    _modelHistoryStatus = DataUiStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchModelHistory();
      _modelHistory = history;
      _modelHistoryStatus =
          history.history.isNotEmpty ? DataUiStatus.loaded : DataUiStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history',
          name: 'AssetMaintenancePlanProvider.fetchModelHistory.ApiException');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.fetchModelHistory.Exception');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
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
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus =
          result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history',
          name: 'AssetMaintenancePlanProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(),
          name: 'AssetMaintenancePlanProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _statuses = const {};
    _companies = const [];
    _assets = const [];
    _selectedCompanyId = null;
    _selectedAssetId = null;
    _selectedStatus = null;
    _selectedActive = null;
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _items = const [];
    _localSearchResults = null;
    _currentPage = null;
    _totalPages = null;
    _modelHistoryStatus = DataUiStatus.initial;
    _modelHistoryError = null;
    _modelHistory = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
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
