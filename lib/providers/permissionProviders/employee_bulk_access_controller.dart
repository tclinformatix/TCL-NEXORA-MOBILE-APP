import '../../models/permissions/employee_access_models.dart';
import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/employee_permission_repository.dart';
import 'bulk_access_controller.dart';

export 'bulk_access_controller.dart';

/// Grant-all / revoke-all for employees.
class EmployeeBulkAccessController
    extends BulkAccessController<UserBulkPreview> {
  final EmployeePermissionRepository _repository;
  final List<String> userIds;
  final bool allEmployees;

  EmployeeBulkAccessController({
    required EmployeePermissionRepository repository,
    required super.initialMode,
    this.userIds = const [],
    this.allEmployees = false,
    super.debounce,
  }) : _repository = repository,
       super(noun: 'employee');

  bool _liftDenies = false;
  bool _includeRoles = true;
  bool _includeDefaults = false;

  bool get liftDenies => _liftDenies;
  bool get includeRoles => _includeRoles;
  bool get includeDefaults => _includeRoles && _includeDefaults;

  void setLiftDenies(bool value) {
    if (value == _liftDenies) return;
    _liftDenies = value;
    refreshPreview();
  }

  void setIncludeRoles(bool value) {
    if (value == _includeRoles) return;
    _includeRoles = value;
    refreshPreview();
  }

  void setIncludeDefaults(bool value) {
    if (value == _includeDefaults) return;
    _includeDefaults = value;
    refreshPreview();
  }

  UserBulkRequest get _request => UserBulkRequest(
    userIds: userIds,
    allEmployees: allEmployees,
    liftDenies: _liftDenies,
    includeRoles: _includeRoles,
    includeDefaults: _includeDefaults,
  );

  @override
  Future<UserBulkPreview> loadPreview(BulkAccessMode mode) =>
      _repository.previewBulk(mode, _request);

  @override
  Future<BulkOperation> run(
    BulkAccessMode mode, {
    required String reason,
    required String confirmText,
  }) => _repository.runBulk(
    mode,
    _request,
    reason: reason,
    confirmText: confirmText,
  );
}
