import '../../models/offboarding/resignation_models.dart';
import '../../repositories/offboardingRepositories/my_resignation_repository.dart';
import '../../utils/permission_registry.dart';
import 'resignations_provider_base.dart';

/// State for the My Resignation Requests list screen. Everything comes from
/// [ResignationsProviderBase]; a self-service resignation is always the signed-in
/// employee's own, so this adds only the create call. The list takes just a
/// status filter and has no search (the self-service endpoint supports neither a
/// search nor any other filter), and the router has no audit history.
class MyResignationsProvider extends ResignationsProviderBase {
  final MyResignationRepository _myRepository;

  MyResignationsProvider({required MyResignationRepository repository})
    : _myRepository = repository,
      super(
        repository: repository,
        permissionFeature: PermissionFeature.myResignationRequests,
      );

  /// The company the employee's notice-period policies belong to: their first
  /// (usually only) company.
  int? get formCompanyId => companies.isEmpty ? null : companies.first.id;

  /// Creates a Draft resignation for the signed-in employee and returns its id
  /// (null on failure).
  Future<int?> createResignation(ResignationFormData data) {
    return runCreate(() => _myRepository.createResignation(data));
  }
}
