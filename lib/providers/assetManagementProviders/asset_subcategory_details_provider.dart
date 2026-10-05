import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:nexora/models/assetManagement/asset_subcategory_models.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_category_models.dart';
import '../../models/assetManagement/asset_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/assetManagementRepositories/asset_subcategory_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetSubCategoryDetailsProvider extends ChangeNotifier {
  final AssetSubCategoryRepository _repository;

  AssetSubCategoryDetailsProvider({required AssetSubCategoryRepository repository}) : _repository = repository;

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
  DataUiStatus _subCategoryDetailsStatus = DataUiStatus.initial;
  DataUiStatus _fieldReqHistoryStatus = DataUiStatus.initial;
  DataUiStatus _subCategoryAssetsStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get subCategoryDetailsStatus => _subCategoryDetailsStatus;
  DataUiStatus get fieldReqHistoryStatus => _fieldReqHistoryStatus;
  DataUiStatus get subCategoryAssetsStatus => _subCategoryAssetsStatus;

  // Errors
  String? _utilsError;
  String? _subCategoryDetailsError;
  String? _fieldReqHistoryError;
  String? _subCategoryAssetsError;

  String? get utilsError => _utilsError;
  String? get subCategoryDetailsError => _subCategoryDetailsError;
  String? get fieldReqHistoryError => _fieldReqHistoryError;
  String? get subCategoryAssetsError => _subCategoryAssetsError;

  // Data
  String? _companyId;
  String? get companyId => _companyId;

  AssetSubcategoryUtilsResponse? _utils;
  AssetSubcategoryUtilsResponse? get utils => _utils;

  AssetSubCategoryDetailModel? _subCategoryDetails;
  AssetSubCategoryDetailModel? get subCategoryDetails => _subCategoryDetails;

  List<AssetListItem> _assets = const [];

  // Assets search
  List<AssetListItem>? _localAssetsSearchResults;
  List<AssetListItem> get assets => _localAssetsSearchResults ?? _assets;

  void _clearAssetsSearch() {
    _localAssetsSearchResults = null;
  }

  Future<void> handleAssetsSearch(String query) async {
    if (query.isEmpty) {
      _clearAssetsSearch();
      notifyListeners();
      await fetchSubCategoryAssets();
      return;
    }

    final lower = query.toLowerCase();
    final local = _assets.where((p) {
      return p.name.toLowerCase().contains(lower) ||
          p.assetCode.toLowerCase().contains(lower) ||
          p.status.toLowerCase().contains(lower);
    }).toList();

    if (local.isNotEmpty) {
      _localAssetsSearchResults = local;
      notifyListeners();
      return;
    }

    _localAssetsSearchResults = null;
    notifyListeners();
    await fetchSubCategoryAssets(searchQuery: query);
  }

  void clearAssetsSearch() {
    _clearAssetsSearch();
    notifyListeners();
    fetchSubCategoryAssets();
  }

  // Assets pagination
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
    await fetchSubCategoryAssets(page: 1);
  }

  Future<void> goToPreviousPageAssets() async {
    if (!canGoPreviousAssets) return;
    await fetchSubCategoryAssets(page: _currentPageAssets! - 1);
  }

  Future<void> goToNextPageAssets() async {
    if (!canGoNextAssets) return;
    await fetchSubCategoryAssets(page: _currentPageAssets! + 1);
  }

  Future<void> goToLastPageAssets() async {
    if (_currentPageAssets == _totalPagesAssets) return;
    await fetchSubCategoryAssets(page: _totalPagesAssets);
  }

  Future<void> jumpToPageAssets(int page) async {
    if (_totalPagesAssets == null || page < 1 || page > _totalPagesAssets!) return;
    await fetchSubCategoryAssets(page: page);
  }

  Future<void> changePageSizeAssets(int pageSize) async {
    if (_pageSizeAssets == pageSize) return;
    _pageSizeAssets = pageSize;
    notifyListeners();
    await fetchSubCategoryAssets(page: 1);
  }

  // History
  AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>? _fieldReqHistory;
  String? _lastFieldReqHistoryId;

  AuditHistoryByIdResponse<AssetCategoryFieldRequirementHistoryData>? get fieldReqHistory => _fieldReqHistory;

  // CRUD
  Future<void> fetchSubCategoryDetails({required String id, bool force = false}) async {
    if (_subCategoryDetailsStatus == DataUiStatus.loading && !force) return;

    _subCategoryDetailsStatus = DataUiStatus.loading;
    _subCategoryDetailsError = null;
    _subCategoryDetails = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetSubCategoryById(id);
      _subCategoryDetails = result;
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load sub-category details', name: 'AssetSubCategoryDetailsProvider.fetchSubCategoryDetails.ApiException');
      _subCategoryDetailsStatus = DataUiStatus.error;
      _subCategoryDetailsError = e.message ?? 'Failed to load sub-category details';
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.fetchSubCategoryDetails.Exception');
      _subCategoryDetailsStatus = DataUiStatus.error;
      _subCategoryDetailsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchSubCategoryAssets({String? searchQuery, int? page}) async {
    if (_subCategoryAssetsStatus == DataUiStatus.loading || _companyId == null || _subCategoryDetails == null) return;

    _subCategoryAssetsStatus = DataUiStatus.loading;
    _subCategoryAssetsError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetsBySubCategory(
        companyUuid: _companyId!,
        subCategoryId: _subCategoryDetails!.id.toString(),
        search: searchQuery,
        page: page,
        pageSize: _pageSizeAssets,
      );
      _assets = result.results;
      _currentPageAssets = result.currentPage;
      _totalPagesAssets = result.totalPages;
      _subCategoryAssetsStatus = result.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load assets', name: 'AssetSubCategoryDetailsProvider.fetchSubCategoryAssets.ApiException');
      _subCategoryAssetsStatus = DataUiStatus.error;
      _subCategoryAssetsError = e.message ?? 'Failed to load assets';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.fetchSubCategoryAssets.Exception');
      _subCategoryAssetsStatus = DataUiStatus.error;
      _subCategoryAssetsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateSubCategory(String pk, Map<String, dynamic> data) async {
    _subCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.updateAssetSubCategory(pk, data);
      CustomToast.showToast('Sub-category updated successfully', type: ToastType.success);
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchSubCategoryDetails(id: pk, force: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update sub-category', name: 'AssetSubCategoryDetailsProvider.updateSubCategory.ApiException');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update sub-category', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.updateSubCategory.Exception');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> setFieldRequirement(String subCategoryPk, Map<String, dynamic> data) async {
    _subCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.setAssetSubCategoryFieldRequirement(subCategoryPk, data);
      CustomToast.showToast('Field requirement set successfully', type: ToastType.success);
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchSubCategoryDetails(id: subCategoryPk, force: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to set field requirement', name: 'AssetSubCategoryDetailsProvider.setFieldRequirement.ApiException');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to set field requirement', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.setFieldRequirement.Exception');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateFieldRequirement(String subCategoryPk, String fieldPk, Map<String, dynamic> data) async {
    _subCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.updateAssetSubCategoryFieldRequirement(subCategoryPk, fieldPk, data);
      CustomToast.showToast('Field requirement updated successfully', type: ToastType.success);
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchSubCategoryDetails(id: subCategoryPk, force: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update field requirement', name: 'AssetSubCategoryDetailsProvider.updateFieldRequirement.ApiException');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update field requirement', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.updateFieldRequirement.Exception');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteAssetSubCategoryFieldRequirement(String subCategoryPk, String fieldPk) async {
    _subCategoryDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.deleteAssetFieldRequirement(subCategoryPk, fieldPk);
      CustomToast.showToast('Asset field requirement deleted successfully', type: ToastType.success);
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      await fetchSubCategoryDetails(id: subCategoryPk, force: true);
    }
    on ApiException catch (e) {
      log(e.message ?? 'Failed to delete asset subcategory field requirement', name: 'AssetSubCategoryDetailsProvider.deleteAssetSubCategoryFieldRequirement.ApiException');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete asset subcategory field requirement', type: ToastType.error);
      notifyListeners();
    }
    catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.deleteAssetSubCategoryFieldRequirement.Exception');
      _subCategoryDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;

    _utils = null;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchAssetSubCategoryUtils(_companyId);
      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetSubCategoryDetailsProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  // Field requirement history
  Future<void> fetchFieldRequirementHistory({required String fieldPk, bool force = false}) async {
    if (!force && (_fieldReqHistoryStatus == DataUiStatus.loading ||
        (_fieldReqHistoryStatus == DataUiStatus.loaded && _lastFieldReqHistoryId == fieldPk))) {
      return;
    }

    _lastFieldReqHistoryId = fieldPk;
    _fieldReqHistoryStatus = DataUiStatus.loading;
    _fieldReqHistory = null;
    _fieldReqHistoryError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetSubCategoryFieldRequirementHistoryById(fieldPk);
      _fieldReqHistory = result;
      _fieldReqHistoryStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load field requirement history', name: 'AssetSubCategoryDetailsProvider.fetchFieldRequirementHistory.ApiException');
      _fieldReqHistoryStatus = DataUiStatus.error;
      _fieldReqHistoryError = e.message ?? 'Failed to load field requirement history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetSubCategoryDetailsProvider.fetchFieldRequirementHistory.Exception');
      _fieldReqHistoryStatus = DataUiStatus.error;
      _fieldReqHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetDataAndState({String? companyId}) {
    _companyId = companyId;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    _utilsStatus = DataUiStatus.initial;
    _subCategoryDetailsStatus = DataUiStatus.initial;
    _fieldReqHistoryStatus = DataUiStatus.initial;
    _subCategoryAssetsStatus = DataUiStatus.initial;

    _utilsError = null;
    _subCategoryDetailsError = null;
    _fieldReqHistoryError = null;
    _subCategoryAssetsError = null;

    _utils = null;
    _subCategoryDetails = null;
    _assets = const [];
    _localAssetsSearchResults = null;

    _currentPageAssets = null;
    _totalPagesAssets = null;

    _fieldReqHistory = null;
    _lastFieldReqHistoryId = null;

    notifyListeners();
  }
}
