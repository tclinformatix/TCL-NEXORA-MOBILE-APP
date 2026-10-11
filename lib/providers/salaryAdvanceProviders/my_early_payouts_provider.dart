import '../../repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import '../../utils/permission_registry.dart';
import 'early_payouts_provider_base.dart';

/// State for the My Early Payouts list screen. Permissions (`view` / `create`),
/// the Company / Payroll Run / Status filters, search, the paginated list and the
/// create form's payroll-run lookup come from [EarlyPayoutsProviderBase]; this
/// adds creating a request for the signed-in employee.
class MyEarlyPayoutsProvider extends EarlyPayoutsProviderBase {
  final MyEarlyPayoutRepository _myRepository;

  MyEarlyPayoutsProvider({required MyEarlyPayoutRepository repository})
    : _myRepository = repository,
      super(
        repository: repository,
        permissionFeature: PermissionFeature.myEarlyPayouts,
      );

  /// Creates a Draft request and returns its id (null on failure).
  Future<int?> createRequest({
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) {
    return runCreate(
      () => _myRepository.createRequest(
        payrollRunId: payrollRunId,
        reason: reason,
        remarks: remarks,
      ),
    );
  }
}
