import '../../models/employee/working_location_transfer_models.dart';
import '../../repositories/employeeRepositories/working_location_transfer_repository.dart';
import '../../utils/permission_registry.dart';
import 'working_location_transfers_provider_base.dart';

/// State for the My Working Location Transfer Requests list screen. Everything
/// comes from [WorkingLocationTransfersProviderBase]; a self-service transfer is
/// always the signed-in employee's own, so this adds only the create call. The
/// list takes just a status filter and has no search (the self-service endpoint
/// supports neither a search nor any other filter), and the router has no audit
/// history.
class MyWorkingLocationTransfersProvider
    extends WorkingLocationTransfersProviderBase {
  final MyWorkingLocationTransferRepository _myRepository;

  MyWorkingLocationTransfersProvider({
    required MyWorkingLocationTransferRepository repository,
  }) : _myRepository = repository,
       super(
         repository: repository,
         permissionFeature: PermissionFeature.myWorkingLocationTransferRequests,
       );

  /// The company whose locations the employee may move to: their first (and
  /// usually only) company.
  int? get formCompanyId => companies.isEmpty ? null : companies.first.id;

  /// Creates a Draft transfer for the signed-in employee and returns its id (null
  /// on failure).
  Future<int?> createTransfer(WorkingLocationTransferFormData data) {
    return runCreate(() => _myRepository.createTransfer(data));
  }
}
