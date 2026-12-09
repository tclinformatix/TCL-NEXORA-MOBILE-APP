import 'dart:developer';

import 'package:cupertino_ui/cupertino_ui.dart';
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

  DataUiStatus _meterListStatus = DataUiStatus.initial;
  String? _meterListError;
  List<AssetMeterReadingListItem> _meterItems = const [];
  int? _meterCurrentPage;
  int? _meterTotalPages;
  int _meterPageSize = 20;
  Map<String, String> _meterTypes = const {};

  DataUiStatus _meterHistoryByIdStatus = DataUiStatus.initial;
  String? _meterHistoryByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? _meterHistoryById;
  String? _lastMeterHistoryByIdId;

  DataUiStatus get meterListStatus => _meterListStatus;
  String? get meterListError => _meterListError;
  List<AssetMeterReadingListItem> get meterItems => _meterItems;
  int? get meterCurrentPage => _meterCurrentPage;
  int? get meterTotalPages => _meterTotalPages;
  int get meterPageSize => _meterPageSize;
  Map<String, String> get meterTypes => _meterTypes;
  bool get meterCanGoPrevious => (_meterCurrentPage ?? 0) > 1;
  bool get meterCanGoNext => _meterCurrentPage != null && _meterTotalPages != null && _meterCurrentPage! < _meterTotalPages!;

  DataUiStatus get meterHistoryByIdStatus => _meterHistoryByIdStatus;
  String? get meterHistoryByIdError => _meterHistoryByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? get meterHistoryById => _meterHistoryById;

  Future<void> fetchMeterReadings({int? page, String? search}) async {
    final assetId = int.tryParse(_assetId ?? '');
    if (assetId == null) return;
    if (_meterListStatus == DataUiStatus.loading) return;

    _meterListStatus = DataUiStatus.loading;
    _meterListError = null;
    notifyListeners();

    try {
      if (_meterTypes.isEmpty) {
        try {
          final u = await _meterRepo.fetchUtils(companyId: _companyId);
          _meterTypes = u.meterTypes;
        } catch (_) {}
      }
      final response = await _meterRepo.fetchList(
        companyId: _companyId,
        assetId: assetId,
        search: search,
        page: page,
        pageSize: _meterPageSize,
      );
      _meterItems = response.results;
      _meterCurrentPage = response.currentPage;
      _meterTotalPages = response.totalPages;
      _meterListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load meter readings', name: 'AssetDetailsProvider.fetchMeterReadings');
      _meterListStatus = DataUiStatus.error;
      _meterListError = e.message ?? 'Failed to load meter readings';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchMeterReadings');
      _meterListStatus = DataUiStatus.error;
      _meterListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createMeterReading(Map<String, dynamic> data) async {
    _meterListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _meterRepo.create(data);
      CustomToast.showToast('Meter reading created successfully', type: ToastType.success);
      _meterListStatus = DataUiStatus.loaded;
      await fetchMeterReadings();
    } on ApiException catch (e) {
      _meterListStatus = _meterItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create meter reading', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _meterListStatus = _meterItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateMeterReading(int pk, Map<String, dynamic> data) async {
    try {
      await _meterRepo.update(pk.toString(), data);
      CustomToast.showToast('Meter reading updated successfully', type: ToastType.success);
      await fetchMeterReadings();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update meter reading', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteMeterReading(String pk) async {
    _meterListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final message = await _meterRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _meterListStatus = DataUiStatus.loaded;
      await fetchMeterReadings();
    } on ApiException catch (e) {
      _meterListStatus = _meterItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete meter reading', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _meterListStatus = _meterItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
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

  Future<void> goMeterFirst() => fetchMeterReadings(page: 1);
  Future<void> goMeterPrevious() async { if (meterCanGoPrevious) await fetchMeterReadings(page: _meterCurrentPage! - 1); }
  Future<void> goMeterNext() async { if (meterCanGoNext) await fetchMeterReadings(page: _meterCurrentPage! + 1); }
  Future<void> goMeterLast() async { if (_meterTotalPages != null) await fetchMeterReadings(page: _meterTotalPages); }
  Future<void> goMeterToPage(int page) async { if (_meterTotalPages != null && page >= 1 && page <= _meterTotalPages!) await fetchMeterReadings(page: page); }

  Future<void> changeMeterPageSize(int pageSize) async {
    if (_meterPageSize == pageSize) return;
    _meterPageSize = pageSize;
    notifyListeners();
    await fetchMeterReadings(page: 1);
  }

  // ── Fuel logs ─────────────────────────────────────────────────────────────

  DataUiStatus _fuelListStatus = DataUiStatus.initial;
  String? _fuelListError;
  List<AssetFuelLogListItem> _fuelItems = const [];
  int? _fuelCurrentPage;
  int? _fuelTotalPages;
  int _fuelPageSize = 20;
  Map<String, String> _fuelTypes = const {};
  Map<String, String> _fuelUnits = const {};

  DataUiStatus _fuelHistoryByIdStatus = DataUiStatus.initial;
  String? _fuelHistoryByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? _fuelHistoryById;
  String? _lastFuelHistoryByIdId;

  DataUiStatus get fuelListStatus => _fuelListStatus;
  String? get fuelListError => _fuelListError;
  List<AssetFuelLogListItem> get fuelItems => _fuelItems;
  int? get fuelCurrentPage => _fuelCurrentPage;
  int? get fuelTotalPages => _fuelTotalPages;
  int get fuelPageSize => _fuelPageSize;
  Map<String, String> get fuelTypes => _fuelTypes;
  Map<String, String> get fuelUnits => _fuelUnits;
  bool get fuelCanGoPrevious => (_fuelCurrentPage ?? 0) > 1;
  bool get fuelCanGoNext => _fuelCurrentPage != null && _fuelTotalPages != null && _fuelCurrentPage! < _fuelTotalPages!;

  DataUiStatus get fuelHistoryByIdStatus => _fuelHistoryByIdStatus;
  String? get fuelHistoryByIdError => _fuelHistoryByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? get fuelHistoryById => _fuelHistoryById;

  Future<void> fetchFuelLogs({int? page, String? search}) async {
    final assetId = int.tryParse(_assetId ?? '');
    if (assetId == null) return;
    if (_fuelListStatus == DataUiStatus.loading) return;

    _fuelListStatus = DataUiStatus.loading;
    _fuelListError = null;
    notifyListeners();

    try {
      if (_fuelTypes.isEmpty) {
        try {
          final u = await _fuelRepo.fetchUtils(companyId: _companyId);
          _fuelTypes = u.fuelTypes;
          _fuelUnits = u.fuelUnits;
        } catch (_) {}
      }
      final response = await _fuelRepo.fetchList(
        companyId: _companyId,
        assetId: assetId,
        search: search,
        page: page,
        pageSize: _fuelPageSize,
      );
      _fuelItems = response.results;
      _fuelCurrentPage = response.currentPage;
      _fuelTotalPages = response.totalPages;
      _fuelListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load fuel logs', name: 'AssetDetailsProvider.fetchFuelLogs');
      _fuelListStatus = DataUiStatus.error;
      _fuelListError = e.message ?? 'Failed to load fuel logs';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchFuelLogs');
      _fuelListStatus = DataUiStatus.error;
      _fuelListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createFuelLog(Map<String, dynamic> data) async {
    _fuelListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _fuelRepo.create(data);
      CustomToast.showToast('Fuel log created successfully', type: ToastType.success);
      _fuelListStatus = DataUiStatus.loaded;
      await fetchFuelLogs();
    } on ApiException catch (e) {
      _fuelListStatus = _fuelItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create fuel log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _fuelListStatus = _fuelItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateFuelLog(int pk, Map<String, dynamic> data) async {
    try {
      await _fuelRepo.update(pk.toString(), data);
      CustomToast.showToast('Fuel log updated successfully', type: ToastType.success);
      await fetchFuelLogs();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update fuel log', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteFuelLog(String pk) async {
    _fuelListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final message = await _fuelRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _fuelListStatus = DataUiStatus.loaded;
      await fetchFuelLogs();
    } on ApiException catch (e) {
      _fuelListStatus = _fuelItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete fuel log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _fuelListStatus = _fuelItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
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

  Future<void> goFuelFirst() => fetchFuelLogs(page: 1);
  Future<void> goFuelPrevious() async { if (fuelCanGoPrevious) await fetchFuelLogs(page: _fuelCurrentPage! - 1); }
  Future<void> goFuelNext() async { if (fuelCanGoNext) await fetchFuelLogs(page: _fuelCurrentPage! + 1); }
  Future<void> goFuelLast() async { if (_fuelTotalPages != null) await fetchFuelLogs(page: _fuelTotalPages); }
  Future<void> goFuelToPage(int page) async { if (_fuelTotalPages != null && page >= 1 && page <= _fuelTotalPages!) await fetchFuelLogs(page: page); }

  Future<void> changeFuelPageSize(int pageSize) async {
    if (_fuelPageSize == pageSize) return;
    _fuelPageSize = pageSize;
    notifyListeners();
    await fetchFuelLogs(page: 1);
  }

  // ── Work logs ─────────────────────────────────────────────────────────────

  DataUiStatus _workListStatus = DataUiStatus.initial;
  String? _workListError;
  List<AssetWorkLogListItem> _workItems = const [];
  int? _workCurrentPage;
  int? _workTotalPages;
  int _workPageSize = 20;

  DataUiStatus _workHistoryByIdStatus = DataUiStatus.initial;
  String? _workHistoryByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? _workHistoryById;
  String? _lastWorkHistoryByIdId;

  DataUiStatus get workListStatus => _workListStatus;
  String? get workListError => _workListError;
  List<AssetWorkLogListItem> get workItems => _workItems;
  int? get workCurrentPage => _workCurrentPage;
  int? get workTotalPages => _workTotalPages;
  int get workPageSize => _workPageSize;
  bool get workCanGoPrevious => (_workCurrentPage ?? 0) > 1;
  bool get workCanGoNext => _workCurrentPage != null && _workTotalPages != null && _workCurrentPage! < _workTotalPages!;

  DataUiStatus get workHistoryByIdStatus => _workHistoryByIdStatus;
  String? get workHistoryByIdError => _workHistoryByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? get workHistoryById => _workHistoryById;

  Future<void> fetchWorkLogs({int? page, String? search}) async {
    final assetId = int.tryParse(_assetId ?? '');
    if (assetId == null) return;
    if (_workListStatus == DataUiStatus.loading) return;

    _workListStatus = DataUiStatus.loading;
    _workListError = null;
    notifyListeners();

    try {
      final response = await _workRepo.fetchList(
        companyId: _companyId,
        assetId: assetId,
        search: search,
        page: page,
        pageSize: _workPageSize,
      );
      _workItems = response.results;
      _workCurrentPage = response.currentPage;
      _workTotalPages = response.totalPages;
      _workListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load work logs', name: 'AssetDetailsProvider.fetchWorkLogs');
      _workListStatus = DataUiStatus.error;
      _workListError = e.message ?? 'Failed to load work logs';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchWorkLogs');
      _workListStatus = DataUiStatus.error;
      _workListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createWorkLog(Map<String, dynamic> data) async {
    _workListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _workRepo.create(data);
      CustomToast.showToast('Work log created successfully', type: ToastType.success);
      _workListStatus = DataUiStatus.loaded;
      await fetchWorkLogs();
    } on ApiException catch (e) {
      _workListStatus = _workItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create work log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _workListStatus = _workItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateWorkLog(int pk, Map<String, dynamic> data) async {
    try {
      await _workRepo.update(pk.toString(), data);
      CustomToast.showToast('Work log updated successfully', type: ToastType.success);
      await fetchWorkLogs();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update work log', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteWorkLog(String pk) async {
    _workListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final message = await _workRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _workListStatus = DataUiStatus.loaded;
      await fetchWorkLogs();
    } on ApiException catch (e) {
      _workListStatus = _workItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete work log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _workListStatus = _workItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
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

  Future<void> goWorkFirst() => fetchWorkLogs(page: 1);
  Future<void> goWorkPrevious() async { if (workCanGoPrevious) await fetchWorkLogs(page: _workCurrentPage! - 1); }
  Future<void> goWorkNext() async { if (workCanGoNext) await fetchWorkLogs(page: _workCurrentPage! + 1); }
  Future<void> goWorkLast() async { if (_workTotalPages != null) await fetchWorkLogs(page: _workTotalPages); }
  Future<void> goWorkToPage(int page) async { if (_workTotalPages != null && page >= 1 && page <= _workTotalPages!) await fetchWorkLogs(page: page); }

  Future<void> changeWorkPageSize(int pageSize) async {
    if (_workPageSize == pageSize) return;
    _workPageSize = pageSize;
    notifyListeners();
    await fetchWorkLogs(page: 1);
  }

  // ── Maintenance plans ─────────────────────────────────────────────────────

  DataUiStatus _planListStatus = DataUiStatus.initial;
  String? _planListError;
  List<AssetMaintenancePlanListItem> _planItems = const [];
  int? _planCurrentPage;
  int? _planTotalPages;
  int _planPageSize = 20;
  Map<String, String> _planStatuses = const {};

  DataUiStatus _planHistoryByIdStatus = DataUiStatus.initial;
  String? _planHistoryByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? _planHistoryById;
  String? _lastPlanHistoryByIdId;

  DataUiStatus get planListStatus => _planListStatus;
  String? get planListError => _planListError;
  List<AssetMaintenancePlanListItem> get planItems => _planItems;
  int? get planCurrentPage => _planCurrentPage;
  int? get planTotalPages => _planTotalPages;
  int get planPageSize => _planPageSize;
  Map<String, String> get planStatuses => _planStatuses;
  bool get planCanGoPrevious => (_planCurrentPage ?? 0) > 1;
  bool get planCanGoNext => _planCurrentPage != null && _planTotalPages != null && _planCurrentPage! < _planTotalPages!;

  DataUiStatus get planHistoryByIdStatus => _planHistoryByIdStatus;
  String? get planHistoryByIdError => _planHistoryByIdError;
  AuditHistoryByIdResponse<AssetMaintenancePlanHistoryData>? get planHistoryById => _planHistoryById;

  Future<void> fetchMaintenancePlans({int? page, String? search}) async {
    final assetId = int.tryParse(_assetId ?? '');
    if (assetId == null) return;
    if (_planListStatus == DataUiStatus.loading) return;

    _planListStatus = DataUiStatus.loading;
    _planListError = null;
    notifyListeners();

    try {
      if (_planStatuses.isEmpty) {
        try {
          final u = await _planRepo.fetchUtils(companyId: _companyId);
          _planStatuses = u.statuses;
        } catch (_) {}
      }
      final response = await _planRepo.fetchList(
        companyId: _companyId,
        assetId: assetId,
        search: search,
        page: page,
        pageSize: _planPageSize,
      );
      _planItems = response.results;
      _planCurrentPage = response.currentPage;
      _planTotalPages = response.totalPages;
      _planListStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load maintenance plans', name: 'AssetDetailsProvider.fetchMaintenancePlans');
      _planListStatus = DataUiStatus.error;
      _planListError = e.message ?? 'Failed to load maintenance plans';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetDetailsProvider.fetchMaintenancePlans');
      _planListStatus = DataUiStatus.error;
      _planListError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createMaintenancePlan(Map<String, dynamic> data) async {
    _planListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      await _planRepo.create(data);
      CustomToast.showToast('Maintenance plan created successfully', type: ToastType.success);
      _planListStatus = DataUiStatus.loaded;
      await fetchMaintenancePlans();
    } on ApiException catch (e) {
      _planListStatus = _planItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create maintenance plan', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _planListStatus = _planItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> updateMaintenancePlan(int pk, Map<String, dynamic> data) async {
    try {
      await _planRepo.update(pk.toString(), data);
      CustomToast.showToast('Maintenance plan updated successfully', type: ToastType.success);
      await fetchMaintenancePlans();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update maintenance plan', type: ToastType.error);
    } catch (e) {
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<void> deleteMaintenancePlan(String pk) async {
    _planListStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final message = await _planRepo.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _planListStatus = DataUiStatus.loaded;
      await fetchMaintenancePlans();
    } on ApiException catch (e) {
      _planListStatus = _planItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete maintenance plan', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      _planListStatus = _planItems.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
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

  Future<void> goPlanFirst() => fetchMaintenancePlans(page: 1);
  Future<void> goPlanPrevious() async { if (planCanGoPrevious) await fetchMaintenancePlans(page: _planCurrentPage! - 1); }
  Future<void> goPlanNext() async { if (planCanGoNext) await fetchMaintenancePlans(page: _planCurrentPage! + 1); }
  Future<void> goPlanLast() async { if (_planTotalPages != null) await fetchMaintenancePlans(page: _planTotalPages); }
  Future<void> goPlanToPage(int page) async { if (_planTotalPages != null && page >= 1 && page <= _planTotalPages!) await fetchMaintenancePlans(page: page); }

  Future<void> changePlanPageSize(int pageSize) async {
    if (_planPageSize == pageSize) return;
    _planPageSize = pageSize;
    notifyListeners();
    await fetchMaintenancePlans(page: 1);
  }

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

    _meterListStatus = DataUiStatus.initial;
    _meterListError = null;
    _meterItems = const [];
    _meterCurrentPage = null;
    _meterTotalPages = null;
    _meterTypes = const {};
    _meterHistoryByIdStatus = DataUiStatus.initial;
    _meterHistoryByIdError = null;
    _meterHistoryById = null;
    _lastMeterHistoryByIdId = null;

    _fuelListStatus = DataUiStatus.initial;
    _fuelListError = null;
    _fuelItems = const [];
    _fuelCurrentPage = null;
    _fuelTotalPages = null;
    _fuelTypes = const {};
    _fuelUnits = const {};
    _fuelHistoryByIdStatus = DataUiStatus.initial;
    _fuelHistoryByIdError = null;
    _fuelHistoryById = null;
    _lastFuelHistoryByIdId = null;

    _workListStatus = DataUiStatus.initial;
    _workListError = null;
    _workItems = const [];
    _workCurrentPage = null;
    _workTotalPages = null;
    _workHistoryByIdStatus = DataUiStatus.initial;
    _workHistoryByIdError = null;
    _workHistoryById = null;
    _lastWorkHistoryByIdId = null;

    _planListStatus = DataUiStatus.initial;
    _planListError = null;
    _planItems = const [];
    _planCurrentPage = null;
    _planTotalPages = null;
    _planStatuses = const {};
    _planHistoryByIdStatus = DataUiStatus.initial;
    _planHistoryByIdError = null;
    _planHistoryById = null;
    _lastPlanHistoryByIdId = null;

    notifyListeners();
  }
}
