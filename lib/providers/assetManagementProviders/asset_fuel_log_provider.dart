import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_fuel_log_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_fuel_log_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';

class AssetFuelLogProvider extends ChangeNotifier {
  final AssetFuelLogRepository _repository;

  AssetFuelLogProvider({required AssetFuelLogRepository repository})
      : _repository = repository;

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
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetFuelLog, PermissionAction.auditViewModel),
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
  List<AssetFuelLogUtilsAsset> _assets = const [];
  Map<String, String> _fuelTypes = const {};
  Map<String, String> _fuelUnits = const {};

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<UtilsCompanyModel> get companies => _companies;
  List<AssetFuelLogUtilsAsset> get assets => _assets;
  Map<String, String> get fuelTypes => _fuelTypes;
  Map<String, String> get fuelUnits => _fuelUnits;

  // Filter selections
  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedFuelType;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  String? get selectedCompanyId => _selectedCompanyId;
  int? get selectedAssetId => _selectedAssetId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedAssetId != null ? 1 : 0) +
      (_selectedFuelType != null ? 1 : 0) +
      (_dateFrom != null ? 1 : 0) +
      (_dateTo != null ? 1 : 0);
  String? get selectedFuelType => _selectedFuelType;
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

  late final list = PagedList<AssetFuelLogListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load fuel logs',
  );
  String? _searchQuery;
  double _grandTotalCost = 0.0;
  double _filteredTotalCost = 0.0;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AssetFuelLogListItem> get items => list.items;
  double get grandTotalCost => _grandTotalCost;
  double get filteredTotalCost => _filteredTotalCost;

  // History state
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? _historyById;
  String? _lastHistoryByIdId;

  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? get historyById => _historyById;

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _fuelTypes = utils.fuelTypes;
      _fuelUnits = utils.fuelUnits;

      if (_selectedCompanyId == null && _companies.isNotEmpty) {
        _selectedCompanyId = _companies.first.id;
      }

      if (_selectedCompanyId != null) {
        final withAssets = await _repository.fetchUtils(companyId: _selectedCompanyId);
        _assets = withAssets.assets ?? const [];
      }

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load utils', name: 'AssetFuelLogProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetFuelLogUtils> fetchUtilsForModal(String? companyId) {
    return _repository.fetchUtils(companyId: companyId);
  }

  Future<AssetFuelLogDetail> fetchDetailById(String pk) {
    return _repository.fetchById(pk);
  }

  // Filter selections
  Future<void> selectCompany(String? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    _selectedAssetId = null;
    _assets = const [];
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
      _assets = utils.assets ?? const [];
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

  Future<void> selectFuelType(String? key) async {
    if (key == _selectedFuelType) return;
    _selectedFuelType = key;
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

  Future<PageResult<AssetFuelLogListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchList(
      companyId: _selectedCompanyId,
      assetId: _selectedAssetId,
      fuelType: _selectedFuelType,
      dateFrom: _dateFrom != null ? _formatDateParam(_dateFrom!) : null,
      dateTo: _dateTo != null ? _formatDateParam(_dateTo!) : null,
      search: _searchQuery,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    if (!cancel.isCancelled) {
      _grandTotalCost = response.grandTotalCost;
      _filteredTotalCost = response.filteredTotalCost;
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
      CustomToast.showToast('Fuel log created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchList(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create fuel log', name: 'AssetFuelLogProvider.createLog.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create fuel log', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.createLog.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<AssetFuelLogDetail?> updateLog(String pk, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.update(pk, data);
      CustomToast.showToast('Fuel log updated successfully', type: ToastType.success);
      await fetchList(silent: true);
      return updated;
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update fuel log', name: 'AssetFuelLogProvider.updateLog.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update fuel log', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.updateLog.Exception');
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
      log(e.message ?? 'Failed to delete fuel log', name: 'AssetFuelLogProvider.deleteLog.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete fuel log', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.deleteLog.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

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
      log(e.message ?? 'Failed to load history', name: 'AssetFuelLogProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.fetchHistoryById.Exception');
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
    _fuelTypes = const {};
    _fuelUnits = const {};
    _selectedCompanyId = null;
    _selectedAssetId = null;
    _selectedFuelType = null;
    _dateFrom = null;
    _dateTo = null;
    list.reset();
    _searchQuery = null;
    _grandTotalCost = 0.0;
    _filteredTotalCost = 0.0;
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
