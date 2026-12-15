import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/assetManagement/asset_work_log_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_work_log_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/assetManagement/asset_models.dart';
import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';

class AssetWorkLogProvider extends ChangeNotifier {
  final AssetWorkLogRepository _repository;
  final AssetMeterReadingRepository _meterReadingRepository;
  final AssetFuelLogRepository _fuelLogRepository;

  AssetWorkLogProvider({required AssetWorkLogRepository repository, required AssetMeterReadingRepository meterReadingRepository, required AssetFuelLogRepository fuelLogRepository})
      : _meterReadingRepository = meterReadingRepository, _fuelLogRepository = fuelLogRepository, _repository = repository;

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
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetWorkLog, PermissionAction.auditViewModel),
      ],
      userId: permissionProvider.loadedUserId ?? context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh ?? false,
    );

    for (final result in results) {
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

  // Utils state
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<UtilsCompanyModel> _companies = const [];
  List<AssetWorkLogUtilsAsset> _assets = const [];
  List<AssetWorkLogUtilsProject> _projects = const [];
  List<AssetWorkLogUtilsCostCenter> _costCenters = const [];
  List<UtilsEmployeeModel> _operators = const [];

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<UtilsCompanyModel> get companies => _companies;
  List<AssetWorkLogUtilsAsset> get assets => _assets;
  List<AssetWorkLogUtilsProject> get projects => _projects;
  List<AssetWorkLogUtilsCostCenter> get costCenters => _costCenters;
  List<UtilsEmployeeModel> get operators => _operators;

  // Filter selections
  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedProjectCode;
  String? _selectedOperatorId;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  String? get selectedCompanyId => _selectedCompanyId;
  int? get selectedAssetId => _selectedAssetId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedAssetId != null ? 1 : 0) +
      (_selectedProjectCode != null ? 1 : 0) +
      (_selectedOperatorId != null ? 1 : 0) +
      (_dateFrom != null ? 1 : 0) +
      (_dateTo != null ? 1 : 0);
  String? get selectedProjectCode => _selectedProjectCode;
  String? get selectedOperatorId => _selectedOperatorId;
  DateTime? get dateFrom => _dateFrom;
  DateTime? get dateTo => _dateTo;

  UtilsCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    try {
      return _companies.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  late final list = PagedList<AssetWorkLogListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load work logs',
  );
  String? _searchQuery;
  double _grandTotalRunHours = 0.0;
  double _filteredTotalRunHours = 0.0;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AssetWorkLogListItem> get items => list.items;
  double get grandTotalRunHours => _grandTotalRunHours;
  double get filteredTotalRunHours => _filteredTotalRunHours;

  // History state
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? _historyById;
  String? _lastHistoryByIdId;

  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<AssetWorkLogHistoryData>? get historyById => _historyById;

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      if (_selectedCompanyId != null) {
        final withData = await _repository.fetchUtils(companyId: _selectedCompanyId);
        _assets = withData.assets;
        _projects = withData.projects;
        _costCenters = withData.costCenters;
        _operators = withData.operators;
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetWorkLogProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetWorkLogProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetWorkLogUtils> fetchUtilsForModal({String? companyId, int? assetId}) {
    return _repository.fetchUtils(companyId: companyId, assetId: assetId);
  }

  Future<AssetWorkLogDetail> fetchDetailById(int pk) {
    return _repository.fetchById(pk.toString());
  }

  Future<AssetMeterReadingDetail> fetchMeterReadingDetailById(String pk) {
    return _meterReadingRepository.fetchById(pk);
  }

  Future<AssetFuelLogDetail> fetchFuelLogDetailById(String pk) {
    return _fuelLogRepository.fetchById(pk);
  }

  // Filter selections
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedAssetId = null;
    _selectedProjectCode = null;
    _selectedOperatorId = null;
    _assets = const [];
    _projects = const [];
    _costCenters = const [];
    _operators = const [];
    notifyListeners();

    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }

    _utilsStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils(companyId: id);
      _assets = utils.assets;
      _projects = utils.projects;
      _costCenters = utils.costCenters;
      _operators = utils.operators;
    } catch (_) {}

    _utilsStatus = DataUiStatus.loaded;
    notifyListeners();
    await fetchList();
  }

  Future<void> selectAsset(int? id) async {
    if (id == _selectedAssetId) return;
    _selectedAssetId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectProject(String? code) async {
    if (code == _selectedProjectCode) return;
    _selectedProjectCode = code;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectOperator(String? id) async {
    if (id == _selectedOperatorId) return;
    _selectedOperatorId = id;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectDateFrom(DateTime? date) async {
    _dateFrom = date;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> selectDateTo(DateTime? date) async {
    _dateTo = date;
    notifyListeners();
    if (_selectedCompanyId == null) return;
    await fetchList();
  }

  Future<void> handleSearch(String query) async {
    _searchQuery = query.trim().isEmpty ? null : query.trim();
    await fetchList();
  }

  void clearSearch() => handleSearch('');

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchList({bool silent = false}) async {
    if (_selectedCompanyId == null) return;
    await list.refresh(silent: silent);
  }

  Future<PageResult<AssetWorkLogListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchList(
      companyId: _selectedCompanyId,
      assetId: _selectedAssetId,
      projectId: _selectedProjectCode,
      operatorId: _selectedOperatorId,
      dateFrom: _dateFrom != null ? _formatDateParam(_dateFrom!) : null,
      dateTo: _dateTo != null ? _formatDateParam(_dateTo!) : null,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) {
      _grandTotalRunHours = response.grandTotalRunHours;
      _filteredTotalRunHours = response.filteredTotalRunHours;
    }
    return (
      items: response.results,
      count: response.count,
      totalPages: response.totalPages,
    );
  }

  Future<void> createLog(Map<String, dynamic> data) async {
    list.isSaving = true;

    try {
      await _repository.create(data);
      CustomToast.showToast('Work log created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchList(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create work log', name: 'AssetWorkLogProvider.createLog.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create work log', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetWorkLogProvider.createLog.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<AssetWorkLogDetail?> updateLog(String pk, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.update(pk, data);
      CustomToast.showToast('Work log updated successfully', type: ToastType.success);
      await fetchList(silent: true);
      return updated;
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update work log', name: 'AssetWorkLogProvider.updateLog.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update work log', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'AssetWorkLogProvider.updateLog.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

  Future<void> deleteLog(String pk) async {
    list.isSaving = true;

    try {
      final message = await _repository.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      list.isSaving = false;
      await fetchList(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete work log', name: 'AssetWorkLogProvider.deleteLog.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete work log', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetWorkLogProvider.deleteLog.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  // History
  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded && _lastHistoryByIdId == id))) {
      return;
    }

    _lastHistoryByIdId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();

    try {
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetWorkLogProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetWorkLogProvider.fetchHistoryById.Exception');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  static String _formatDateParam(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  void resetDataAndState() {
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _assets = const [];
    _projects = const [];
    _costCenters = const [];
    _operators = const [];
    _selectedCompanyId = null;
    _selectedAssetId = null;
    _selectedProjectCode = null;
    _selectedOperatorId = null;
    _dateFrom = null;
    _dateTo = null;
    list.reset();
    _searchQuery = null;
    _grandTotalRunHours = 0.0;
    _filteredTotalRunHours = 0.0;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _historyById = null;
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
