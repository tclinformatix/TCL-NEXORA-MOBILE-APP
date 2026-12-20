import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/employee_regularization_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class EmployeeRegularizationProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final EmployeeRegularizationRepository _repository;

  EmployeeRegularizationProvider({
    required EmployeeRegularizationRepository repository,
  }) : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;
  bool get hasAuditViewModelPermission => _hasAuditViewModelPermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularization,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularization,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularization,
          PermissionAction.auditViewModel,
        ),
      ],
      userId:
          permissionProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      switch (result.action) {
        case PermissionAction.view:
          _hasViewPermission = result.allowed;
          break;
        case PermissionAction.auditView:
          _hasAuditViewPermission = result.allowed;
          break;
        case PermissionAction.auditViewModel:
          _hasAuditViewModelPermission = result.allowed;
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<EmployeeRegularizationCompanyModel> _companies = const [];
  Map<String, String> _attendanceChoices = const {};
  Map<String, String> _statusChoices = const {};

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<EmployeeRegularizationCompanyModel> get companies => _companies;
  Map<String, String> get attendanceChoices => _attendanceChoices;
  Map<String, String> get statusChoices => _statusChoices;

  int? _selectedCompanyId;
  String? _selectedRequestedStatus;
  String? _selectedStatus;
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  int? get selectedCompanyId => _selectedCompanyId;
  String? get selectedRequestedStatus => _selectedRequestedStatus;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedRequestedStatus != null ? 1 : 0) +
      (_selectedStatus != null ? 1 : 0) +
      (_selectedStartDate != null ? 1 : 0) +
      (_selectedEndDate != null ? 1 : 0);
  String? get selectedStatus => _selectedStatus;
  DateTime? get selectedStartDate => _selectedStartDate;
  DateTime? get selectedEndDate => _selectedEndDate;

  EmployeeRegularizationCompanyModel? get selectedCompany {
    for (final company in _companies) {
      if (company.id == _selectedCompanyId) return company;
    }
    return null;
  }

  late final list = PagedList<EmployeeRegularizationListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load employee regularizations',
  );
  String? _search;

  DataUiStatus get listStatus => list.status;
  String? get listError => list.error;
  List<EmployeeRegularizationListItemModel> get items => list.items;

  AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>?
  _historyById;
  DataUiStatus _historyByIdStatus = DataUiStatus.initial;
  String? _historyByIdError;
  int? _lastHistoryId;

  AuditHistoryByIdResponse<EmployeeRegularizationHistoryDataModel>?
  get historyById => _historyById;
  DataUiStatus get historyByIdStatus => _historyByIdStatus;
  String? get historyByIdError => _historyByIdError;

  Future<void> fetchUtils({bool force = false}) async {
    if (!force &&
        (_utilsStatus == DataUiStatus.loading ||
            _utilsStatus == DataUiStatus.loaded)) {
      return;
    }
    _utilsStatus = DataUiStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils(staticData: true);
      _companies = utils.companies;
      _attendanceChoices = utils.attendanceChoices;
      _statusChoices = utils.statusChoices;
      _selectedCompanyId ??= _companies.firstOrNull?.id;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await fetchRegularizations();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load filter data';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRegularizations({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<EmployeeRegularizationListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final response = await _repository.fetchRegularizations(
      companyId: _selectedCompanyId,
      requestedStatus: _selectedRequestedStatus,
      status: _selectedStatus,
      startDate: _selectedStartDate,
      endDate: _selectedEndDate,
      search: _search,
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

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    if (id == null) {
      list.reset();
      notifyListeners();
      return;
    }
    await fetchRegularizations();
  }

  Future<void> selectRequestedStatus(String? value) async {
    if (value == _selectedRequestedStatus) return;
    _selectedRequestedStatus = value;
    notifyListeners();
    await fetchRegularizations();
  }

  Future<void> selectStatus(String? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchRegularizations();
  }

  Future<void> selectStartDate(DateTime? value) async {
    _selectedStartDate = value;
    if (value != null &&
        _selectedEndDate != null &&
        _selectedEndDate!.isBefore(value)) {
      _selectedEndDate = value;
    }
    notifyListeners();
    await fetchRegularizations();
  }

  Future<void> selectEndDate(DateTime? value) async {
    _selectedEndDate = value;
    if (value != null &&
        _selectedStartDate != null &&
        value.isBefore(_selectedStartDate!)) {
      _selectedStartDate = value;
    }
    notifyListeners();
    await fetchRegularizations();
  }

  Future<void> handleSearch(String value) async {
    _search = value.trim().isEmpty ? null : value.trim();
    await fetchRegularizations();
  }

  Future<void> clearSearch() async {
    _search = null;
    await fetchRegularizations();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedRequestedStatus = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    _search = null;
    notifyListeners();
    if (_selectedCompanyId != null) await fetchRegularizations();
  }

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force &&
        (_historyByIdStatus == DataUiStatus.loading ||
            (_historyByIdStatus == DataUiStatus.loaded &&
                _lastHistoryId == id))) {
      return;
    }
    _lastHistoryId = id;
    _historyByIdStatus = DataUiStatus.loading;
    _historyByIdError = null;
    notifyListeners();
    try {
      _historyById = await _repository.fetchHistoryById(id);
      _historyByIdStatus = _historyById!.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError = e.message ?? 'Failed to load audit history';
    } catch (_) {
      _historyById = null;
      _historyByIdStatus = DataUiStatus.error;
      _historyByIdError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'company': _selectedCompanyId,
      'requestedStatus': _selectedRequestedStatus,
      'status': _selectedStatus,
      'startDate': _selectedStartDate,
      'endDate': _selectedEndDate,
      'search': _search,
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedRequestedStatus = state['requestedStatus'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedStartDate = state['startDate'] as DateTime?;
    _selectedEndDate = state['endDate'] as DateTime?;
    _search = state['search'] as String?;
    notifyListeners();
  }

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasAuditViewPermission = false;
    _hasAuditViewModelPermission = false;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _attendanceChoices = const {};
    _statusChoices = const {};
    _selectedCompanyId = null;
    _selectedRequestedStatus = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    list.reset();
    _search = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryId = null;
    notifyListeners();
  }
}
