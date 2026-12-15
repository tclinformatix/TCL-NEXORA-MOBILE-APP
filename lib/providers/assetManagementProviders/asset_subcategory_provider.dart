import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../models/utils_company_model.dart';
import '../../repositories/assetManagementRepositories/asset_subcategory_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';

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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get subCategoryListStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get subCategoryListError => list.error;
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

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedCategoryId != null ? 1 : 0);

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

  late final list = PagedList<AssetSubCategoryListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load sub-categories',
  );
  String? _searchQuery;

  List<AssetSubCategoryListItem> get subCategories => list.items;

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchAssetSubCategories();
  }

  void clearSearch() => handleSearch('');

  // History
  AuditHistoryByIdResponse<AssetSubCategoryHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<AssetSubCategoryHistoryByIdData>? get historyById => _historyById;

  // Filter selection
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedCategoryId = null;
    _filterCategories = const [];
    notifyListeners();

    if (id == null) {
      list.reset();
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

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchAssetSubCategories({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetSubCategoryListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchAssetSubCategoryList(
      companyUuid: _selectedCompanyId ?? '',
      categoryId: _selectedCategoryId,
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

  Future<void> createAssetSubCategory(Map<String, dynamic> data) async {
    list.isSaving = true;

    try {
      await _repository.createAssetSubCategory(data);
      CustomToast.showToast('Sub-category created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchAssetSubCategories(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create sub-category', name: 'AssetSubCategoryProvider.createAssetSubCategory.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create sub-category', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.createAssetSubCategory.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteAssetSubCategory(String id) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteAssetSubCategory(id);
      CustomToast.showToast(message, type: ToastType.success);
      list.isSaving = false;
      await fetchAssetSubCategories(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete sub-category', name: 'AssetSubCategoryProvider.deleteAssetSubCategory.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete sub-category', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryProvider.deleteAssetSubCategory.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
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
    list.reset();
    _searchQuery = null;
    _selectedCompanyId = null;
    _selectedCategoryId = null;
    _filterCompanies = const [];
    _filterCategories = const [];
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
