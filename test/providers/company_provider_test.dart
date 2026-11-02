import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_models.dart';
import 'package:nexora/providers/businessCompanyProviders/company_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_form_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

List<CompanyModel> _companies(int count) => [
  for (var i = count; i >= 1; i--) company(id: i, name: 'Company $i'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('list', () {
    test('loads the first page with no search and no filter', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyProvider(repository: repo, geo: GeoData());

      await provider.fetchCompanies();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.companies.map((c) => c.id), [3, 2, 1]);
      final query = repo.listQueries.single;
      expect(query['search'], isNull);
      expect(query['company_type'], isNull);
      expect(query['status'], isNull);
      expect(query['page_size'], 20);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('no companies is the empty state, not an error', () async {
      final provider = CompanyProvider(
        repository: FakeCompanyRepository(companies: []),
      );

      await provider.fetchCompanies();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test("a failed list call reports the backend's message", () async {
      final provider = CompanyProvider(
        repository: FakeCompanyRepository()..listError = apiError('Nope'),
      );

      await provider.fetchCompanies();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Nope');
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyProvider(repository: _ThrowingRepository());

      await provider.fetchCompanies();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, contains('Network error'));
    });
  });

  group('filters and search', () {
    test('each filter is sent, together, and starts again at page 1', () async {
      final repo = FakeCompanyRepository(companies: _companies(45));
      final provider = CompanyProvider(repository: repo);
      await provider.fetchCompanies();
      await provider.goToNextPage();
      expect(repo.listQueries.last['page'], 2);

      await provider.selectCompanyType('LLC');
      expect(repo.listQueries.last['company_type'], 'LLC');
      expect(repo.listQueries.last['page'], 1);

      await provider.selectStatus('ACTIVE');
      expect(repo.listQueries.last['company_type'], 'LLC');
      expect(repo.listQueries.last['status'], 'ACTIVE');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'search is sent, cleared again, and a repeat asks for nothing',
      () async {
        final repo = FakeCompanyRepository();
        final provider = CompanyProvider(repository: repo);

        await provider.handleSearch('tcl');
        await provider.handleSearch('tcl');
        expect(repo.listQueries.length, 1);
        expect(repo.listQueries.last['search'], 'tcl');
        expect(provider.hasActiveFilters, isTrue);

        await provider.clearSearch();
        expect(repo.listQueries.last['search'], isNull);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test('picking the same filter again asks for nothing', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyProvider(repository: repo);

      await provider.selectStatus('ACTIVE');
      await provider.selectStatus('ACTIVE');

      expect(repo.listQueries.length, 1);
    });

    test('reset clears both filters and the search in one request', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyProvider(repository: repo);
      await provider.selectCompanyType('LLC');
      await provider.selectStatus('ACTIVE');
      await provider.handleSearch('a');
      repo.listQueries.clear();

      await provider.resetFilters();

      expect(repo.listQueries.length, 1);
      expect(repo.listQueries.single['company_type'], isNull);
      expect(repo.listQueries.single['status'], isNull);
      expect(repo.listQueries.single['search'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });
  });

  group('utils', () {
    test('loads the types and statuses with the static flag only', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companyTypes.length, 3);
      expect(provider.statuses.length, 4);
      expect(repo.utilsQueries.single, {
        'static': true,
        'company_group': false,
        'industry': false,
      });
    });

    test('is not asked twice unless forced', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyProvider(repository: repo);

      await provider.fetchUtils();
      await provider.fetchUtils();
      expect(repo.utilsQueries.length, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsQueries.length, 2);
    });

    test('a failure costs the filters, not the list', () async {
      final repo = FakeCompanyRepository()..utilsError = apiError('No utils');
      final provider = CompanyProvider(repository: repo);

      await provider.fetchUtils();
      await provider.fetchCompanies();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'No utils');
      expect(provider.listStatus, DataUiStatus.loaded);
    });
  });

  group('pagination', () {
    test('moves between pages and keeps the filters', () async {
      final repo = FakeCompanyRepository(companies: _companies(45));
      final provider = CompanyProvider(repository: repo);
      await provider.selectStatus('ACTIVE');

      expect(provider.totalPages, 3);
      expect(provider.canGoPrevious, isFalse);
      expect(provider.canGoNext, isTrue);

      await provider.goToNextPage();
      expect(repo.listQueries.last['page'], 2);
      expect(repo.listQueries.last['status'], 'ACTIVE');

      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      expect(provider.canGoNext, isFalse);

      await provider.goToPreviousPage();
      expect(provider.currentPage, 2);

      await provider.jumpToPage(99);
      expect(provider.currentPage, 2);
    });

    test('a new page size goes back to page 1', () async {
      final repo = FakeCompanyRepository(companies: _companies(45));
      final provider = CompanyProvider(repository: repo);
      await provider.fetchCompanies();
      await provider.goToLastPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
    });
  });

  group('create', () {
    testWidgets('toasts, then shows the first page again', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRepository(companies: _companies(45));
      final provider = CompanyProvider(repository: repo);
      await provider.fetchCompanies();
      await provider.goToNextPage();

      final ok = await provider.createCompany(
        const CompanyFormData(name: 'New Co', companyType: 'LLC'),
      );

      expect(ok, isTrue);
      expect(repo.created.single.name, 'New Co');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refusal keeps the list and reports false', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRepository()
        ..mutationError = apiError('Name taken');
      final provider = CompanyProvider(repository: repo);
      await provider.fetchCompanies();
      repo.listQueries.clear();

      final ok = await provider.createCompany(
        const CompanyFormData(name: 'X', companyType: 'LLC'),
      );

      expect(ok, isFalse);
      expect(repo.listQueries, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('refreshList stays on the page the user is on', (tester) async {
      final repo = FakeCompanyRepository(companies: _companies(45));
      final provider = CompanyProvider(repository: repo);
      await provider.fetchCompanies();
      await provider.goToNextPage();

      await provider.refreshList();

      expect(repo.listQueries.last['page'], 2);
    });
  });

  group('history', () {
    test(
      'is fetched for the record, and once per record unless forced',
      () async {
        final repo = FakeCompanyRepository();
        final provider = CompanyProvider(repository: repo);

        await provider.fetchHistoryById(id: 3);
        await provider.fetchHistoryById(id: 3);
        expect(repo.historyRequests, [3]);
        expect(provider.historyByIdStatus, DataUiStatus.empty);

        await provider.fetchHistoryById(id: 2);
        await provider.fetchHistoryById(id: 2, force: true);
        expect(repo.historyRequests, [3, 2, 2]);
      },
    );
  });

  group('form options', () {
    test(
      'one utils call loads types, statuses, groups and industries',
      () async {
        final repo = FakeCompanyRepository();
        final form = CompanyFormProvider(repository: repo);

        await form.load();

        expect(form.status, DataUiStatus.loaded);
        expect(repo.utilsQueries.single, {
          'static': true,
          'company_group': true,
          'industry': true,
        });
        expect(form.companyTypes.length, 3);
        expect(form.statuses.length, 4);
        // The first page only (two per page in the fake).
        expect(form.groups.map((g) => g.name), ['TCL Group', 'Apex Holdings']);
        expect(form.groupsHasMore, isTrue);
        expect(form.industries.length, 2);
      },
    );

    test('a failed load says why and can be retried', () async {
      final repo = FakeCompanyRepository()..utilsError = apiError('Nope');
      final form = CompanyFormProvider(repository: repo);

      await form.load();
      expect(form.status, DataUiStatus.error);
      expect(form.error, 'Nope');

      repo.utilsError = null;
      await form.load();
      expect(form.status, DataUiStatus.loaded);
      expect(form.error, isNull);
    });

    test('"Load More" appends the next page of groups', () async {
      final repo = FakeCompanyRepository();
      final form = CompanyFormProvider(repository: repo);
      await form.load();

      await form.loadMoreGroups();

      expect(form.groups.map((g) => g.id), [7, 8, 9]);
      expect(form.groupsHasMore, isFalse);
      expect(repo.groupQueries.single.pageParams?['company_group_page'], '2');
    });

    test('a search replaces the groups with the server\'s matches', () async {
      final repo = FakeCompanyRepository();
      final form = CompanyFormProvider(repository: repo);
      await form.load();

      await form.searchGroups('bravo');

      expect(form.groups.map((g) => g.name), ['Bravo Group']);
      expect(repo.groupQueries.single.search, 'bravo');

      await form.searchGroups('');
      expect(form.groups.length, 2);
    });

    test('industries search and page on their own', () async {
      final repo = FakeCompanyRepository();
      final form = CompanyFormProvider(repository: repo);
      await form.load();

      await form.loadMoreIndustries();
      expect(form.industries.length, 4);

      await form.searchIndustries('health');
      expect(form.industries.map((i) => i.name), ['Healthcare']);
      // Groups were not touched by either.
      expect(repo.groupQueries, isEmpty);
    });

    test(
      'a sheet closed mid-load does not blow up when the answer lands',
      () async {
        final repo = FakeCompanyRepository()..deferUtils = true;
        final form = CompanyFormProvider(repository: repo);

        final loading = form.load();
        form.dispose();
        repo.pendingUtils.single.complete(
          const CompanyUtilsResponse(companyTypes: defaultCompanyTypes),
        );

        await loading;
      },
    );
  });

  group('details', () {
    test('loads the record', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyDetailsProvider(repository: repo, geo: GeoData());

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.name, 'Tanvir Constructions');
      expect(repo.detailRequests, [3]);
    });

    test('a failed load reports the message and keeps no record', () async {
      final provider = CompanyDetailsProvider(
        repository: FakeCompanyRepository()..detailsError = apiError('Gone'),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Gone');
      expect(provider.details, isNull);
    });

    testWidgets('an update reloads the record', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRepository();
      final provider = CompanyDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final ok = await provider.updateCompany(
        3,
        const CompanyFormData(name: 'Renamed', companyType: 'PLC'),
      );

      expect(ok, isTrue);
      expect(repo.updated.single.id, 3);
      expect(repo.detailRequests, [3, 3]);
      expect(provider.details?.name, 'Renamed');
      await _settleToasts(tester);
    });

    testWidgets('a refused update keeps the record as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRepository();
      final provider = CompanyDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      repo.mutationError = apiError('Bad');

      final ok = await provider.updateCompany(
        3,
        const CompanyFormData(name: 'Renamed', companyType: 'PLC'),
      );

      expect(ok, isFalse);
      expect(provider.details?.name, 'Tanvir Constructions');
      expect(repo.detailRequests, [3]);
      await _settleToasts(tester);
    });

    test('history is fetched for the record', () async {
      final repo = FakeCompanyRepository();
      final provider = CompanyDetailsProvider(repository: repo);

      await provider.fetchHistoryById(3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });
  });
}

/// A repository whose every call fails the way a dropped connection does.
class _ThrowingRepository extends FakeCompanyRepository {
  @override
  Future<CompanyListResponseModel> fetchCompanies({
    String? companyType,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
  }) async => throw PlatformException(code: 'offline');
}
