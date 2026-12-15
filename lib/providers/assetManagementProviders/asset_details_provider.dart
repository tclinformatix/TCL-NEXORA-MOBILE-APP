import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_maintenance_plan_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/assetManagement/asset_work_log_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_maintenance_plan_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/error_message.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../authProviders/auth_provider.dart';
import '../common/paged_list.dart';
import '../permissions_provider.dart';

class AssetDetailsProvider extends ChangeNotifier {
  final AssetRepository _repository;
  final AssetMeterReadingRepository _meterRepo;
  final AssetFuelLogRepository _fuelRepo;
  final AssetWorkLogRepository _workRepo;
  final AssetMaintenancePlanRepository _planRepo;

  AssetDetailsProvider({
    required AssetRepository repository,
    required AssetMeterReadingRepository meterReadingRepository,
    required AssetFuelLogRepository fuelLogRepository,
    required AssetWorkLogRepository workLogRepository,
    required AssetMaintenancePlanRepository maintenancePlanRepository,
  })  : _repository = repository,
        _meterRepo = meterReadingRepository,
        _fuelRepo = fuelLogRepository,
        _workRepo = workLogRepository,
        _planRepo = maintenancePlanRepository;

  // ── Asset permissions ─────────────────────────────────────────────────────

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

  // ── Meter reading permissions ─────────────────────────────────────────────

  bool _hasMeterViewPermission = false;
  bool _hasMeterCreatePermission = false;
  bool _hasMeterDeletePermission = false;
  bool _hasMeterAuditViewPermission = false;
  bool _hasMeterEditPermission = false;

  bool get hasMeterViewPermission => _hasMeterViewPermission;
  bool get hasMeterCreatePermission => _hasMeterCreatePermission;
  bool get hasMeterDeletePermission => _hasMeterDeletePermission;
  bool get hasMeterAuditViewPermission => _hasMeterAuditViewPermission;
  bool get hasMeterEditPermission => _hasMeterEditPermission;

  // ── Fuel log permissions ──────────────────────────────────────────────────

  bool _hasFuelViewPermission = false;
  bool _hasFuelCreatePermission = false;
  bool _hasFuelDeletePermission = false;
  bool _hasFuelAuditViewPermission = false;
  bool _hasFuelEditPermission = false;

  bool get hasFuelViewPermission => _hasFuelViewPermission;
  bool get hasFuelCreatePermission => _hasFuelCreatePermission;
  bool get hasFuelDeletePermission => _hasFuelDeletePermission;
  bool get hasFuelAuditViewPermission => _hasFuelAuditViewPermission;
  bool get hasFuelEditPermission => _hasFuelEditPermission;

  // ── Work log permissions ──────────────────────────────────────────────────

  bool _hasWorkViewPermission = false;
  bool _hasWorkCreatePermission = false;
  bool _hasWorkDeletePermission = false;
  bool _hasWorkAuditViewPermission = false;
  bool _hasWorkEditPermission = false;

  bool get hasWorkViewPermission => _hasWorkViewPermission;
  bool get hasWorkCreatePermission => _hasWorkCreatePermission;
  bool get hasWorkDeletePermission => _hasWorkDeletePermission;
  bool get hasWorkAuditViewPermission => _hasWorkAuditViewPermission;
  bool get hasWorkEditPermission => _hasWorkEditPermission;

  // ── Maintenance plan permissions ──────────────────────────────────────────

  bool _hasPlanViewPermission = false;
  bool _hasPlanCreatePermission = false;
  bool _hasPlanDeletePermission = false;
  bool _hasPlanAuditViewPermission = false;
  bool _hasPlanEditPermission = false;

