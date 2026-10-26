import 'resignation_repository_base.dart';

/// HTTP client for the self-service My Resignation Requests endpoints
/// (`/api/employee/employee/employee-resignation-requests/`, HRM backend).
///
/// Everything comes from [ResignationRepositoryBase]: a self-service resignation
/// is always the signed-in employee's own, so it needs no employee in its
/// payload, and the router has no audit history.
class MyResignationRepository extends ResignationRepositoryBase {
  MyResignationRepository({required super.apiService, super.backend})
    : super(endpoints: ResignationEndpoints.self);
}
