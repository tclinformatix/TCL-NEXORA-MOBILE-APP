import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/bonus_record_models.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_form_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_type_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bonus_fixtures.dart';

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
  group('BonusTypeProvider', () {
    test('selects the first company and loads its types', () async {
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.bonusTypes.map((t) => t.id), [3, 2, 1]);
      expect(provider.calculationTypes.map((c) => c.value), [
        'FIXED',
        'PERCENTAGE',
        'PERFORMANCE',
      ]);
      expect(repo.listQueries.single['company_id'], 7);
    });

    test('every filter and the search are sent', () async {
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCalculationType('PERCENTAGE');
      await provider.selectTaxable(false);
      await provider.selectRecurring(true);
      await provider.selectStatus(true);
      await provider.handleSearch('annual');

      final last = repo.listQueries.last;
      expect(last['calculation_type'], 'PERCENTAGE');
      expect(last['is_taxable'], false);
      expect(last['is_recurring'], true);
      expect(last['is_active'], true);
      expect(last['search'], 'annual');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'reset clears every filter and returns to the first company',
      () async {
        final repo = FakeBonusTypeRepository();
        final provider = BonusTypeProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectRecurring(true);

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedRecurring, isNull);
        expect(provider.hasActiveFilters, isFalse);
      },
    );

    testWidgets('create refreshes the first page and reports success', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createBonusType({'bonus_name': 'Puja Bonus'});

      expect(ok, isTrue);
      expect(repo.created.single['bonus_name'], 'Puja Bonus');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete from the details page reports failure', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeDetailsProvider(repository: repo);

      expect(await provider.deleteBonusType(3), isTrue);
      repo.mutationError = apiError(
        'Cannot delete a bonus type that is used in bonus records.',
      );
      expect(await provider.deleteBonusType(2), isFalse);
      expect(repo.deleted, [3]);
      await _settleToasts(tester);
    });

    test('the details provider loads the record and the choices', () async {
      final repo = FakeBonusTypeRepository();
      final provider = BonusTypeDetailsProvider(repository: repo);

      await provider.fetchDetails(5);
      await provider.fetchCalculationTypes();

      expect(provider.details?.id, 5);
      expect(provider.details?.company?.name, 'Tanvir Constructions');
      expect(provider.calculationTypes.last.label, 'Performance Based');
    });
  });

  group('BonusRecordProvider', () {
    test(
      'selects the first company and loads its records and options',
      () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 7);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.bonusRecords.map((r) => r.id), [4, 3, 2, 1]);
        expect(provider.statuses.first.value, 'PENDING');
        // One batched call for the drawer's three lists.
        final scoped = repo.scopedQueries.single;
        expect(scoped['employees'], isTrue);
        expect(scoped['bonus_types'], isTrue);
        expect(scoped['pay_periods'], isTrue);
        expect(provider.employeeOptions.map((e) => e.employeeId), [
          'EMP-001',
          'EMP-002',
        ]);
        expect(provider.bonusTypeOptions, hasLength(2));
        expect(provider.payPeriodOptions, hasLength(2));
        expect(provider.optionsStatus, DataUiStatus.loaded);
      },
    );

    test('a failed options call leaves the list alone', () async {
      final provider = BonusRecordProvider(
        repository: _FailingOptionsRepository(),
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.bonusRecords, hasLength(4));
      expect(provider.optionsStatus, DataUiStatus.error);
      expect(provider.employeeOptions, isEmpty);
    });

    test('every filter is sent, dates as yyyy-MM-dd', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('EMP-002');
      await provider.selectBonusType(3);
      await provider.selectPayPeriod(11);
      await provider.selectStatus('APPROVED');
      await provider.setDateRange(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 31),
      );
      await provider.handleSearch('jane');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'EMP-002');
      expect(last['bonus_type_id'], 3);
      expect(last['pay_period_id'], 11);
      expect(last['status'], 'APPROVED');
      expect(last['date_from'], '2026-10-01');
      expect(last['date_to'], '2026-10-31');
      expect(last['search'], 'jane');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('changing company drops the company-scoped picks only', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('EMP-002');
      await provider.selectBonusType(3);
      await provider.selectPayPeriod(11);
      await provider.selectStatus('PENDING');
      final scopedBefore = repo.scopedQueries.length;

      await provider.selectCompany(8);

      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedBonusTypeId, isNull);
      expect(provider.selectedPayPeriodId, isNull);
      expect(provider.selectedStatus, 'PENDING');
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['employee_id'], isNull);
      expect(repo.listQueries.last['status'], 'PENDING');
      // The lists were reloaded for the new company.
      expect(repo.scopedQueries.length, scopedBefore + 1);
      expect(repo.scopedQueries.last['company_id'], 8);
    });

    test(
      'reset clears every filter and returns to the first company',
      () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectStatus('PAID');
        await provider.setDateRange(from: DateTime(2026, 1, 1));
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedStatus, isNull);
        expect(provider.dateFrom, isNull);
        expect(provider.hasActiveFilters, isFalse);
        final last = repo.listQueries.last;
        expect(last['company_id'], 7);
        expect(last['status'], isNull);
        expect(last['date_from'], isNull);
        expect(last['search'], isNull);
      },
    );

    test(
      'searching an option list asks the server for that list only',
      () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();

        await provider.searchEmployees('jane');

        final query = repo.scopedQueries.last;
        expect(query['employees'], isTrue);
        expect(query['bonus_types'], isFalse);
        expect(query['employee_search'], 'jane');
      },
    );

    group('selection mode', () {
      test('only pending rows can be selected', () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();

        expect(provider.selectableIds, [4, 3]);
        expect(provider.isItemSelectable(provider.bonusRecords.last), isFalse);
      });

      test(
        'select all, deselect all and toggling follow the pending rows',
        () async {
          final repo = FakeBonusRecordRepository();
          final provider = BonusRecordProvider(repository: repo);
          await provider.fetchUtils();
          provider.enterSelectionMode();

          provider.toggleSelectAll();
          expect(provider.selectedIds, {4, 3});

          provider.toggleSelectAll();
          expect(provider.selectedIds, isEmpty);

          provider.toggleItemSelection(provider.bonusRecords.first);
          expect(provider.selectedIds, {4});
          expect(provider.selectedRecords.single.id, 4);
        },
      );

      testWidgets('an approved row is refused with a toast', (tester) async {
        await _withToasts(tester);
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode();

        provider.toggleItemSelection(provider.bonusRecords[2]);

        expect(provider.selectedIds, isEmpty);
        await _settleToasts(tester);
      });

      test(
        'without a decision permission bulk selection does not start',
        () async {
          final repo = FakeBonusRecordRepository();
          final provider = BonusRecordProvider(repository: repo);
          await provider.fetchUtils();

          // No permission check has run, so neither decision is held.
          expect(provider.canBulkDecide, isFalse);
          expect(provider.startBulkSelection(), isFalse);
          expect(provider.isSelectionMode, isFalse);
        },
      );

      test('a page change drops selected rows that left the screen', () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode(4);
        provider.toggleSelection(3);

        // Page 2 holds different rows.
        repo.records = [bonusRecord(id: 9), bonusRecord(id: 8)];
        await provider.fetchBonusRecords();

        expect(provider.isSelectionMode, isTrue);
        expect(provider.selectedIds, isEmpty);
      });

      test('changing company leaves selection mode', () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode(4);

        await provider.selectCompany(8);

        expect(provider.isSelectionMode, isFalse);
        expect(provider.selectedIds, isEmpty);
      });
    });

    group('bulk decision', () {
      testWidgets('sends the selected ids and leaves selection mode', (
        tester,
      ) async {
        await _withToasts(tester);
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode(4);
        provider.toggleSelection(3);
        final asked = repo.listQueries.length;

        final result = await provider.bulkDecide(
          action: 'approve',
          remarks: 'ok',
        );

        expect(result?.succeeded, 2);
        expect(repo.bulkCalls.single.action, 'approve');
        expect(repo.bulkCalls.single.ids, unorderedEquals([4, 3]));
        expect(repo.bulkCalls.single.remarks, 'ok');
        expect(provider.isSelectionMode, isFalse);
        expect(repo.listQueries, hasLength(asked + 1));
        await _settleToasts(tester);
      });

      testWidgets('a partial success is a result, not an error', (
        tester,
      ) async {
        await _withToasts(tester);
        final repo = FakeBonusRecordRepository()
          ..bulkAnswer = (action, ids) => bulkResult(
            action: action,
            succeeded: [ids.first],
            failed: {ids.last: 'No longer pending.'},
          );
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode(4);
        provider.toggleSelection(3);

        final result = await provider.bulkDecide(action: 'reject');

        expect(result?.hasFailures, isTrue);
        expect(result?.succeeded, 1);
        expect(provider.isSelectionMode, isFalse);
        await _settleToasts(tester);
      });

      testWidgets('a failed call keeps the selection so it can be retried', (
        tester,
      ) async {
        await _withToasts(tester);
        final repo = FakeBonusRecordRepository()
          ..bulkError = apiError('You do not have permission to approve.');
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();
        provider.enterSelectionMode(4);
        final asked = repo.listQueries.length;

        final result = await provider.bulkDecide(action: 'approve');

        expect(result, isNull);
        expect(provider.isSelectionMode, isTrue);
        expect(provider.selectedIds, {4});
        expect(repo.listQueries, hasLength(asked));
        await _settleToasts(tester);
      });

      test('nothing selected asks for nothing', () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordProvider(repository: repo);
        await provider.fetchUtils();

        expect(await provider.bulkDecide(action: 'approve'), isNull);
        expect(repo.bulkCalls, isEmpty);
      });
    });

    test('scrolling further keeps the rows that were selected', () async {
      final repo = FakeBonusRecordRepository(
        records: [
          for (var i = 40; i >= 1; i--)
            bonusRecord(
              id: i,
              employeeId: 'EMP-$i',
              employeeName: 'Employee $i',
            ),
        ],
      );
      final provider = BonusRecordProvider(repository: repo);
      await provider.fetchUtils();
      provider
        ..enterSelectionMode(40)
        ..toggleSelection(39);

      await provider.list.loadMore();
      provider.toggleSelection(1);

      expect(provider.bonusRecords, hasLength(40));
      expect(provider.selectedIds, {40, 39, 1});

      // A selected record that has gone can no longer be reviewed.
      repo.records = repo.records.where((r) => r.id != 39).toList();
      await provider.refreshList();
      expect(provider.selectedIds, {40, 1});
    });

    testWidgets('create refreshes the first page and reports success', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createBonusRecord({'employee': 'EMP-001'});

      expect(ok, isTrue);
      expect(repo.created.single['employee'], 'EMP-001');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });
  });

  group('BonusRecordDetailsProvider', () {
    test('loads the record with its server flags', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.details?.id, 5);
      expect(provider.details?.canApprove, isTrue);
      expect(repo.detailRequests, [5]);
    });

    test('a failed load is an error with the backend message', () async {
      final repo = FakeBonusRecordRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      final provider = BonusRecordDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    testWidgets('approve sends the remarks and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.approve(5, remarks: 'Looks right');

      expect(ok, isTrue);
      expect(repo.approvals.single, (id: 5, remarks: 'Looks right'));
      expect(repo.detailRequests, [5, 5]);
      expect(provider.actionInFlight, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('reject and mark-as-paid call their own endpoints', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordDetailsProvider(repository: repo);

      expect(await provider.reject(5, remarks: 'Over budget'), isTrue);
      expect(await provider.markAsPaid(6), isTrue);

      expect(repo.rejections.single, (id: 5, remarks: 'Over budget'));
      expect(repo.paid, [6]);
      await _settleToasts(tester);
    });

    testWidgets('a refusal is reported and the record is reloaded anyway', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      repo.mutationError = apiError(
        'Only a pending bonus record can be approved.',
      );

      final ok = await provider.approve(5);

      expect(ok, isFalse);
      // Someone decided it first: the page must show where it stands now.
      expect(repo.detailRequests, [5, 5]);
      expect(provider.actionInFlight, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('update reloads, delete reports its outcome', (tester) async {
      await _withToasts(tester);
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordDetailsProvider(repository: repo);

      expect(await provider.updateBonusRecord(5, {'remarks': 'x'}), isTrue);
      expect(repo.updated.single.id, 5);
      expect(repo.detailRequests, [5]);

      expect(await provider.deleteBonusRecord(5), isTrue);
      repo.mutationError = apiError('Cannot delete.');
      expect(await provider.deleteBonusRecord(6), isFalse);
      await _settleToasts(tester);
    });
  });

  group('BonusRecordFormProvider', () {
    test('loads the three lists in one call', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordFormProvider(repository: repo, companyId: 7);

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      final query = repo.scopedQueries.single;
      expect(query['company_id'], 7);
      expect(query['employees'], isTrue);
      expect(query['bonus_types'], isTrue);
      expect(query['pay_periods'], isTrue);
      expect(provider.employees, hasLength(2));
    });

    test('a fixed employee skips the employee list', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordFormProvider(
        repository: repo,
        companyId: 7,
        fixedEmployeeId: 'EMP-001',
      );

      await provider.load();

      expect(repo.scopedQueries.single['employees'], isFalse);
      expect(provider.employees, isEmpty);
      expect(provider.bonusTypes, hasLength(2));
    });

    test(
      'the preview is asked for the picked pair and can be cleared',
      () async {
        final repo = FakeBonusRecordRepository();
        final provider = BonusRecordFormProvider(
          repository: repo,
          companyId: 7,
        );

        await provider.loadPreview(employeeId: 'EMP-001', bonusTypeId: 3);

        expect(repo.previewRequests.single, (
          employeeId: 'EMP-001',
          bonusTypeId: 3,
        ));
        expect(provider.previewStatus, DataUiStatus.loaded);
        expect(provider.preview?.calculatedAmount, 5000);

        provider.clearPreview();
        expect(provider.preview, isNull);
        expect(provider.previewStatus, DataUiStatus.initial);
      },
    );

    test('a failed preview is an error and shows no stale figures', () async {
      final repo = FakeBonusRecordRepository();
      final provider = BonusRecordFormProvider(repository: repo, companyId: 7);
      await provider.loadPreview(employeeId: 'EMP-001', bonusTypeId: 3);

      repo.previewError = apiError(
        'Employee and bonus type must belong to the same company',
      );
      await provider.loadPreview(employeeId: 'EMP-001', bonusTypeId: 2);

      expect(provider.previewStatus, DataUiStatus.error);
      expect(provider.preview, isNull);
      expect(provider.previewError, contains('same company'));
    });
  });
}

/// A repository whose company-scoped option lists always fail.
class _FailingOptionsRepository extends FakeBonusRecordRepository {
  @override
  Future<BonusRecordUtilsResponse> fetchScopedOptions({
    required int companyId,
    bool employees = false,
    bool bonusTypes = false,
    bool payPeriods = false,
    String? employeeSearch,
    String? bonusTypeSearch,
    String? payPeriodSearch,
    Map<String, dynamic>? pageParams,
  }) async => throw apiError('Options unavailable');
}
