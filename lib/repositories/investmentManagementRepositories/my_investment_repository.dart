import '../../services/api_service.dart';
import 'investment_repository_base.dart';

/// HTTP client for the self-service My Investment Requests endpoints
/// (`/api/employee/employee/employee-investment-requests/`, HRM backend).
///
/// Everything comes from [InvestmentRepositoryBase]: a self-service declaration
/// is always the signed-in employee's own, so it needs no employee in its
/// payload and has no audit history.
class MyInvestmentRepository extends InvestmentRepositoryBase {
  MyInvestmentRepository({
    required ApiService apiService,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         endpoints: InvestmentEndpoints.self,
         backend: backend,
       );
}
