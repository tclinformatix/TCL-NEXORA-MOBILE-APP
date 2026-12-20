import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/providers/businessCompanyProviders/company_group_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/industry_provider.dart';
import 'package:nexora/providers/loanProviders/loan_type_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_provider.dart';
import 'package:nexora/routes/navigation_restorable.dart';

import '../helpers/bonus_fixtures.dart' hide apiError;
import '../helpers/company_group_fixtures.dart' hide apiError;
import '../helpers/industry_fixtures.dart';
import '../helpers/loan_type_fixtures.dart';

/// What every provider that opts in to back-navigation restore must satisfy:
/// the snapshot it hands out survives `resetDataAndState()` (which the screen
/// runs first) and comes back identical, and a fresh provider's snapshot is a
/// different, default one.
void _roundTrips(
  NavigationRestorable provider,
  void Function() reset,
  Map<String, Object?> expectedKeys,
) {
  final snapshot = provider.captureNavigationState()!;
  for (final entry in expectedKeys.entries) {
    expect(snapshot[entry.key], entry.value, reason: entry.key);
  }

  reset();
  expect(
    provider.captureNavigationState(),
    isNot(snapshot),
    reason: 'the reset starts the screen from its defaults',
  );

  provider.restoreNavigationState(snapshot);
  expect(provider.captureNavigationState(), snapshot);
}

void main() {
  test('industry list: type and search', () async {
    final provider = IndustryProvider(repository: FakeIndustryRepository());
    await provider.fetchUtils();
    await provider.selectIndustryType('IT');
    await provider.handleSearch('soft');

    _roundTrips(provider, provider.resetDataAndState, {
      'industryType': 'IT',
      'search': 'soft',
    });
  });

  test('company group list: search', () async {
    final provider = CompanyGroupProvider(
      repository: FakeCompanyGroupRepository(),
    );
    await provider.handleSearch('acme');

    _roundTrips(provider, provider.resetDataAndState, {'search': 'acme'});
  });

  test('bonus types: company, tri-state flags and search', () async {
    final provider = BonusTypeProvider(repository: FakeBonusTypeRepository());
    await provider.fetchUtils();
    await provider.selectTaxable(true);
    await provider.selectStatus(false);
    await provider.handleSearch('festival');

    _roundTrips(provider, provider.resetDataAndState, {
      'taxable': true,
      'status': false,
      'search': 'festival',
    });
    // The company is part of it too.
    expect(provider.captureNavigationState()!['company'], isNotNull);
  });

  test('loan types: several flags, a null flag stays null', () async {
    final provider = LoanTypeProvider(repository: FakeLoanTypeRepository());
    await provider.fetchUtils();
    await provider.selectAllowMultiple(true);

    _roundTrips(provider, provider.resetDataAndState, {
      'allowMultiple': true,
      'status': null,
    });
  });

  test('restoring only sets fields: it does not fetch by itself', () async {
    final repo = FakeIndustryRepository();
    final provider = IndustryProvider(repository: repo);
    provider.restoreNavigationState({'industryType': 'IT', 'search': 'x'});

    expect(repo.listQueries, isEmpty);
  });

  test('a restored list starts at the top, with its filters', () async {
    final repo = FakeIndustryRepository();
    final provider = IndustryProvider(repository: repo);
    // 'page' is what an earlier version of the app saved.
    provider.restoreNavigationState({
      'industryType': 'IT',
      'search': 'x',
      'page': 3,
    });

    await provider.fetchIndustries();

    expect(repo.listQueries.single['page'], 1);
    expect(repo.listQueries.single['search'], 'x');
  });

  test(
    'a list that loads inside fetchUtils starts at the top with its filters',
    () async {
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeProvider(repository: repo);
      provider.restoreNavigationState({
        'company': null,
        'calculationType': null,
        'taxable': null,
        'recurring': null,
        'status': true,
        'search': null,
      });

      await provider.fetchUtils();

      expect(repo.listQueries.first['page'], 1);
      expect(repo.listQueries.first['is_active'], true);
    },
  );
}
