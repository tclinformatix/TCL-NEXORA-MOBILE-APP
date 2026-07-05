import 'dart:developer';

import 'package:flutter/material.dart';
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

  // List state
  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<AssetFuelLogListItem> _items = const [];
  List<AssetFuelLogListItem>? _localSearchResults;
  int? _currentPage;
  int? _totalPages;
  double _grandTotalCost = 0.0;
  double _filteredTotalCost = 0.0;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<AssetFuelLogListItem> get items => _localSearchResults ?? _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  double get grandTotalCost => _grandTotalCost;
  double get filteredTotalCost => _filteredTotalCost;

  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext => _currentPage != null && _totalPages != null && _currentPage! < _totalPages!;

  // History state
  DataUiStatus _modelHistoryStatus = DataUiStatus.initial;
  String? _modelHistoryError;
  AuditHistoryResponse? _modelHistory;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<AssetFuelLogHistoryData>? _historyById;
  String? _lastHistoryByIdId;

  DataUiStatus get modelHistoryStatus => _modelHistoryStatus;
  String? get modelHistoryError => _modelHistoryError;
  AuditHistoryResponse? get modelHistory => _modelHistory;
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
      _items = const [];
      _listStatus = DataUiStatus.empty;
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

  // Pagination
  Future<void> goToFirstPage() async {
    if (_currentPage == 1) return;
    await fetchList(page: 1);
  }

  Future<void> goToPreviousPage() async {
    if (!canGoPrevious) return;
    await fetchList(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (!canGoNext) return;
    await fetchList(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_currentPage == _totalPages) return;
    await fetchList(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > _totalPages!) return;
    await fetchList(page: page);
  }

  Future<void> handleSearch(String query) async {
    if (query.isEmpty) {
      _localSearchResults = null;
      notifyListeners();
      await fetchList();
      return;
    }
    final lower = query.toLowerCase();
    final local = _items
        .where((item) =>
            item.assetName.toLowerCase().contains(lower) ||
            item.fuelType.toLowerCase().contains(lower) ||
            (item.slipNo != null && item.slipNo!.toLowerCase().contains(lower)))
        .toList();
    if (local.isNotEmpty) {
      _localSearchResults = local;
      notifyListeners();
      return;
    }
    _localSearchResults = null;
    notifyListeners();
    await fetchList(searchQuery: query);
  }

  void clearSearch() {
    _localSearchResults = null;
    notifyListeners();
  }

  // CRUD
  Future<void> fetchList({int? page, String? searchQuery}) async {
    if (_selectedCompanyId == null) return;
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;

    try {
      final response = await _repository.fetchList(
        companyId: _selectedCompanyId,
        assetId: _selectedAssetId,
        fuelType: _selectedFuelType,
        dateFrom: _dateFrom != null ? _formatDateParam(_dateFrom!) : null,
        dateTo: _dateTo != null ? _formatDateParam(_dateTo!) : null,
        search: searchQuery,
        page: page,
      );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _grandTotalCost = response.grandTotalCost;
      _filteredTotalCost = response.filteredTotalCost;
      _listStatus = response.results.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load fuel logs', name: 'AssetFuelLogProvider.fetchList.ApiException');
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load fuel logs';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.fetchList.Exception');
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> createLog(Map<String, dynamic> data) async {
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      await _repository.create(data);
      CustomToast.showToast('Fuel log created successfully', type: ToastType.success);
      _listStatus = DataUiStatus.loaded;
      await fetchList();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create fuel log', name: 'AssetFuelLogProvider.createLog.ApiException');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create fuel log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.createLog.Exception');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<AssetFuelLogDetail?> updateLog(String pk, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.update(pk, data);
      CustomToast.showToast('Fuel log updated successfully', type: ToastType.success);
      await fetchList();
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
    _listStatus = DataUiStatus.loading;
    notifyListeners();

    try {
      final message = await _repository.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      _listStatus = DataUiStatus.loaded;
      await fetchList();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete fuel log', name: 'AssetFuelLogProvider.deleteLog.ApiException');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to delete fuel log', type: ToastType.error);
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.deleteLog.Exception');
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  // History
  Future<void> fetchModelHistory({bool force = false}) async {
    if (!force && _modelHistoryStatus == DataUiStatus.loading) return;
    _modelHistoryStatus = DataUiStatus.loading;
    _modelHistoryError = null;
    notifyListeners();

    try {
      final history = await _repository.fetchModelHistory();
      _modelHistory = history;
      _modelHistoryStatus = history.history.isNotEmpty ? DataUiStatus.loaded : DataUiStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetFuelLogProvider.fetchModelHistory.ApiException');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetFuelLogProvider.fetchModelHistory.Exception');
      _modelHistory = null;
      _modelHistoryStatus = DataUiStatus.error;
      _modelHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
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
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _items = const [];
    _localSearchResults = null;
    _currentPage = null;
    _totalPages = null;
    _grandTotalCost = 0.0;
    _filteredTotalCost = 0.0;
    _modelHistoryStatus = DataUiStatus.initial;
    _modelHistoryError = null;
    _modelHistory = null;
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