  bool get hasPlanViewPermission => _hasPlanViewPermission;
  bool get hasPlanCreatePermission => _hasPlanCreatePermission;
  bool get hasPlanDeletePermission => _hasPlanDeletePermission;
  bool get hasPlanAuditViewPermission => _hasPlanAuditViewPermission;
  bool get hasPlanEditPermission => _hasPlanEditPermission;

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
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetMaintenancePlan, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetMaintenancePlan, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetMaintenancePlan, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetMaintenancePlan, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetMaintenancePlan, PermissionAction.auditView),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (final r in results) {
      if (r.feature == PermissionFeature.asset) {
        if (r.action == PermissionAction.view) {
          _hasViewPermission = r.allowed;
        } else if (r.action == PermissionAction.create) {
          _hasCreatePermission = r.allowed;
        }
        else if (r.action == PermissionAction.update) {
          _hasEditPermission = r.allowed;
        }
        else if (r.action == PermissionAction.delete) {
          _hasDeletePermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditView) {
          _hasAuditViewPermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditViewModel) {
          _hasAuditViewModelPermission = r.allowed;
        }
      } else if (r.feature == PermissionFeature.assetMeterReading) {
        if (r.action == PermissionAction.view) {
          _hasMeterViewPermission = r.allowed;
        } else if (r.action == PermissionAction.create) {
          _hasMeterCreatePermission = r.allowed;
        }
        else if (r.action == PermissionAction.update) {
          _hasMeterEditPermission = r.allowed;
        }
        else if (r.action == PermissionAction.delete) {
          _hasMeterDeletePermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditView) {
          _hasMeterAuditViewPermission = r.allowed;
        }
      } else if (r.feature == PermissionFeature.assetFuelLog) {
        if (r.action == PermissionAction.view) {
          _hasFuelViewPermission = r.allowed;
        } else if (r.action == PermissionAction.create) {
          _hasFuelCreatePermission = r.allowed;
        }
        else if (r.action == PermissionAction.update) {
          _hasFuelEditPermission = r.allowed;
        }
        else if (r.action == PermissionAction.delete) {
          _hasFuelDeletePermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditView) {
          _hasFuelAuditViewPermission = r.allowed;
        }
      } else if (r.feature == PermissionFeature.assetWorkLog) {
        if (r.action == PermissionAction.view) {
          _hasWorkViewPermission = r.allowed;
        } else if (r.action == PermissionAction.create) {
          _hasWorkCreatePermission = r.allowed;
        }
        else if (r.action == PermissionAction.update) {
          _hasWorkEditPermission = r.allowed;
        }
        else if (r.action == PermissionAction.delete) {
          _hasWorkDeletePermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditView) {
          _hasWorkAuditViewPermission = r.allowed;
        }
      } else if (r.feature == PermissionFeature.assetMaintenancePlan) {
        if (r.action == PermissionAction.view) {
          _hasPlanViewPermission = r.allowed;
        } else if (r.action == PermissionAction.create) {
          _hasPlanCreatePermission = r.allowed;
        }
        else if (r.action == PermissionAction.update) {
          _hasPlanEditPermission = r.allowed;
        }
        else if (r.action == PermissionAction.delete) {
          _hasPlanDeletePermission = r.allowed;
        }
        else if (r.action == PermissionAction.auditView) {
          _hasPlanAuditViewPermission = r.allowed;
        }
      }
    }
    notifyListeners();
  }

  // ── Context ───────────────────────────────────────────────────────────────

  String? _companyId;
  String? _assetId;
  String? get companyId => _companyId;
  String? get assetId => _assetId;

  // ── Asset details state ───────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _assetDetailsStatus = DataUiStatus.initial;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  DataUiStatus _changeStatusStatus = DataUiStatus.initial;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get assetDetailsStatus => _assetDetailsStatus;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  DataUiStatus get changeStatusStatus => _changeStatusStatus;

  String? _utilsError;
  String? _assetDetailsError;
  String? _historyByIdError;

  String? get utilsError => _utilsError;
  String? get assetDetailsError => _assetDetailsError;
  String? get historyByIdError => _historyByIdError;

  AssetUtilsResponse? _utils;
  AssetUtilsResponse? get utils => _utils;
  Map<String, dynamic> get assetStatusMap => _utils?.assetStatusMap ?? {};

  AssetDetailModel? _assetDetails;
  AssetDetailModel? get assetDetails => _assetDetails;

  AuditHistoryByIdResponse<AssetHistoryByIdData>? _historyById;
  String? _lastHistoryByIdId;
  AuditHistoryByIdResponse<AssetHistoryByIdData>? get historyById => _historyById;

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
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchAssetDetails.Exception');
      _assetDetailsStatus = DataUiStatus.error;
      _assetDetailsError = describeError(e);
      notifyListeners();
    }
  }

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

  // ── Meter readings ────────────────────────────────────────────────────────

  late final meterList = PagedList<AssetMeterReadingListItem>(
    fetch: _fetchMeterPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load meter readings',
  );
  String? _meterSearch;
  Map<String, String> _meterTypes = const {};

  DataUiStatus _meterHistoryByIdStatus = DataUiStatus.initial;
  String? _meterHistoryByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? _meterHistoryById;
  String? _lastMeterHistoryByIdId;

  Map<String, String> get meterTypes => _meterTypes;

  DataUiStatus get meterHistoryByIdStatus => _meterHistoryByIdStatus;
  String? get meterHistoryByIdError => _meterHistoryByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? get meterHistoryById => _meterHistoryById;

  /// Reads the list from the start, with the search in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchMeterReadings({bool silent = false}) async {
    if (int.tryParse(_assetId ?? '') == null) return;
    await meterList.refresh(silent: silent);
  }

  Future<void> searchMeterReadings(String query) async {
    _meterSearch = query.trim().isEmpty ? null : query.trim();
    await fetchMeterReadings();
  }

  Future<PageResult<AssetMeterReadingListItem>> _fetchMeterPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    if (_meterTypes.isEmpty) {
      try {
        final u = await _meterRepo.fetchUtils(companyId: _companyId);
        _meterTypes = u.meterTypes;
      } catch (_) {}
    }
    final response = await _meterRepo.fetchList(
      companyId: _companyId,
      assetId: int.parse(_assetId!),
      search: _meterSearch,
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

  Future<void> createMeterReading(Map<String, dynamic> data) async {
    meterList.isSaving = true;
    try {
      await _meterRepo.create(data);
      CustomToast.showToast('Meter reading created successfully', type: ToastType.success);
      meterList.isSaving = false;
      await fetchMeterReadings(silent: true);
    } on ApiException catch (e) {
      meterList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create meter reading', type: ToastType.error);
    } catch (e) {
      meterList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> updateMeterReading(int pk, Map<String, dynamic> data) async {
    try {
      await _meterRepo.update(pk.toString(), data);
      CustomToast.showToast('Meter reading updated successfully', type: ToastType.success);
      await fetchMeterReadings(silent: true);
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update meter reading', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteMeterReading(String pk) async {
    meterList.isSaving = true;
    try {
      final message = await _meterRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      meterList.isSaving = false;
      await fetchMeterReadings(silent: true);
    } on ApiException catch (e) {
      meterList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete meter reading', type: ToastType.error);
    } catch (e) {
      meterList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> fetchMeterHistoryById({required String id, bool force = false}) async {
    if (!force && (_meterHistoryByIdStatus == DataUiStatus.loading ||
        (_meterHistoryByIdStatus == DataUiStatus.loaded && _lastMeterHistoryByIdId == id))) {
      return;
    }
    _lastMeterHistoryByIdId = id;
    _meterHistoryByIdStatus = DataUiStatus.loading;
    _meterHistoryByIdError = null;
    notifyListeners();
    try {
      final result = await _meterRepo.fetchHistoryById(id);
      _meterHistoryById = result;
      _meterHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _meterHistoryById = null;
      _meterHistoryByIdStatus = DataUiStatus.error;
      _meterHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      _meterHistoryById = null;
      _meterHistoryByIdStatus = DataUiStatus.error;
      _meterHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetMeterReadingUtils> fetchMeterUtilsForModal(String? companyId) =>
      _meterRepo.fetchUtils(companyId: companyId);

  Future<AssetMeterReadingDetail> fetchMeterDetailById(String pk) =>
      _meterRepo.fetchById(pk);

  // ── Fuel logs ─────────────────────────────────────────────────────────────

  late final fuelList = PagedList<AssetFuelLogListItem>(
    fetch: _fetchFuelPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load fuel logs',
  );
  String? _fuelSearch;
  Map<String, String> _fuelTypes = const {};
  Map<String, String> _fuelUnits = const {};

  DataUiStatus _fuelHistoryByIdStatus = DataUiStatus.initial;
  String? _fuelHistoryByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? _fuelHistoryById;
  String? _lastFuelHistoryByIdId;

  Map<String, String> get fuelTypes => _fuelTypes;
  Map<String, String> get fuelUnits => _fuelUnits;

  DataUiStatus get fuelHistoryByIdStatus => _fuelHistoryByIdStatus;
  String? get fuelHistoryByIdError => _fuelHistoryByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? get fuelHistoryById => _fuelHistoryById;

  /// Reads the list from the start, with the search in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchFuelLogs({bool silent = false}) async {
    if (int.tryParse(_assetId ?? '') == null) return;
    await fuelList.refresh(silent: silent);
  }

  Future<void> searchFuelLogs(String query) async {
    _fuelSearch = query.trim().isEmpty ? null : query.trim();
    await fetchFuelLogs();
  }

  Future<PageResult<AssetFuelLogListItem>> _fetchFuelPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    if (_fuelTypes.isEmpty) {
      try {
        final u = await _fuelRepo.fetchUtils(companyId: _companyId);
        _fuelTypes = u.fuelTypes;
        _fuelUnits = u.fuelUnits;
      } catch (_) {}
    }
    final response = await _fuelRepo.fetchList(
      companyId: _companyId,
      assetId: int.parse(_assetId!),
      search: _fuelSearch,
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

  Future<void> createFuelLog(Map<String, dynamic> data) async {
    fuelList.isSaving = true;
    try {
      await _fuelRepo.create(data);
      CustomToast.showToast('Fuel log created successfully', type: ToastType.success);
      fuelList.isSaving = false;
      await fetchFuelLogs(silent: true);
    } on ApiException catch (e) {
      fuelList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create fuel log', type: ToastType.error);
    } catch (e) {
      fuelList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> updateFuelLog(int pk, Map<String, dynamic> data) async {
    try {
      await _fuelRepo.update(pk.toString(), data);
      CustomToast.showToast('Fuel log updated successfully', type: ToastType.success);
      await fetchFuelLogs(silent: true);
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update fuel log', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteFuelLog(String pk) async {
    fuelList.isSaving = true;
    try {
      final message = await _fuelRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      fuelList.isSaving = false;
      await fetchFuelLogs(silent: true);
    } on ApiException catch (e) {
      fuelList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete fuel log', type: ToastType.error);
    } catch (e) {
      fuelList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> fetchFuelHistoryById({required String id, bool force = false}) async {
    if (!force && (_fuelHistoryByIdStatus == DataUiStatus.loading ||
        (_fuelHistoryByIdStatus == DataUiStatus.loaded && _lastFuelHistoryByIdId == id))) {
      return;
    }
    _lastFuelHistoryByIdId = id;
    _fuelHistoryByIdStatus = DataUiStatus.loading;
    _fuelHistoryByIdError = null;
    notifyListeners();
    try {
      final result = await _fuelRepo.fetchHistoryById(id);
      _fuelHistoryById = result;
      _fuelHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fuelHistoryById = null;
      _fuelHistoryByIdStatus = DataUiStatus.error;
      _fuelHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      _fuelHistoryById = null;
      _fuelHistoryByIdStatus = DataUiStatus.error;
      _fuelHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetFuelLogUtils> fetchFuelUtilsForModal(String? companyId) =>
      _fuelRepo.fetchUtils(companyId: companyId);

  Future<AssetFuelLogDetail> fetchFuelDetailById(String pk) =>
      _fuelRepo.fetchById(pk);

  // ── Work logs ─────────────────────────────────────────────────────────────

  late final workList = PagedList<AssetWorkLogListItem>(
    fetch: _fetchWorkPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load work logs',
  );
  String? _workSearch;

  DataUiStatus _workHistoryByIdStatus = DataUiStatus.initial;
  String? _workHistoryByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? _workHistoryById;
  String? _lastWorkHistoryByIdId;


  DataUiStatus get workHistoryByIdStatus => _workHistoryByIdStatus;
  String? get workHistoryByIdError => _workHistoryByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? get workHistoryById => _workHistoryById;

  /// Reads the list from the start, with the search in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchWorkLogs({bool silent = false}) async {
    if (int.tryParse(_assetId ?? '') == null) return;
    await workList.refresh(silent: silent);
  }

  Future<void> searchWorkLogs(String query) async {
    _workSearch = query.trim().isEmpty ? null : query.trim();
    await fetchWorkLogs();
  }

  Future<PageResult<AssetWorkLogListItem>> _fetchWorkPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _workRepo.fetchList(
      companyId: _companyId,
      assetId: int.parse(_assetId!),
      search: _workSearch,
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

  Future<void> createWorkLog(Map<String, dynamic> data) async {
    workList.isSaving = true;
    try {
      await _workRepo.create(data);
      CustomToast.showToast('Work log created successfully', type: ToastType.success);
      workList.isSaving = false;
      await fetchWorkLogs(silent: true);
    } on ApiException catch (e) {
      workList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create work log', type: ToastType.error);
    } catch (e) {
      workList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> updateWorkLog(int pk, Map<String, dynamic> data) async {
    try {
      await _workRepo.update(pk.toString(), data);
      CustomToast.showToast('Work log updated successfully', type: ToastType.success);
      await fetchWorkLogs(silent: true);
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update work log', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteWorkLog(String pk) async {
    workList.isSaving = true;
    try {
      final message = await _workRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      workList.isSaving = false;
      await fetchWorkLogs(silent: true);
    } on ApiException catch (e) {
      workList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete work log', type: ToastType.error);
    } catch (e) {
      workList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> fetchWorkHistoryById({required String id, bool force = false}) async {
    if (!force && (_workHistoryByIdStatus == DataUiStatus.loading ||
        (_workHistoryByIdStatus == DataUiStatus.loaded && _lastWorkHistoryByIdId == id))) {
      return;
    }
    _lastWorkHistoryByIdId = id;
    _workHistoryByIdStatus = DataUiStatus.loading;
    _workHistoryByIdError = null;
    notifyListeners();
    try {
      final result = await _workRepo.fetchHistoryById(id);
      _workHistoryById = result;
      _workHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _workHistoryById = null;
      _workHistoryByIdStatus = DataUiStatus.error;
      _workHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      _workHistoryById = null;
      _workHistoryByIdStatus = DataUiStatus.error;
      _workHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetWorkLogUtils> fetchWorkUtilsForModal({String? companyId, int? assetId}) =>
      _workRepo.fetchUtils(companyId: companyId, assetId: assetId);

  Future<AssetWorkLogDetail> fetchWorkDetailById(int pk) =>
      _workRepo.fetchById(pk.toString());

  Future<AssetMeterReadingDetail> fetchWorkRelatedMeterReading(int pk) =>
      _meterRepo.fetchById(pk.toString());

  Future<AssetFuelLogDetail> fetchWorkRelatedFuelLog(int pk) =>
      _fuelRepo.fetchById(pk.toString());

  // ── Maintenance plans ─────────────────────────────────────────────────────

  late final planList = PagedList<AssetMaintenancePlanListItem>(
    fetch: _fetchPlanPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load maintenance plans',
  );
  String? _planSearch;
  Map<String, String> _planStatuses = const {};

  DataUiStatus _planHistoryByIdStatus = DataUiStatus.initial;
  String? _planHistoryByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? _planHistoryById;
  String? _lastPlanHistoryByIdId;

  Map<String, String> get planStatuses => _planStatuses;

  DataUiStatus get planHistoryByIdStatus => _planHistoryByIdStatus;
  String? get planHistoryByIdError => _planHistoryByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? get planHistoryById => _planHistoryById;

  /// Reads the list from the start, with the search in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchMaintenancePlans({bool silent = false}) async {
    if (int.tryParse(_assetId ?? '') == null) return;
    await planList.refresh(silent: silent);
  }

  Future<void> searchMaintenancePlans(String query) async {
    _planSearch = query.trim().isEmpty ? null : query.trim();
    await fetchMaintenancePlans();
  }

  Future<PageResult<AssetMaintenancePlanListItem>> _fetchPlanPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    if (_planStatuses.isEmpty) {
      try {
        final u = await _planRepo.fetchUtils(companyId: _companyId);
        _planStatuses = u.statuses;
      } catch (_) {}
    }
    final response = await _planRepo.fetchList(
      companyId: _companyId,
      assetId: int.parse(_assetId!),
      search: _planSearch,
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

  Future<void> createMaintenancePlan(Map<String, dynamic> data) async {
    planList.isSaving = true;
    try {
      await _planRepo.create(data);
      CustomToast.showToast('Maintenance plan created successfully', type: ToastType.success);
      planList.isSaving = false;
      await fetchMaintenancePlans(silent: true);
    } on ApiException catch (e) {
      planList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create maintenance plan', type: ToastType.error);
    } catch (e) {
      planList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> updateMaintenancePlan(int pk, Map<String, dynamic> data) async {
    try {
      await _planRepo.update(pk.toString(), data);
      CustomToast.showToast('Maintenance plan updated successfully', type: ToastType.success);
      await fetchMaintenancePlans(silent: true);
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update maintenance plan', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteMaintenancePlan(String pk) async {
    planList.isSaving = true;
    try {
      final message = await _planRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      planList.isSaving = false;
      await fetchMaintenancePlans(silent: true);
    } on ApiException catch (e) {
      planList.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete maintenance plan', type: ToastType.error);
    } catch (e) {
      planList.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> fetchPlanHistoryById({required String id, bool force = false}) async {
    if (!force && (_planHistoryByIdStatus == DataUiStatus.loading ||
        (_planHistoryByIdStatus == DataUiStatus.loaded && _lastPlanHistoryByIdId == id))) {
      return;
    }
    _lastPlanHistoryByIdId = id;
    _planHistoryByIdStatus = DataUiStatus.loading;
    _planHistoryByIdError = null;
    notifyListeners();
    try {
      final result = await _planRepo.fetchHistoryById(id);
      _planHistoryById = result;
      _planHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _planHistoryById = null;
      _planHistoryByIdStatus = DataUiStatus.error;
      _planHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      _planHistoryById = null;
      _planHistoryByIdStatus = DataUiStatus.error;
      _planHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetMaintenancePlanUtils> fetchPlanUtilsForModal({String? companyId}) =>
      _planRepo.fetchUtils(companyId: companyId);

  Future<AssetMaintenancePlanDetail> fetchPlanDetailById(int pk) =>
      _planRepo.fetchById(pk.toString());

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState({String? companyId, String? assetId}) {
    _companyId = companyId;
    _assetId = assetId;

    _hasViewPermission = false;
    _hasCreatePermission = false;
    _hasEditPermission = false;
    _hasDeletePermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _hasMeterViewPermission = false;
    _hasMeterCreatePermission = false;
    _hasMeterEditPermission = false;
    _hasMeterDeletePermission = false;
    _hasMeterAuditViewPermission = false;
    _hasFuelViewPermission = false;
    _hasFuelCreatePermission = false;
    _hasFuelEditPermission = false;
    _hasFuelDeletePermission = false;
    _hasFuelAuditViewPermission = false;
    _hasWorkViewPermission = false;
    _hasWorkCreatePermission = false;
    _hasWorkEditPermission = false;
    _hasWorkDeletePermission = false;
    _hasWorkAuditViewPermission = false;
    _hasPlanViewPermission = false;
    _hasPlanCreatePermission = false;
    _hasPlanEditPermission = false;
    _hasPlanDeletePermission = false;
    _hasPlanAuditViewPermission = false;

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

    meterList.reset();
    _meterSearch = null;
    _meterTypes = const {};
    _meterHistoryByIdStatus = DataUiStatus.initial;
    _meterHistoryByIdError = null;
    _meterHistoryById = null;
    _lastMeterHistoryByIdId = null;

    fuelList.reset();
    _fuelSearch = null;
    _fuelTypes = const {};
    _fuelUnits = const {};
    _fuelHistoryByIdStatus = DataUiStatus.initial;
    _fuelHistoryByIdError = null;
    _fuelHistoryById = null;
    _lastFuelHistoryByIdId = null;

    workList.reset();
    _workSearch = null;
    _workHistoryByIdStatus = DataUiStatus.initial;
    _workHistoryByIdError = null;
    _workHistoryById = null;
    _lastWorkHistoryByIdId = null;

    planList.reset();
    _planSearch = null;
    _planStatuses = const {};
    _planHistoryByIdStatus = DataUiStatus.initial;
    _planHistoryByIdError = null;
    _planHistoryById = null;
    _lastPlanHistoryByIdId = null;

    notifyListeners();
  }
}
