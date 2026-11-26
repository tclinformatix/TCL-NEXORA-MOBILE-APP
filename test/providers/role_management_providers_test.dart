import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/models/permissions/role_models.dart';
import 'package:nexora/providers/permissionProviders/role_access_log_provider.dart';
import 'package:nexora/providers/permissionProviders/role_bulk_access_controller.dart';
import 'package:nexora/providers/permissionProviders/role_bulk_operations_provider.dart';
import 'package:nexora/providers/permissionProviders/role_management_provider.dart';
import 'package:nexora/providers/permissionProviders/role_matrix_provider.dart';
import 'package:nexora/providers/permissionProviders/role_members_provider.dart';
import 'package:nexora/providers/permissionProviders/role_scope_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/role_management_fixtures.dart';

/// The providers toast; the toast manager needs somewhere to draw.
Future<void> _host(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: Scaffold())),
);

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  late FakeRoleRepository repo;

  setUp(() => repo = FakeRoleRepository());

  group('list', () {
    test('filters and search are sent, starting from page one', () async {
      final provider = RoleManagementProvider(repository: repo);

      await provider.fetchRoles();
      await provider.selectStatus('active');
      await provider.selectType('system');
      await provider.handleSearch('  fin ');

      expect(repo.listQueries.last, {
        'page': 1,
        'pageSize': 20,
        'search': 'fin',
        'status': 'active',
        'type': 'system',
      });
      expect(provider.activeFilterCount, 2);
      expect(provider.summary?.membersAssigned, 11);
    });

    test('a failure and an empty answer are told apart', () async {
      final provider = RoleManagementProvider(repository: repo);

      repo.readError = ApiException(statusCode: 500, message: 'Boom');
      await provider.fetchRoles();
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Boom');

      repo
        ..readError = null
        ..roles = [];
      await provider.fetchRoles();
      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a role that left the page is no longer picked', () async {
      final provider = RoleManagementProvider(repository: repo);
      await provider.fetchRoles();
      provider
        ..enterSelectionMode(1)
        ..toggleSelection(2);

      repo.roles = [role()];
      await provider.refreshList();

      expect(provider.selectedIds, {1});
    });

    test('filters and the page come back after navigation', () async {
      final provider = RoleManagementProvider(repository: repo);
      await provider.fetchRoles(page: 3);
      await provider.selectType('custom');
      await provider.fetchRoles(page: 3);
      final state = provider.captureNavigationState()!;

      provider
        ..resetDataAndState()
        ..restoreNavigationState(state);
      await provider.fetchRoles();

      expect(repo.listQueries.last['page'], 3);
      expect(repo.listQueries.last['type'], 'custom');
    });

    testWidgets('create returns the role; delete of a gone role succeeds', (
      tester,
    ) async {
      await _host(tester);
      final provider = RoleManagementProvider(repository: repo);

      final created = await provider.createRole(
        const RoleFormData(name: 'Auditor'),
      );
      expect(created?.name, 'Auditor');

      repo.writeError = ApiException(statusCode: 404, message: 'gone');
      expect(await provider.deleteRole(1, 'Finance Manager'), isTrue);

      repo.writeError = ApiException(statusCode: 409, message: 'In use');
      expect(await provider.deleteRole(1, 'Finance Manager'), isFalse);
      await _settleToasts(tester);
    });
  });

  group('matrix', () {
    testWidgets('staged changes survive a search and are applied together', (
      tester,
    ) async {
      await _host(tester);
      final provider = RoleMatrixProvider(repository: repo, roleId: 1);
      await provider.load();

      provider.toggleCell(provider.shown!.features[1], 'view');
      await provider.setSearch('leave');
      expect(provider.shown!.features.single.name, 'leave');
      expect(provider.hiddenChangedFeatureCount, 1);

      provider.toggleCell(provider.shown!.features.single, 'approve');
      expect(await provider.apply(), isTrue);

      expect(repo.calls, contains('apply +leave:approve -payroll-run:view'));
      expect(provider.draft.isEmpty, isTrue);
      await _settleToasts(tester);
    });

    testWidgets('a refused apply keeps the changes', (tester) async {
      await _host(tester);
      final provider = RoleMatrixProvider(repository: repo, roleId: 1);
      await provider.load();
      provider.applyStandardSet();
      final count = provider.draft.changeCount;
      repo.writeError = ApiException(statusCode: 403, message: 'No');

      expect(await provider.apply(), isFalse);
      expect(provider.draft.changeCount, count);
      await _settleToasts(tester);
    });

    test('clearing the search does not ask again', () async {
      final provider = RoleMatrixProvider(repository: repo, roleId: 1);
      await provider.load();
      await provider.setSearch('leave');
      repo.calls.clear();

      await provider.setSearch('');

      expect(repo.calls, isEmpty);
      expect(provider.shown!.features, hasLength(3));
    });
  });

  group('members', () {
    test(
      'lists current members first and never ticks a login-less one',
      () async {
        final provider = RoleMembersProvider(repository: repo, roleId: 1);
        await provider.load();

        expect(provider.visible.first.id, 'E1');
        provider.toggleAllVisible();
        expect(provider.toAdd.map((e) => e.id), ['E2']);

        provider
          ..discard()
          ..setMembersOnly(true);
        expect(provider.visible.map((e) => e.id), ['E1']);
      },
    );

    testWidgets('adds and removes in two calls, reporting who failed', (
      tester,
    ) async {
      await _host(tester);
      final provider = RoleMembersProvider(repository: repo, roleId: 1);
      await provider.load();
      repo.failures = const [
        MembershipFailure(userId: 'E2', error: 'User not found'),
      ];
      provider
        ..toggle(repo.directory[0])
        ..toggle(repo.directory[1]);

      final failures = await provider.apply();

      expect(repo.calls, ['add E2', 'remove E1']);
      expect(failures?.single.userId, 'E2');
      await _settleToasts(tester);
    });
  });

  group('scope', () {
    testWidgets('sends additions and removals separately', (tester) async {
      await _host(tester);
      final provider = RoleScopeProvider(repository: repo, roleId: 1);
      await provider.load();
      expect(provider.visibleLocations.map((l) => l.id), [10]);

      provider
        ..toggleCompany(2)
        ..toggleLocation(20)
        ..toggleLocation(10);
      expect(provider.changeCount, 3);
      await provider.apply();

      expect(repo.calls, ['assign [2] [20]', 'unassign [] [10]']);
      await _settleToasts(tester);
    });

    test('unticking the last company drops the locations with it', () async {
      final provider = RoleScopeProvider(repository: repo, roleId: 1);
      await provider.load();

      provider.toggleCompany(1);

      expect(provider.locationsToRemove, {10});
      expect(provider.visibleLocations, isEmpty);
    });
  });

  group('bulk access', () {
    testWidgets('revoking needs a preview and a reason', (tester) async {
      await _host(tester);
      final controller = RoleBulkAccessController(
        repository: repo,
        initialMode: BulkAccessMode.revoke,
        roleIds: const [1],
      );
      expect(controller.canSubmit, isFalse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.preview, isNotNull);
      expect(controller.canSubmit, isFalse);

      controller.setReason('Cleanup');
      expect(controller.canSubmit, isTrue);
      expect(await controller.submit(), isNotNull);
      expect(repo.calls.last, 'bulk revoke "Cleanup" ""');
      controller.dispose();
      await _settleToasts(tester);
    });

    testWidgets('targeting everyone needs the phrase typed', (tester) async {
      repo.preview = const RoleBulkPreview(
        subjects: 5,
        confirmationPhrase: 'GRANT ALL',
      );
      final controller = RoleBulkAccessController(
        repository: repo,
        initialMode: BulkAccessMode.grant,
        allRoles: true,
      );
      await tester.pump(const Duration(milliseconds: 300));

      controller.setConfirmText('grant all');
      expect(controller.canSubmit, isFalse);
      controller.setConfirmText('GRANT ALL');
      expect(controller.canSubmit, isTrue);
      controller.dispose();
    });
  });

  group('operations log', () {
    test('pages by the total the server reports', () async {
      repo.operationCount = 45;
      final provider = RoleBulkOperationsProvider(repository: repo);

      await provider.fetchOperations();
      expect(provider.totalPages, 3);
      await provider.goToLastPage();
      expect(repo.calls.last, 'operations 3 20');
      expect(provider.canGoNext, isFalse);

      await provider.changePageSize(50);
      expect(repo.calls.last, 'operations 1 50');
      expect(provider.totalPages, 1);
    });

    testWidgets('an undo that would discard later work asks first', (
      tester,
    ) async {
      await _host(tester);
      repo.undoConflict = ApiException(
        statusCode: 409,
        message: 'Later changes',
        details: {
          'conflicts': [
            {'id': 8, 'operation': 'GRANT_ALL'},
          ],
        },
      );
      final provider = RoleBulkOperationsProvider(repository: repo);

      final first = await provider.undo(7);
      expect(first.undone, isFalse);
      expect(first.conflicts.single.id, 8);

      final second = await provider.undo(7, force: true);
      expect(second.undone, isTrue);
      // The undo is the newest operation, so the first page is read again.
      expect(repo.calls.last, 'operations 1 20');
      await _settleToasts(tester);
    });
  });

  group('access log', () {
    test('filters and search start from page one', () async {
      repo.logCount = 45;
      final provider = RoleAccessLogProvider(repository: repo);
      await provider.fetchEntries(page: 3);

      await provider.selectAction('REVOKE');
      await provider.setActor('  Admin ');
      await provider.handleSearch('payroll');

      expect(repo.logQueries.last, {
        'page': 1,
        'pageSize': 20,
        'action': 'REVOKE',
        'actor': 'Admin',
        'search': 'payroll',
      });
      expect(provider.activeFilterCount, 2);
      expect(provider.totalPages, 3);

      await provider.resetFilters();
      expect(repo.logQueries.last['action'], isNull);
      expect(repo.logQueries.last['actor'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('a failure is reported', () async {
      repo.readError = ApiException(statusCode: 500, message: 'Boom');
      final provider = RoleAccessLogProvider(repository: repo);

      await provider.fetchEntries();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Boom');
    });
  });
}
