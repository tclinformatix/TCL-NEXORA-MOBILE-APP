import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/messFooding/mess_fooding_entry_models.dart';
import 'package:nexora/models/messFooding/mess_fooding_header_models.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_collection_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_config_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_disbursement_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_details_provider.dart';
import 'package:nexora/providers/messFoodingProviders/mess_fooding_header_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/mess_fooding_fixtures.dart';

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
  group('config list', () {
    test(
      'selects the first company and loads its configs and locations',
      () async {
        final repo = FakeMessFoodingConfigRepository();
        final provider = MessFoodingConfigProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.selectedCompanyId, 7);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.configs.map((c) => c.id), [2, 1]);
        expect(repo.listQueries.single['company_id'], 7);
        expect(repo.listQueries.single['location_id'], isNull);
        expect(repo.listQueries.single['page_size'], 20);
        expect(provider.filterLocations.map((l) => l.id), [1, 2]);
        expect(repo.locationQueries.single['company_id'], 7);
      },
    );

    test('no configs is the empty state, not an error', () async {
      final provider = MessFoodingConfigProvider(
        repository: FakeMessFoodingConfigRepository(configs: []),
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeMessFoodingConfigRepository()
        ..utilsError = messFoodingError('Not allowed');
      final provider = MessFoodingConfigProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error', () async {
      final repo = FakeMessFoodingConfigRepository()
        ..listError = messFoodingError('Company ID is required');
      final provider = MessFoodingConfigProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('location and search are sent', () async {
      final repo = FakeMessFoodingConfigRepository();
      final provider = MessFoodingConfigProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectLocation(2);
      await provider.handleSearch('annex');

      final last = repo.listQueries.last;
      expect(last['location_id'], 2);
      expect(last['search'], 'annex');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'changing company drops the location, which is the company\'s',
      () async {
        final repo = FakeMessFoodingConfigRepository();
        final provider = MessFoodingConfigProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectLocation(2);

        await provider.selectCompany(8);

        expect(provider.selectedCompanyId, 8);
        expect(provider.selectedLocationId, isNull);
        expect(repo.listQueries.last['company_id'], 8);
        expect(repo.listQueries.last['location_id'], isNull);
        expect(repo.locationQueries.last['company_id'], 8);
      },
    );

    test(
      'reset clears the filters and goes back to the first company',
      () async {
        final repo = FakeMessFoodingConfigRepository();
        final provider = MessFoodingConfigProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectLocation(2);
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedLocationId, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['search'], isNull);
      },
    );

    test('page size is sent and starts over at page one', () async {
      final repo = FakeMessFoodingConfigRepository();
      final provider = MessFoodingConfigProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(50);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 50);
    });

    testWidgets('create sends the payload and shows the newest first', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingConfigRepository();
      final provider = MessFoodingConfigProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createConfig({'company': 7, 'location': 1});

      expect(ok, isTrue);
      expect(repo.created.single, {'company': 7, 'location': 1});
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create does not reload the list', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingConfigRepository()
        ..mutationError = messFoodingError(
          'Mess Fooding for this company and location already exists',
        );
      final provider = MessFoodingConfigProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.createConfig({'company': 7, 'location': 1});

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    testWidgets('deleting the only row of a later page steps back a page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingConfigRepository(
        configs: [for (var i = 21; i >= 1; i--) messFoodingConfig(id: i)],
      );
      final provider = MessFoodingConfigProvider(repository: repo);
      await provider.fetchUtils();
      await provider.goToLastPage();
      expect(provider.configs.map((c) => c.id), [1]);

      await provider.deleteConfig(1);

      expect(repo.deleted, [1]);
      expect(provider.currentPage, 1);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('header list', () {
    test('loads the statuses, the first company and its headers', () async {
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.statusOptions.map((s) => s.value), [
        'DRAFT',
        'SUBMITTED',
        'FINALIZED',
        'COLLECTED',
      ]);
      expect(provider.headers.map((h) => h.id), [2, 1]);
      expect(repo.listQueries.single['status'], isNull);
    });

    test('the company-scoped lists come in one call', () async {
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderProvider(repository: repo);

      await provider.fetchUtils();

      final query = repo.optionQueries.single;
      expect(query['company_id'], 7);
      expect(query['mess_fooding'], isTrue);
      expect(query['pay_periods'], isTrue);
      expect(provider.filterMessFoodings.map((m) => m.id), [5, 6]);
      expect(provider.filterPayPeriods.map((p) => p.id), [9, 8]);
    });

    test('filters are sent: the status as its raw value', () async {
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectMessFooding(6);
      await provider.selectPayPeriod(8);
      await provider.selectStatus('SUBMITTED');
      await provider.handleSearch('annex');

      final last = repo.listQueries.last;
      expect(last['mess_fooding_id'], 6);
      expect(last['pay_period_id'], 8);
      expect(last['status'], 'SUBMITTED');
      expect(last['search'], 'annex');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('changing company drops the company-scoped picks', () async {
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectMessFooding(6);
      await provider.selectPayPeriod(8);
      await provider.selectStatus('DRAFT');

      await provider.selectCompany(8);

      expect(provider.selectedMessFoodingId, isNull);
      expect(provider.selectedPayPeriodId, isNull);
      // The status is not company-scoped.
      expect(provider.selectedStatus, 'DRAFT');
      expect(repo.optionQueries.last['company_id'], 8);
    });

    testWidgets('create answers the new header and shows the newest first', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderProvider(repository: repo);
      await provider.fetchUtils();

      final created = await provider.createHeader({
        'mess_fooding': 5,
        'pay_period': 9,
      });

      expect(created?.id, 101);
      expect(repo.created.single, {'mess_fooding': 5, 'pay_period': 9});
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create answers null', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository()
        ..mutationError = messFoodingError(
          'Mess Fooding Header for this mess fooding and pay period already exists',
        );
      final provider = MessFoodingHeaderProvider(repository: repo);
      await provider.fetchUtils();

      expect(
        await provider.createHeader({'mess_fooding': 5, 'pay_period': 9}),
        isNull,
      );
      await _settleToasts(tester);
    });

    group('bulk submit / finalize', () {
      Future<(FakeMessFoodingHeaderRepository, MessFoodingHeaderProvider)>
      loaded({FakeMessFoodingHeaderRepository? repo}) async {
        final fake = repo ?? FakeMessFoodingHeaderRepository();
        final provider = MessFoodingHeaderProvider(repository: fake);
        await provider.fetchUtils();
        return (fake, provider);
      }

      testWidgets('submits the headers and reloads the page they were on', (
        tester,
      ) async {
        await _withToasts(tester);
        final (repo, provider) = await loaded();
        final draft = provider.headers.firstWhere((h) => h.id == 1);
        provider.enterSelectionMode(draft.id);
        final asked = repo.listQueries.length;

        final result = await provider.performBulkAction(
          action: MessFoodingBulkAction.submit,
          headers: [draft],
        );

        expect(repo.bulkCalls.single.action, MessFoodingBulkAction.submit);
        expect(repo.bulkCalls.single.companyId, 7);
        expect(repo.bulkCalls.single.ids, [1]);
        expect(result?.successCount, 1);
        // Done with the selection; the moved header shows its new status.
        expect(provider.isSelectionMode, isFalse);
        expect(provider.selectedIds, isEmpty);
        expect(repo.listQueries, hasLength(asked + 1));
        expect(
          provider.headers.firstWhere((h) => h.id == 1).status,
          'Submitted',
        );
        expect(provider.isBulkRunning, isFalse);
        await _settleToasts(tester);
      });

      testWidgets('a partial result still comes back whole', (tester) async {
        await _withToasts(tester);
        final (repo, provider) = await loaded();
        repo.bulkRefusals[1] = 'No Employees added. Cannot submit';
        provider.enterSelectionMode(1);

        final result = await provider.performBulkAction(
          action: MessFoodingBulkAction.submit,
          headers: [provider.headers.firstWhere((h) => h.id == 1)],
        );

        expect(result?.hasFailures, isTrue);
        expect(result?.results.single.message, contains('No Employees'));
        // The call itself worked, so the selection is over either way.
        expect(provider.isSelectionMode, isFalse);
        await _settleToasts(tester);
      });

      testWidgets('a refused request keeps the selection to retry', (
        tester,
      ) async {
        await _withToasts(tester);
        final (repo, provider) = await loaded();
        repo.bulkError = messFoodingError('Select at least one header.');
        provider.enterSelectionMode(1);
        final asked = repo.listQueries.length;

        final result = await provider.performBulkAction(
          action: MessFoodingBulkAction.finalize,
          headers: [provider.headers.first],
        );

        expect(result, isNull);
        expect(provider.isSelectionMode, isTrue);
        expect(provider.selectedIds, {1});
        expect(repo.listQueries, hasLength(asked));
        expect(provider.isBulkRunning, isFalse);
        await _settleToasts(tester);
      });

      test('asks for nothing with no headers', () async {
        final (repo, provider) = await loaded();

        final result = await provider.performBulkAction(
          action: MessFoodingBulkAction.submit,
          headers: const [],
        );

        expect(result, isNull);
        expect(repo.bulkCalls, isEmpty);
      });

      test('leaving the pay period leaves selection mode', () async {
        final (_, provider) = await loaded();
        await provider.selectPayPeriod(8);
        provider.enterSelectionMode(1);

        await provider.selectPayPeriod(null);

        expect(provider.isSelectionMode, isFalse);
        expect(provider.selectedIds, isEmpty);
      });

      test('a company change leaves selection mode', () async {
        final (_, provider) = await loaded();
        provider.enterSelectionMode(1);

        await provider.selectCompany(8);

        expect(provider.isSelectionMode, isFalse);
      });
    });

    test('refreshing keeps the page, and steps back after a delete', () async {
      final repo = FakeMessFoodingHeaderRepository(
        headers: [for (var i = 21; i >= 1; i--) messFoodingHeader(id: i)],
      );
      final provider = MessFoodingHeaderProvider(repository: repo);
      await provider.fetchUtils();
      await provider.goToLastPage();

      await provider.refreshList();
      expect(repo.listQueries.last['page'], 2);

      repo.headers = repo.headers.where((h) => h.id != 1).toList();
      await provider.refreshList(afterDelete: true);
      expect(repo.listQueries.last['page'], 1);
    });
  });

  group('header details', () {
    test('loads the record', () async {
      final repo = FakeMessFoodingHeaderRepository(
        detail: messFoodingHeaderDetail(id: 4),
      );
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );

      await provider.fetchDetails(4);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 4);
      expect(provider.details?.canSubmit, isTrue);
    });

    test('a failed load is an error', () async {
      final repo = FakeMessFoodingHeaderRepository()
        ..detailsError = messFoodingError('Not found', statusCode: 404);
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );

      await provider.fetchDetails(4);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    testWidgets('submitting moves the header on and reloads it', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );
      await provider.fetchDetails(1);

      final ok = await provider.submitHeader(1);

      expect(ok, isTrue);
      expect(repo.submitted, [1]);
      expect(provider.details?.status, 'Submitted');
      expect(provider.details?.canFinalize, isTrue);
      expect(provider.actionInFlight, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('a refused finalize still reloads the record', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository()
        ..mutationError = messFoodingError(
          "Cannot finalize. Header is already in 'Finalized' status.",
        );
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );
      await provider.fetchDetails(1);

      final ok = await provider.finalizeHeader(1);

      expect(ok, isFalse);
      expect(repo.finalized, isEmpty);
      expect(provider.detailsStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('a quiet reload keeps the page on its record', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );
      await provider.fetchDetails(1);
      repo.detailsError = messFoodingError('Network hiccup');

      await provider.fetchDetails(1, force: true, quiet: true);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 1);
      await _settleToasts(tester);
    });

    testWidgets('update sends the payload and reloads', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );
      await provider.fetchDetails(1);

      final ok = await provider.updateHeader(1, {
        'mess_fooding': 6,
        'pay_period': 8,
      });

      expect(ok, isTrue);
      expect(repo.updated.single.id, 1);
      expect(repo.updated.single.data, {'mess_fooding': 6, 'pay_period': 8});
      await _settleToasts(tester);
    });

    testWidgets('delete reports whether it worked', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );

      expect(await provider.deleteHeader(1), isTrue);
      expect(repo.deleted, [1]);

      repo.mutationError = messFoodingError(
        "Header is 'SUBMITTED' and cannot be deleted.",
      );
      expect(await provider.deleteHeader(2), isFalse);
      await _settleToasts(tester);
    });

    testWidgets('the PDF is asked for with the pay period and the header', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingHeaderRepository();
      final provider = MessFoodingHeaderDetailsProvider(
        repository: repo,
        collectionRepository: FakeMessFoodingCollectionRepository(),
      );
      await provider.fetchDetails(1);

      await provider.exportPdf();

      expect(repo.exports.single.payPeriodId, 9);
      expect(repo.exports.single.headerId, 1);
      expect(provider.exporting, isFalse);
      await _settleToasts(tester);
    });
  });

  group('disbursements', () {
    MessFoodingDisbursementProvider build(
      FakeMessFoodingDisbursementRepository repo,
    ) {
      final provider = MessFoodingDisbursementProvider(repository: repo);
      provider.attach(headerId: 1, companyId: 7);
      return provider;
    }

    test('loads the header\'s disbursements and the grand total', () async {
      final repo = FakeMessFoodingDisbursementRepository();
      final provider = build(repo);

      await provider.fetchItems();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.map((d) => d.id), [2, 1]);
      expect(provider.grandTotal, 15000);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.listQueries.single['header_id'], 1);
    });

    test('nothing is asked for before a header is attached', () async {
      final repo = FakeMessFoodingDisbursementRepository();
      final provider = MessFoodingDisbursementProvider(repository: repo);

      await provider.fetchItems();

      expect(repo.listQueries, isEmpty);
    });

    test('dates and search are sent and start over at page one', () async {
      final repo = FakeMessFoodingDisbursementRepository();
      final provider = build(repo);
      await provider.fetchItems();

      await provider.selectStartDate('2026-07-03');
      await provider.selectEndDate('2026-07-20');
      await provider.handleSearch('head');

      final last = repo.listQueries.last;
      expect(last['start_date'], '2026-07-03');
      expect(last['end_date'], '2026-07-20');
      expect(last['search'], 'head');
      expect(last['page'], 1);
      expect(provider.hasActiveFilters, isTrue);

      await provider.resetFilters();
      expect(provider.hasActiveFilters, isFalse);
      expect(repo.listQueries.last['start_date'], isNull);
    });

    test('a failed list is an error', () async {
      final repo = FakeMessFoodingDisbursementRepository()
        ..listError = messFoodingError('Company ID is required');
      final provider = build(repo);

      await provider.fetchItems();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Company ID is required');
    });

    test('an empty list is the empty state', () async {
      final provider = build(FakeMessFoodingDisbursementRepository(items: []));

      await provider.fetchItems();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    testWidgets('create shows the newest first, update keeps the page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingDisbursementRepository();
      final provider = build(repo);
      await provider.fetchItems();

      expect(
        await provider.createItem({
          'mess_fooding_header': 1,
          'date': '2026-07-15',
          'amount': '1000.00',
        }),
        isTrue,
      );
      expect(repo.created.single['date'], '2026-07-15');
      expect(repo.listQueries.last['page'], 1);

      expect(
        await provider.updateItem(2, {
          'date': '2026-07-16',
          'amount': '900.00',
        }),
        isTrue,
      );
      expect(repo.updated.single.id, 2);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refusal is reported and nothing reloads', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingDisbursementRepository()
        ..mutationError = messFoodingError(
          'A disbursement entry for this header and date already exists.',
        );
      final provider = build(repo);
      await provider.fetchItems();
      final asked = repo.listQueries.length;

      expect(await provider.createItem({'date': '2026-07-05'}), isFalse);
      expect(await provider.deleteItem(1), isFalse);

      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    testWidgets('deleting the only row of a later page steps back a page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingDisbursementRepository(
        items: [
          for (var i = 21; i >= 1; i--)
            MessFoodingDisbursementModel.fromJson(disbursementJson(id: i)),
        ],
      );
      final provider = build(repo);
      await provider.fetchItems();
      await provider.goToLastPage();
      expect(provider.items, hasLength(1));

      await provider.deleteItem(provider.items.single.id);

      expect(provider.currentPage, 1);
      await _settleToasts(tester);
    });

    test('resetting forgets the header and the filters', () async {
      final repo = FakeMessFoodingDisbursementRepository();
      final provider = build(repo);
      await provider.fetchItems();
      await provider.handleSearch('x');

      provider.resetState();

      expect(provider.items, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.hasActiveFilters, isFalse);
      expect(provider.headerId, isNull);
      expect(provider.grandTotal, 0);
    });
  });

  group('collections', () {
    MessFoodingCollectionProvider build(
      FakeMessFoodingCollectionRepository repo,
    ) {
      final provider = MessFoodingCollectionProvider(repository: repo);
      provider.attach(headerId: 1, companyId: 7);
      return provider;
    }

    test('loads the header\'s collection records', () async {
      final repo = FakeMessFoodingCollectionRepository();
      final provider = build(repo);

      await provider.fetchItems();

      expect(provider.items.map((c) => c.id), [2, 1]);
      expect(repo.listQueries.single['header_id'], 1);
    });

    testWidgets('create, update and delete are sent', (tester) async {
      await _withToasts(tester);
      final repo = FakeMessFoodingCollectionRepository();
      final provider = build(repo);
      await provider.fetchItems();

      expect(
        await provider.createItem({
          'mess_fooding_header': 1,
          'employee': 'EMP-001',
          'date': '2026-07-06',
          'amount': '150.00',
        }),
        isTrue,
      );
      expect(repo.created.single['employee'], 'EMP-001');

      expect(
        await provider.updateItem(2, {
          'date': '2026-07-07',
          'amount': '160.00',
        }),
        isTrue,
      );
      expect(repo.updated.single.id, 2);

      expect(await provider.deleteItem(2), isTrue);
      expect(repo.deleted, [2]);
      await _settleToasts(tester);
    });

    test(
      'bulk upload is guarded by the umbrella and one action per format',
      () {
        final provider = MessFoodingCollectionProvider(
          repository: FakeMessFoodingCollectionRepository(),
        );
        expect(provider.extraPermissionActions, [
          'bulk_upload',
          'bulk-upload-excel',
          'bulk-upload-csv',
          'bulk-upload-json',
        ]);
      },
    );

    test('nothing is offered for upload until permissions are loaded', () {
      final provider = MessFoodingCollectionProvider(
        repository: FakeMessFoodingCollectionRepository(),
      );
      expect(provider.bulkFormats, isEmpty);
      expect(provider.hasBulkUploadPermission, isFalse);
    });
  });
}
