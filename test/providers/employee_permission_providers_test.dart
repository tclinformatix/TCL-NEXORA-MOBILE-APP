import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/permissions/employee_access_models.dart';
import 'package:nexora/models/permissions/permission_matrix_models.dart';
import 'package:nexora/models/permissions/role_access_models.dart';
import 'package:nexora/providers/permissionProviders/employee_bulk_access_controller.dart';
import 'package:nexora/providers/permissionProviders/employee_permissions_provider.dart';
import 'package:nexora/providers/permissionProviders/employee_scope_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/employee_permission_fixtures.dart';

void main() {
  late FakeEmployeeRepository repo;

  setUp(() => repo = FakeEmployeeRepository());

  group('draft over a person\'s grid', () {
    final matrix = PermissionMatrixData.fromJson(userMatrixJson());
    final run = matrix.features.single;

    test('a row toggle leaves what a role gives and what is denied', () {
      final draft = PermissionDraft()..toggleRow(run);
      expect(draft.grants.map((p) => p.action), ['delete']);
      expect(draft.denies, isEmpty);
      expect(draft.undenies, isEmpty);

      // Nothing is left to grant, so the next one clears direct grants only.
      draft.toggleRow(run);
      expect(draft.grants, isEmpty);
      expect(draft.revokes.map((p) => p.action), ['create']);
      expect(draft.stateOf(run, 'view'), cellInherited);
      expect(draft.stateOf(run, 'approve'), cellDenied);
    });

    test('denying and lifting a deny are told apart', () {
      final draft = PermissionDraft()
        ..setState(run, 'view', cellDenied)
        ..setState(run, 'approve', cellGranted);

      expect(draft.denies.map((p) => p.action), ['view']);
      expect(draft.undenies.map((p) => p.action), ['approve']);
      expect(draft.grants.map((p) => p.action), ['approve']);
      expect(draft.revokes, isEmpty);

      draft
        ..reset(run.name, 'view')
        ..reset(run.name, 'approve');
      expect(draft.isEmpty, isTrue);
    });

    test('a row held through roles cannot be toggled', () {
      final held = MatrixFeature(
        name: 'x',
        label: 'X',
        module: 'x',
        moduleLabel: 'X',
        cells: const {'view': cellInherited},
      );
      expect(PermissionDraft().canToggleRow(held), isFalse);
    });
  });

  group('effective access', () {
    final access = EffectiveAccess.fromJson(effectiveJson());

    test('is grouped by module and narrowed by source and text', () {
      expect(access.modules().single.label, 'Payroll');
      expect(access.modules().single.allowedCount, 2);
      expect(access.modules().single.deniedCount, 1);
      expect(
        access
            .modules(filter: EffectiveFilter.denied)
            .single
            .features
            .single
            .permissions
            .map((p) => p.action),
        ['approve'],
      );
      // A parent's name finds what sits under it.
      expect(access.modules(query: 'payroll'), hasLength(1));
      expect(access.modules(query: 'nothing'), isEmpty);
    });
  });

  group('list', () {
    late EmployeePermissionsProvider provider;

    setUp(() async {
      provider = EmployeePermissionsProvider(repository: repo);
      await provider.fetchDirectory();
    });

    test('totals count everyone, whatever the filter', () {
      provider.selectRoleFilter(EmployeePermissionsProvider.withoutRole);

      expect(provider.totalCount, 3);
      expect(provider.withRoleCount, 1);
      expect(provider.withoutRoleCount, 2);
      expect(provider.filtered.map((e) => e.id), ['E2', 'E3']);
    });

    test('search covers names, ids, departments and roles', () {
      for (final (term, id) in [
        ('bashir', 'E2'),
        ('e3', 'E3'),
        ('sales', 'E2'),
        ('finance', 'E1'),
      ]) {
        provider.handleSearch(term);
        expect(provider.filtered.single.id, id, reason: term);
      }
      provider.handleSearch('nobody');
      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('changing company drops the narrower picks', () {
      provider
        ..selectCompany(1)
        ..selectLocation(10)
        ..selectCompany(2);

      expect(provider.locationFilter, isNull);
      expect(provider.locations.map((l) => l.name), ['Sylhet Office']);
      expect(provider.activeFilterCount, 1);
    });

    test('pages, and nobody off screen stays picked', () {
      repo.people = [for (var i = 0; i < 45; i++) person('P$i', 'Person $i')];
      return provider.fetchDirectory().then((_) {
        expect(provider.totalPages, 3);
        provider.enterSelectionMode('P0');
        provider.goToLastPage();
        expect(provider.employees, hasLength(5));
        expect(provider.selectedCount, 0);

        provider.changePageSize(50);
        expect(provider.currentPage, 1);
        expect(provider.employees, hasLength(45));
      });
    });

    test('a failed first load is an error', () async {
      final failing = EmployeePermissionsProvider(
        repository: FakeEmployeeRepository()
          ..readError = ApiException(statusCode: 500, message: 'Boom'),
      );

      await failing.fetchDirectory();

      expect(failing.listStatus, DataUiStatus.error);
      expect(failing.listError, 'Boom');
    });
  });

  group('data scope', () {
    test('never removes the working company or location', () async {
      final provider = EmployeeScopeProvider(
        repository: repo,
        userId: 'E1',
        workingCompanyIds: () => {1},
        workingLocationIds: () => {10},
      );
      await provider.load();

      provider.toggleCompany(1);

      expect(provider.companiesToRemove, isEmpty);
      expect(provider.locationsToRemove, isEmpty);
    });
  });

  group('bulk access', () {
    test('sends the options of the mode', () async {
      final controller = EmployeeBulkAccessController(
        repository: repo,
        initialMode: BulkAccessMode.revoke,
        userIds: const ['E1'],
        debounce: Duration.zero,
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      controller.setIncludeDefaults(true);
      controller.setIncludeRoles(false);
      await Future<void>.delayed(const Duration(milliseconds: 5));

      expect(repo.previews.last.toJson(BulkAccessMode.revoke)['options'], {
        'include_roles': false,
        'include_defaults': false,
      });
      expect(repo.previews.last.toJson(BulkAccessMode.grant)['options'], {
        'lift_denies': false,
      });
      // Revoking needs a reason.
      expect(controller.canSubmit, isFalse);
      controller.setReason('Offboarding');
      expect(controller.canSubmit, isTrue);
      controller.dispose();
    });

    test('everyone is not sent as a list', () {
      const request = UserBulkRequest(userIds: ['E1'], allEmployees: true);
      expect(request.toJson(BulkAccessMode.grant)['user_ids'], isEmpty);
    });
  });
}
