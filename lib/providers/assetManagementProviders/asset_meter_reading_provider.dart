import 'dart:developer';

import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/assetManagement/asset_meter_reading_models.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/assetManagementRepositories/asset_meter_reading_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:provider/provider.dart';

import '../../models/utils_company_model.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../common/paged_list.dart';

class AssetMeterReadingProvider extends ChangeNotifier {
  final AssetMeterReadingRepository _repository;

  AssetMeterReadingProvider({required AssetMeterReadingRepository repository})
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
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.view),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.create),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.update),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.delete),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.auditView),
        PermissionCheckRequest(PermissionFeature.assetMeterReading, PermissionAction.auditViewModel),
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
  List<AssetMeterReadingUtilsAsset> _assets = const [];
  Map<String, String> _meterTypes = const {};

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<UtilsCompanyModel> get companies => _companies;
  List<AssetMeterReadingUtilsAsset> get assets => _assets;
  Map<String, String> get meterTypes => _meterTypes;

  // Filter selections
  String? _selectedCompanyId;
  int? _selectedAssetId;
  String? _selectedMeterType;
  DateTime? _dateFrom;
  DateTime? _dateTo;

  String? get selectedCompanyId => _selectedCompanyId;
  int? get selectedAssetId => _selectedAssetId;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedAssetId != null ? 1 : 0) +
      (_selectedMeterType != null ? 1 : 0) +
      (_dateFrom != null ? 1 : 0) +
      (_dateTo != null ? 1 : 0);
  String? get selectedMeterType => _selectedMeterType;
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

  late final list = PagedList<AssetMeterReadingListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load meter readings',
  );
  String? _searchQuery;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<AssetMeterReadingListItem> get items => list.items;

  // History state
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? _historyById;
  String? _lastHistoryByIdId;

  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;
  AuditHistoryByIdResponse<AssetMeterReadingHistoryData>? get historyById => _historyById;

  // Utils
  Future<void> fetchUtils() async {
    if (_utilsStatus == DataUiStatus.loading) return;
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companies = utils.companies;
      _meterTypes = utils.meterTypes;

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
      log(e.message ?? 'Failed to load utils', name: 'AssetMeterReadingProvider.fetchUtils.ApiException');
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load utils';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetMeterReadingProvider.fetchUtils.Exception');
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<AssetMeterReadingUtils> fetchUtilsForModal(String? companyId) {
    return _repository.fetchUtils(companyId: companyId);
  }

  Future<AssetMeterReadingDetail> fetchDetailById(String pk) {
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

  Future<void> selectMeterType(String? key) async {
    if (key == _selectedMeterType) return;
    _selectedMeterType = key;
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

  Future<PageResult<AssetMeterReadingListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchList(
      companyId: _selectedCompanyId,
      assetId: _selectedAssetId,
      meterType: _selectedMeterType,
      dateFrom: _dateFrom != null ? _formatDateParam(_dateFrom!) : null,
      dateTo: _dateTo != null ? _formatDateParam(_dateTo!) : null,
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

  Future<void> createReading(Map<String, dynamic> data) async {
    list.isSaving = true;

    try {
      await _repository.create(data);
      CustomToast.showToast('Meter reading created successfully', type: ToastType.success);
      list.isSaving = false;
      await fetchList(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to create reading', name: 'AssetMeterReadingProvider.createReading.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to create meter reading', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetMeterReadingProvider.createReading.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
    }
  }

  Future<AssetMeterReadingDetail?> updateReading(String pk, Map<String, dynamic> data) async {
    try {
      final updated = await _repository.update(pk, data);
      CustomToast.showToast('Meter reading updated successfully', type: ToastType.success);
      await fetchList(silent: true);
      return updated;
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to update reading', name: 'AssetMeterReadingProvider.updateReading.ApiException');
      CustomToast.showToast(e.message ?? 'Failed to update meter reading', type: ToastType.error);
      return null;
    } catch (e) {
      log(e.toString(), name: 'AssetMeterReadingProvider.updateReading.Exception');
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      return null;
    }
  }

  Future<void> deleteReading(String pk) async {
    list.isSaving = true;

    try {
      final message = await _repository.delete(pk);
      CustomToast.showToast(message, type: ToastType.success);
      list.isSaving = false;
      await fetchList(silent: true);
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to delete reading', name: 'AssetMeterReadingProvider.deleteReading.ApiException');
      list.isSaving = false;
      CustomToast.showToast(e.message ?? 'Failed to delete meter reading', type: ToastType.error);
    } catch (e) {
      log(e.toString(), name: 'AssetMeterReadingProvider.deleteReading.Exception');
      list.isSaving = false;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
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
      final result = await _repository.fetchHistoryById(id);
      _historyById = result;
      _historyByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      log(e.message ?? 'Failed to load history', name: 'AssetMeterReadingProvider.fetchHistoryById.ApiException');
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (e) {
      log(e.toString(), name: 'AssetMeterReadingProvider.fetchHistoryById.Exception');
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
    _meterTypes = const {};
    _selectedCompanyId = null;
    _selectedAssetId = null;
    _selectedMeterType = null;
    _dateFrom = null;
    _dateTo = null;
    list.reset();
    _searchQuery = null;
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
