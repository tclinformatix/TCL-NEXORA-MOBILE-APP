import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/permissions/default_permission_models.dart';
import 'package:nexora/providers/permissionProviders/default_permissions_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/default_permission_fixtures.dart';

void main() {
  test('coverage reads the role, the counts and who is missing', () {
    final coverage = DefaultCoverage.fromJson(coverageJson());
    expect(coverage.role!.name, 'General Employee');
    expect(coverage.role!.isSystemRole, isTrue);
    expect(
      (coverage.employees, coverage.covered, coverage.missing),
      (10, 8, 2),
    );
    expect(coverage.missingEmployees.first.department, 'Accounts');

    expect(DefaultCoverage.fromJson(coverageJson(hasRole: false)).role, isNull);
  });

  test('the missing list narrows by name, ID or department', () async {
    final provider = DefaultPermissionsProvider(
      repository: FakeDefaultRepository(),
    );
    await provider.fetchCoverage();
    expect(provider.status, DataUiStatus.loaded);
    expect(provider.visibleMissing, hasLength(2));

    provider.setSearch('sales');
    expect(provider.visibleMissing.single.name, 'Gita Sen');
    provider.setSearch('e7');
    expect(provider.visibleMissing.single.name, 'Farid Hasan');
  });

  test('a failed read keeps what was already shown', () async {
    final repository = FakeDefaultRepository();
    final provider = DefaultPermissionsProvider(repository: repository);
    await provider.fetchCoverage();

    repository.readError = ApiException(message: 'Down');
    await provider.fetchCoverage();
    expect(provider.status, DataUiStatus.error);
    expect(provider.error, 'Down');
    expect(provider.coverage!.employees, 10);
  });
}
