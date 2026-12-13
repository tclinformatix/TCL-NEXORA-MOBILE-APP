import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/employee_regularization_models.dart';
import '../../models/attendance/my_regularization_request_models.dart';
import '../../models/audit_history_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/attendanceRepositories/my_regularization_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class MyRegularizationRequestProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final MyRegularizationRequestRepository _repository;

  MyRegularizationRequestProvider({
    required MyRegularizationRequestRepository repository,
  }) : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasAuditViewPermission = false;
  bool _hasAuditViewModelPermission = false;

  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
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
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.view,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.create,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
          PermissionAction.auditView,
        ),
        PermissionCheckRequest(
          PermissionFeature.attendanceRegularizationRequest,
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
        case PermissionAction.create:
          _hasCreatePermission = result.allowed;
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
      final utils = await _repository.fetchStaticUtils();
      _companies = utils.companies;
      _attendanceChoices = utils.attendanceChoices;
      _statusChoices = utils.statusChoices;
      _selectedCompanyId ??= _companies.firstOrNull?.id;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      if (_selectedCompanyId != null) await fetchRequests();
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

  Future<void> fetchRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequests(page: 1);
      return;
    }
    if (_listStatus == DataUiStatus.loading) return;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();

    try {
      final response = await _repository.fetchRequests(
        companyId: _selectedCompanyId,
        requestedStatus: _selectedRequestedStatus,
        status: _selectedStatus,
        startDate: _selectedStartDate,
        endDate: _selectedEndDate,
        page: page,
        pageSize: _pageSize,
      );
      _items = response.results;
      _currentPage = response.currentPage;
      _totalPages = response.totalPages;
      _listStatus = _items.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
    } on ApiException catch (e) {
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load regularization requests';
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
    await fetchRequests();
  }

  Future<void> selectRequestedStatus(String? value) async {
    if (value == _selectedRequestedStatus) return;
    _selectedRequestedStatus = value;
    notifyListeners();
    await fetchRequests();
  }

  Future<void> selectStatus(String? value) async {
    if (value == _selectedStatus) return;
    _selectedStatus = value;
    notifyListeners();
    await fetchRequests();
  }

  Future<void> selectStartDate(DateTime? value) async {
    _selectedStartDate = value;
    if (value != null &&
        _selectedEndDate != null &&
        _selectedEndDate!.isBefore(value)) {
      _selectedEndDate = value;
    }
    notifyListeners();
    await fetchRequests();
  }

  Future<void> selectEndDate(DateTime? value) async {
    _selectedEndDate = value;
    if (value != null &&
        _selectedStartDate != null &&
        value.isBefore(_selectedStartDate!)) {
      _selectedStartDate = value;
    }
    notifyListeners();
    await fetchRequests();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedRequestedStatus = null;
    _selectedStatus = null;
    _selectedStartDate = null;
    _selectedEndDate = null;
    notifyListeners();
    if (_selectedCompanyId != null) await fetchRequests();
  }

  Future<void> goToFirstPage() => fetchRequests(page: 1);

  Future<void> goToPreviousPage() =>
      canGoPrevious ? fetchRequests(page: _currentPage! - 1) : Future.value();

  Future<void> goToNextPage() =>
      canGoNext ? fetchRequests(page: _currentPage! + 1) : Future.value();

  Future<void> goToLastPage() =>
      _totalPages == null ? Future.value() : fetchRequests(page: _totalPages);

  Future<void> jumpToPage(int page) =>
      _totalPages == null || page < 1 || page > _totalPages!
      ? Future.value()
      : fetchRequests(page: page);

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> fetchHistoryById({required int id, bool force = false}) async {
    if (!force && _historyByIdStatus == DataUiStatus.loading) return;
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

  // ── Create-request flow — driven by MyRegularizationCreateModal ────────
  //
  // The modal owns its own company/date pickers (a user may create a
  // request under a different company than the one currently filtered, same
  // reasoning as the Workshifts form), and calls back into these methods to
  // fetch attendance and leave options live while it's open.

  DataUiStatus _createAttendanceStatus = DataUiStatus.initial;
  String? _createAttendanceError;
  MyRegularizationAttendanceModel? _createAttendance;

  DataUiStatus get createAttendanceStatus => _createAttendanceStatus;
  String? get createAttendanceError => _createAttendanceError;
  MyRegularizationAttendanceModel? get createAttendance => _createAttendance;

  Future<void> fetchCreateAttendance({
    required int companyId,
    required DateTime date,
  }) async {
    _createAttendanceStatus = DataUiStatus.loading;
    _createAttendanceError = null;
    _createAttendance = null;
    notifyListeners();
    try {
      final attendance = await _repository.fetchAttendance(
        companyId: companyId,
        date: date,
      );
      if (attendance.isLocked) {
        _createAttendanceStatus = DataUiStatus.error;
        _createAttendanceError =
            'This attendance record is locked and cannot be regularized.';
      } else if (attendance.appliedForRegularization) {
        _createAttendanceStatus = DataUiStatus.error;
        _createAttendanceError =
            'A regularization request already exists for this date.';
      } else if (attendance.isRegularized) {
        _createAttendanceStatus = DataUiStatus.error;
        _createAttendanceError =
            'This attendance record has already been regularized.';
      } else {
        _createAttendance = attendance;
        _createAttendanceStatus = DataUiStatus.loaded;
      }
    } on ApiException catch (e) {
      _createAttendanceStatus = DataUiStatus.error;
      _createAttendanceError =
          e.message ??
          'No attendance record exists on this date for the current employee.';
    } catch (_) {
      _createAttendanceStatus = DataUiStatus.error;
      _createAttendanceError =
          'Network error. Please check your connection and try again.';
    } finally {
      notifyListeners();
    }
  }

  void resetCreateAttendance() {
    _createAttendanceStatus = DataUiStatus.initial;
    _createAttendanceError = null;
    _createAttendance = null;
    _createLeaveOptions = MyRegularizationLeaveOptionsList.initial();
    _createLeaveOptionsLoading = false;
    _createLeaveOptionsLoadingMore = false;
    notifyListeners();
  }

  MyRegularizationLeaveOptionsList _createLeaveOptions =
      MyRegularizationLeaveOptionsList.initial();
  bool _createLeaveOptionsLoading = false;
  bool _createLeaveOptionsLoadingMore = false;

  MyRegularizationLeaveOptionsList get createLeaveOptions =>
      _createLeaveOptions;
  bool get createLeaveOptionsLoading => _createLeaveOptionsLoading;
  bool get createLeaveOptionsLoadingMore => _createLeaveOptionsLoadingMore;

  Future<void> loadCreateLeaveOptions({
    required int companyId,
    String? search,
  }) async {
    _createLeaveOptionsLoading = true;
    notifyListeners();
    try {
      _createLeaveOptions = await _repository.fetchLeaveOptions(
        companyId: companyId,
        search: search,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load leave types',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _createLeaveOptionsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreCreateLeaveOptions({required int companyId}) async {
    if (_createLeaveOptionsLoadingMore || !_createLeaveOptions.hasMore) return;
    _createLeaveOptionsLoadingMore = true;
    notifyListeners();
    try {
      final nextPage = await _repository.fetchLeaveOptions(
        companyId: companyId,
        pageParams: _createLeaveOptions.nextPageQueryParams,
      );
      _createLeaveOptions = _createLeaveOptions.appendPage(nextPage);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to load more leave types',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    } finally {
      _createLeaveOptionsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<bool> createRequest(Map<String, dynamic> data) async {
    try {
      await _repository.createRequest(data);
      CustomToast.showToast(
        'Regularization request created successfully',
        type: ToastType.success,
      );
      await fetchRequests();
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to create regularization request',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    return false;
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
    };
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedRequestedStatus = state['requestedStatus'] as String?;
    _selectedStatus = state['status'] as String?;
    _selectedStartDate = state['startDate'] as DateTime?;
    _selectedEndDate = state['endDate'] as DateTime?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  void resetDataAndState() {
    _restoredPage = null;
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;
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
    _currentPage = null;
    _totalPages = null;
    _historyById = null;
    _historyByIdStatus = DataUiStatus.initial;
    _historyByIdError = null;
    resetCreateAttendance();
    notifyListeners();
  }
}
