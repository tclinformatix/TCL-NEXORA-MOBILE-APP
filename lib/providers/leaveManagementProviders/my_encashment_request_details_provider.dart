import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../repositories/leaveManagementRepositories/my_encashment_request_repository.dart';
import '../../utils/permission_registry.dart';
import 'encashment_request_details_provider_base.dart';

/// State for a single My Encashment Request's details page. Permissions, the
/// record and the update / submit / cancel actions come from
/// [EncashmentRequestDetailsProviderBase]; this adds the signed-in employee's
/// own encashment summary for the edit form.
class MyEncashmentRequestDetailsProvider
    extends EncashmentRequestDetailsProviderBase {
  final MyEncashmentRequestRepository _myRepository;

  MyEncashmentRequestDetailsProvider({
    required MyEncashmentRequestRepository repository,
  }) : _myRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.myEncashmentRequests,
       );

  @override
  Future<MyEncashableModel> fetchEncashableForEdit(
    MyEncashmentDetailModel details,
  ) {
    return _myRepository.fetchEncashable(
      year: details.year,
      encashmentId: details.id,
    );
  }
}
