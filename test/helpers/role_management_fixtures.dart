import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permissions/permission_matrix_models.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/repositories/permissionRepositories/role_management_repository.dart';
import 'package:nexora/utils/api_exception.dart';

Map<String, dynamic> roleJson({
  int id = 1,
  String name = 'Finance Manager',
  String description = 'Looks after the money',
  bool active = true,
  bool system = false,
  int permissions = 4,
  int users = 2,
}) => {
  'id': id,
  'name': name,
  'description': description,
  'is_active': active,
  'is_system_role': system,
  'permissions_count': permissions,
  'users_count': users,
  'created_at': '2026-09-01T10:00:00+06:00',
  'updated_at': '2026-10-02T10:00:00+06:00',
};

RoleModel role({
  int id = 1,
  String name = 'Finance Manager',
  bool active = true,
  bool system = false,
  int users = 2,
}) => RoleModel.fromJson(
  roleJson(id: id, name: name, active: active, system: system, users: users),
);

/// Two modules: Payroll (with a child feature) and Leave.
Map<String, dynamic> matrixJson({
  Map<String, String> run = const {'view': 'granted', 'create': 'none'},
}) => {
  'actions': [
    {'name': 'view', 'label': 'View'},
    {'name': 'create', 'label': 'Create'},
    {'name': 'approve', 'label': 'Approve'},
  ],
  'features': [
    {
      'name': 'payroll',
      'label': 'Payroll',
      'depth': 0,
      'module': 'payroll',
      'module_label': 'Payroll',
      'cells': {'view': 'none'},
    },
    {
      'name': 'payroll-run',
      'label': 'Payroll Run',
      'depth': 1,
      'module': 'payroll',
      'module_label': 'Payroll',
      'cells': run,
    },
    {
      'name': 'leave',
      'label': 'Leave',
      'depth': 0,
      'module': 'leave',
      'module_label': 'Leave Management',
      'cells': {'view': 'none', 'approve': 'none'},
    },
  ],
  'totals': {'granted': run.values.where((s) => s == 'granted').length},
};

PermissionMatrixData matrixData() =>
    PermissionMatrixData.fromJson(matrixJson());

Map<String, dynamic> impactJson({int affected = 1, bool canDelete = true}) => {
  'role': {'id': 1, 'name': 'Finance Manager', 'is_active': true},
  'can_delete': canDelete,
  'blocked_reason': canDelete ? null : 'System roles cannot be deleted',
  'permissions_count': 4,
  'members_count': 2,
  'dormant_members_count': 0,
  'affected_count': affected,
  'unaffected_count': 2 - affected,
  'permissions_lost_total': affected * 3,
  'hidden_members_count': 0,
  'members_truncated': false,
  'members': [
    {
      'id': 'E1',
      'employee_id': 'E1',
      'name': 'Ayesha Rahman',
      'lost_count': affected > 0 ? 3 : 0,
      'kept_count': 1,
      'lost': [
        {
          'feature': 'payroll-run',
          'label': 'Payroll Run',
          'actions': ['View', 'Create'],
        },
      ],
    },
  ],
};

DirectoryEmployee employee(
  String id,
  String name, {
  Set<int> roles = const {},
  bool login = true,
}) => DirectoryEmployee(
  id: id,
  employeeId: id,
  name: name,
  department: 'Accounts',
  roleIds: roles,
  hasLogin: login,
);

BulkOperation bulkOperation({
  int id = 7,
  String operation = 'REVOKE_ALL',
  bool canUndo = true,
}) => BulkOperation(
  id: id,
  operation: operation,
  label: operation == 'REVOKE_ALL' ? 'Revoke all' : 'Grant all',
  subjects: 1,
  subjectNames: const ['Finance Manager'],
  reason: 'Cleanup',
  performedBy: 'Admin',
  canUndo: canUndo,
);

class FakeRoleRepository extends Fake implements RoleManagementRepository {
  List<RoleModel> roles = [
    role(),
    role(id: 2, name: 'General Employee', system: true, users: 9),
  ];
  RoleSummary summary = const RoleSummary(
    total: 2,
    active: 2,
    system: 1,
    custom: 1,
    membersAssigned: 11,
  );
  PermissionMatrixData matrix = matrixData();
  List<DirectoryEmployee> directory = [
    employee('E2', 'Bashir Khan'),
    employee('E1', 'Ayesha Rahman', roles: {1}),
    employee('E3', 'Chandan Roy', login: false),
  ];
  ScopeOptions scopeOptions = const ScopeOptions(
    companies: [
      ScopeCompany(id: 1, name: 'Acme'),
      ScopeCompany(id: 2, name: 'Globex'),
    ],
    locations: [
      ScopeLocation(id: 10, name: 'Dhaka Office', companyId: 1),
      ScopeLocation(id: 20, name: 'Sylhet Office', companyId: 2),
    ],
  );
  RoleScope scope = const RoleScope(companyIds: {1}, locationIds: {10});
  RoleDeleteImpact impact = RoleDeleteImpact.fromJson(impactJson());
  RoleBulkPreview preview = const RoleBulkPreview(
    subjects: 1,
    permissionsTotal: 50,
    toGrant: 46,
    toRemove: 4,
    subjectNames: ['Finance Manager'],
  );
  List<BulkOperation> operations = [bulkOperation()];
  List<MembershipFailure> failures = const [];

  /// Thrown by every write while set.
  ApiException? writeError;
  ApiException? readError;
  ApiException? undoConflict;

  /// How many rows the two logs report in total.
  int operationCount = 1;
  int logCount = 1;
  final List<Map<String, Object?>> logQueries = [];

