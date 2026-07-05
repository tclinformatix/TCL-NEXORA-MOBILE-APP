import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/assetManagementRepositories/asset_category_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetCategoryProvider extends ChangeNotifier {
  final AssetCategoryRepository _repository;

  AssetCategoryProvider({required AssetCategoryRepository repository}) : _repository = repository;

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

  Future<void> checkActionPermissions({bool? forceRefresh, required BuildContext context}) async {
    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.budgetManagement, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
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

  // Statuses
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _assetCategoryListStatus = DataUiStatus.initial;
  DataUiStatus _modelHistoryStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetCategoryListStatus => _assetCategoryListStatus;
  DataUiStatus get modelHistoryStatus => _modelHistoryStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _assetCategoryListError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetCategoryListError => _assetCategoryListError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Filters
  List<UtilsCompanyModel> _filterCompanies = const [];
  String? _selectedCompanyId;

  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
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

  selectCompany(String? id) async {
    if (id != _selectedCompanyId) {
      _selectedCompanyId = id;
      notifyListeners();
      if (id == null) {
        _assetCategories = const [];
        _assetCategoryListStatus = DataUiStatus.empty;
        notifyListeners();
        return;
      }

      await Future.wait([
        fetchUtils(),
        fetchAssetCategories(),
      ]);
    }
  }

  // Data
  List<AssetCategoryListItem> _assetCategories = const [];

  AssetCategoryUtilsResponse? _utils;
  AssetCategoryUtilsResponse? get utils => _utils;

  // Search
  List<AssetCategoryListItem>? _localSearchResults;
  List<AssetCategoryListItem> get assetCategories => _localSearchResults ?? _assetCategories;
  void _clearSearch() {
    _localSearchResults = null;
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;

    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchAssetCategories();
      return;
    }

    final lower = query.toLowerCase();
    final local = _assetCategories.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.codePrefix.toLowerCase().contains(lower) ||
          p.defaultDepreciationMethod.toLowerCase().contains(lower) ||
          p.subCategoryCount.toString().contains(lower) ||
          p.assetCount.toString().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      notifyListeners();
      return;
    }

    // No local match — fetch from API with search param
    _localSearchResults = null;
    notifyListeners();
    await fetchAssetCategories(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();

    if (_selectedCompanyId == null) return;
    fetchAssetCategories();
  }

  // Pagination
  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchAssetCategories(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchAssetCategories(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchAssetCategories(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchAssetCategories(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchAssetCategories(page: page);
  }

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<AssetCategoryHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<AssetCategoryHistoryByIdData>? get historyById => _historyById;

  // CRUD
  Future<void> fetchAssetCategories({String? searchQuery, int? page}) async {
    if (_assetCategoryListStatus == DataUiStatus.loading) return;
    _assetCategoryListStatus = DataUiStatus.loading;
    _assetCategoryListError = null;

    try {
      final response = await _repository.fetchAssetCategoryList(
        companyUuid: _selectedCompanyId ?? '',
        search: searchQuery,
        page: page,
      );
      _assetCategories = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _assetCategoryListStatus =
      response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load asset categories', name: 'AssetCategoryProvider.fetchAssetCategories.ApiException');
      _assetCategoryListStatus = DataUiStatus.error;
      _assetCategoryListError = e.message ?? 'Failed to load asset categories';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.fetchAssetCategories.Exception');
      _assetCategoryListStatus = DataUiStatus.error;
      _assetCategoryListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createAssetCategory(Map<String, dynamic> assetCategoryDetail) async {
    _assetCategoryListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.createAssetCategory(assetCategoryDetail);
      CustomToast.showToast('Asset category created successfully', type: ToastType.success);
      _assetCategoryListStatus = DataUiStatus.loaded;
      await fetchAssetCategories();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to create asset category', name: 'AssetCategoryProvider.createAssetCategory.ApiException');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create asset category', type: ToastType.error);
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.createAssetCategory.Exception');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateAssetCategory(AssetCategoryDetail assetCategoryDetail) async {
    _assetCategoryListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final data = assetCategoryDetail.toJson();
      data.remove(['id']);
      data.remove(['asset_field_requirements']);

      await _repository.updateAssetCategory(assetCategoryDetail.id.toString(), data);
      CustomToast.showToast('Asset category updated successfully', type: ToastType.success);
      _assetCategoryListStatus = DataUiStatus.loaded;
      await fetchAssetCategories();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to update asset category', name: 'AssetCategoryProvider.updateAssetCategory.ApiException');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update asset category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.updateAssetCategory.Exception');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteAssetCategory(String id) async {
    _assetCategoryListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteAssetCategory(id);
      CustomToast.showToast(
          message, type: ToastType.success);
      _assetCategoryListStatus = DataUiStatus.loaded;
      await fetchAssetCategories();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset category', name: 'AssetCategoryProvider.deleteAssetCategory.ApiException');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete asset category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.deleteAssetCategory.Exception');
      _assetCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) {
      return;
    }

    _utils = null;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      AssetCategoryUtilsResponse utils = await _repository.fetchAssetCategoryUtils(_selectedCompanyId);
      _filterCompanies = utils.companies;
      log(_filterCompanies.length.toString(), name: 'AssetCategoryProvider.fetchUtils.companiesCount');
      if (_selectedCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
        utils = await _repository.fetchAssetCategoryUtils(_selectedCompanyId);
      }
      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetCategoryProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // History
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && (_modelHistoryStatus == DataUiStatus.loading)) {
      return;
    }

    _modelHistoryStatus = DataUiStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchAssetCategoryHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? DataUiStatus.loaded : DataUiStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetCategoryProvider.fetchModelHistory.ApiException');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.fetchModelHistory.Exception');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force && (_historyByIdStatus == DataUiStatus.loading ||
        (_historyByIdStatus == DataUiStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetCategoryHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetCategoryProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  resetDataAndState() {
    _assetCategories = const [];
    _assetCategoryListStatus = DataUiStatus.initial;
    _localSearchResults = null;
    _currentPage = null;
    _totalPages = null;
    _selectedCompanyId = null;
    _filterCompanies = const [];
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _modelHistory = null;
    _modelHistoryStatus = DataUiStatus.initial;
    _modelHistoryError = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;

    notifyListeners();
  }
}