import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/assetManagementRepositories/asset_category_repository.dart';
import '../../repositories/assetManagementRepositories/asset_subcategory_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetSubCategoryProvider extends ChangeNotifier {
  final AssetSubCategoryRepository _repository;

  AssetSubCategoryProvider({required AssetSubCategoryRepository repository}) : _repository = repository;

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
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetSubCategory, PermissionAction.auditViewModel),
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
  DataUiStatus _subCategoryListStatus = DataUiStatus.initial;
  DataUiStatus _modelHistoryStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get subCategoryListStatus => _subCategoryListStatus;
  DataUiStatus get modelHistoryStatus => _modelHistoryStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _subCategoryListError;
  String? _modelHistoryError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get subCategoryListError => _subCategoryListError;
  String? get modelHistoryError => _modelHistoryError;
  String? get historyByIdError => _historyByIdError;

  // Filters
  List<UtilsCompanyModel> _filterCompanies = const [];
  List<AssetSubcategoryUtilsCategory> _filterCategories = const [];
  String? _selectedCompanyId;
  String? _selectedCategoryId;

  List<UtilsCompanyModel> get filterCompanies => _filterCompanies;
  List<AssetSubcategoryUtilsCategory> get filterCategories => _filterCategories;
  String? get selectedCompanyId => _selectedCompanyId;
  String? get selectedCategoryId => _selectedCategoryId;

  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _filterCompanies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  AssetSubcategoryUtilsCategory? get selectedCategory {
    final id = _selectedCategoryId;
    if (id == null) return null;
    try {
      return _filterCategories.firstWhere((c) => c.id.toString() == id);
    } catch (_) {
      return null;
    }
  }

  // Utils
  AssetSubcategoryUtilsResponse? _utils;
  AssetSubcategoryUtilsResponse? get utils => _utils;

  // Data
  List<AssetSubCategoryListItem> _subCategories = const [];

  // Search
  List<AssetSubCategoryListItem>? _localSearchResults;
  List<AssetSubCategoryListItem> get subCategories => _localSearchResults ?? _subCategories;

  void _clearSearch() {
    _localSearchResults = null;
  }

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;

    if (query.isEmpty) {
      _clearSearch();
      notifyListeners();
      await fetchAssetSubCategories();
      return;
    }

    final lower = query.toLowerCase();
    final local = _subCategories.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.codePrefix.toLowerCase().contains(lower) ||
          p.categoryName.toLowerCase().contains(lower) ||
          p.assetCount.toString().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localSearchResults = local;
      notifyListeners();
      return;
    }

    _localSearchResults = null;
    notifyListeners();
    await fetchAssetSubCategories(searchQuery: query);
  }

  void clearSearch() {
    _clearSearch();
    notifyListeners();
    if (_selectedCompanyId == null) return;
    fetchAssetSubCategories();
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
    await fetchAssetSubCategories(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchAssetSubCategories(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchAssetSubCategories(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchAssetSubCategories(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchAssetSubCategories(page: page);
  }

  // History
  AuditHistoryResponse? _modelHistory;
  AuditHistoryByIdResponse<AssetSubCategoryHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryResponse? get modelHistory => _modelHistory;
  AuditHistoryByIdResponse<AssetSubCategoryHistoryByIdData>? get historyById => _historyById;

  // Filter selection
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedCategoryId = null;
    _filterCategories = const [];
    notifyListeners();

    if (id == null) {
      _subCategories = const [];
      _subCategoryListStatus = DataUiStatus.empty;
      notifyListeners();
      return;
    }

    await fetchUtils(companyId: id);
    await fetchAssetSubCategories();
  }

  Future<void> selectCategory(String? id) async {
    if (id == _selectedCategoryId) return;
    _selectedCategoryId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchAssetSubCategories();
  }

  // CRUD
  Future<void> fetchAssetSubCategories({String? searchQuery, int? page}) async {
    if (_subCategoryListStatus == DataUiStatus.loading) return;
    _subCategoryListStatus = DataUiStatus.loading;
    _subCategoryListError = null;

    try {
      final response = await _repository.fetchAssetSubCategoryList(
        companyUuid: _selectedCompanyId ?? '',
        categoryId: _selectedCategoryId,
        search: searchQuery,
        page: page,
      );
      _subCategories = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _subCategoryListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load sub-categories', name: 'AssetSubCategoryProvider.fetchAssetSubCategories.ApiException');
      _subCategoryListStatus = DataUiStatus.error;
      _subCategoryListError = e.message ?? 'Failed to load sub-categories';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.fetchAssetSubCategories.Exception');
      _subCategoryListStatus = DataUiStatus.error;
      _subCategoryListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createAssetSubCategory(Map<String, dynamic> data) async {
    _subCategoryListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.createAssetSubCategory(data);
      CustomToast.showToast('Sub-category created successfully', type: ToastType.success);
      _subCategoryListStatus = DataUiStatus.loaded;
      await fetchAssetSubCategories();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create sub-category', name: 'AssetSubCategoryProvider.createAssetSubCategory.ApiException');
      _subCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create sub-category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.createAssetSubCategory.Exception');
      _subCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteAssetSubCategory(String id) async {
    _subCategoryListStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.deleteAssetSubCategory(id);
      CustomToast.showToast(message, type: ToastType.success);
      _subCategoryListStatus = DataUiStatus.loaded;
      await fetchAssetSubCategories();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete sub-category', name: 'AssetSubCategoryProvider.deleteAssetSubCategory.ApiException');
      _subCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete sub-category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.deleteAssetSubCategory.Exception');
      _subCategoryListStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // Utils
  Future<void> fetchUtils({String? companyId}) async {
    if (_utilsStatus == DataUiStatus.loading) return;

    _utils = null;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final targetCompanyId = companyId ?? _selectedCompanyId;
      AssetSubcategoryUtilsResponse utils = await _repository.fetchAssetSubCategoryUtils(null);

      _filterCompanies = utils.companies;

      if (targetCompanyId == null && _filterCompanies.isNotEmpty) {
        _selectedCompanyId = _filterCompanies.first.id;
      }

      if (_selectedCompanyId != null) {
        utils = await _repository.fetchAssetSubCategoryUtils(_selectedCompanyId);
        _filterCategories = utils.categories ?? const [];
      }

      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetSubCategoryProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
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
      final history = await _repository.fetchAssetSubCategoryHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? DataUiStatus.loaded : DataUiStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetSubCategoryProvider.fetchModelHistory.ApiException');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.fetchModelHistory.Exception');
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
      final result = await _repository.fetchAssetSubCategoryHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetSubCategoryProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetDataAndState() {
    _subCategories = const [];
    _subCategoryListStatus = DataUiStatus.initial;
    _localSearchResults = null;
    _currentPage = null;
    _totalPages = null;
    _selectedCompanyId = null;
    _selectedCategoryId = null;
    _filterCompanies = const [];
    _filterCategories = const [];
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
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    notifyListeners();
  }
}
