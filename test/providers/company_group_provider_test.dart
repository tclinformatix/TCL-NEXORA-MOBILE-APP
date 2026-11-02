import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_group_models.dart';
import 'package:nexora/providers/businessCompanyProviders/company_group_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_group_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_group_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

List<CompanyGroupModel> _groups(int count) => [
  for (var i = count; i >= 1; i--) companyGroup(id: i, name: 'Group $i'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('list', () {
    test('loads the first page with no search', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo, geo: GeoData());

      await provider.fetchCompanyGroups();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.companyGroups.map((g) => g.id), [3, 2, 1]);
      expect(repo.listQueries.single['search'], isNull);
      expect(repo.listQueries.single['page_size'], 20);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('no groups is the empty state, not an error', () async {
      final provider = CompanyGroupProvider(
        repository: FakeCompanyGroupRepository(groups: []),
      );

      await provider.fetchCompanyGroups();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed list call reports the backend\'s message', () async {
      final provider = CompanyGroupProvider(
        repository: FakeCompanyGroupRepository()..listError = apiError('Nope'),
      );

      await provider.fetchCompanyGroups();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Nope');
    });

    test('a network failure gets the generic message', () async {
      final repo = _ThrowingRepository();
      final provider = CompanyGroupProvider(repository: repo);

      await provider.fetchCompanyGroups();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, contains('Network error'));
    });

    test(
      'only the latest answer lands, whatever order they arrive in',
      () async {
        final repo = FakeCompanyGroupRepository()..deferList = true;
        final provider = CompanyGroupProvider(repository: repo);

        final first = provider.fetchCompanyGroups();
        final second = provider.handleSearch('apex');
        // The newer request answers first, then the older one limps in.
        repo.pending[1].complete(
          CompanyGroupListResponseModel(
            count: 1,
            totalPages: 1,
            currentPage: 1,
            pageSize: 20,
            results: [companyGroup(id: 2, name: 'Apex Holdings')],
          ),
        );
        await second;
        repo.pending[0].complete(repo.page(1, 20));
        await first;

        expect(provider.companyGroups.map((g) => g.name), ['Apex Holdings']);
      },
    );
  });

  group('search', () {
    test('is sent, and cleared again', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo);

      await provider.handleSearch('tcl');
      expect(repo.listQueries.last['search'], 'tcl');
      expect(provider.hasActiveFilters, isTrue);

      await provider.clearSearch();
      expect(repo.listQueries.last['search'], isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('repeating the same search asks for nothing', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo);

      await provider.handleSearch('a');
      await provider.handleSearch('a');
      await provider.clearSearch();
      await provider.clearSearch();

      expect(repo.listQueries.length, 2);
    });
  });

  group('pagination', () {
    test('moves between pages and keeps the search', () async {
      final repo = FakeCompanyGroupRepository(groups: _groups(45));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.handleSearch('group');

      expect(provider.totalPages, 3);
      expect(provider.canGoPrevious, isFalse);
      expect(provider.canGoNext, isTrue);

      await provider.goToNextPage();
      expect(repo.listQueries.last['page'], 2);
      expect(repo.listQueries.last['search'], 'group');

      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      expect(provider.canGoNext, isFalse);

      await provider.goToPreviousPage();
      expect(provider.currentPage, 2);

      await provider.goToFirstPage();
      expect(provider.currentPage, 1);

      await provider.jumpToPage(3);
      expect(provider.currentPage, 3);
    });

    test('ignores a page that does not exist', () async {
      final repo = FakeCompanyGroupRepository(groups: _groups(45));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      final calls = repo.listQueries.length;

      await provider.jumpToPage(0);
      await provider.jumpToPage(4);
      await provider.goToPreviousPage();
      await provider.goToFirstPage();

      expect(repo.listQueries.length, calls);
    });

    test('a new page size starts again from page 1', () async {
      final repo = FakeCompanyGroupRepository(groups: _groups(45));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
      expect(provider.totalPages, 5);
    });
  });

  group('create', () {
    testWidgets('sends the form and returns the list to page 1', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository(groups: _groups(45));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      await provider.goToNextPage();

      final ok = await provider.createCompanyGroup(
        const CompanyGroupFormData(name: 'New Group'),
      );

      expect(ok, isTrue);
      expect(repo.created.single.name, 'New Group');
      expect(repo.listQueries.last['page'], 1);
      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    testWidgets('a refusal is reported and the list is left alone', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository()
        ..mutationError = apiError('Name is required.');
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      final calls = repo.listQueries.length;

      final ok = await provider.createCompanyGroup(
        const CompanyGroupFormData(name: ''),
      );

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.listQueries.length, calls);
      await _settleToasts(tester);
    });
  });

  group('delete', () {
    testWidgets('removes the row and reloads', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();

      final ok = await provider.deleteCompanyGroup(3);

      expect(ok, isTrue);
      expect(repo.deleted, [3]);
      expect(provider.companyGroups.map((g) => g.id), [2, 1]);
      await _settleToasts(tester);
    });

    testWidgets('steps back a page when it deletes the last row on it', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository(groups: _groups(21));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      await provider.goToNextPage();
      expect(provider.companyGroups.length, 1);

      await provider.deleteCompanyGroup(1);

      // Page 2 would now be past the end (the backend answers 404 for it).
      expect(repo.listQueries.last['page'], 1);
      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete (the group still has companies) keeps it', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository()
        ..mutationError = apiError(
          'This company group cannot be deleted because it is associated '
          'with one company.',
        );
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      final calls = repo.listQueries.length;

      final ok = await provider.deleteCompanyGroup(3);

      expect(ok, isFalse);
      expect(repo.deleted, isEmpty);
      expect(repo.listQueries.length, calls);
      expect(provider.companyGroups.length, 3);
      await _settleToasts(tester);
    });
  });

  group('history', () {
    test('loads one record\'s trail and remembers it', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);
      expect(provider.historyById?.moduleData?.recordId, '3');
    });

    test('another record, or force, asks again', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupProvider(repository: repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 2);
      await provider.fetchHistoryById(id: 2, force: true);

      expect(repo.historyRequests, [3, 2, 2]);
    });
  });

  group('countries', () {
    test('names arrive once the offline list has loaded', () async {
      final geo = GeoData();
      final provider = CompanyGroupProvider(
        repository: FakeCompanyGroupRepository(),
        geo: geo,
      );
      var notified = 0;
      provider.addListener(() => notified++);

      expect(provider.countryName('BD'), 'BD');
      await provider.loadCountries();

      expect(provider.countryName('BD'), 'Bangladesh');
      expect(notified, 1);

      await provider.loadCountries();
      expect(notified, 1, reason: 'already loaded');
    });

    test('a failed load keeps the codes and does not throw', () async {
      final provider = CompanyGroupProvider(
        repository: FakeCompanyGroupRepository(),
        geo: GeoData(bundle: FailingAssetBundle(fallback: rootBundle)),
      );

      await provider.loadCountries();

      expect(provider.countryName('BD'), 'BD');
    });
  });

  test('reset puts everything back', () async {
    final repo = FakeCompanyGroupRepository();
    final provider = CompanyGroupProvider(repository: repo);
    await provider.handleSearch('tcl');
    await provider.fetchHistoryById(id: 3);

    provider.resetDataAndState();

    expect(provider.listStatus, DataUiStatus.initial);
    expect(provider.permissionStatus, DataUiStatus.initial);
    expect(provider.companyGroups, isEmpty);
    expect(provider.currentPage, isNull);
    expect(provider.hasActiveFilters, isFalse);
    expect(provider.historyById, isNull);
    expect(provider.hasViewPermission, isFalse);
  });

  group('refreshList', () {
    test('re-asks for the current page', () async {
      final repo = FakeCompanyGroupRepository(groups: _groups(45));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      await provider.goToNextPage();

      await provider.refreshList();

      expect(repo.listQueries.last['page'], 2);
    });

    test('after a delete it steps back from an emptied last page', () async {
      final repo = FakeCompanyGroupRepository(groups: _groups(21));
      final provider = CompanyGroupProvider(repository: repo);
      await provider.fetchCompanyGroups();
      await provider.goToNextPage();

      await provider.refreshList(afterDelete: true);

      expect(repo.listQueries.last['page'], 1);
    });
  });

  group('details provider', () {
    test('loads the record', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.name, 'TCL Group');
      expect(repo.detailRequests, [3]);
    });

    test('a failed load is an error with the backend\'s message', () async {
      final repo = FakeCompanyGroupRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      final provider = CompanyGroupDetailsProvider(repository: repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
      expect(provider.details, isNull);
    });

    testWidgets('an update sends the form and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);
      await provider.fetchDetails(3);

      final ok = await provider.updateCompanyGroup(
        3,
        const CompanyGroupFormData(name: 'Renamed', headquartersCountry: 'GB'),
      );

      expect(ok, isTrue);
      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data.name, 'Renamed');
      expect(repo.detailRequests, [3, 3]);
      expect(provider.details?.name, 'Renamed');
      expect(provider.details?.headquartersCountry, 'GB');
      await _settleToasts(tester);
    });

    testWidgets('a refused update keeps what is shown', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      repo.mutationError = apiError('Enter a valid URL.');

      final ok = await provider.updateCompanyGroup(
        3,
        const CompanyGroupFormData(name: 'X', website: 'nope'),
      );

      expect(ok, isFalse);
      expect(provider.details?.name, 'TCL Group');
      expect(repo.detailRequests, [3], reason: 'no reload after a refusal');
      await _settleToasts(tester);
    });

    testWidgets('delete reports success and failure', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);

      expect(await provider.deleteCompanyGroup(3), isTrue);
      expect(repo.deleted, [3]);

      repo.mutationError = apiError('Has companies');
      expect(await provider.deleteCompanyGroup(3), isFalse);
      expect(repo.deleted, [3]);
      await _settleToasts(tester);
    });

    test('history is its own state', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);

      await provider.fetchHistoryById(3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });

    test('reset clears the record, the history and the permissions', () async {
      final repo = FakeCompanyGroupRepository();
      final provider = CompanyGroupDetailsProvider(repository: repo);
      await provider.fetchDetails(3);
      await provider.fetchHistoryById(3);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.historyStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasViewPermission, isFalse);
    });

    test('country names come from the offline list', () async {
      final provider = CompanyGroupDetailsProvider(
        repository: FakeCompanyGroupRepository(),
        geo: GeoData(),
      );

      expect(provider.countryName('GB'), 'GB');
      await provider.loadCountries();
      expect(provider.countryName('GB'), 'United Kingdom');
    });
  });
}

/// Fails the way a dropped connection does: not with an `ApiException`.
class _ThrowingRepository extends FakeCompanyGroupRepository {
  @override
  Future<CompanyGroupListResponseModel> fetchCompanyGroups({
    String? search,
    int? page,
    int pageSize = 20,
  }) => Future.error(StateError('socket closed'));
}
