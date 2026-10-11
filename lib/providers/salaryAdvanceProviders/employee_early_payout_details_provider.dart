import '../../models/audit_history_models.dart';
import '../../models/salaryAdvance/employee_early_payout_models.dart';
import '../../repositories/salaryAdvanceRepositories/employee_early_payout_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'early_payout_details_provider_base.dart';

/// State for a single Employee Early Payout's details page. Permissions
/// (`view` / `update` / `delete` / `submit` / `export`), the record and the
/// update / submit / delete / PDF actions come from
/// [EarlyPayoutDetailsProviderBase]; this adds the `audit-view` permission, the
/// per-record audit history and Mark as Paid.
class EmployeeEarlyPayoutDetailsProvider
    extends EarlyPayoutDetailsProviderBase {
  final EmployeeEarlyPayoutRepository _employeeRepository;

  EmployeeEarlyPayoutDetailsProvider({
    required EmployeeEarlyPayoutRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeEarlyPayouts,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Mark as paid ──────────────────────────────────────────────────────────

  /// Marks the request paid. The doc lists no permission for this action, so the
  /// page gates it on the response's `can_mark_as_paid` alone.
  Future<bool> markAsPaid(int id) {
    return runMutation(
      id,
      () => _employeeRepository.markAsPaid(id),
      successMessage: 'Early payout marked as paid',
      failureMessage: 'Failed to mark early payout as paid',
    );
  }

  // ── Audit history ─────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<EarlyPayoutHistoryByIdData>? get historyById =>
      _historyById;

  Future<void> fetchHistoryById(int id, {bool force = false}) async {
    if (!force && _historyStatus == DataUiStatus.loading) return;
    _historyStatus = DataUiStatus.loading;
    _historyError = null;
    notifyListeners();
    try {
      final result = await _employeeRepository.fetchHistoryById(id);
      _historyById = result;
      _historyStatus = result.history.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (error) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError = error.message ?? 'Failed to load early payout history';
    } catch (_) {
      _historyById = null;
      _historyStatus = DataUiStatus.error;
      _historyError =
          'Network error. Please check your connection and try again.';
    }
    notifyListeners();
  }

  @override
  void resetState() {
    _historyStatus = DataUiStatus.initial;
    _historyError = null;
    _historyById = null;
    super.resetState();
  }
}
