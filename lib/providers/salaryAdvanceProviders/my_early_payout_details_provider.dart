import '../../repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import '../../utils/permission_registry.dart';
import 'early_payout_details_provider_base.dart';

/// State for a single My Early Payout's details page. Everything — permissions,
/// the record, update / submit / delete and the application PDF — comes from
/// [EarlyPayoutDetailsProviderBase]; the self-service feature adds nothing.
class MyEarlyPayoutDetailsProvider extends EarlyPayoutDetailsProviderBase {
  MyEarlyPayoutDetailsProvider({required MyEarlyPayoutRepository repository})
    : super(
        repository: repository,
        permissionFeature: PermissionFeature.myEarlyPayouts,
      );
}
