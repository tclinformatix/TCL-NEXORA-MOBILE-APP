import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:cupertino_ui/cupertino_ui.dart';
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
import '../common/paged_list.dart';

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
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetCategoryListStatus => list.status;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;

  // Errors
  String? _utilsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetCategoryListError => list.error;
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
        list.reset();
        notifyListeners();
        return;
      }

      await Future.wait([
        fetchUtils(),
        fetchAssetCategories(),
      ]);
    }
  }

  late final list = PagedList<AssetCategoryListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load asset categories',
  );
  String? _searchQuery;

  AssetCategoryUtilsResponse? _utils;
  AssetCategoryUtilsResponse? get utils => _utils;

  List<AssetCategoryListItem> get assetCategories => list.items;

  Future<void> handleSearch(String query) async {
    if (_selectedCompanyId == null) return;
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchAssetCategories();
  }

  void clearSearch() => handleSearch('');

  // History
  AuditHistoryByIdResponse<AssetCategoryHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;

  AuditHistoryByIdResponse<AssetCategoryHistoryByIdData>? get historyById => _historyById;

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchAssetCategories({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetCategoryListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchAssetCategoryList(
      companyUuid: _selectedCompanyId ?? '',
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

  Future<void> createAssetCategory(Map<String, dynamic> assetCategoryDetail) async {
    list.isSaving = true;

    try {
      await _repository.createAssetCategory(assetCategoryDetail);
      CustomToast.showToast('Asset category created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchAssetCategories(silent: true);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to create asset category', name: 'AssetCategoryProvider.createAssetCategory.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create asset category', type: ToastType.error);
    }
    catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.createAssetCategory.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> updateAssetCategory(AssetCategoryDetail assetCategoryDetail) async {
    list.isSaving = true;

    try {
      final data = assetCategoryDetail.toJson();
      data.remove(['id']);
      data.remove(['asset_field_requirements']);

      await _repository.updateAssetCategory(assetCategoryDetail.id.toString(), data);
      CustomToast.showToast('Asset category updated successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchAssetCategories(silent: true);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to update asset category', name: 'AssetCategoryProvider.updateAssetCategory.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to update asset category', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.updateAssetCategory.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteAssetCategory(String id) async {
    list.isSaving = true;

    try {
      final message = await _repository.deleteAssetCategory(id);
      CustomToast.showToast(
          message, type: ToastType.success);
      list.isSaving = false;
      await fetchAssetCategories(silent: true);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset category', name: 'AssetCategoryProvider.deleteAssetCategory.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete asset category', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetCategoryProvider.deleteAssetCategory.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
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
    list.reset();
    _searchQuery = null;
    _selectedCompanyId = null;
    _filterCompanies = const [];
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryByIdId = null;

    notifyListeners();
  }
}
