import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the My Encashment Requests list screen: permissions, the status
/// filter choices, the year-scoped encashment summary, the paginated list and
/// request creation.
///
/// The summary ([encashable]) and the list share the year filter; with no year
/// selected the list shows every year and the summary falls back to the
/// backend's default (the current year). Update / submit / cancel belong to the
/// details screen (`MyEncashmentRequestDetailsProvider`).
class MyEncashmentRequestsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final MyEncashmentRequestRepository _repository;

  MyEncashmentRequestsProvider({
    required MyEncashmentRequestRepository repository,
  }) : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    const feature = PermissionFeature.myEncashmentRequests;
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(feature, PermissionAction.view),
        PermissionCheckRequest(feature, PermissionAction.create),
      ],
      userId:
          permissionsProvider.loadedUserId ??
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
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Status ────────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _summaryStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _summaryError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get summaryStatus => _summaryStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get summaryError => _summaryError;
  String? get listError => list.error;

  // ── Filters ───────────────────────────────────────────────────────────────

  Map<String, String> _statuses = const {};
  String? _selectedStatus;
  int? _selectedYear;

  Map<String, String> get statuses => _statuses;
  String? get selectedStatus => _selectedStatus;
  int? get selectedYear => _selectedYear;

  List<int> get years => encashmentFilterYears();

  bool get hasActiveFilters => _selectedStatus != null || _selectedYear != null;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount =>
      (_selectedStatus != null ? 1 : 0) + (_selectedYear != null ? 1 : 0);

  // ── Summary ───────────────────────────────────────────────────────────────

  MyEncashableModel? _encashable;
  int _summarySerial = 0;

  MyEncashableModel? get encashable => _encashable;

  // ── List ──────────────────────────────────────────────────────────────────

  late final list = PagedList<MyEncashmentListItemModel>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load your encashment requests',
  );

  List<MyEncashmentListItemModel> get items => list.items;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the status choices, then the summary and the first page of the list
  /// together. The summary and list report their own errors, so only the
  /// status choices can put the whole screen into the utils-error state.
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
      _statuses = utils.statuses;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load encashment filters';
      notifyListeners();
      return;
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
      return;
    }
    await Future.wait([fetchSummary(), fetchRequests()]);
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRequests();
  }

  Future<void> selectYear(int? year) async {
    if (year == _selectedYear) return;
    _selectedYear = year;
    notifyListeners();
    await Future.wait([fetchSummary(), fetchRequests()]);
  }

  Future<void> resetFilters() async {
    final yearChanged = _selectedYear != null;
    _selectedStatus = null;
    _selectedYear = null;
    notifyListeners();
    await Future.wait([if (yearChanged) fetchSummary(), fetchRequests()]);
  }

  // ── Summary fetch ─────────────────────────────────────────────────────────

  Future<void> fetchSummary() async {
    final serial = ++_summarySerial;
    _summaryStatus = DataUiStatus.loading;
    _summaryError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchEncashable(year: _selectedYear);
      if (serial != _summarySerial) return;
      _encashable = result;
      _summaryStatus = DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _summarySerial) return;
      _encashable = null;
      _summaryStatus = DataUiStatus.error;
      _summaryError = error.message ?? 'Failed to load encashment summary';
    } catch (_) {
      if (serial != _summarySerial) return;
      _encashable = null;
      _summaryStatus = DataUiStatus.error;
      _summaryError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  // ── List fetch ────────────────────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRequests({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<MyEncashmentListItemModel>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchRequests(
      status: _selectedStatus,
      year: _selectedYear,
      page: page,
      pageSize: pageSize,
      cancelToken: cancel,
    );
    return (
      items: result.results,
      count: result.count,
      totalPages: result.totalPages,
    );
  }

  /// Re-syncs the summary and the current list page after the details screen
  /// changed a request (the two providers share no state).
  Future<void> refreshAfterChange() =>
      Future.wait([fetchSummary(), fetchRequests(silent: true)]);

  // ── Create ────────────────────────────────────────────────────────────────

  /// The current year's summary for the create form. Fetched separately from
  /// [encashable] because that one follows the year filter, while a new request
  /// always counts against the current year. Throws [ApiException] for the
  /// form to display.
  Future<MyEncashableModel> fetchEncashableForCreate() =>
      _repository.fetchEncashable();

  /// Creates a Draft request and returns its id (null on failure) so the
  /// screen can open it — submitting happens on the details page only.
  Future<int?> createRequest({
    required int numberOfDays,
    required String employeeComments,
  }) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _repository.createRequest(
        numberOfDays: numberOfDays,
        employeeComments: employeeComments,
      );
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Encashment request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await refreshAfterChange();
      return created.id;
    } on ApiException catch (error) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        error.message ?? 'Failed to create encashment request',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
    notifyListeners();
    return null;
  }

  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'status': _selectedStatus, 'year': _selectedYear};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedStatus = state['status'] as String?;
    _selectedYear = state['year'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _hasViewPermission = false;
    _hasCreatePermission = false;
    _permissionStatus = DataUiStatus.initial;

    _utilsStatus = DataUiStatus.initial;
    _summaryStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;
    _summaryError = null;

    _statuses = const {};
    _selectedStatus = null;
    _selectedYear = null;

    _encashable = null;
    _summarySerial = 0;

    list.reset();
    notifyListeners();
  }
}
