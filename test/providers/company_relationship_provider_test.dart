import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';
import 'package:nexora/providers/businessCompanyProviders/company_relationship_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/company_relationship_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/company_relationship_fixtures.dart';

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

List<CompanyRelationshipListItem> _many(int count) => [
  for (var i = count; i >= 1; i--) relationship(id: i, toId: 2),
];

const _form = CompanyRelationshipFormData(
  fromCompanyId: 1,
  toCompanyId: 2,
  relationshipType: 'SUBSIDIARY',
  ownershipPercentage: 51,
);

/// Answers the utils (so a company gets selected), then loses the network for
/// the list and the hierarchy.
class _OfflineAfterUtilsRepository extends FakeCompanyRelationshipRepository {
  @override
  Future<CompanyRelationshipListResponseModel> fetchRelationships({
    int? companyId,
    String? relationshipType,
    bool? isActive,
    String? search,
    int? page,
    int pageSize = 20,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyHierarchy> fetchHierarchy(int companyId) =>
      Future.error(StateError('offline'));
}

/// A provider that has loaded its utils, so a company is selected.
Future<CompanyRelationshipProvider> _ready(
  FakeCompanyRelationshipRepository repo,
) async {
  final provider = CompanyRelationshipProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('utils', () {
    test(
      'selects the first company and keeps the relationship types',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.companies.map((c) => c.id), [1, 2, 3]);
        expect(provider.selectedCompanyId, 1);
        expect(provider.selectedCompany?.name, 'Tanvir Constructions');
        expect(provider.relationshipTypes.map((t) => t.value), [
          'SUBSIDIARY',
          'SISTER',
          'PARTNER',
          'VENDOR',
        ]);
      },
    );

    test('a second load is skipped unless forced', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);

      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test('a reload keeps the company the user picked', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.selectCompany(2);

      await provider.fetchUtils(force: true);

      expect(provider.selectedCompanyId, 2);
    });

    test(
      'a company the user can no longer see falls back to the first',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(3);
        repo.companies = [defaultRelationshipCompanies.first];

        await provider.fetchUtils(force: true);

        expect(provider.selectedCompanyId, 1);
      },
    );

