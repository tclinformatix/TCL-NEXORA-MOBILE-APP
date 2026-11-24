import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payout_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_emergency_advance_repository.dart';

void main() {
  late FakeEmergencyAdvanceRepository repository;
  late EmergencyAdvancePayoutsProvider provider;

  setUp(() {
    repository = FakeEmergencyAdvanceRepository();
    provider = EmergencyAdvancePayoutsProvider(repository: repository);
  });

  group('list provider', () {
    test(
      'loads the static data, selects the first company and fetches',
      () async {
        await provider.fetchUtils();

        expect(provider.utilsStatus, DataUiStatus.loaded);
        expect(provider.selectedCompanyId, 1);
        expect(provider.statuses['IN_PROGRESS'], 'In Progress');
        expect(provider.routes['ADVANCE'], 'Salary Advance');
        expect(provider.nextActions['PAY_FROM_PAYROLL'], 'Pay from payroll');
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(repository.listCalls.single['companyId'], 1);
        expect(repository.listCalls.single['page'], 1);
        expect(provider.currentPage, 1);
        expect(provider.totalPages, 3);
        expect(provider.items.single.nextAction.key, 'PAY_FROM_PAYROLL');
      },
    );

    test(
      'Next Step offers every step the server can filter by, not Blocked',
      () async {
        await provider.fetchUtils();

        // BLOCKED is a per-record condition the list query cannot select, so the
        // server ignores it as a filter; offering it would show everything.
        expect(provider.nextActionFilterOptions.keys, [
          'PAY_FROM_PAYROLL',
          'START_ADVANCE',
          'SUBMIT_ADVANCE',
          'AWAIT_APPROVAL',
          'DISBURSE_ADVANCE',
          'NONE',
        ]);
        expect(provider.nextActions.containsKey('BLOCKED'), isTrue);
      },
    );

    test(
      'employees and pay periods come from one batched utils call',
      () async {
        await provider.fetchUtils();

        expect(repository.scopedCalls, hasLength(1));
        expect(repository.employeeCalls, isEmpty);
        expect(repository.periodCalls, isEmpty);
        expect(provider.filterEmployees.single.employeeId, 'TCL10126');
        expect(provider.filterEmployeesHasMore, isTrue);
        expect(provider.filterPayPeriods.single.id, 26);
        expect(provider.filterPayPeriodsHasMore, isFalse);
      },
    );

    test(
      'every filter goes to the list call and returns to page one',
      () async {
        await provider.fetchUtils();
        await provider.goToNextPage();
        expect(repository.listCalls.last['page'], 2);

        await provider.selectEmployee('TCL10126');
        expect(repository.listCalls.last['employeeId'], 'TCL10126');
        expect(repository.listCalls.last['page'], 1);

        await provider.selectPayPeriod(26);
        await provider.selectStatus('IN_PROGRESS');
        await provider.selectNextAction('AWAIT_APPROVAL');
        await provider.selectRoute('ADVANCE');
        await provider.handleSearch('  hospital ');

        final last = repository.listCalls.last;
        expect(last['employeeId'], 'TCL10126');
        expect(last['payPeriodId'], 26);
        expect(last['status'], 'IN_PROGRESS');
        expect(last['nextAction'], 'AWAIT_APPROVAL');
        expect(last['route'], 'ADVANCE');
        expect(last['search'], 'hospital');
        expect(last.containsKey('kind'), isFalse);
        expect(provider.hasActiveFilters, isTrue);
      },
    );

    test(
      'changing the company drops the employee and period and reloads',
      () async {
        await provider.fetchUtils();
        await provider.selectEmployee('TCL10126');
        await provider.selectPayPeriod(26);
        await provider.selectStatus('RESOLVED');
        await provider.selectRoute('PAYROLL');

        await provider.selectCompany(2);

        expect(provider.selectedEmployeeId, isNull);
        expect(provider.selectedPayPeriodId, isNull);
        // Status, next step and route are not company-scoped.
        expect(provider.selectedStatus, 'RESOLVED');
        expect(provider.selectedRoute, 'PAYROLL');
        expect(repository.scopedCalls.last['companyId'], 2);
        expect(repository.listCalls.last['companyId'], 2);
        expect(repository.listCalls.last['employeeId'], isNull);
        expect(repository.listCalls.last['payPeriodId'], isNull);
      },
    );

    test(
      'resetFilters returns to the first company with nothing applied',
      () async {
        await provider.fetchUtils();
        await provider.selectCompany(2);
        await provider.selectNextAction('START_ADVANCE');
        await provider.selectRoute('ADVANCE');
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 1);
        expect(provider.hasActiveFilters, isFalse);
        expect(repository.listCalls.last['nextAction'], isNull);
        expect(repository.listCalls.last['route'], isNull);
        // The repository leaves an empty search out of the query.
        expect(repository.listCalls.last['search'], isEmpty);
      },
    );

    test('the employee filter searches and pages via "next"', () async {
      await provider.fetchUtils();

      await provider.searchFilterEmployees('niloy');
      expect(repository.employeeCalls.last['search'], 'niloy');

      await provider.loadMoreFilterEmployees();
      expect(repository.employeeCalls.last['pageParams'], isNotNull);
      expect(provider.filterEmployeesHasMore, isFalse);
    });

    test('a page size change fetches page one with the new size', () async {
      await provider.fetchUtils();

      await provider.changePageSize(50);

      expect(provider.pageSize, 50);
      expect(repository.listCalls.last['pageSize'], 50);
      expect(repository.listCalls.last['page'], 1);
    });

    test('refreshAfterChange keeps the current page', () async {
      await provider.fetchUtils();
      await provider.goToNextPage();

      await provider.refreshAfterChange();

      expect(repository.listCalls.last['page'], 2);
    });

    test('resetDataAndState clears everything', () async {
      await provider.fetchUtils();
      await provider.fetchSummary();

      provider.resetDataAndState();

      expect(provider.items, isEmpty);
      expect(provider.selectedCompanyId, isNull);
      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.listStatus, DataUiStatus.initial);
      expect(provider.summary, isNull);
      expect(provider.summaryStatus, DataUiStatus.initial);
      expect(provider.filterEmployees, isEmpty);
    });
  });

  group('KPI summary', () {
    test(
      'is fetched on demand, scoped by the filters but not status or next step',
      () async {
        await provider.fetchUtils();
        expect(repository.summaryCalls, isEmpty);
        await provider.selectEmployee('TCL10126');
        await provider.selectRoute('ADVANCE');
        await provider.selectStatus('RESOLVED');
        await provider.selectNextAction('NONE');
        await provider.handleSearch('niloy');

        await provider.fetchSummary();

        expect(provider.summaryStatus, DataUiStatus.loaded);
        expect(provider.summary?.total, 12);
        expect(provider.summary?.payableNow, 3);
        expect(repository.summaryCalls.single, {
          'companyId': 1,
          'employeeId': 'TCL10126',
          'payPeriodId': null,
          'route': 'ADVANCE',
          'search': 'niloy',
        });
      },
    );

    test('a failure keeps the message and no counts', () async {
      repository.summaryError = refusal('Company ID is required.');
      await provider.fetchUtils();

      await provider.fetchSummary();

      expect(provider.summaryStatus, DataUiStatus.error);
      expect(provider.summaryError, 'Company ID is required.');
      expect(provider.summary, isNull);
    });

    test('counts for other filters are not shown while these load', () async {
      await provider.fetchUtils();
      await provider.fetchSummary();
      expect(provider.summary, isNotNull);

      await provider.selectCompany(2);
      repository.summaryError = refusal('later');
      await provider.fetchSummary();

      // The company changed, so company 1's counts must not linger.
      expect(provider.summary, isNull);
    });

    test('a tile applies a status or a next step, never both', () async {
      await provider.fetchUtils();

      await provider.applyKpiFilter(status: 'UNRESOLVED');
      expect(provider.selectedStatus, 'UNRESOLVED');
      expect(provider.selectedNextAction, isNull);
      expect(repository.listCalls.last['status'], 'UNRESOLVED');
      expect(repository.listCalls.last['page'], 1);

      await provider.applyKpiFilter(nextAction: 'PAY_FROM_PAYROLL');
      expect(provider.selectedStatus, isNull);
      expect(provider.selectedNextAction, 'PAY_FROM_PAYROLL');
      expect(repository.listCalls.last['status'], isNull);
      expect(repository.listCalls.last['nextAction'], 'PAY_FROM_PAYROLL');

      await provider.applyKpiFilter();
      expect(provider.selectedStatus, isNull);
      expect(provider.selectedNextAction, isNull);
    });

    test('applying what is already applied fetches nothing', () async {
      await provider.fetchUtils();
      await provider.applyKpiFilter(status: 'RESOLVED');
      final calls = repository.listCalls.length;

      await provider.applyKpiFilter(status: 'RESOLVED');

      expect(repository.listCalls, hasLength(calls));
    });
  });

  group('details provider', () {
    late FakeAdvanceActionsRepository advances;
    late EmergencyAdvancePayoutDetailsProvider details;

    setUp(() {
      advances = FakeAdvanceActionsRepository();
      details = EmergencyAdvancePayoutDetailsProvider(
        repository: repository,
        advanceRepository: advances,
      );
    });

    Future<void> pumpToasts(WidgetTester tester) => tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );

    test('loads the record with its resolution', () async {
      await details.fetchDetails(8);

      expect(details.detailsStatus, DataUiStatus.loaded);
      expect(details.details?.id, 8);
      expect(details.details?.canEdit, isTrue);
      expect(details.details?.nextAction.key, 'PAY_FROM_PAYROLL');
      expect(details.details?.resolution.payAmount, 20000);
    });

    test('a failed load surfaces the backend message', () async {
      repository.detailJson = (_) =>
          throw refusal('No emergency record found with id 8.');

      await details.fetchDetails(8);

      expect(details.detailsStatus, DataUiStatus.error);
      expect(details.detailsError, 'No emergency record found with id 8.');
    });

    testWidgets('update shows the saved record and sends only what changed', (
      tester,
    ) async {
      await pumpToasts(tester);

      final ok = await details.updateRecord(8, reason: 'Surgery');
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));

      expect(ok, isTrue);
      expect(repository.updateCalls.single, {
        'id': 8,
        'amount': null,
        'reason': 'Surgery',
        'remarks': null,
        'acknowledgeOverCap': false,
      });
      // The update response is the full record; no second fetch is needed.
      expect(details.details?.reason, 'Surgery');
      expect(details.detailsStatus, DataUiStatus.loaded);
    });

    testWidgets('a refused update says why and keeps the record', (
      tester,
    ) async {
      await pumpToasts(tester);
      await details.fetchDetails(8);
      repository.updateError = refusal(
        'At most 15,000.00 can be paid for this period.',
      );

      final ok = await details.updateRecord(8, amount: 30000);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));

      expect(ok, isFalse);
      expect(details.details?.amount, 20000);
    });

    testWidgets('delete reports success and failure', (tester) async {
      await pumpToasts(tester);

      expect(await details.deleteRecord(8), isTrue);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(repository.deleteCalls, [8]);

      repository.deleteError = refusal(
        'Only an unresolved record with no advance in progress can be deleted.',
      );
      expect(await details.deleteRecord(9), isFalse);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    group('resolving', () {
      testWidgets('paying from payroll resolves the record', (tester) async {
        await pumpToasts(tester);
        await details.fetchDetails(8);

        final ok = await details.payFromPayroll(8);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        expect(ok, isTrue);
        expect(repository.payrollCalls, [8]);
        expect(details.details?.isResolved, isTrue);
        expect(details.details?.payrollPayment?.amount, 20000);
        expect(details.isActing, isFalse);
      });

      testWidgets('a refused payment leaves the record as it was', (
        tester,
      ) async {
        await pumpToasts(tester);
        await details.fetchDetails(8);
        repository.payrollResponder = () =>
            Future.error(refusal('The salary is on hold.'));

        final ok = await details.payFromPayroll(8);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        expect(ok, isFalse);
        expect(details.details?.isResolved, isFalse);
        expect(details.details?.nextAction.key, 'PAY_FROM_PAYROLL');
        expect(details.isActing, isFalse);
      });

      testWidgets('raising an advance approves it and shows the new state', (
        tester,
      ) async {
        await pumpToasts(tester);
        repository.detailJson = (id) => emergencyRecordJson(
          id: id,
          scenario: EmergencyScenario.needsAdvance,
        );
        await details.fetchDetails(8);

        final error = await details.startAdvance(
          8,
          amount: 15000,
          remarks: 'urgent',
          submitNow: true,
        );
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        expect(error, isNull);
        expect(repository.advanceCalls.single, {
          'id': 8,
          'amount': 15000.0,
          'remarks': 'urgent',
          'submitNow': true,
        });
        expect(details.details?.status, 'IN_PROGRESS');
        // An emergency advance is approved as it is raised: ready to disburse.
        expect(details.details?.nextAction.key, 'DISBURSE_ADVANCE');
        expect(details.details?.resolution.advance?.id, 103);
      });

      testWidgets('an advance whose submit step failed is still raised', (
        tester,
      ) async {
        await pumpToasts(tester);
        repository.advanceResponder = () async =>
            EmergencyAdvancePayoutDetail.fromJson({
              ...emergencyRecordJson(scenario: EmergencyScenario.advanceDraft),
              'submit_error': 'No approval workflow is configured.',
            });

        final error = await details.startAdvance(
          8,
          amount: 15000,
          remarks: '',
          submitNow: true,
        );
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        // Not an error: the advance exists, as a draft the user can submit.
        expect(error, isNull);
        expect(details.details?.nextAction.key, 'SUBMIT_ADVANCE');
        expect(
          details.details?.submitError,
          'No approval workflow is configured.',
        );
      });

      testWidgets('a refused advance hands the reason back for the sheet', (
        tester,
      ) async {
        await pumpToasts(tester);
        repository.advanceResponder = () =>
            Future.error(refusal('The most that can be advanced is 15,000.'));

        final error = await details.startAdvance(
          8,
          amount: 99999,
          remarks: '',
          submitNow: true,
        );

        expect(error, 'The most that can be advanced is 15,000.');
        expect(details.isActing, isFalse);
      });

      testWidgets(
        'submitting the draft calls Salary Advance Management and re-reads',
        (tester) async {
          await pumpToasts(tester);
          repository.detailJson = (id) => emergencyRecordJson(
            id: id,
            scenario: EmergencyScenario.advanceDraft,
          );
          await details.fetchDetails(8);
          advances.onSubmitted = () {
            repository.detailJson = (id) => emergencyRecordJson(
              id: id,
              scenario: EmergencyScenario.advancePending,
            );
          };

          final ok = await details.submitAdvance(recordId: 8, advanceId: 103);
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(const Duration(seconds: 1));

          expect(ok, isTrue);
          expect(advances.submitCalls, [103]);
          expect(details.details?.nextAction.key, 'AWAIT_APPROVAL');
        },
      );

      testWidgets('a refused submit leaves the record alone', (tester) async {
        await pumpToasts(tester);
        advances.submitError = refusal('Nothing to submit.');
        await details.fetchDetails(8);

        final ok = await details.submitAdvance(recordId: 8, advanceId: 103);
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        expect(ok, isFalse);
        expect(details.details?.nextAction.key, 'PAY_FROM_PAYROLL');
      });

      testWidgets(
        'disbursing the advance sends the sheet\'s payload and re-reads',
        (tester) async {
          await pumpToasts(tester);
          repository.detailJson = (id) => emergencyRecordJson(
            id: id,
            scenario: EmergencyScenario.advanceApproved,
          );
          await details.fetchDetails(8);
          advances.onDisbursed = () {
            repository.detailJson = (id) => emergencyRecordJson(
              id: id,
              scenario: EmergencyScenario.resolvedAdvance,
            );
          };

          final ok = await details.disburseAdvance(
            recordId: 8,
            advanceId: 103,
            payload: {'disbursed_amount': '20000.00', 'payment_method': 'CASH'},
          );
          await tester.pump(const Duration(seconds: 10));
          await tester.pump(const Duration(seconds: 1));

          expect(ok, isTrue);
          expect(advances.disburseCalls.single.id, 103);
          expect(
            advances.disburseCalls.single.payload['payment_method'],
            'CASH',
          );
          expect(details.details?.isResolved, isTrue);
          expect(details.details?.resolutionSource, 'ADVANCE');
        },
      );

      testWidgets('an ERP refusal means nothing was paid', (tester) async {
        await pumpToasts(tester);
        advances.disburseError = refusal('ERP refused the voucher.');
        await details.fetchDetails(8);

        final ok = await details.disburseAdvance(
          recordId: 8,
          advanceId: 103,
          payload: const {},
        );
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));

        expect(ok, isFalse);
        expect(details.details?.isResolved, isFalse);
      });
    });

    test(
      'resetState forgets the record, the permissions and the history',
      () async {
        await details.fetchDetails(8);

        details.resetState();

        expect(details.details, isNull);
        expect(details.detailsStatus, DataUiStatus.initial);
        expect(details.permissionStatus, DataUiStatus.initial);
        expect(details.historyStatus, DataUiStatus.initial);
        expect(details.hasResolvePermission, isFalse);
      },
    );
  });
}
