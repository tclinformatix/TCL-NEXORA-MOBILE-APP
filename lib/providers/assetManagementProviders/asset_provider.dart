import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_category_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetProvider extends ChangeNotifier {
  final AssetRepository _repository;

  AssetProvider({required AssetRepository repository}) : _repository = repository;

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
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.asset, PermissionAction.auditViewModel),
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
  DataUiStatus _assetListStatus = DataUiStatus.initial;
  DataUiStatus _modelHistoryStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  DataUiStatus _modalSubCatsStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetListStatus => _assetListStatus;
  DataUiStatus get modelHistoryStatus => _modelHistoryStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  DataUiStatus get modalSubCatsStatus => _modalSubCatsStatus;

  // Errors
  String? _utilsError;
  String? _assetListError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetListError => _assetListError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Utils data
  AssetUtilsResponse? _utils;
  List<AssetUtilsCompanyModel> _filterCompanies = const [];
  List<AssetCategoryListItem> _filterCategories = const [];
  List<UtilsCompanyLocationModel> _filterLocations = const [];
  List<UtilsProjectModel> _filterProjects = const [];
  List<UtilsEmployeeModel> _filterEmployees = const [];
  List<AssetSubCategoryDetailModel> _filterSubCategories = const [];
  List<AssetSubCategoryDetailModel> _modalSubCategories = const [];
  Map<String, dynamic> _assetStatusMap = {};
  Map<String, dynamic> _landAreaUnitsMap = {};

  AssetUtilsResponse? get utils => _utils;
  List<AssetUtilsCompanyModel> get filterCompanies => _filterCompanies;
  List<AssetCategoryListItem> get filterCategories => _filterCategories;
  List<UtilsCompanyLocationModel> get filterLocations => _filterLocations;
  List<UtilsProjectModel> get filterProjects => _filterProjects;
  List<UtilsEmployeeModel> get filterEmployees => _filterEmployees;
  List<AssetSubCategoryDetailModel> get filterSubCategories => _filterSubCategories;
  List<AssetSubCategoryDetailModel> get modalSubCategories => _modalSubCategories;
  Map<String, dynamic> get assetStatusMap => _assetStatusMap;
  Map<String, dynamic> get landAreaUnitsMap => _landAreaUnitsMap;

  // Filter selections
  String? _selectedCompanyId;
  String? _selectedCategoryId;
  String? _selectedSubCategoryId;
  String? _selectedLocationId;
  String? _selectedProjectCode;
  String? _selectedCustodianId;
  String? _selectedStatus;

  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedSubCategoryId => _selectedSubCategoryId;
  String? get selectedLocationId => _selectedLocationId;
  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedCustodianId => _selectedCustodianId;
  String? get selectedStatus => _selectedStatus;

  AssetUtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _filterCompanies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  AssetCategoryListItem? get selectedCategory {
    final id = _selectedCategoryId;
    if (id == null) return null;
    try {
      return _filterCategories.firstWhere((c) => c.id.toString() == id);
    } catch (_) {
      return null;
    }
  }

  // Asset list
  List<AssetListItem> _assets = const [];
  List<AssetListItem>? _localSearchResults;

  List<AssetListItem> get assets => _localSearchResults ?? _assets;

  // Pagination
  int? _currentPage;
  int? _totalPages;

  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchAssets(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchAssets(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchAssets(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchAssets(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchAssets(page: page);
  }

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<AssetHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<AssetHistoryByIdData>? get historyById => _historyById;

  // Utils
  Future<void> fetchUtils({String? companyId}) async {
    if (_utilsStatus == DataUiStatus.loading) return;

    _utils = null;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final targetCompanyId = companyId ?? _selectedCompanyId;
      AssetUtilsResponse utils = await _repository.fetchAssetUtils();

      _filterCompanies = utils.companies;
      _assetStatusMap = utils.assetStatusMap;
      _landAreaUnitsMap = utils.landAreaUnitsMap;

      if (targetCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
      }

      if (_selectedCompanyId != null) {
        utils = await _repository.fetchAssetUtils(companyId: _selectedCompanyId);
        _filterCategories = utils.assetCategories ?? const [];
        _filterLocations = utils.locations ?? const [];
        _filterProjects = utils.projects ?? const [];
        _filterEmployees = utils.employees ?? const [];
        _assetStatusMap = utils.assetStatusMap;
        _landAreaUnitsMap = utils.landAreaUnitsMap;
      }

      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchModalSubCategories(String categoryId) async {
    if (_selectedCompanyId == null) return;

    _modalSubCatsStatus = DataUiStatus.loading;
    _modalSubCategories = const [];
    notifyListeners();

    try {
      final utils = await _repository.fetchAssetUtils(
        companyId: _selectedCompanyId,
        categoryId: categoryId,
      );
      _modalSubCategories = utils.assetSubCategories ?? const [];
      _modalSubCatsStatus = _modalSubCategories.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load sub-categories', name: 'AssetProvider.fetchModalSubCategories');
      _modalSubCatsStatus = DataUiStatus.error;
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.fetchModalSubCategories.Exception');
      _modalSubCatsStatus = DataUiStatus.error;
      notifyListeners();
    }
  }

  // Filter selections
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedCategoryId = null;
    _selectedSubCategoryId = null;
    _selectedLocationId = null;
    _selectedProjectCode = null;
    _selectedCustodianId = null;
    _selectedStatus = null;
    _filterCategories = const [];
    _filterSubCategories = const [];
    _filterLocations = const [];
    _filterProjects = const [];
    _filterEmployees = const [];
    _assetStatusMap = {};
    notifyListeners();

    if (id == null) {
      _assets = const [];
      _assetListStatus = DataUiStatus.empty;
      notifyListeners();
      return;
    }

    _utilsStatus = DataUiStatus.loading;

    try {
      final utils = await _repository.fetchAssetUtils(companyId: id);
      _filterCategories = utils.assetCategories ?? const [];
      _filterLocations = utils.locations ?? const [];
      _filterProjects = utils.projects ?? const [];
      _filterEmployees = utils.employees ?? const [];
      _assetStatusMap = utils.assetStatusMap;
      _utils = utils;
    } catch (_) {}

    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();

    await fetchAssets();
  }

  Future<void> selectCategory(String? id) async {
    if (id == _selectedCategoryId) return;
    _selectedCategoryId = id;
    _selectedSubCategoryId = null;
    _filterSubCategories = const [];
    notifyListeners();

    if (id != null && _selectedCompanyId != null) {
      _utilsStatus = DataUiStatus.loading;

      try {
        final utils = await _repository.fetchAssetUtils(
          companyId: _selectedCompanyId,
          categoryId: id,
        );
        _filterSubCategories = utils.assetSubCategories ?? const [];
        notifyListeners();
      } catch (_) {}

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    }

    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  Future<void> selectSubCategory(String? id) async {
    if (id == _selectedSubCategoryId) return;
    _selectedSubCategoryId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  Future<void> selectLocation(String? id) async {
    if (id == _selectedLocationId) return;
    _selectedLocationId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  Future<void> selectProject(String? code) async {
    if (code == _selectedProjectCode) return;
    _selectedProjectCode = code;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  Future<void> selectCustodian(String? id) async {
    if (id == _selectedCustodianId) return;
    _selectedCustodianId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  Future<void> selectStatus(String? key) async {
    if (key == _selectedStatus) return;
    _selectedStatus = key;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssets();
  }

  // Search
  void _clearSearch() {
    _localSearchResults = null;
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;

    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchAssets();
      return;
    }

    final lower = query.toLowerCase();
    final local = _assets.where((a) {
      return a.name.toLowerCase().contains(lower) ||
          a.assetCode.toLowerCase().contains(lower) ||
          a.categoryName.toLowerCase().contains(lower) ||
          a.subCategoryName.toLowerCase().contains(lower) ||
          (a.custodian?.toLowerCase().contains(lower) ?? false) ||
          (a.currentLocation?.toLowerCase().contains(lower) ?? false);
    }).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      notifyListeners();
      return;
    }

    _localSearchResults = null;
    notifyListeners();
    await fetchAssets(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();
    if (_selectedCompanyId == null) return;
    fetchAssets();
  }

  // CRUD
  Future<void> fetchAssets({String? searchQuery, int? page}) async {
    if (_selectedCompanyId == null) return;
    if (_assetListStatus == DataUiStatus.loading) return;
    _assetListStatus = DataUiStatus.loading;
    _assetListError = null;

    try {
      final response = await _repository.fetchAssetList(
        companyId: _selectedCompanyId!,
        categoryId: _selectedCategoryId,
        subCategoryId: _selectedSubCategoryId,
        status: _selectedStatus,
        locationId: _selectedLocationId,
        projectCode: _selectedProjectCode,
        custodianId: _selectedCustodianId,
        search: searchQuery,
        page: page,
      );
      _assets = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _assetListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load assets', name: 'AssetProvider.fetchAssets.ApiException');
      _assetListStatus = DataUiStatus.error;
      _assetListError = e.message ?? 'Failed to load assets';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.fetchAssets.Exception');
      _assetListStatus = DataUiStatus.error;
      _assetListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createAsset(Map<String, dynamic> data) async {
    _assetListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.createAsset(data);
      CustomToast.showToast('Asset created successfully', type: ToastType.success);
      _assetListStatus = DataUiStatus.loaded;
      await fetchAssets();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create asset', name: 'AssetProvider.createAsset.ApiException');
      _assetListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create asset', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.createAsset.Exception');
      _assetListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteAsset(String id) async {
    _assetListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteAsset(id);
      CustomToast.showToast(message, type: ToastType.success);
      _assetListStatus = DataUiStatus.loaded;
      await fetchAssets();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset', name: 'AssetProvider.deleteAsset.ApiException');
      _assetListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete asset', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.deleteAsset.Exception');
      _assetListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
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
      final history = await _repository.fetchAssetModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? DataUiStatus.loaded : DataUiStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetProvider.fetchModelHistory.ApiException');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.fetchModelHistory.Exception');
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
      final result = await _repository.fetchAssetHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    }
    // catch (e) {
    //   log(e.toString(), name: 'AssetProvider.fetchHistoryById.Exception');
    //   _historyById = null;
    //   _historyByIdStatus = DataUiStatus.error;
    //   _historyByIdError = 'Network error. Please check your connection and try again.';
    //   notifyListeners();
    // }
  }

  void resetDataAndState() {
    _assets = const [];
    _assetListStatus = DataUiStatus.initial;
    _assetListError = null;
    _localSearchResults = null;
    _currentPage = null;
    _totalPages = null;
    _selectedCompanyId = null;
    _selectedCategoryId = null;
    _selectedSubCategoryId = null;
    _selectedLocationId = null;
    _selectedProjectCode = null;
    _selectedCustodianId = null;
    _selectedStatus = null;
    _filterCompanies = const [];
    _filterCategories = const [];
    _filterSubCategories = const [];
    _filterLocations = const [];
    _filterProjects = const [];
    _filterEmployees = const [];
    _modalSubCategories = const [];
    _assetStatusMap = {};
    _landAreaUnitsMap = {};
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _utils = null;
    _modelHistory = null;
    _modelHistoryStatus = DataUiStatus.initial;
    _modelHistoryError = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;
    _modalSubCatsStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    notifyListeners();
  }
}
