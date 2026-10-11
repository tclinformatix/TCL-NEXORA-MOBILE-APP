import '../../repositories/investmentManagementRepositories/my_investment_repository.dart';
import '../../utils/permission_registry.dart';
import 'investment_details_provider_base.dart';

/// State for a single My Investment Request's details page. Everything —
/// permissions (`view` / `update` / `cancel` / `submit`), the record and the
/// update / cancel / submit actions — comes from
/// [InvestmentDetailsProviderBase]; the self-service feature adds nothing.
class MyInvestmentDetailsProvider extends InvestmentDetailsProviderBase {
  MyInvestmentDetailsProvider({required MyInvestmentRepository repository})
    : super(
        repository: repository,
        permissionFeature: PermissionFeature.myInvestmentRequests,
      );
}
