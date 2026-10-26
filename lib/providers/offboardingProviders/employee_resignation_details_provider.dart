import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../repositories/offboardingRepositories/employee_resignation_repository.dart';
import '../../utils/permission_registry.dart';
import 'offboarding_history_mixin.dart';
import 'resignation_details_provider_base.dart';

/// State for a single Employee Resignation Management details page. Permissions
/// (`view` / `update` / `cancel` / `submit`), the record and the update / cancel /
/// submit actions come from [ResignationDetailsProviderBase]; this adds the
/// `audit-view` permission and the per-record audit history.
class EmployeeResignationDetailsProvider extends ResignationDetailsProviderBase
    with OffboardingHistoryMixin {
  final EmployeeResignationRepository _employeeRepository;

  EmployeeResignationDetailsProvider({
    required EmployeeResignationRepository repository,
  }) : _employeeRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.employeeResignationManagement,
         extraPermissionActions: const [PermissionAction.auditView],
       );

  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);

  @override
  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>>
  requestHistoryById(int id) => _employeeRepository.fetchHistoryById(id);

  @override
  void resetState() {
    resetHistory();
    super.resetState();
  }
}
