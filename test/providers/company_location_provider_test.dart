import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_location_models.dart';
import 'package:nexora/providers/businessCompanyProviders/company_location_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_location_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/geo_data.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_location_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<CompanyLocationListItem> _locations(int count) => [
  for (var i = count; i >= 1; i--) location(id: i, name: 'Location $i'),
];

const _form = CompanyLocationFormData(
  companyId: 1,
  name: 'New Site',
  locationType: 'SITE',
  locationIdPrefix: '12',
  country: 'BD',
  city: 'Dhaka',
  addressLine1: 'Road 1',
);

/// A provider that has loaded its utils, so a company is selected.
Future<CompanyLocationProvider> _ready(
  FakeCompanyLocationRepository repo,
) async {
  final provider = CompanyLocationProvider(repository: repo, geo: GeoData());
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('utils', () {
    test('selects the first company and keeps the location types', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.companies.map((c) => c.id), [1, 2]);
      expect(provider.selectedCompanyId, 1);
      expect(provider.locationTypes.map((t) => t.value), [
        'SITE',
        'HQ',
        'BRANCH',
      ]);
    });

    test('a second load is skipped unless forced', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test('a reload keeps the company the user picked', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);
      await provider.selectCompany(2);

      await provider.fetchUtils(force: true);

      expect(provider.selectedCompanyId, 2);
    });

    test(
      'a company the user can no longer see falls back to the first',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        repo.companies = [defaultLocationCompanies.first];

        await provider.fetchUtils(force: true);

        expect(provider.selectedCompanyId, 1);
      },
    );

    test("a failed call reports the backend's message", () async {
      final provider = CompanyLocationProvider(
        repository: FakeCompanyLocationRepository()
          ..utilsError = apiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyLocationProvider(
        repository: ThrowingLocationRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, contains('Network error'));
    });

    test('a user with no company has nothing to list', () async {
      final repo = FakeCompanyLocationRepository(companies: []);
      final provider = await _ready(repo);

      await provider.fetchLocations();

      expect(provider.selectedCompanyId, isNull);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(repo.listQueries, isEmpty);
    });
  });

  group('list', () {
    test(
      'loads the first page for the company with no search or filter',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);

        await provider.fetchLocations();

        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.locations.map((l) => l.id), [3, 2, 1]);
        final query = repo.listQueries.single;
        expect(query['company_id'], 1);
        expect(query['search'], isNull);
        expect(query['location_type'], isNull);
        expect(query['page_size'], 20);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test(
      'a company with no locations is the empty state, not an error',
      () async {
        final provider = await _ready(
          FakeCompanyLocationRepository(locationsByCompany: {1: []}),
        );

        await provider.fetchLocations();

        expect(provider.listStatus, DataUiStatus.empty);
      },
    );

    test("a failed list call reports the backend's message", () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);
      repo.listError = apiError('Company ID is required');

      await provider.fetchLocations();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyLocationProvider(
        repository: _OnlyListThrows(FakeCompanyLocationRepository()),
      );
      await provider.fetchUtils();

      await provider.fetchLocations();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, contains('Network error'));
    });
  });

  group('company, filter and search', () {
    test('picking another company lists that company from page 1', () async {
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(45), 2: _locations(3)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();
      await provider.goToNextPage();
      expect(repo.listQueries.last['page'], 2);

      await provider.selectCompany(2);

      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.locations.length, 3);
    });

    test('picking the same company again asks for nothing', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);

      await provider.selectCompany(1);

      expect(repo.listQueries, isEmpty);
    });

    test(
      'the location type is sent, starts again at page 1, and narrows',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);
        await provider.fetchLocations();

        await provider.selectLocationType('SITE');

        expect(repo.listQueries.last['location_type'], 'SITE');
        expect(repo.listQueries.last['page'], 1);
        expect(provider.locations.map((l) => l.id), [2]);
        expect(provider.hasActiveFilters, isTrue);
      },
    );

    test('picking the same type again asks for nothing', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);

      await provider.selectLocationType('SITE');
      await provider.selectLocationType('SITE');

      expect(repo.listQueries.length, 1);
    });

    test('a type the utils do not offer is dropped on reload', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);
      await provider.selectLocationType('SITE');
      repo.locationTypes = const [CompanyLocationChoice('HQ', 'Headquarters')];

      await provider.fetchUtils(force: true);

      expect(provider.selectedLocationType, isNull);
    });

    test(
      'search is sent, cleared again, and a repeat asks for nothing',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);

        await provider.handleSearch('head');
        await provider.handleSearch('head');
        expect(repo.listQueries.length, 1);
        expect(repo.listQueries.last['search'], 'head');
        expect(provider.hasActiveFilters, isTrue);

        await provider.clearSearch();
        expect(repo.listQueries.last['search'], isNull);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test(
      'reset clears the type and the search, keeps the company, in one request',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        await provider.selectLocationType('FACTORY');
        await provider.handleSearch('a');
        repo.listQueries.clear();

        await provider.resetFilters();

        expect(repo.listQueries.length, 1);
        expect(repo.listQueries.single['company_id'], 2);
        expect(repo.listQueries.single['location_type'], isNull);
        expect(repo.listQueries.single['search'], isNull);
        expect(provider.selectedCompanyId, 2);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test(
      'a slow answer for an earlier company never overwrites a newer one',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = await _ready(repo);
        repo.deferList = true;

        final first = provider.fetchLocations();
        final second = provider.selectCompany(2);
        expect(repo.pendingLists.length, 2);

        repo.pendingLists[1].complete(
          repo.page(repo.locationsByCompany[2]!, 1, 20),
        );
        await second;
        repo.pendingLists[0].complete(
          repo.page(repo.locationsByCompany[1]!, 1, 20),
        );
        await first;

        expect(provider.locations.map((l) => l.id), [9]);
        expect(provider.listStatus, DataUiStatus.loaded);
      },
    );
  });

  group('pagination', () {
    test('moves between pages and reports the bounds', () async {
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();

      expect(provider.currentPage, 1);
      expect(provider.totalPages, 3);
      expect(provider.canGoPrevious, isFalse);
      expect(provider.canGoNext, isTrue);

      await provider.goToNextPage();
      expect(provider.currentPage, 2);

      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      expect(provider.canGoNext, isFalse);

      await provider.goToPreviousPage();
      expect(provider.currentPage, 2);

      await provider.goToFirstPage();
      expect(provider.currentPage, 1);

      await provider.jumpToPage(3);
      expect(provider.currentPage, 3);
      await provider.jumpToPage(9);
      expect(provider.currentPage, 3);
    });

    test('a new page size starts again at page 1', () async {
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 10);
      expect(provider.totalPages, 5);
    });

    test('deleting the only row of the last page steps back a page', () async {
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(21)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();
      await provider.goToNextPage();
      expect(provider.locations.length, 1);
      repo.locationsByCompany[1] = _locations(20);

      await provider.refreshList(afterDelete: true);

      expect(provider.currentPage, 1);
      expect(provider.locations.length, 20);
    });

    test('a refresh stays on the current page', () async {
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();
      await provider.goToNextPage();

      await provider.refreshList();

      expect(repo.listQueries.last['page'], 2);
    });
  });

  group('create', () {
    testWidgets('sends the form, toasts, and shows the first page again', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyLocationRepository(
        locationsByCompany: {1: _locations(45)},
      );
      final provider = await _ready(repo);
      await provider.fetchLocations();
      await provider.goToNextPage();

      final ok = await provider.createLocation(_form);
      await _showToast(tester);

      expect(ok, isTrue);
      expect(repo.created.single.name, 'New Site');
      expect(repo.listQueries.last['page'], 1);
      expect(
        find.text('Company location created successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets("a refusal toasts the backend's message and changes nothing", (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);
      await provider.fetchLocations();
      repo.mutationError = apiError(
        'Location ID prefix must be a positive integer.',
      );

      final ok = await provider.createLocation(_form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(repo.created, isEmpty);
      expect(repo.listQueries.length, 1);
      expect(
        find.text('Location ID prefix must be a positive integer.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a network failure toasts the generic message', (tester) async {
      await _withToasts(tester);
      final provider = CompanyLocationProvider(
        repository: ThrowingLocationRepository(),
      );

      final ok = await provider.createLocation(_form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(find.textContaining('Network error'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('history', () {
    test('loads one record\'s trail once, and again when forced', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);
      expect(repo.historyRequests, [3]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);

      await provider.fetchHistoryById(id: 3, force: true);
      expect(repo.historyRequests, [3, 3]);

      await provider.fetchHistoryById(id: 2);
      expect(repo.historyRequests, [3, 3, 2]);
    });

    test('changing the company forgets the trail', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = await _ready(repo);
      await provider.fetchHistoryById(id: 3);

      await provider.selectCompany(2);

      expect(provider.historyById, isNull);
      expect(provider.historyByIdStatus, DataUiStatus.initial);
    });
  });

  test('reset puts the provider back to its start', () async {
    final repo = FakeCompanyLocationRepository();
    final provider = await _ready(repo);
    await provider.selectLocationType('SITE');
    await provider.handleSearch('a');

    provider.resetDataAndState();

    expect(provider.selectedCompanyId, isNull);
    expect(provider.selectedLocationType, isNull);
    expect(provider.companies, isEmpty);
    expect(provider.locations, isEmpty);
    expect(provider.utilsStatus, DataUiStatus.initial);
    expect(provider.listStatus, DataUiStatus.initial);
    expect(provider.permissionStatus, DataUiStatus.initial);
    expect(provider.hasActiveFilters, isFalse);
  });

  group('details provider', () {
    CompanyLocationDetailsProvider details(
      FakeCompanyLocationRepository repo,
    ) => CompanyLocationDetailsProvider(repository: repo, geo: GeoData());

    test('loads a record', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = details(repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.name, 'Head Office');
      expect(repo.detailRequests, [3]);
    });

    test("a failed load reports the backend's message", () async {
      final provider = details(
        FakeCompanyLocationRepository()
          ..detailsError = apiError('Not found.', statusCode: 404),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found.');
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyLocationDetailsProvider(
        repository: ThrowingLocationRepository(),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsError, contains('Network error'));
    });

    test(
      'the form options load on request and a failure costs nothing',
      () async {
        final repo = FakeCompanyLocationRepository();
        final provider = details(repo);

        await provider.fetchOptions();
        expect(provider.companies.map((c) => c.id), [1, 2]);
        expect(provider.locationTypes.length, 3);

        repo.utilsError = apiError('Nope');
        await provider.fetchOptions();
        expect(provider.companies.map((c) => c.id), [1, 2]);
      },
    );

    testWidgets('an update toasts and shows the saved record', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyLocationRepository();
      final provider = details(repo);
      await provider.fetchDetails(3);

      final ok = await provider.updateLocation(
        3,
        const CompanyLocationFormData(
          companyId: 1,
          name: 'Renamed Office',
          locationType: 'HQ',
          locationIdPrefix: '101',
          country: 'BD',
          city: 'Dhaka',
          addressLine1: 'Road 1',
        ),
      );
      await _showToast(tester);

      expect(ok, isTrue);
      expect(provider.details?.name, 'Renamed Office');
      expect(repo.updated.single.id, 3);
      expect(
        find.text('Company location updated successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a refused update keeps the record and toasts why', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyLocationRepository();
      final provider = details(repo);
      await provider.fetchDetails(3);
      repo.mutationError = apiError('Enter a valid phone number');

      final ok = await provider.updateLocation(3, _form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(provider.details?.name, 'Head Office');
      expect(repo.detailRequests, [3]);
      expect(find.text('Enter a valid phone number'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a delete toasts, and a refusal toasts its reason', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyLocationRepository();
      final provider = details(repo);

      expect(await provider.deleteLocation(3), isTrue);
      await _showToast(tester);
      expect(repo.deleted, [3]);
      expect(
        find.text('Company location deleted successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);

      repo.mutationError = apiError('Cannot delete: employees are assigned.');
      expect(await provider.deleteLocation(3), isFalse);
      await _showToast(tester);
      expect(repo.deleted, [3]);
      expect(
        find.text('Cannot delete: employees are assigned.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    test('history loads and can be asked for again', () async {
      final repo = FakeCompanyLocationRepository();
      final provider = details(repo);

      await provider.fetchHistoryById(3, force: true);

      expect(provider.historyStatus, DataUiStatus.empty);
      expect(repo.historyRequests, [3]);
    });

    test('reset forgets the previous record', () async {
      final provider = details(FakeCompanyLocationRepository());
      await provider.fetchDetails(3);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
    });
  });
}

/// Answers everything like the wrapped fake except the list, which throws a
/// non-API error — a network failure that leaves the utils working.
class _OnlyListThrows extends FakeCompanyLocationRepository {
  _OnlyListThrows(FakeCompanyLocationRepository base)
    : super(companies: base.companies);

  @override
  Future<CompanyLocationListResponseModel> fetchLocations({
    required int companyId,
    String? locationType,
    String? search,
    int? page,
    int pageSize = 20,
  }) => Future.error(StateError('offline'));
}
