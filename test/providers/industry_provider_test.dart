import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/industry_models.dart';
import 'package:nexora/providers/businessCompanyProviders/industry_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/industry_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('loading', () {
    test('utils fills the types and the list is independent of it', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);

      await provider.fetchUtils();
      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.industryTypes.map((t) => t.value), [
        'IT',
        'Finance',
        'Other',
      ]);
      expect(provider.industryTypeLabel('IT'), 'Information Technology');
      expect(provider.industryTypeLabel('Unknown'), 'Unknown');
      expect(repo.listQueries, isEmpty);

      await provider.fetchIndustries();
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.industries.map((i) => i.id), [3, 2, 1]);
      expect(repo.listQueries.single['industry_type'], isNull);
      expect(repo.listQueries.single['search'], isNull);
      expect(repo.listQueries.single['page_size'], 20);
    });

    test('a failed utils call leaves the list alone', () async {
      final repo = FakeIndustryRepository()
        ..utilsError = apiError('Not allowed');
      final provider = IndustryProvider(repository: repo);

      await provider.fetchUtils();
      await provider.fetchIndustries();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    test('no industries is the empty state, not an error', () async {
      final provider = IndustryProvider(
        repository: FakeIndustryRepository(industries: []),
      );

      await provider.fetchIndustries();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed list call reports the backend\'s message', () async {
      final provider = IndustryProvider(
        repository: FakeIndustryRepository()..listError = apiError('Nope'),
      );

      await provider.fetchIndustries();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Nope');
    });
  });

  group('filters and search', () {
    test('type and search are sent, and cleared by reset', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      await provider.fetchUtils();
      await provider.fetchIndustries();

      await provider.selectIndustryType('Finance');
      await provider.handleSearch('bank');

      expect(repo.listQueries.last['industry_type'], 'Finance');
      expect(repo.listQueries.last['search'], 'bank');
      expect(provider.hasActiveFilters, isTrue);

      await provider.resetFilters();

      expect(repo.listQueries.last['industry_type'], isNull);
      expect(repo.listQueries.last['search'], isNull);
      expect(provider.selectedIndustryType, isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('re-selecting the same type or search asks for nothing', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);

      await provider.selectIndustryType('IT');
      await provider.selectIndustryType('IT');
      await provider.handleSearch('a');
      await provider.handleSearch('a');

      expect(repo.listQueries, hasLength(2));
    });

    test('the latest list request wins', () async {
      final repo = FakeIndustryRepository()..deferList = true;
      final provider = IndustryProvider(repository: repo);

      final first = provider.fetchIndustries();
      final second = provider.handleSearch('x');
      repo.pending[1].complete(repo.page(1, 20));
      await second;
      repo.pending[0].complete(
        IndustryListResponseModel(
          count: 1,
          totalPages: 1,
          currentPage: 1,
          pageSize: 20,
          results: [industry(id: 99, name: 'Stale')],
        ),
      );
      await first;

      expect(provider.industries.map((i) => i.id), [3, 2, 1]);
      expect(provider.listStatus, DataUiStatus.loaded);
    });
  });

  group('pagination', () {
    test('pages and page size are passed through', () async {
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      await provider.changePageSize(2);
      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 2);
      expect(provider.totalPages, 2);

      await provider.goToNextPage();
      expect(repo.listQueries.last['page'], 2);
      expect(provider.industries.map((i) => i.id), [1]);
      expect(provider.canGoNext, isFalse);

      await provider.goToPreviousPage();
      expect(repo.listQueries.last['page'], 1);

      await provider.jumpToPage(9);
      expect(repo.listQueries.last['page'], 1);
    });
  });

  group('mutations', () {
    testWidgets('create reloads the first page', (tester) async {
      await _withToasts(tester);
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      await provider.fetchIndustries();

      final ok = await provider.createIndustry({
        'name': 'New',
        'industry_type': 'IT',
        'description': '',
      });
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.created.single['name'], 'New');
      expect(repo.listQueries.last['page'], isNull);
    });

    testWidgets('a rejected create is false and does not reload', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeIndustryRepository()
        ..mutationError = apiError('name already exists');
      final provider = IndustryProvider(repository: repo);
      await provider.fetchIndustries();

      final ok = await provider.createIndustry({'name': 'x'});
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(1));
    });

    testWidgets('update keeps the current page', (tester) async {
      await _withToasts(tester);
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      await provider.changePageSize(2);
      await provider.goToNextPage();

      final ok = await provider.updateIndustry(1, {'name': 'Renamed'});
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.updated.single.id, 1);
      expect(repo.listQueries.last['page'], 2);
    });

    testWidgets('deleting a page\'s only row steps back a page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeIndustryRepository();
      final provider = IndustryProvider(repository: repo);
      await provider.changePageSize(2);
      await provider.goToNextPage();
      expect(provider.industries.single.id, 1);

      final ok = await provider.deleteIndustry(1);
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.deleted, [1]);
      expect(repo.listQueries.last['page'], 1);
    });

    testWidgets('a refused delete is false', (tester) async {
      await _withToasts(tester);
      final repo = FakeIndustryRepository()
        ..mutationError = apiError('used by companies');
      final provider = IndustryProvider(repository: repo);
      await provider.fetchIndustries();

      expect(await provider.deleteIndustry(3), isFalse);
      await _settleToasts(tester);
      expect(repo.deleted, isEmpty);
    });
  });

  test('history is fetched once per record unless forced', () async {
    final repo = FakeIndustryRepository();
    final provider = IndustryProvider(repository: repo);

    await provider.fetchHistoryById(id: 3);
    await provider.fetchHistoryById(id: 3);
    expect(repo.historyRequests, [3]);
    expect(provider.historyByIdStatus, DataUiStatus.empty);

    await provider.fetchHistoryById(id: 3, force: true);
    await provider.fetchHistoryById(id: 2);
    expect(repo.historyRequests, [3, 3, 2]);
  });

  test('reset puts everything back', () async {
    final repo = FakeIndustryRepository();
    final provider = IndustryProvider(repository: repo);
    await provider.fetchUtils();
    await provider.selectIndustryType('IT');

    provider.resetDataAndState();

    expect(provider.industryTypes, isEmpty);
    expect(provider.industries, isEmpty);
    expect(provider.selectedIndustryType, isNull);
    expect(provider.listStatus, DataUiStatus.initial);
    expect(provider.permissionStatus, DataUiStatus.initial);
  });
}
