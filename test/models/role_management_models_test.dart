import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/permissions/permission_matrix_models.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/models/permissions/role_models.dart';

import '../helpers/role_management_fixtures.dart';

void main() {
  test('a role page reads its rows and totals', () {
    final page = RolePage.fromJson({
      'count': 21,
      'page': 2,
      'total_pages': 2,
      'results': [roleJson(system: true)],
      'summary': {'total': 21, 'active': 20, 'members_assigned': 40},
    });

    expect(page.count, 21);
    expect(page.page, 2);
    expect(page.results.single.isSystemRole, isTrue);
    expect(page.results.single.permissionsCount, 4);
    expect(page.summary.membersAssigned, 40);
  });

  test('the delete impact keeps what each member loses', () {
    final impact = RoleDeleteImpact.fromJson(impactJson());

    expect(impact.canDelete, isTrue);
    expect(impact.affectedCount, 1);
    expect(impact.members.single.lost.single.actions, ['View', 'Create']);
  });

  test('the matrix leaves out unavailable cells and groups by module', () {
    final matrix = PermissionMatrixData.fromJson({
      'features': [
        {
          'name': 'a',
          'module': 'a',
          'cells': {
            'view': {'state': 'granted'},
            'create': {'state': 'unavailable'},
          },
        },
      ],
    });
    expect(matrix.features.single.cells, {'view': 'granted'});

    final modules = matrixData().modules;
    expect(modules.map((m) => m.label), ['Payroll', 'Leave Management']);
    expect(modules.first.features, hasLength(2));
  });

  group('PermissionDraft', () {
    final matrix = matrixData();
    final run = matrix.features[1];

    test('an edit that returns to the start disappears', () {
      final draft = PermissionDraft()..toggle(run, 'view');
      expect(draft.revokes, [(feature: 'payroll-run', action: 'view')]);

      draft.toggle(run, 'view');
      expect(draft.isEmpty, isTrue);
    });

    test('ignores a pair the catalogue has no permission for', () {
      final draft = PermissionDraft()..set(run, 'approve', true);
      expect(draft.isEmpty, isTrue);
    });

    test('a row grants what is missing, then clears when all are held', () {
      final draft = PermissionDraft()..toggleRow(run);
      expect(draft.grants, [(feature: 'payroll-run', action: 'create')]);
      expect(draft.isRowFullyGranted(run), isTrue);

      draft.toggleRow(run);
      expect(draft.grants, isEmpty);
      expect(draft.revokes, [(feature: 'payroll-run', action: 'view')]);
    });

    test('a column covers every listed feature that offers the action', () {
      final draft = PermissionDraft()..setAction(matrix.features, 'view', true);

      expect(draft.grants.map((p) => p.feature), ['payroll', 'leave']);
      expect(draft.isActionFullyGranted(matrix.features, 'view'), isTrue);
    });

    test('rebase drops changes the server already has', () {
      final draft = PermissionDraft()
        ..toggle(run, 'create')
        ..toggle(run, 'view');

      final reloaded = PermissionMatrixData.fromJson(
        matrixJson(run: {'view': 'granted', 'create': 'granted'}),
      );
      draft.rebase(reloaded.features);

      expect(draft.grants, isEmpty);
      expect(draft.revokes, [(feature: 'payroll-run', action: 'view')]);
    });
  });

  test('the access summary lists only what is granted', () {
    final summary = AccessSummary.fromMatrix(matrixData());

    expect(summary.held, 1);
    expect(summary.available, 5);
    expect(summary.percent, 20);
    expect(summary.modules.single.features.single.actionLabels, ['View']);
    expect(summary.emptyModules, ['Leave Management']);
    expect(summary.search('run'), hasLength(1));
    expect(summary.search('leave'), isEmpty);
  });

  test('a role scope joins every row of the role', () {
    final scope = RoleScope.fromRows([
      {
        'companies': [1, '2'],
        'locations': [10],
      },
      {
        'companies': [1],
        'locations': [20],
      },
    ]);

    expect(scope.companyIds, {1, 2});
    expect(scope.locationIds, {10, 20});
  });

  test('targeting all roles sends no ids', () {
    expect(
      const RoleBulkRequest(roleIds: [4], allRoles: true).toJson()['role_ids'],
      isEmpty,
    );
  });

  test('undoing an undo needs the permission of what it undid', () {
    final operation = BulkOperation.fromJson({
      'id': 9,
      'operation': 'UNDO',
      'options': {'undid_operation': 'REVOKE_ALL'},
    });
    expect(operation.permissionKind, 'REVOKE_ALL');
  });
}
