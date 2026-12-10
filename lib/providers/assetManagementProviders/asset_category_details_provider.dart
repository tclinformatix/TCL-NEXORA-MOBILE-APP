import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/models/assetManagement/asset_category_models.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_models.dart';
import '../../models/assetManagement/asset_subcategory_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_category_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetCategoryDetailsProvider extends ChangeNotifier {
  final AssetCategoryRepository _repository;

  AssetCategoryDetailsProvider({required AssetCategoryRepository repository}) : _repository = repository;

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
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetCategory, PermissionAction.auditViewModel),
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
  DataUiStatus _assetCategoryDetailsStatus = DataUiStatus.initial;
  DataUiStatus _assetFieldRequirementHistoryStatus = DataUiStatus.initial;
  DataUiStatus _assetCategorySubCategoriesStatus = DataUiStatus.initial;
  DataUiStatus _assetCategoryAssetsStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetCategoryDetailsStatus => _assetCategoryDetailsStatus;
  DataUiStatus get assetFieldRequirementHistoryStatus => _assetFieldRequirementHistoryStatus;
  DataUiStatus get assetCategorySubCategoriesStatus => _assetCategorySubCategoriesStatus;
  DataUiStatus get assetCategoryAssetsStatus => _assetCategoryAssetsStatus;


  // Errors
  String? _utilsError;
  String? _assetCategoryDetailsError;
  String? _assetFieldRequirementHistoryStatusError;
  String? _assetCategorySubCategoriesError;
  String? _assetCategoryAssetsError;

  String? get utilsError => _utilsError;
  String? get assetCategoryDetailsError => _assetCategoryDetailsError;
  String? get assetFieldRequirementHistoryStatusError => _assetFieldRequirementHistoryStatusError;
  String? get assetCategorySubCategoriesError => _assetCategorySubCategoriesError;
  String? get assetCategoryAssetsError => _assetCategoryAssetsError;

  // Data
  AssetCategoryUtilsResponse? _utils;
  AssetCategoryUtilsResponse? get utils => _utils;

  String? _companyId;
  String? get getCompanyId => _companyId;
  set setCompanyId(String? value) {
    _companyId = value;
    notifyListeners();
  }

  AssetCategoryDetail? _assetCategoryDetails;
  AssetCategoryDetail? get assetCategoryDetails => _assetCategoryDetails;
  List<AssetSubCategoryListItem> _assetCategorySubCategories = const [];
  List<AssetListItem> _assetCategoryAssets = const [];

  // Search
  List<AssetSubCategoryListItem>? _localSubCategorySearchResults;
  List<AssetSubCategoryListItem> get assetCategorySubCategories => _localSubCategorySearchResults ?? _assetCategorySubCategories;
  void _clearSubCategorySearch() {
    _localSubCategorySearchResults = null;
  }

  Future<void> handleSubCategorySearch(String query) async {
    if (_companyId == null) return;

    if (query.isEmpty) {
      _clearSubCategorySearch();
      notifyListeners();
      await fetchAssetCategorySubCategories();
      return;
    }

    final lower = query.toLowerCase();
    final local = _assetCategorySubCategories.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.codePrefix.toLowerCase().contains(lower) ||
          p.categoryName .toLowerCase().contains(lower) ||
          p.assetCount.toString().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localSubCategorySearchResults = local;
      notifyListeners();
      return;
    }

    // No local match — fetch from API with search param
    _localSubCategorySearchResults = null;
    notifyListeners();
    await fetchAssetCategorySubCategories(searchQuery: query);
  }

  void clearSubCategorySearch() {
    _clearSubCategorySearch();
    notifyListeners();

    fetchAssetCategorySubCategories();
  }

  List<AssetListItem>? _localCategoryAssetsSearchResults;
  List<AssetListItem> get assetCategoryAssets => _localCategoryAssetsSearchResults ?? _assetCategoryAssets;
  void _clearAssetCategoryAssetsSearch() {
    _localCategoryAssetsSearchResults = null;
  }

  Future<void> handleAssetCategoryAssetsSearch(String query) async {
    if (query.isEmpty) {
      _clearAssetCategoryAssetsSearch();
      notifyListeners();
      await fetchAssetCategoryAssets();
      return;
    }

    final lower = query.toLowerCase();
    final local = _assetCategorySubCategories.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.codePrefix.toLowerCase().contains(lower) ||
          p.categoryName .toLowerCase().contains(lower) ||
          p.assetCount.toString().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localSubCategorySearchResults = local;
      notifyListeners();
      return;
    }

    // No local match — fetch from API with search param
    _localSubCategorySearchResults = null;
    notifyListeners();
    await fetchAssetCategoryAssets(searchQuery: query);
  }

  void clearCategoryAssetsSearch() {
    _clearAssetCategoryAssetsSearch();
    notifyListeners();

    fetchAssetCategoryAssets();
  }

  // Sub Category Pagination
  int? _currentPageSubCat;
  int? _totalPagesSubCat;
  int _pageSizeSubCat = 20;

  int? get currentPageSubCat => _currentPageSubCat;
  int? get totalPagesSubCat => _totalPagesSubCat;
  int get pageSizeSubCat => _pageSizeSubCat;

  bool get canGoPreviousSubCat => _currentPageSubCat != null && _currentPageSubCat! > 1;
  bool get canGoNextSubCat =>
      _currentPageSubCat != null && _totalPagesSubCat != null && _currentPageSubCat! < _totalPagesSubCat!;

  Future<void> goToFirstPageSubCat() async {
    if (_currentPageSubCat == 1) return;
    await fetchAssetCategorySubCategories(page: 1);
  }

  Future<void> goToPreviousPageSubCat() async {
    if (!canGoPreviousSubCat) return;
    await fetchAssetCategorySubCategories(page: _currentPageSubCat! - 1);
  }

  Future<void> goToNextPageSubCat() async {
    if (!canGoNextSubCat) return;
    await fetchAssetCategorySubCategories(page: _currentPageSubCat! + 1);
  }

  Future<void> goToLastPageSubCat() async {
    if (_currentPageSubCat == _totalPagesSubCat) return;
    await fetchAssetCategorySubCategories(page: _totalPagesSubCat);
  }

  Future<void> jumpToPageSubCat(int page) async {
    if (_totalPagesSubCat == null || page < 1 || page > _totalPagesSubCat!) return;
    await fetchAssetCategorySubCategories(page: page);
  }

  Future<void> changePageSizeSubCat(int pageSize) async {
    if (_pageSizeSubCat == pageSize) return;
    _pageSizeSubCat = pageSize;
    notifyListeners();
    await fetchAssetCategorySubCategories(page: 1);
  }

  // Assets Pagination
  int? _currentPageAssets;
  int? _totalPagesAssets;
  int _pageSizeAssets = 20;

  int? get currentPageAssets => _currentPageAssets;
  int? get totalPagesAssets => _totalPagesAssets;
  int get pageSizeAssets => _pageSizeAssets;

  bool get canGoPreviousAssets => _currentPageAssets != null && _currentPageAssets! > 1;
  bool get canGoNextAssets =>
      _currentPageAssets != null && _totalPagesAssets != null && _currentPageAssets! < _totalPagesAssets!;

  Future<void> goToFirstPageAssets() async {
    if (_currentPageAssets == 1) return;
    await fetchAssetCategoryAssets(page: 1);
  }

  Future<void> goToPreviousPageAssets() async {
    if (!canGoPreviousAssets) return;
    await fetchAssetCategoryAssets(page: _currentPageAssets! - 1);
  }

  Future<void> goToNextPageAssets() async {
    if (!canGoNextAssets) return;
    await fetchAssetCategoryAssets(page: _currentPageAssets! + 1);
  }

  Future<void> goToLastPageAssets() async {
    if (_currentPageAssets == _totalPagesAssets) return;
    await fetchAssetCategoryAssets(page: _totalPagesAssets);
  }

  Future<void> jumpToPageAssets(int page) async {
    if (_totalPagesAssets == null || page < 1 || page > _totalPagesAssets!) return;
    await fetchAssetCategoryAssets(page: page);
  }

  Future<void> changePageSizeAssets(int pageSize) async {
    if (_pageSizeAssets == pageSize) return;
    _pageSizeAssets = pageSize;
    notifyListeners();
    await fetchAssetCategoryAssets(page: 1);
  }

  // History
  AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>? _fieldReqHistory;
  String? _lastFieldReqHistoryByIdId;

  AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>? get fieldReqHistory => _fieldReqHistory;

  // CRUD
  Future<void> fetchAssetCategoryDetails({required String id, bool? force = false}) async {
    if (_assetCategoryDetailsStatus == DataUiStatus.loading && force == false) {
      return;
    }

    _assetCategoryDetailsStatus = DataUiStatus.loading;
    _assetCategoryDetailsError = null;
    _assetCategoryDetails = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetCategoryById(id);
      _assetCategoryDetails = result;
      _companyId = result.companyUuid;
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load asset category details', name: 'AssetCategoryDetailsProvider.fetchAssetCategoryDetails.ApiException');
      _assetCategoryDetailsStatus = DataUiStatus.error;
      _assetCategoryDetailsError = e.message ?? 'Failed to load asset category details';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.fetchAssetCategoryDetails.Exception');
      _assetCategoryDetailsStatus = DataUiStatus.error;
      _assetCategoryDetailsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchAssetCategorySubCategories({String? searchQuery, int? page}) async {
    if (_assetCategorySubCategoriesStatus == DataUiStatus.loading || _companyId == null) {
      return;
    }
    _assetCategorySubCategoriesStatus = DataUiStatus.loading;
    _assetCategorySubCategoriesError = null;
    notifyListeners();
    
    try {
      final result = await _repository.fetchAssetSubCategoryList(
        categoryId: _assetCategoryDetails!.id.toString(),
        companyUuid: _companyId!,
        search: searchQuery,
        page: page,
        pageSize: _pageSizeSubCat,
      );
      _assetCategorySubCategories = result.results;
      _currentPageSubCat = result.currentPage;
      _totalPagesSubCat = result.totalPages;
      _assetCategorySubCategoriesStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load asset category sub categories', name: 'AssetCategoryDetailsProvider.fetchAssetCategorySubCategories.ApiException');
      _assetCategorySubCategoriesStatus = DataUiStatus.error;
      _assetCategorySubCategoriesError = e.message ?? 'Failed to load asset category sub categories';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.fetchAssetCategorySubCategories.Exception');
      _assetCategorySubCategoriesStatus = DataUiStatus.error;
      _assetCategorySubCategoriesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }
  
  Future<void> fetchAssetCategoryAssets({String? searchQuery, int? page}) async {
    if (_assetCategoryAssetsStatus == DataUiStatus.loading || _companyId == null) {
      return;
    }
    _assetCategoryAssetsStatus = DataUiStatus.loading;
    _assetCategoryAssetsError = null;
    notifyListeners();
    
    try {
      final result = await _repository.fetchAssetList(
        categoryId: _assetCategoryDetails!.id.toString(),
        companyUuid: _companyId!,
        search: searchQuery,
        page: page,
        pageSize: _pageSizeAssets,
      );
      _assetCategoryAssets = result.results;
      _currentPageAssets = result.currentPage;
      _totalPagesAssets = result.totalPages;
      _assetCategoryAssetsStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load asset category assets', name: 'AssetCategoryDetailsProvider.fetchAssetCategoryAssets.ApiException');
      _assetCategoryAssetsStatus = DataUiStatus.error;
      _assetCategoryAssetsError = e.message ?? 'Failed to load asset category assets';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.fetchAssetCategoryAssets.Exception');
      _assetCategoryAssetsStatus = DataUiStatus.error;
      _assetCategoryAssetsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateAssetCategory(String categoryId, Map<String, dynamic> data) async {
    _assetCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.updateAssetCategory(categoryId, data);
      CustomToast.showToast('Asset category updated successfully', type: ToastType.success);
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchAssetCategoryDetails(id: categoryId);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to update asset category', name: 'AssetCategoryDetailsProvider.updateAssetCategory.ApiException');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update asset category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.updateAssetCategory.Exception');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> assetCategorySetFieldRequirement(String categoryPk, Map<String, dynamic> data) async {
    _assetCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _repository.setAssetFieldRequirement(categoryPk, data);
      CustomToast.showToast('Asset field requirement updated successfully', type: ToastType.success);
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchAssetCategoryDetails(id: categoryPk);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to set asset category field requirement', name: 'AssetCategoryDetailsProvider.assetCategorySetFieldRequirement.ApiException');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to set asset category field requirement', type: ToastType.error);
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.assetCategorySetFieldRequirement.Exception');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> assetCategoryUpdateFieldRequirement(String categoryPk, String fieldPk, Map<String, dynamic> data) async {
    _assetCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _repository.updateAssetFieldRequirement(categoryPk, fieldPk, data);
      CustomToast.showToast('Asset field requirement updated successfully', type: ToastType.success);
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchAssetCategoryDetails(id: categoryPk);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to update asset category field requirement', name: 'AssetCategoryDetailsProvider.assetCategoryUpdateFieldRequirement.ApiException');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update asset category field requirement', type: ToastType.error);
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.assetCategoryUpdateFieldRequirement.Exception');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteAssetCategoryFieldRequirement(String categoryPk, String fieldPk) async {
    _assetCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.deleteAssetFieldRequirement(categoryPk, fieldPk);
      CustomToast.showToast('Asset field requirement deleted successfully', type: ToastType.success);
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchAssetCategoryDetails(id: categoryPk);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset category field requirement', name: 'AssetCategoryDetailsProvider.deleteAssetCategoryFieldRequirement.ApiException');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete asset category field requirement', type: ToastType.error);
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.deleteAssetCategoryFieldRequirement.Exception');
      _assetCategoryDetailsStatus = DataUiStatus.loaded;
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
      AssetCategoryUtilsResponse utils = await _repository.fetchAssetCategoryUtils(_companyId);

      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetCategoryDetailsProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // History

  Future<void> fetchAssetFieldRequirementHistory({required String categoryId, required String id, bool force = false}) async {
    if (!force && (_assetFieldRequirementHistoryStatus == DataUiStatus.loading ||
        (_assetFieldRequirementHistoryStatus == DataUiStatus.loaded && _lastFieldReqHistoryByIdId == id))) {
      return;
    }

    _lastFieldReqHistoryByIdId = id;
    _assetFieldRequirementHistoryStatus = DataUiStatus.loading;
    _assetFieldRequirementHistoryStatusError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetCategoryFieldRequirementHistoryById(categoryId,id);
      _fieldReqHistory = result;
      _assetFieldRequirementHistoryStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetCategoryDetailsProvider.fetchHistoryById.ApiException');
      _fieldReqHistory = null;
      _assetFieldRequirementHistoryStatus = DataUiStatus.error;
      _assetFieldRequirementHistoryStatusError = e.message ?? 'Failed to load history';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryDetailsProvider.fetchHistoryById.Exception');
      _fieldReqHistory = null;
      _assetFieldRequirementHistoryStatus = DataUiStatus.error;
      _assetFieldRequirementHistoryStatusError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetDataAndState() {
    _companyId = null;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    _utilsStatus = DataUiStatus.initial;
    _assetCategoryDetailsStatus = DataUiStatus.initial;
    _assetFieldRequirementHistoryStatus = DataUiStatus.initial;
    _assetCategorySubCategoriesStatus = DataUiStatus.initial;
    _assetCategoryAssetsStatus = DataUiStatus.initial;

    _utilsError = null;
    _assetCategoryDetailsError = null;
    _assetFieldRequirementHistoryStatusError = null;
    _assetCategorySubCategoriesError = null;
    _assetCategoryAssetsError = null;

    _assetCategoryDetails = null;
    _assetCategorySubCategories = [];
    _assetCategoryAssets = [];
    _utils = null;

    _localSubCategorySearchResults = null;
    _localCategoryAssetsSearchResults = null;

    _currentPageSubCat = null;
    _totalPagesSubCat = null;

    _currentPageAssets = null;
    _totalPagesAssets = null;

    _fieldReqHistory = null;
    _lastFieldReqHistoryByIdId = null;

    notifyListeners();
  }
}
