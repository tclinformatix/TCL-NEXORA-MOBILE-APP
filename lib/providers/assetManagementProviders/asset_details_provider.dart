import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';

class AssetDetailsProvider extends ChangeNotifier {
  final AssetRepository _repository;

  AssetDetailsProvider({required AssetRepository repository}) : _repository = repository;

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
  DataUiStatus _assetDetailsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  DataUiStatus _changeStatusStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetDetailsStatus => _assetDetailsStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  DataUiStatus get changeStatusStatus => _changeStatusStatus;

  // Errors
  String? _utilsError;
  String? _assetDetailsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetDetailsError => _assetDetailsError;
  String? get historyByIdError => _historyByIdError;

  // Data
  String? _companyId;
  String? _assetId;
  String? get companyId => _companyId;
  String? get assetId => _assetId;

  AssetUtilsResponse? _utils;
  AssetUtilsResponse? get utils => _utils;
  Map<String, dynamic> get assetStatusMap => _utils?.assetStatusMap ?? {};

  AssetDetailModel? _assetDetails;
  AssetDetailModel? get assetDetails => _assetDetails;

  AuditHistoryByIdResponse<AssetHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;
  AuditHistoryByIdResponse<AssetHistoryByIdData>? get historyById => _historyById;

  // Fetch details
  Future<void> fetchAssetDetails({required String id, bool force = false}) async {
    if (_assetDetailsStatus == DataUiStatus.loading && !force) return;

    _assetDetailsStatus = DataUiStatus.loading;
    _assetDetailsError = null;
    _assetDetails = null;
    notifyListeners();

    try {
      final result = await _repository.fetchAssetById(id);
      _assetDetails = result;
      _assetDetailsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load asset details', name: 'AssetDetailsProvider.fetchAssetDetails.ApiException');
      _assetDetailsStatus = DataUiStatus.error;
      _assetDetailsError = e.message ?? 'Failed to load asset details';
      notifyListeners();
    }
    // catch (e) {
    //   log(e.toString(), name: 'AssetDetailsProvider.fetchAssetDetails.Exception');
    //   _assetDetailsStatus = DataUiStatus.error;
    //   _assetDetailsError = 'Network error. Please check your connection and try again.';
    //   notifyListeners();
    // }
  }

  // Fetch utils (for status options and form dropdowns)
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;

    _utils = null;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchAssetUtils(companyId: _companyId);
      _utils = utils;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetDetailsProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetUtilsResponse> fetchUtilsForModal(String companyId, {String? categoryId}) {
    return _repository.fetchAssetUtils(companyId: companyId, categoryId: categoryId);
  }

  // Update asset
  Future<void> updateAsset(String pk, Map<String, dynamic> data) async {
    _assetDetailsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.updateAsset(pk, data);
      CustomToast.showToast('Asset updated successfully', type: ToastType.success);
      _assetDetailsStatus = DataUiStatus.loaded;
      await fetchAssetDetails(id: pk, force: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update asset', name: 'AssetDetailsProvider.updateAsset.ApiException');
      _assetDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update asset', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.updateAsset.Exception');
      _assetDetailsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // Change status
  Future<void> changeAssetStatus(String pk, String statusKey) async {
    _changeStatusStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.changeAssetStatus(pk, {'status': statusKey});
      CustomToast.showToast('Asset status updated successfully', type: ToastType.success);
      _changeStatusStatus = DataUiStatus.loaded;
      await fetchAssetDetails(id: pk, force: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to change asset status', name: 'AssetDetailsProvider.changeAssetStatus.ApiException');
      _changeStatusStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to change asset status', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.changeAssetStatus.Exception');
      _changeStatusStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // Fetch audit history for this asset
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
      log(e.message ?? 'Failed to load history', name: 'AssetDetailsProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void resetDataAndState({String? companyId, String? assetId}) {
    _companyId = companyId;
    _assetId = assetId;
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;

    _utilsStatus = DataUiStatus.initial;
    _assetDetailsStatus = DataUiStatus.initial;
    _historyByIdStatus = DataUiStatus.initial;
    _changeStatusStatus = DataUiStatus.initial;

    _utilsError = null;
    _assetDetailsError = null;
    _historyByIdError = null;

    _utils = null;
    _assetDetails = null;
    _historyById = null;
    _lastHistoryByIdId = null;

    notifyListeners();
  }
}
