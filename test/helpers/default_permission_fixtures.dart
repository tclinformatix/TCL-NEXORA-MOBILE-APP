import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/permissions/default_permission_models.dart';
import 'package:nexora/models/permissions/permission_matrix_models.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/repositories/permissionRepositories/default_permission_repository.dart';
import 'package:nexora/utils/api_exception.dart';

import 'role_management_fixtures.dart' show matrixData;

Map<String, dynamic> coverageJson({
  int missing = 2,
  bool hasRole = true,
  bool active = true,
}) => {
  'role': hasRole
      ? {
          'id': 2,
          'name': 'General Employee',
          'description': 'Permissions every employee holds by default.',
          'is_system_role': true,
          'is_active': active,
        }
      : null,
  'permissions_count': 1,
  'employees': 10,
  'covered': 10 - missing,
  'missing': missing,
  'missing_employees': [
    for (final (id, name, department) in [
      ('E7', 'Farid Hasan', 'Accounts'),
      ('E8', 'Gita Sen', 'Sales'),
    ].take(missing))
      {
        'id': id,
        'employee_id': id,
        'name': name,
        'department': department,
        'company': 'Acme',
      },
  ],
};

class FakeDefaultRepository extends Fake
    implements DefaultPermissionRepository {
  Map<String, dynamic> coverage = coverageJson();
  ApiException? readError;
  ApiException? writeError;
  ApiException? undoConflict;
  final List<String> calls = [];

  @override
  Future<DefaultCoverage> fetchSummary() async {
    calls.add('summary');
    final error = readError;
    if (error != null) throw error;
    return DefaultCoverage.fromJson(coverage);
  }

  @override
  Future<PermissionMatrixData> fetchMatrix({String? search}) async {
    calls.add('matrix ${search ?? ''}'.trim());
    return matrixData();
  }

  @override
  Future<int> applyMatrix({
    required List<PermissionPair> grants,
    required List<PermissionPair> revokes,
  }) async {
    String list(List<PermissionPair> pairs) =>
        pairs.map((p) => '${p.feature}:${p.action}').join(',');
    calls.add('set +${list(grants)} -${list(revokes)}');
    return 0;
  }

  @override
  Future<BulkOperation> applyToMissing({String reason = ''}) async {
    calls.add('apply "$reason"');
    final error = writeError;
    if (error != null) throw error;
    coverage = coverageJson(missing: 0);
    return const BulkOperation(
      id: 12,
      operation: 'APPLY_DEFAULTS',
      label: 'Apply default permissions',
      targetType: 'USER',
      subjects: 2,
    );
  }

  @override
  Future<BulkOperationPage> fetchOperations({
    int page = 1,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async => const BulkOperationPage(
    count: 2,
    results: [
      BulkOperation(
        id: 5,
        operation: 'APPLY_DEFAULTS',
        label: 'Apply default permissions',
        targetType: 'USER',
        subjects: 3,
        canUndo: true,
      ),
      BulkOperation(
        id: 4,
        operation: 'SEED_DEFAULTS',
        label: 'Sync default role',
        subjects: 1,
        subjectNames: ['General Employee'],
        canUndo: true,
      ),
    ],
  );

  @override
  Future<void> undoOperation(int id, {bool force = false}) async {
    calls.add('undo $id${force ? ' force' : ''}');
    final conflict = undoConflict;
    if (conflict != null && !force) throw conflict;
  }
}
