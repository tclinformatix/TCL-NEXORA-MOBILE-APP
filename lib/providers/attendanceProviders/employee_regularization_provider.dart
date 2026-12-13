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

  DataUiStatus _listStatus = DataUiStatus.initial;
  String? _listError;
  List<EmployeeRegularizationListItemModel> _items = const [];
  String? _search;
  int? _currentPage;
  int? _totalPages;
  int _pageSize = 20;

  DataUiStatus get listStatus => _listStatus;
  String? get listError => _listError;
  List<EmployeeRegularizationListItemModel> get items => _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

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

  Future<void> fetchRegularizations({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRegularizations(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) {
        await fetchRegularizations(page: 1);
      }
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchRegularizations(
        companyId: _selectedCompanyId,
        requestedStatus: _selectedRequestedStatus,
        status: _selectedStatus,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        search: _search,
        page: page,
        pageSize: _pageSize,
      );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load employee regularizations';
    } catch (_) {
      _listStatus = DataUiStatus.error;
      _listError = 'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  Future<void> selectCompany(int? id) async {
    if (id == _selectedCompanyId) return;
    _selectedCompanyId = id;
    notifyListeners();
    if (id == null) {
      _items = const [];
      _listStatus = DataUiStatus.initial;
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

  Future<void> goToFirstPage() => fetchRegularizations(page: 1);

  Future<void> goToPreviousPage() => canGoPrevious
      ? fetchRegularizations(page: _currentPage! - 1)
      : Future.value();

  Future<void> goToNextPage() => canGoNext
      ? fetchRegularizations(page: _currentPage! + 1)
      : Future.value();

  Future<void> goToLastPage() => _totalPages == null
      ? Future.value()
      : fetchRegularizations(page: _totalPages);

  Future<void> jumpToPage(int page) =>
      _totalPages == null || page < 1 || page > _totalPages!
      ? Future.value()
      : fetchRegularizations(page: page);

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRegularizations(page: 1);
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

  /// The page the list was on, used once by the first list fetch after a
  /// restore (a page that no longer exists falls back to the first).
  int? _restoredPage;

  int? _takeRestoredPage() {
    final page = _restoredPage;
    _restoredPage = null;
    return page;
  }

  @override
  Map<String, Object?>? captureNavigationState() {
    return {
      'page': _currentPage ?? _restoredPage,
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
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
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
    _listStatus = DataUiStatus.initial;
    _listError = null;
    _items = const [];
    _search = null;
    _currentPage = null;
    _totalPages = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    _lastHistoryId = null;
    notifyListeners();
  }
}
