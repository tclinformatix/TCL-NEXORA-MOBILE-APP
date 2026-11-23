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

  group('page restore', () {
    Map<String, Object?> state(Object? page) => {
      'industryType': null,
      'search': null,
      'page': page,
    };

    test('the first list fetch after a restore opens the saved page', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      provider.restoreNavigationState(state(3));

      await provider.fetchIndustries();
      await provider.fetchIndustries();

      // Used once: the next fetch is an ordinary first page again.
      expect([for (final q in repo.listQueries) q['page']], [3, null]);
    });

    test('a page that no longer exists falls back to page one', () async {
      final repo = FakeIndustryRepository()
        ..listError = apiError('Invalid page.');
      final provider = IndustryProvider(repository: repo);
      provider.restoreNavigationState(state(3));

      await provider.fetchIndustries();

      expect([for (final q in repo.listQueries) q['page']], [3, 1]);
    });

    test('page one needs no special fetch', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      provider.restoreNavigationState(state(1));

      await provider.fetchIndustries();

      expect([for (final q in repo.listQueries) q['page']], [null]);
    });

    test(
      'resetting the screen drops a restored page that was never used',
      () async {
        final repo = FakeIndustryRepository();
        final provider = IndustryProvider(repository: repo);
        provider.restoreNavigationState(state(3));
        provider.resetDataAndState();

        await provider.fetchIndustries();

        expect([for (final q in repo.listQueries) q['page']], [null]);
      },
    );

    test(
      'a list that loads inside fetchUtils opens the saved page there',
      () async {
        final repo = FakeBonusTypeRepository();
        final provider = BonusTypeProvider(repository: repo);
        provider.restoreNavigationState({
          'company': null,
          'calculationType': null,
          'taxable': null,
          'recurring': null,
          'status': null,
          'search': null,
          'page': 2,
        });

        await provider.fetchUtils();

        expect(repo.listQueries.first['page'], 2);
      },
    );

    test('the snapshot carries the page the list is on', () async {
      final provider = IndustryProvider(repository: FakeIndustryRepository());
      await provider.fetchIndustries(page: 1);

      expect(provider.captureNavigationState()!.containsKey('page'), isTrue);
    });
  });
}
