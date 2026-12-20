import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/permissions/employee_access_models.dart';
import 'package:nexora/models/permissions/permission_matrix_models.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/repositories/permissionRepositories/employee_permission_repository.dart';
import 'package:nexora/utils/api_exception.dart';

import 'role_management_fixtures.dart' show roleJson;

DirectoryEmployee person(
  String id,
  String name, {
  List<String> roles = const [],
  Set<int> roleIds = const {},
  int company = 1,
  int direct = 0,
  int denies = 0,
  bool login = true,
  bool superuser = false,
}) => DirectoryEmployee(
  id: id,
  employeeId: id,
  name: name,
  status: 'Active',
  companyId: company,
  company: company == 1 ? 'Acme' : 'Globex',
  locationId: company * 10,
  location: company == 1 ? 'Dhaka Office' : 'Sylhet Office',
  departmentId: company,
  department: company == 1 ? 'Accounts' : 'Sales',
  designation: 'Officer',
  roleNames: roles,
  roleIds: roleIds,
  directGrants: direct,
  directDenies: denies,
  hasLogin: login,
  isSuperuser: superuser,
);

List<DirectoryEmployee> samplePeople() => [
  person(
    'E1',
    'Ayesha Rahman',
    roles: ['Finance Manager'],
    roleIds: {1},
    direct: 2,
    denies: 1,
  ),
  person('E2', 'Bashir Khan', company: 2),
  person('E3', 'Chitra Das', login: false),
];

PermissionDirectory directoryOf(List<DirectoryEmployee> people) =>
    PermissionDirectory(
      employees: people,
      companies: const [
        DirectoryOption(id: 1, name: 'Acme'),
        DirectoryOption(id: 2, name: 'Globex'),
      ],
      locations: const [
        DirectoryOption(id: 10, name: 'Dhaka Office', companyIds: {1}),
        DirectoryOption(id: 20, name: 'Sylhet Office', companyIds: {2}),
      ],
      departments: const [
        DirectoryOption(id: 1, name: 'Accounts', companyIds: {1}),
        DirectoryOption(id: 2, name: 'Sales', companyIds: {2}),
      ],
    );

/// One person's grid: a cell of every kind.
Map<String, dynamic> userMatrixJson() => {
  'actions': [
    {'name': 'view', 'label': 'View'},
    {'name': 'create', 'label': 'Create'},
    {'name': 'approve', 'label': 'Approve'},
    {'name': 'delete', 'label': 'Delete'},
  ],
  'features': [
    {
      'name': 'payroll-run',
      'label': 'Payroll Run',
      'module': 'payroll',
      'module_label': 'Payroll',
      'cells': {
        'view': 'inherited',
        'create': 'granted',
        'approve': 'denied',
        'delete': 'none',
      },
    },
  ],
  'totals': {'granted': 2, 'denied': 1},
};

Map<String, dynamic> effectiveJson() {
  Map<String, dynamic> row(
    String action,
    String source,
    String detail, {
    bool allowed = true,
  }) => {
    'feature': 'payroll-run',
    'feature_label': 'Payroll Run',
    'feature_path': [
      {'name': 'payroll', 'label': 'Payroll'},
    ],
    'action': action,
    'allowed': allowed,
    'source': source,
    'source_detail': detail,
  };
  return {
    'roles': ['Finance Manager'],
    'totals': {'allowed': 2, 'denied': 1, 'from_roles': 1, 'direct': 1},
    'permissions': [
      row('view', 'role', 'Role: Finance Manager'),
      row('create', 'direct_grant', 'Direct assignment'),
      row('approve', 'direct_deny', 'Explicitly denied', allowed: false),
    ],
  };
}

