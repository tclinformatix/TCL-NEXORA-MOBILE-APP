import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import '../common/paged_list.dart';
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
  DataUiStatus _createStatus = DataUiStatus.initial;

  String? _utilsError;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get listStatus => list.status;
  DataUiStatus get createStatus => _createStatus;
  String? get utilsError => _utilsError;
  String? get listError => list.error;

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

  late final list = PagedList<SalaryIncrementListItem>(
    fetch: _fetchPage,
    idOf: (item) => item.id,
    notify: notifyListeners,
    failure: 'Failed to load your salary increment requests',
  );

  List<SalaryIncrementListItem> get items => list.items;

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
      await fetchRequests();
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
    await fetchRequests();
  }

  Future<void> resetFilters() => selectStatus(null);

  // ── List fetch + pagination ───────────────────────────────────────────────

  /// Reads the list from the start, with the filters in force. [silent] keeps
  /// the rows and the place on screen: for after a change to one of them.
  Future<void> fetchRequests({bool silent = false}) async {
    await list.refresh(silent: silent);
  }

  Future<PageResult<SalaryIncrementListItem>> _fetchPage(
    int page,
    int pageSize,
    CancelToken cancel,
  ) async {
    final result = await _repository.fetchRequests(
      status: _selectedStatus,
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

  /// Reads the loaded rows again after the details screen changed a request
  /// (the two providers share no state).
  Future<void> refreshAfterChange() => fetchRequests(silent: true);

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
      await fetchRequests();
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

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'status': _selectedStatus};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedStatus = state['status'] as String?;
    notifyListeners();
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    _permissionStatus = DataUiStatus.initial;
    _hasViewPermission = false;
    _hasCreatePermission = false;

    _utilsStatus = DataUiStatus.initial;
    _createStatus = DataUiStatus.initial;
    _utilsError = null;

    _companies = const [];
    _statuses = defaultSalaryIncrementStatuses;
    _selectedStatus = null;

    list.reset();

    notifyListeners();
  }
}
