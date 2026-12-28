import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/leaveManagement/my_leave_request_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import '../../routes/navigation_restorable.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State for the "Leave Balance" tab of My Leave Requests: permission, the
/// company + year filters and the signed-in employee's per-policy balances.
///
/// The tab is a dashboard, not a list — no search, no pagination — so the
/// KPI totals are derived here from the fetched balances.
class MyLeaveBalanceProvider extends SafeChangeNotifier
    implements NavigationRestorable {
  final MyLeaveRequestRepository _repository;

  MyLeaveBalanceProvider({required MyLeaveRequestRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  bool _hasViewPermission = false;
  DataUiStatus _permissionStatus = DataUiStatus.initial;

  bool get hasViewPermission => _hasViewPermission;
  DataUiStatus get permissionStatus => _permissionStatus;

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionsProvider = context.read<PermissionsProvider>();
    final results = await permissionsProvider.bulkCheckPermissions(
      requests: [
        PermissionCheckRequest(
          PermissionFeature.myLeaveRequests,
          PermissionAction.view,
        ),
      ],
      userId:
          permissionsProvider.loadedUserId ??
          context.read<AuthProvider>().currentUser!.username,
      forceRefresh: forceRefresh,
    );

    for (final result in results) {
      if (result.action == PermissionAction.view) {
        _hasViewPermission = result.allowed;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  DataUiStatus _utilsStatus = DataUiStatus.initial;
  String? _utilsError;
  List<EmployeeLeaveCompanyModel> _companies = const [];
  int? _selectedCompanyId;
  late int _selectedYear = DateTime.now().year;

  DataUiStatus get utilsStatus => _utilsStatus;
  String? get utilsError => _utilsError;
  List<EmployeeLeaveCompanyModel> get companies => _companies;
  int? get selectedCompanyId => _selectedCompanyId;
  int get selectedYear => _selectedYear;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedYear != DateTime.now().year ? 1 : 0);

  EmployeeLeaveCompanyModel? get selectedCompany {
    final id = _selectedCompanyId;
    if (id == null) return null;
    for (final company in _companies) {
      if (company.id == id) return company;
    }
    return null;
  }

  /// Six choices: the five years up to now plus next year (same window as the
  /// Leave Balance management screen's year filter).
  List<int> get years {
    final current = DateTime.now().year;
    return List.generate(6, (index) => current + 1 - index);
  }

  // ── Balances ──────────────────────────────────────────────────────────────

  DataUiStatus _balanceStatus = DataUiStatus.initial;
  String? _balanceError;
  List<MyLeaveBalanceModel> _balances = const [];
  int _requestSerial = 0;

  DataUiStatus get balanceStatus => _balanceStatus;
  String? get balanceError => _balanceError;
  List<MyLeaveBalanceModel> get balances => _balances;

  /// Days that can be booked right now, across every policy.
  double get totalUsable => _sum((b) => b.usableLeaveDays);

  /// Days already taken.
  double get totalUtilized => _sum((b) => b.totalUsedDays);

  /// Days held by requests that are still pending approval.
  double get totalPending => _sum((b) => b.pendingLeaveDays);

  /// Remaining balance before pending requests are deducted.
  double get totalBalance => _sum((b) => b.leaveBalance);

  /// Combined annual quota.
  double get totalEntitlement => _sum((b) => b.annualLeaveEntitlement);

  /// Percentage (0–100) of the combined quota already taken.
  double get utilizationPercent =>
      totalEntitlement <= 0 ? 0 : totalUtilized / totalEntitlement * 100;

  double _sum(double Function(MyLeaveBalanceModel) pick) =>
      _balances.fold(0, (total, balance) => total + pick(balance));

  // ── Fetching ──────────────────────────────────────────────────────────────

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
      final selected = _selectedCompanyId;
      if (selected == null || !_companies.any((c) => c.id == selected)) {
        _selectedCompanyId = _companies.firstOrNull?.id;
      }
      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
      await fetchBalances();
    } on ApiException catch (error) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = error.message ?? 'Failed to load leave balance filters';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError =
          'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchBalances() async {
    final serial = ++_requestSerial;
    _balanceStatus = DataUiStatus.loading;
    _balanceError = null;
    notifyListeners();
    try {
      final result = await _repository.fetchLeaveBalances(
        year: _selectedYear,
        companyId: _selectedCompanyId,
      );
      if (serial != _requestSerial) return;
      _balances = result;
      _balanceStatus = result.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      if (serial != _requestSerial) return;
      _balanceStatus = DataUiStatus.error;
      _balanceError = error.message ?? 'Failed to load leave balances';
    } catch (_) {
      if (serial != _requestSerial) return;
      _balanceStatus = DataUiStatus.error;
      _balanceError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  Future<void> selectCompany(int? companyId) async {
    if (companyId == _selectedCompanyId) return;
    _selectedCompanyId = companyId;
    await fetchBalances();
  }

  Future<void> selectYear(int? year) async {
    if (year == null || year == _selectedYear) return;
    _selectedYear = year;
    await fetchBalances();
  }

  Future<void> resetFilters() async {
    _selectedCompanyId = _companies.firstOrNull?.id;
    _selectedYear = DateTime.now().year;
    await fetchBalances();
  }
  // ── Back navigation ───────────────────────────────────────────────────────

  @override
  Map<String, Object?>? captureNavigationState() {
    return {'company': _selectedCompanyId, 'year': _selectedYear};
  }

  @override
  void restoreNavigationState(Map<String, Object?> state) {
    _selectedCompanyId = state['company'] as int?;
    _selectedYear = (state['year'] as int?) ?? DateTime.now().year;
    notifyListeners();
  }

  void resetDataAndState() {
    _hasViewPermission = false;
    _permissionStatus = DataUiStatus.initial;
    _utilsStatus = DataUiStatus.initial;
    _utilsError = null;
    _companies = const [];
    _selectedCompanyId = null;
    _selectedYear = DateTime.now().year;
    _balanceStatus = DataUiStatus.initial;
    _balanceError = null;
    _balances = const [];
    _requestSerial = 0;
    notifyListeners();
  }
}
