import '../../repositories/offboardingRepositories/my_resignation_repository.dart';
import '../../utils/permission_registry.dart';
import 'resignation_details_provider_base.dart';

/// State for a single My Resignation Requests details page: permissions
/// (`view` / `update` / `cancel` / `submit`), the record and the update / cancel /
/// submit actions, all from [ResignationDetailsProviderBase]. The self-service
/// router has no audit history, so there is nothing more.
class MyResignationDetailsProvider extends ResignationDetailsProviderBase {
  MyResignationDetailsProvider({required MyResignationRepository repository})
    : super(
        repository: repository,
        permissionFeature: PermissionFeature.myResignationRequests,
      );
}
