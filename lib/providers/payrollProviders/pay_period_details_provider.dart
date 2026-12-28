import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/pay_period_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/payrollRepositories/pay_period_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../authProviders/auth_provider.dart';
import '../permissions_provider.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// State of one Pay Period details page.
///
/// **Route-scoped, not app-wide:** `PayPeriodDetailsScreen` creates it, so each
/// pushed page has its own state and nothing from a previously opened period is
/// ever on screen while a new one loads.
///
/// The whole page — period facts, KPIs, runs, breakdowns, disbursement, recovery
/// and alerts — is one `dashboard/` call, so there is a single status and error.
class PayPeriodDetailsProvider extends SafeChangeNotifier {
  final PayPeriodRepository _repository;
  final int periodId;

  PayPeriodDetailsProvider({
    required PayPeriodRepository repository,
    required this.periodId,
  }) : _repository = repository;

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

  /// Gates "Create Payroll Run", as the web's details page does.
  bool get hasCreatePermission => _hasCreatePermission;

  Future<void> checkPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    _permissionStatus = DataUiStatus.loading;
    notifyListeners();

    final permissionProvider = context.read<PermissionsProvider>();

    final results = await permissionProvider.bulkCheckPermissions(
      requests: [
        for (final action in const [
          PermissionAction.view,
          PermissionAction.create,
        ])
          PermissionCheckRequest(PermissionFeature.payPeriod, action),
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
        default:
          break;
      }
    }
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  // ── Dashboard ─────────────────────────────────────────────────────────────

  DataUiStatus _dashboardStatus = DataUiStatus.initial;
  String? _dashboardError;
  PayPeriodDashboard? _dashboard;

  /// Bumped per request: only the latest answer may land.
  int _token = 0;

  DataUiStatus get dashboardStatus => _dashboardStatus;
  String? get dashboardError => _dashboardError;
  PayPeriodDashboard? get dashboard => _dashboard;

  /// Loads the dashboard. [silent] keeps what is on screen while it reloads
  /// (pull-to-refresh), so the page does not flash a skeleton.
  Future<void> fetchDashboard({bool silent = false}) async {
    final token = ++_token;
    if (!silent || _dashboard == null) {
      _dashboardStatus = DataUiStatus.loading;
      _dashboardError = null;
      notifyListeners();
    }

    try {
      final result = await _repository.fetchDashboard(periodId);
      if (token != _token) return;
      _dashboard = result;
      _dashboardStatus = DataUiStatus.loaded;
      _dashboardError = null;
      notifyListeners();
    } on ApiException catch (e) {
      if (token != _token) return;
      _failDashboard(e.message ?? 'Failed to load the pay period dashboard');
    } catch (_) {
      if (token != _token) return;
      _failDashboard(_networkError);
    }
  }

  void _failDashboard(String message) {
    // A failed refresh keeps the last good page and reports on top of it.
    if (_dashboard == null) _dashboardStatus = DataUiStatus.error;
    _dashboardError = message;
    notifyListeners();
  }
}