    test("a failed call reports the backend's message", () async {
      final provider = CompanyRelationshipProvider(
        repository: FakeCompanyRelationshipRepository()
          ..utilsError = apiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = CompanyRelationshipProvider(
        repository: ThrowingRelationshipRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, contains('Network error'));
    });

    test('a user with no company has nothing to list', () async {
      final repo = FakeCompanyRelationshipRepository(companies: []);
      final provider = await _ready(repo);

      await provider.fetchRelationships();
      await provider.fetchHierarchy();

      expect(provider.selectedCompanyId, isNull);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(repo.listQueries, isEmpty);
      expect(repo.hierarchyRequests, isEmpty);
    });
  });

  group('list', () {
    test(
      'loads the first page for the company with no search or filter',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);

        await provider.fetchRelationships();

        expect(provider.listStatus, DataUiStatus.loaded);
        // Company 1 is either end of all three.
        expect(provider.relationships.map((r) => r.id), [3, 2, 1]);
        final query = repo.listQueries.single;
        expect(query['company_id'], 1);
        expect(query['search'], isNull);
        expect(query['relationship_type'], isNull);
        expect(query['is_active'], isNull);
        expect(query['page_size'], 20);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test('a relationship counts for both of its companies', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);

      await provider.selectCompany(2);

      expect(provider.relationships.map((r) => r.id), [3]);
      await provider.selectCompany(3);
      expect(provider.relationships.map((r) => r.id), [2, 1]);
    });

    test(
      'a company with no relationships is the empty state, not an error',
      () async {
        final provider = await _ready(
          FakeCompanyRelationshipRepository(relationships: []),
        );

        await provider.fetchRelationships();

        expect(provider.listStatus, DataUiStatus.empty);
        expect(provider.relationships, isEmpty);
      },
    );

    test(
      'changing the company starts at page 1 and drops the open history',
      () async {
        final repo = FakeCompanyRelationshipRepository(
          relationships: _many(45),
        );
        final provider = await _ready(repo);
        await provider.fetchRelationships();
        await provider.goToNextPage();
        await provider.fetchHistoryById(id: 5);
        expect(provider.historyById, isNotNull);

        await provider.selectCompany(2);

        expect(repo.listQueries.last['company_id'], 2);
        expect(repo.listQueries.last['page'], 1);
        expect(provider.historyById, isNull);
        expect(provider.historyByIdStatus, DataUiStatus.initial);
      },
    );

    test('a company the user cannot see is ignored', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();

      await provider.selectCompany(99);

      expect(provider.selectedCompanyId, 1);
      expect(repo.listQueries, hasLength(1));
    });

    test('selecting the company already selected asks for nothing', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();

      await provider.selectCompany(1);

      expect(repo.listQueries, hasLength(1));
    });

    test(
      'the relationship type narrows the list and starts at page 1',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);
        await provider.fetchRelationships();

        await provider.selectRelationshipType('VENDOR');

        expect(provider.relationships.map((r) => r.id), [1]);
        expect(repo.listQueries.last['relationship_type'], 'VENDOR');
        expect(repo.listQueries.last['page'], 1);
        expect(provider.hasActiveFilters, isTrue);

        await provider.selectRelationshipType(null);
        expect(provider.relationships, hasLength(3));
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    test('the validity filter asks for active or for expired', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);

      await provider.selectIsActive(false);
      expect(repo.listQueries.last['is_active'], isFalse);
      expect(provider.relationships.map((r) => r.id), [2]);
      expect(provider.hasActiveFilters, isTrue);

      await provider.selectIsActive(true);
      expect(repo.listQueries.last['is_active'], isTrue);
      expect(provider.relationships.map((r) => r.id), [3, 1]);

      await provider.selectIsActive(null);
      expect(repo.listQueries.last['is_active'], isNull);
    });

    test('search asks the server and clearing it asks again', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);

      await provider.handleSearch('delta');
      expect(provider.relationships.map((r) => r.id), [2, 1]);
      expect(repo.listQueries.last['search'], 'delta');
      expect(provider.hasActiveFilters, isTrue);

      await provider.clearSearch();
      expect(repo.listQueries.last['search'], isNull);
      expect(provider.relationships, hasLength(3));
    });

    test('searching for what is already searched asks for nothing', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.handleSearch('delta');

      await provider.handleSearch('delta');

      expect(repo.listQueries, hasLength(1));
    });

    test('reset clears the type, the validity and the search but keeps the '
        'company', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.selectCompany(3);
      await provider.selectRelationshipType('PARTNER');
      await provider.selectIsActive(false);
      await provider.handleSearch('tanvir');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 3);
      expect(provider.selectedType, isNull);
      expect(provider.selectedIsActive, isNull);
      expect(provider.hasActiveFilters, isFalse);
      final query = repo.listQueries.last;
      expect(query['relationship_type'], isNull);
      expect(query['is_active'], isNull);
      expect(query['search'], isNull);
    });

    test('a type no longer offered is dropped when utils reload', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.selectRelationshipType('VENDOR');
      repo.relationshipTypes = [defaultRelationshipTypes.first];

      await provider.fetchUtils(force: true);

      expect(provider.selectedType, isNull);
    });

    test("a failed list reports the backend's message", () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      repo.listError = apiError('Cannot list');

      await provider.fetchRelationships();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Cannot list');
    });

    test('a network failure gets the generic message', () async {
      final provider = await _ready(_OfflineAfterUtilsRepository());

      await provider.fetchRelationships();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, contains('Network error'));
    });
  });

  group('paging', () {
    test('walks forward, back, to the ends and to a page', () async {
      final repo = FakeCompanyRelationshipRepository(relationships: _many(45));
      final provider = await _ready(repo);
      await provider.fetchRelationships();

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

    test('a new page size goes back to page 1', () async {
      final repo = FakeCompanyRelationshipRepository(relationships: _many(45));
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      await provider.goToNextPage();

      await provider.changePageSize(10);

      expect(repo.listQueries.last['page_size'], 10);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.totalPages, 5);
    });

    test('a slow answer for a company the user left never overwrites the '
        'newer list', () async {
      final repo = FakeCompanyRelationshipRepository()..deferList = true;
      final provider = await _ready(repo);

      final first = provider.fetchRelationships();
      final second = provider.selectCompany(2);
      // Answer the newer request first, then the stale one.
      repo.pendingLists[1].complete(repo.page([relationship(id: 3)], 1, 20));
      await second;
      repo.pendingLists[0].complete(repo.page(defaultRelationships(), 1, 20));
      await first;

      expect(provider.relationships.map((r) => r.id), [3]);
    });

    test('refreshList reloads the current page, stepping back after deleting '
        'the only row on the last one', () async {
      final repo = FakeCompanyRelationshipRepository(relationships: _many(21));
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      await provider.goToNextPage();
      expect(provider.relationships, hasLength(1));

      await provider.refreshList();
      expect(repo.listQueries.last['page'], 2);

      await provider.refreshList(afterDelete: true);
      expect(repo.listQueries.last['page'], 1);
    });
  });

  group('hierarchy view', () {
    test('switching to it fetches the selected company once', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();

      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

      expect(provider.viewMode, CompanyRelationshipViewMode.hierarchy);
      expect(provider.hierarchyStatus, DataUiStatus.loaded);
      expect(provider.hierarchy?.subsidiaries.single.name, 'Apex Textiles');
      expect(repo.hierarchyRequests, [1]);

      // Back to the list and again: nothing changed, so nothing is refetched.
      await provider.setViewMode(CompanyRelationshipViewMode.table);
      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);
      expect(repo.hierarchyRequests, [1]);
      expect(repo.listQueries, hasLength(1));
    });

    test('a company picked in the hierarchy view fetches its hierarchy, and '
        'the list follows on the way back', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

      await provider.selectCompany(2);

      expect(repo.hierarchyRequests, [1, 2]);
      expect(provider.hierarchy?.companyName, 'Apex Textiles');
      // The list was not asked for while it was out of sight.
      expect(repo.listQueries, hasLength(1));

      await provider.setViewMode(CompanyRelationshipViewMode.table);
      expect(repo.listQueries, hasLength(2));
      expect(repo.listQueries.last['company_id'], 2);
      expect(provider.relationships.map((r) => r.id), [3]);
    });

    test(
      'a company picked in the list marks the hierarchy out of date',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);
        await provider.fetchRelationships();
        await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);
        await provider.setViewMode(CompanyRelationshipViewMode.table);

        await provider.selectCompany(3);
        await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

        expect(repo.hierarchyRequests, [1, 3]);
        expect(provider.hierarchy?.isEmpty, isTrue);
      },
    );

    test('a failure is reported and cleared by a retry', () async {
      final repo = FakeCompanyRelationshipRepository()
        ..hierarchyError = apiError('No hierarchy');
      final provider = await _ready(repo);

      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);
      expect(provider.hierarchyStatus, DataUiStatus.error);
      expect(provider.hierarchyError, 'No hierarchy');
      expect(provider.hierarchy, isNull);

      repo.hierarchyError = null;
      await provider.fetchHierarchy();
      expect(provider.hierarchyStatus, DataUiStatus.loaded);
      expect(provider.hierarchyError, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = await _ready(_OfflineAfterUtilsRepository());

      await provider.fetchHierarchy();

      expect(provider.hierarchyStatus, DataUiStatus.error);
      expect(provider.hierarchyError, contains('Network error'));
    });

    test(
      'refreshing after a change refetches whichever view is showing',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);
        await provider.fetchRelationships();
        await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

        await provider.refreshList();
        expect(repo.hierarchyRequests, [1, 1]);
        expect(repo.listQueries, hasLength(1));

        await provider.setViewMode(CompanyRelationshipViewMode.table);
        // The list was marked stale while the hierarchy was showing.
        expect(repo.listQueries, hasLength(2));
      },
    );
  });

  group('create', () {
    testWidgets('creates, toasts and goes back to page 1', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository(relationships: _many(45));
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      await provider.goToNextPage();

      final ok = await provider.createRelationship(_form);
      await _showToast(tester);

      expect(ok, isTrue);
      expect(repo.created.single.toCompanyId, 2);
      expect(repo.listQueries.last['page'], 1);
      expect(
        find.text('Company relationship created successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('moves the list to the source company when neither end is the '
        'list\'s own', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      expect(provider.selectedCompanyId, 1);

      await provider.createRelationship(
        const CompanyRelationshipFormData(
          fromCompanyId: 2,
          toCompanyId: 3,
          relationshipType: 'SISTER',
        ),
      );
      await _showToast(tester);

      expect(provider.selectedCompanyId, 2);
      expect(repo.listQueries.last['company_id'], 2);
      await _settleToasts(tester);
    });

    testWidgets(
      'keeps the company when it is one end of the new relationship',
      (tester) async {
        await _withToasts(tester);
        final repo = FakeCompanyRelationshipRepository();
        final provider = await _ready(repo);
        await provider.fetchRelationships();

        await provider.createRelationship(
          const CompanyRelationshipFormData(
            fromCompanyId: 3,
            toCompanyId: 1,
            relationshipType: 'SISTER',
          ),
        );
        await _showToast(tester);

        expect(provider.selectedCompanyId, 1);
        await _settleToasts(tester);
      },
    );

    testWidgets('in the hierarchy view it refetches the hierarchy', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.fetchRelationships();
      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

      await provider.createRelationship(_form);
      await _showToast(tester);

      expect(repo.hierarchyRequests, [1, 1]);
      await _settleToasts(tester);
    });

    testWidgets("a refusal toasts the backend's reason and changes nothing", (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository()
        ..mutationError = apiError(
          'A SUBSIDIARY relationship already exists between Tanvir '
          'Constructions and Apex Textiles.',
        );
      final provider = await _ready(repo);
      await provider.fetchRelationships();

      final ok = await provider.createRelationship(_form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(1));
      expect(find.textContaining('already exists'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a network failure toasts the generic message', (tester) async {
      await _withToasts(tester);
      final provider = CompanyRelationshipProvider(
        repository: ThrowingRelationshipRepository(),
      );

      final ok = await provider.createRelationship(_form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(find.textContaining('Network error'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('history', () {
    test('loads once per record unless forced, and clears', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);

      await provider.fetchHistoryById(id: 3);
      await provider.fetchHistoryById(id: 3);
      expect(repo.historyRequests, [3]);
      expect(provider.historyByIdStatus, DataUiStatus.empty);

      await provider.fetchHistoryById(id: 3, force: true);
      await provider.fetchHistoryById(id: 2);
      expect(repo.historyRequests, [3, 3, 2]);

      provider.clearHistoryById();
      expect(provider.historyById, isNull);
      expect(provider.historyByIdStatus, DataUiStatus.initial);
    });
  });

  group('reset', () {
    test('forgets the company, filters, view and data', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = await _ready(repo);
      await provider.selectCompany(2);
      await provider.selectRelationshipType('SUBSIDIARY');
      await provider.setViewMode(CompanyRelationshipViewMode.hierarchy);

      provider.resetDataAndState();

      expect(provider.companies, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.selectedType, isNull);
      expect(provider.viewMode, CompanyRelationshipViewMode.table);
      expect(provider.relationships, isEmpty);
      expect(provider.hierarchy, isNull);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.hierarchyStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasViewPermission, isFalse);
    });
  });

  group('details provider', () {
    CompanyRelationshipDetailsProvider details(
      FakeCompanyRelationshipRepository repo,
    ) => CompanyRelationshipDetailsProvider(repository: repo);

    test('loads the record, then the hierarchy of both companies', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.title, 'Tanvir Constructions → Apex Textiles');
      expect(provider.networkStatus, DataUiStatus.loaded);
      expect(repo.hierarchyRequests, unorderedEquals([1, 2]));
      expect(provider.fromHierarchy?.companyName, 'Tanvir Constructions');
      expect(provider.toHierarchy?.parents.single.name, 'Tanvir Constructions');
    });

    test('the record shows before its network arrives', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);
      final seen = <DataUiStatus>[];
      provider.addListener(() {
        if (provider.detailsStatus == DataUiStatus.loaded) {
          seen.add(provider.networkStatus);
        }
      });

      await provider.fetchDetails(3);

      // Loaded with the network still unknown/loading, then loaded.
      expect(seen.first, isNot(DataUiStatus.loaded));
      expect(seen.last, DataUiStatus.loaded);
    });

    test('a failed hierarchy only leaves that side unavailable', () async {
      final repo = FakeCompanyRelationshipRepository()
        ..hierarchyError = apiError('No hierarchy');
      final provider = details(repo);

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.networkStatus, DataUiStatus.loaded);
      expect(provider.fromHierarchy, isNull);
      expect(provider.toHierarchy, isNull);
    });

    test(
      "a failed record reports the backend's message and loads no network",
      () async {
        final repo = FakeCompanyRelationshipRepository()
          ..detailsError = apiError('Not found', statusCode: 404);
        final provider = details(repo);

        await provider.fetchDetails(3);

        expect(provider.detailsStatus, DataUiStatus.error);
        expect(provider.detailsError, 'Not found');
        expect(provider.details, isNull);
        expect(repo.hierarchyRequests, isEmpty);
      },
    );

    test('a network failure gets the generic message', () async {
      final provider = CompanyRelationshipDetailsProvider(
        repository: ThrowingRelationshipRepository(),
      );

      await provider.fetchDetails(3);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, contains('Network error'));
    });

    test('resetting while a record loads drops its late answer', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);

      final pending = provider.fetchDetails(3);
      provider.resetState();
      await pending;

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.networkStatus, DataUiStatus.initial);
    });

    test(
      'the type options load when asked, and a failure keeps the old ones',
      () async {
        final repo = FakeCompanyRelationshipRepository();
        final provider = details(repo);

        await provider.fetchOptions();
        expect(provider.relationshipTypes, hasLength(4));
        expect(provider.companies, hasLength(3));

        repo.utilsError = apiError('Nope');
        await provider.fetchOptions();
        expect(provider.relationshipTypes, hasLength(4));
      },
    );

    testWidgets('update toasts, reloads the record and its network', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);
      await provider.fetchDetails(3);

      final ok = await provider.updateRelationship(
        3,
        const CompanyRelationshipFormData(
          fromCompanyId: 1,
          toCompanyId: 2,
          relationshipType: 'PARTNER',
          description: 'Changed',
        ),
      );
      await _showToast(tester);

      expect(ok, isTrue);
      expect(repo.updated.single.id, 3);
      expect(provider.details?.relationshipType, 'PARTNER');
      expect(provider.details?.description, 'Changed');
      expect(repo.detailRequests, [3, 3]);
      expect(
        find.text('Company relationship updated successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a refused update toasts the reason and keeps the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);
      await provider.fetchDetails(3);
      repo.mutationError = apiError('End date cannot be earlier than start.');

      final ok = await provider.updateRelationship(3, _form);
      await _showToast(tester);

      expect(ok, isFalse);
      expect(repo.detailRequests, [3]);
      expect(find.textContaining('End date cannot be earlier'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('delete toasts on success and on a refusal', (tester) async {
      await _withToasts(tester);
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);

      expect(await provider.deleteRelationship(3), isTrue);
      await _showToast(tester);
      expect(repo.deleted, [3]);
      expect(
        find.text('Company relationship deleted successfully'),
        findsOneWidget,
      );
      await _settleToasts(tester);

      repo.mutationError = apiError('Cannot delete');
      expect(await provider.deleteRelationship(3), isFalse);
      await _showToast(tester);
      expect(find.text('Cannot delete'), findsOneWidget);
      await _settleToasts(tester);
    });

    test('history loads and reports its state', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);

      await provider.fetchHistoryById(3);

      expect(repo.historyRequests, [3]);
      expect(provider.historyStatus, DataUiStatus.empty);
      expect(provider.historyById?.history, isEmpty);
    });

    test('reset forgets everything', () async {
      final repo = FakeCompanyRelationshipRepository();
      final provider = details(repo);
      await provider.fetchDetails(3);

      provider.resetState();

      expect(provider.details, isNull);
      expect(provider.fromHierarchy, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(provider.permissionStatus, DataUiStatus.initial);
      expect(provider.hasCompanyViewPermission, isFalse);
    });
  });
}
