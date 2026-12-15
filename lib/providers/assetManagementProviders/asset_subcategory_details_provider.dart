import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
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
import '../common/paged_list.dart';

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

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get subCategoryDetailsStatus => _subCategoryDetailsStatus;
  DataUiStatus get fieldReqHistoryStatus => _fieldReqHistoryStatus;
  DataUiStatus get subCategoryAssetsStatus => assetList.status;

  // Errors
  String? _utilsError;
  String? _subCategoryDetailsError;
  String? _fieldReqHistoryError;

  String? get utilsError => _utilsError;
  String? get subCategoryDetailsError => _subCategoryDetailsError;
  String? get fieldReqHistoryError => _fieldReqHistoryError;
  String? get subCategoryAssetsError => assetList.error;

  // Data
  String? _companyId;
  String? get companyId => _companyId;

  AssetSubcategoryUtilsResponse? _utils;
  AssetSubcategoryUtilsResponse? get utils => _utils;

  AssetSubCategoryDetailModel? _subCategoryDetails;
  AssetSubCategoryDetailModel? get subCategoryDetails => _subCategoryDetails;

  late final assetList = PagedList<AssetListItem>(
    fetch: _fetchAssetPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load assets',
  );
  String? _assetSearch;

  List<AssetListItem> get assets => assetList.items;

  Future<void> handleAssetsSearch(String query) async {
    _assetSearch = query.trim().isEmpty ? null : query.trim();
    await fetchSubCategoryAssets();
  }

  void clearAssetsSearch() => handleAssetsSearch('');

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

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchSubCategoryAssets({bool silent = false}) async {
    if (_companyId == null || _subCategoryDetails == null) return;
    await assetList.refresh(silent: silent);
  }

  Future<PageResult<AssetListItem>> _fetchAssetPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchAssetsBySubCategory(
      companyUuid: _companyId!,
      subCategoryId: _subCategoryDetails!.id.toString(),
      search: _assetSearch,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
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

    _utilsError = null;
    _subCategoryDetailsError = null;
    _fieldReqHistoryError = null;

    _utils = null;
    _subCategoryDetails = null;
    assetList.reset();
    _assetSearch = null;

    _fieldReqHistory = null;
    _lastFieldReqHistoryId = null;

    notifyListeners();
  }
}
