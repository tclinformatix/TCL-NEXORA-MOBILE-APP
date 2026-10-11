import '../../models/investmentManagement/investment_models.dart';
import '../../repositories/investmentManagementRepositories/my_investment_repository.dart';
import '../../utils/permission_registry.dart';
import 'investments_provider_base.dart';

/// State for the My Investment Requests list screen. Permissions
/// (`view` / `create`), the Investment Type / Fiscal Year / Status filters,
/// search and the paginated list come from [InvestmentsProviderBase]; this adds
/// creating a declaration for the signed-in employee.
class MyInvestmentsProvider extends InvestmentsProviderBase {
  final MyInvestmentRepository _myRepository;

  MyInvestmentsProvider({required MyInvestmentRepository repository})
    : _myRepository = repository,
      super(
        repository: repository,
        permissionFeature: PermissionFeature.myInvestmentRequests,
      );

  /// Creates a Draft declaration and returns its id (null on failure).
  Future<int?> createInvestment(InvestmentFormData data) {
    return runCreate(() => _myRepository.createInvestment(data));
  }
}