  /// What was asked for and written, in order.
  final List<String> calls = [];
  final List<Map<String, Object?>> listQueries = [];

  void _write(String call) {
    calls.add(call);
    final error = writeError;
    if (error != null) throw error;
  }

  void _read() {
    final error = readError;
    if (error != null) throw error;
  }

  @override
  Future<RolePage> fetchRoles({
    int page = 1,
    int pageSize = 20,
    String? search,
    String? status,
    String? type,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'page': page,
      'pageSize': pageSize,
      'search': search,
      'status': status,
      'type': type,
    });
    _read();
    return RolePage(
      results: roles,
      count: roles.length,
      page: page,
      summary: summary,
    );
  }

  @override
  Future<RoleModel?> fetchRole(int id) async {
    _read();
    return roles.where((r) => r.id == id).firstOrNull;
  }

  @override
  Future<RoleModel> createRole(RoleFormData data) async {
    _write('create ${data.name}');
    final created = role(id: 3, name: data.name, users: 0);
    roles = [...roles, created];
    return created;
  }

  @override
  Future<void> updateRole(int id, RoleFormData data) async =>
      _write('update $id ${data.name} ${data.isActive}');

  @override
  Future<RoleDeleteImpact> fetchDeleteImpact(int id) async => impact;

  @override
  Future<int> deleteRole(int id) async {
    _write('delete $id');
    roles = roles.where((r) => r.id != id).toList();
    return 2;
  }

  @override
  Future<AuditHistoryByIdResponse<RoleHistoryModuleData>> fetchHistoryById(
    int id,
  ) async => AuditHistoryByIdResponse.fromJson(
    json: {
      'total_changes': 1,
      'history': [
        {
          'id': 'h1',
          'timestamp': '2026-10-02T10:00:00+06:00',
          'action': 'CREATE',
          'action_type': 'Create',
          'performed_by': 'Admin',
          'summary': 'Role created',
          'changes_made': const [],
        },
      ],
    },
    moduleDataParser: RoleHistoryModuleData.fromJson,
  );

  @override
  Future<PermissionMatrixData> fetchMatrix(int roleId, {String? search}) async {
    calls.add('matrix ${search ?? ''}'.trim());
    _read();
    if (search == null) return matrix;
    final term = search.toLowerCase();
    return PermissionMatrixData(
      actions: matrix.actions,
      features: matrix.features
          .where((f) => f.label.toLowerCase().contains(term))
          .toList(),
    );
  }

  @override
  Future<int> applyMatrix(
    int roleId, {
    required List<PermissionPair> grants,
    required List<PermissionPair> revokes,
  }) async {
    String keys(List<PermissionPair> pairs) =>
        pairs.map((p) => '${p.feature}:${p.action}').join(',');
    _write('apply +${keys(grants)} -${keys(revokes)}');
    return 0;
  }

  @override
  Future<List<DirectoryEmployee>> fetchDirectory() async {
    _read();
    return directory;
  }

  @override
  Future<List<MembershipFailure>> changeMembers(
    int roleId,
    List<String> userIds, {
    required bool add,
  }) async {
    _write('${add ? 'add' : 'remove'} ${userIds.join(',')}');
    return add ? failures : const [];
  }

  @override
  Future<ScopeOptions> fetchScopeOptions() async {
    _read();
    return scopeOptions;
  }

  @override
  Future<RoleScope> fetchScope(int roleId) async => scope;

  @override
  Future<void> assignScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) async => _write('assign $companyIds $locationIds');

  @override
  Future<void> removeScope(
    int roleId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) async => _write('unassign $companyIds $locationIds');

  @override
  Future<RoleBulkPreview> previewBulk(
    BulkAccessMode mode,
    RoleBulkRequest request,
  ) async {
    calls.add('preview ${mode.name} ${request.toJson()['role_ids']}');
    _read();
    return preview;
  }

  @override
  Future<BulkOperation> runBulk(
    BulkAccessMode mode,
    RoleBulkRequest request, {
    required String reason,
    required String confirmText,
  }) async {
    _write('bulk ${mode.name} "$reason" "$confirmText"');
    return bulkOperation();
  }

  @override
  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async {
    calls.add('operations $page $pageSize');
    _read();
    return BulkOperationPage(
      results: operations,
      count: operations.isEmpty ? 0 : operationCount,
    );
  }

  @override
  Future<void> undoOperation(int id, {bool force = false}) async {
    final conflict = undoConflict;
    calls.add('undo $id${force ? ' force' : ''}');
    if (conflict != null && !force) throw conflict;
  }

  @override
  Future<AccessLogPage> fetchAccessLog({
    int page = 1,
    int pageSize = 15,
    String? action,
    String? actor,
    String? search,
    CancelToken? cancelToken,
  }) async {
    logQueries.add({
      'page': page,
      'pageSize': pageSize,
      'action': action,
      'actor': actor,
      'search': search,
    });
    _read();
    return AccessLogPage(
      count: logCount,
      results: [
        AuditHistoryEntry.fromJson({
          'id': 'a1',
          'time': '10:00:00',
          'timestamp': '2026-10-02T10:00:00+06:00',
          'action': 'GRANT',
          'action_type': 'Grant',
          'performed_by': 'Admin',
          'summary': "Granted 'view' on 'Payroll Run'",
          'changes_made': [
            {
              'field': 'permissions',
              'field_name': 'Permissions',
              'old_value': '"none"',
              'new_value': '"payroll-run:view"',
            },
          ],
        }),
      ],
    );
  }
}
