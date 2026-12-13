import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/pagination_utils.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the My Salary Increment Requests list screen: permissions, the
/// Status filter, the employee's paginated list and request creation.
///
/// The backend lists only the signed-in employee's own requests, so the company
/// plays no part in the list; the companies are loaded for the create form,
/// whose designations, structures, locations and departments belong to one.
/// Update / submit / cancel belong to the details screen
/// (`MySalaryIncrementDetailsProvider`).
class MySalaryIncrementsProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final MySalaryIncrementRepository _repository;

  MySalaryIncrementsProvider({required MySalaryIncrementRepository repository})
    : _repository = repository;

  static const String _networkError =
      'Network error. Please check your connection and try again.';

  // ── Permissions ───────────────────────────────────────────────────────────

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;

  /// `loading` until the (forced) permission check has answered, so the screen
  /// shows a spinner instead of flashing the no-permission view.
  DataUiStatus get permissionStatus => _permissionStatus;
  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();
    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in [PermissionAction.view, PermissionAction.create])
          PermissionCheckRequest(
            PermissionFeature.employeeSalaryIncrementRequest,
            action,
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
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Statuses / errors ─────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _listStatus = DataUiStatus.initial;
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _listError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => _listStatus;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => _listError;

  // ── Filter / companies ────────────────────────────────────────────────────

  List<SalaryTypeCompanyModel> _companies = const [];
  List<SalaryTypeChoice> _statuses = defaultSalaryIncrementStatuses;
  String? _selectedStatus;

  /// The companies the create form may pick from.
  List<SalaryTypeCompanyModel> get companies => _companies;

  /// The company a new request starts in: the user's first.
  int? get defaultCompanyId => _companies.firstOrNull?.id;
  List<SalaryTypeChoice> get statuses => _statuses;
  String? get selectedStatus => _selectedStatus;

  /// How many filters the drawer has set; the filter button's badge shows it.
  int get activeFilterCount => _selectedStatus != null ? 1 : 0;

  // ── List ──────────────────────────────────────────────────────────────────

  List<SalaryIncrementListItem> _items = const [];
  int? _currentPage;
  int? _totalPages;
  int _pageSize = PaginationUtils.defaultPageSize;

  /// Bumped per list request (and on reset): only the latest one may land.
  int _listToken = 0;

  List<SalaryIncrementListItem> get items => _items;
  int? get currentPage => _currentPage;
  int? get totalPages => _totalPages;
  int get pageSize => _pageSize;
  bool get canGoPrevious => _currentPage != null && _currentPage! > 1;
  bool get canGoNext =>
      _currentPage != null &&
      _totalPages != null &&
      _currentPage! < _totalPages!;

  // ── Utils ─────────────────────────────────────────────────────────────────

  /// Loads the companies and status choices, then the first page of the list.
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
      if (utils.statuses.isNotEmpty) _statuses = utils.statuses;
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      await fetchRequests(page: 1);
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load salary increment filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = _networkError;
      notifyListeners();
    }
  }

  Future<void> selectStatus(String? status) async {
    if (status == _selectedStatus) return;
    _selectedStatus = status;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  Future<void> resetFilters() => selectStatus(null);

  // ── List fetch + pagination ───────────────────────────────────────────────

  Future<void> fetchRequests({int? page}) async {
    final restoredPage = _takeRestoredPage();
    if (page == null && restoredPage != null && restoredPage != 1) {
      await fetchRequests(page: restoredPage);
      // The data may have shrunk since the page was left.
      if (_listStatus == DataUiStatus.error) await fetchRequests(page: 1);
      return;
    }
    final token = ++_listToken;
    _listStatus = DataUiStatus.loading;
    _listError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchRequests(
        status: _selectedStatus,
        page: page,
        pageSize: _pageSize,
      );
      if (token != _listToken) return;
      _items = result.results;
      _currentPage = result.currentPage;
      _totalPages = result.totalPages;
      _listStatus = result.results.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = e.message ?? 'Failed to load your salary increment requests';
    } catch (_) {
      if (token != _listToken) return;
      _listStatus = DataUiStatus.error;
      _listError = _networkError;
    }
    notifyListeners();
  }

  /// Re-syncs the current list page after the details screen changed a request
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchRequests(page: _currentPage);

  Future<void> goToFirstPage() async => fetchRequests(page: 1);

  Future<void> goToPreviousPage() async {
    if (canGoPrevious) await fetchRequests(page: _currentPage! - 1);
  }

  Future<void> goToNextPage() async {
    if (canGoNext) await fetchRequests(page: _currentPage! + 1);
  }

  Future<void> goToLastPage() async {
    if (_totalPages != null) await fetchRequests(page: _totalPages);
  }

  Future<void> jumpToPage(int page) async {
    if (_totalPages == null || page < 1 || page > (_totalPages ?? 1)) return;
    await fetchRequests(page: page);
  }

  Future<void> changePageSize(int pageSize) async {
    if (_pageSize == pageSize) return;
    _pageSize = pageSize;
    notifyListeners();
    await fetchRequests(page: 1);
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates a draft request and returns its id (null on failure) so the
  /// screen can open it — submitting happens on the details page only.
  Future<int?> createRequest(Map<String, dynamic> data) async {
    _createStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final created = await _repository.createRequest(data);
      _createStatus = DataUiStatus.loaded;
      CustomToast.showToast(
        'Salary increment request created successfully',
        type: ToastType.success,
      );
      notifyListeners();
      await fetchRequests(page: 1);
      return created.id;
    } on ApiException catch (e) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(
        e.message ?? 'Failed to create salary increment request',
        type: ToastType.error,
      );
    } catch (_) {
      _createStatus = DataUiStatus.error;
      CustomToast.showToast(_networkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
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
    return {'page': _currentPage ?? _restoredPage, 'status': _selectedStatus};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedStatus = state['status'] as String?;
    _restoredPage = state['page'] as int?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _restoredPage = null;
    _listToken++;

    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;

    _utilsStatus = DataUiStatus.initial;
    _listStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;
    _listError = null;

    _companies = const [];
    _statuses = defaultSalaryIncrementStatuses;
    _selectedStatus = null;

    _items = const [];
    _currentPage = null;
    _totalPages = null;

    notifyListeners();
  }
}
