import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import 'early_payout_repository_base.dart';

/// HTTP client for the self-service My Early Payouts endpoints
/// (`/api/service_payroll/my-payroll-payment-collection/`, HRM backend).
///
/// Everything but creating a request comes from [EarlyPayoutRepositoryBase]:
/// a self-service request is always the signed-in employee's, so it needs no
/// employee or company in its payload.
class MyEarlyPayoutRepository extends EarlyPayoutRepositoryBase {
  MyEarlyPayoutRepository({
    required ApiService apiService,
    required DownloadManager downloadManager,
    BackendSource backend = BackendSource.hrm,
  }) : super(
         apiService: apiService,
         downloadManager: downloadManager,
         endpoints: EarlyPayoutEndpoints.self,
         backend: backend,
       );

  Future<MyEarlyPayoutDetailModel> createRequest({
    required int payrollRunId,
    required String reason,
    String remarks = '',
  }) async {
    final response = await apiService.post(
      endpoints.create,
      data: {'payroll_run': payrollRunId, 'reason': reason, 'remarks': remarks},
      requiresAuth: true,
      backend: backend,
    );
    return MyEarlyPayoutDetailModel.fromJson(
      decodeOrThrow(response, 'Failed to create early payout request'),
    );
  }
}
