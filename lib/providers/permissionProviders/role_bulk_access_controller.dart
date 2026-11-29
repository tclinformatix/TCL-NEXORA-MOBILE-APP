import '../../models/permissions/role_access_models.dart';
import '../../repositories/permissionRepositories/role_management_repository.dart';
import 'bulk_access_controller.dart';

export 'bulk_access_controller.dart';

/// Grant-all / revoke-all for roles.
class RoleBulkAccessController extends BulkAccessController<RoleBulkPreview> {
  final RoleManagementRepository _repository;
  final List<int> roleIds;
  final bool allRoles;

  RoleBulkAccessController({
    required RoleManagementRepository repository,
    required super.initialMode,
    this.roleIds = const [],
    this.allRoles = false,
    super.debounce,
  }) : _repository = repository,
       super(noun: 'role');

  bool _includeSystemRoles = false;
  bool get includeSystemRoles => _includeSystemRoles;

  void setIncludeSystemRoles(bool value) {
    if (value == _includeSystemRoles) return;
    _includeSystemRoles = value;
    refreshPreview();
  }

  RoleBulkRequest get _request => RoleBulkRequest(
    roleIds: roleIds,
    allRoles: allRoles,
    includeSystemRoles: _includeSystemRoles,
  );

  @override
  Future<RoleBulkPreview> loadPreview(BulkAccessMode mode) =>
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
