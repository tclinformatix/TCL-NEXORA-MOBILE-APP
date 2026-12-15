import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/error_message.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';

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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetListStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetListError => list.error;
  String? get historyByIdError => _historyByIdError;

  // Utils data
  AssetUtilsResponse? _utils;
  List<UtilsCompanyModel> _filterCompanies = const [];
  List<AssetCategoryListItem> _filterCategories = const [];
  List<UtilsCompanyLocationModel> _filterLocations = const [];
  List<UtilsProjectModel> _filterProjects = const [];
  List<UtilsEmployeeModel> _filterEmployees = const [];
  List<AssetSubCategoryDetailModel> _filterSubCategories = const [];
  Map<String, dynamic> _assetStatusMap = {};
  Map<String, dynamic> _landAreaUnitsMap = {};

  AssetUtilsResponse? get utils => _utils;
  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
  List<AssetCategoryListItem> get filterCategories => _filterCategories;
  List<UtilsCompanyLocationModel> get filterLocations => _filterLocations;
  List<UtilsProjectModel> get filterProjects => _filterProjects;
  List<UtilsEmployeeModel> get filterEmployees => _filterEmployees;
  List<AssetSubCategoryDetailModel> get filterSubCategories => _filterSubCategories;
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

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedCategoryId != null ? 1 : 0) +
      (_selectedSubCategoryId != null ? 1 : 0) +
      (_selectedLocationId != null ? 1 : 0) +
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedCustodianId != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0);
  String? get selectedSubCategoryId => _selectedSubCategoryId;
  String? get selectedLocationId => _selectedLocationId;
  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedCustodianId => _selectedCustodianId;
  String? get selectedStatus => _selectedStatus;

  UtilsCompanyModel? get selectedCompany {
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

  late final list = PagedList<AssetListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load assets',
  );
  String? _searchQuery;

  List<AssetListItem> get assets => list.items;

  // History
  AuditHistoryByIdResponse<AssetHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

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

  Future<AssetUtilsResponse> fetchUtilsForModal(String companyId, {String? categoryId}) {
    return _repository.fetchAssetUtils(companyId: companyId, categoryId: categoryId);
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
      list.reset();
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

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchAssets();
  }

  void clearSearch() => handleSearch('');

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchAssets({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchAssetList(
      companyId: _selectedCompanyId!,
      categoryId: _selectedCategoryId,
      subCategoryId: _selectedSubCategoryId,
      status: _selectedStatus,
      locationId: _selectedLocationId,
      projectCode: _selectedProjectCode,
      custodianId: _selectedCustodianId,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<void> createAsset(Map<String, dynamic> data) async {
    list.isSaving = true;

    try {
      await _repository.createAsset(data);
      CustomToast.showToast('Asset created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchAssets(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create asset', name: 'AssetProvider.createAsset.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create asset', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.createAsset.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteAsset(String id) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteAsset(id);
      CustomToast.showToast(message, type: ToastType.success);
      list.isSaving = false;
      await fetchAssets(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset', name: 'AssetProvider.deleteAsset.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete asset', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.deleteAsset.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  // History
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
    } catch (e) {
      log(e.toString(), name: 'AssetProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = describeError(e);
      notifyListeners();
    }
  }

  void resetDataAndState() {
    list.reset();
    _searchQuery = null;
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
    _assetStatusMap = {};
    _landAreaUnitsMap = {};
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _utils = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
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