class FakeEmployeeRepository extends Fake
    implements EmployeePermissionRepository {
  List<DirectoryEmployee> people = samplePeople();
  ScopeOptions scopeOptions = const ScopeOptions(
    companies: [
      ScopeCompany(id: 1, name: 'Acme'),
      ScopeCompany(id: 2, name: 'Globex'),
    ],
    locations: [
      ScopeLocation(
        id: 10,
        name: 'Dhaka Office',
        companyId: 1,
        companyName: 'Acme',
      ),
      ScopeLocation(
        id: 20,
        name: 'Sylhet Office',
        companyId: 2,
        companyName: 'Globex',
      ),
    ],
  );
  RoleScope scope = const RoleScope(companyIds: {1}, locationIds: {10});
  ApiException? readError;
  List<MembershipFailure> failures = const [];
  final List<String> calls = [];
  final List<UserBulkRequest> previews = [];

  void _read() {
    final error = readError;
    if (error != null) throw error;
  }

  @override
  Future<PermissionDirectory> fetchDirectory() async {
    calls.add('directory');
    _read();
    return directoryOf(people);
  }

  @override
  Future<DirectoryEmployee?> fetchEmployee(String userId) async {
    _read();
    return people.where((p) => p.id == userId).firstOrNull;
  }

  @override
  Future<EffectiveAccess> fetchEffective(String userId) async {
    calls.add('effective $userId');
    return EffectiveAccess.fromJson(effectiveJson());
  }

  @override
  Future<AuditHistoryByIdResponse<Object>> fetchHistoryById(
    String userId,
  ) async => AuditHistoryByIdResponse<Object>.fromJson(
    json: {
      'total_changes': 1,
      'history': [
        {
          'id': '1',
          'action': 'GRANT',
          'action_display': 'Granted',
          'timestamp': '2026-10-02T10:00:00+06:00',
          'performed_by': 'Admin',
          'summary': 'Access granted',
          'changes_made': const [],
        },
      ],
    },
    moduleDataParser: (json) => json,
  );

  @override
  Future<List<RoleModel>> fetchRoles() async => [
    RoleModel.fromJson(roleJson()),
    RoleModel.fromJson(roleJson(id: 2, name: 'Auditor')),
  ];

  @override
  Future<List<MembershipFailure>> changeRoles(
    List<String> userIds, {
    List<int> add = const [],
    List<int> remove = const [],
  }) async {
    calls.add('roles $userIds +$add -$remove');
    return failures;
  }

  @override
  Future<PermissionMatrixData> fetchMatrix(
    String userId, {
    String? search,
  }) async => PermissionMatrixData.fromJson(userMatrixJson());

  @override
  Future<int> applyMatrix(
    String userId, {
    List<PermissionPair> grants = const [],
    List<PermissionPair> revokes = const [],
    List<PermissionPair> denies = const [],
    List<PermissionPair> undenies = const [],
    String? reason,
  }) async {
    String list(List<PermissionPair> pairs) =>
        pairs.map((p) => p.action).join(',');
    calls.add(
      'matrix +${list(grants)} -${list(revokes)} '
      'deny:${list(denies)} undeny:${list(undenies)} "${reason ?? ''}"',
    );
    return 0;
  }

  @override
  Future<ScopeOptions> fetchScopeOptions() async => scopeOptions;

  @override
  Future<RoleScope> fetchScope(String userId) async => scope;

  @override
  Future<void> assignScope(
    String userId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) async => calls.add('assign $companyIds $locationIds');

  @override
  Future<void> removeScope(
    String userId, {
    required List<int> companyIds,
    required List<int> locationIds,
  }) async => calls.add('remove $companyIds $locationIds');

  @override
  Future<UserBulkPreview> previewBulk(
    BulkAccessMode mode,
    UserBulkRequest request,
  ) async {
    previews.add(request);
    calls.add('preview ${mode.name} ${request.userIds}');
    return UserBulkPreview(
      subjects: request.allEmployees ? 40 : request.userIds.length,
      permissionsTotal: 50,
      toGrant: 46,
      grantsToRemove: 3,
      rolesToRemove: 1,
    );
  }

  @override
  Future<BulkOperation> runBulk(
    BulkAccessMode mode,
    UserBulkRequest request, {
    required String reason,
    required String confirmText,
  }) async {
    calls.add('bulk ${mode.name} "$reason"');
    return const BulkOperation(
      id: 9,
      operation: 'GRANT_ALL',
      label: 'Grant all',
      targetType: 'USER',
      subjects: 1,
    );
  }

  @override
  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async => const BulkOperationPage(
    count: 1,
    results: [
      BulkOperation(
        id: 5,
        operation: 'GRANT_ALL',
        label: 'Grant all',
        targetType: 'USER',
        subjects: 2,
        canUndo: true,
      ),
    ],
  );

  @override
  Future<void> undoOperation(int id, {bool force = false}) async =>
      calls.add('undo $id');
}
