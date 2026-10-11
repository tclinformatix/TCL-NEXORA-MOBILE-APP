import '../../models/audit_history_models.dart';
import '../../models/investmentManagement/investment_models.dart';
import '../../repositories/investmentManagementRepositories/employee_investment_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import 'investment_details_provider_base.dart';

/// State for a single Employee Investment Management details page. Permissions
/// (`view` / `update` / `cancel` / `submit`), the record and the update / cancel /
/// submit actions come from [InvestmentDetailsProviderBase]; this adds the
/// `audit-view` permission and the per-record audit history.
class EmployeeInvestmentDetailsProvider extends InvestmentDetailsProviderBase {
  final EmployeeInvestmentRepository _employeeRepository;

  EmployeeInvestmentDetailsProvider({
    required EmployeeInvestmentRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeInvestmentManagement,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  // ── Audit history ─────────────────────────────────────────────────────────

  DataUiStatus _historyStatus = DataUiStatus.initial;
  String? _historyError;
  AuditHistoryByIdResponse<InvestmentHistoryByIdData>? _historyById;

  DataUiStatus get historyStatus => _historyStatus;
  String? get historyError => _historyError;
  AuditHistoryByIdResponse<InvestmentHistoryByIdData>? get historyById =>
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
      _historyError = error.message ?? 'Failed to load investment history';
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
