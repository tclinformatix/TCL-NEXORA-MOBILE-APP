import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAppraisal/salary_appraisal_record_models.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_form_provider.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_appraisal_record_fixtures.dart';
import '../helpers/salary_structure_fixtures.dart' show apiError;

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
  group('models', () {
    test('a list row reads the employee, the type and the money', () {
      final item = SalaryAppraisalListItem.fromJson(appraisalListJson());

      expect(item.employee?.displayName, 'Amina Rahman');
      // The backend sends the choice labels in capitals.
      expect(item.appraisalTypeDisplay, 'Increment');
      expect(item.isDecrement, isFalse);
      expect(item.currentSalary, 40000);
      expect(item.changeBy, 10);
      expect(item.finalSalary, 44000);
      expect(item.effectiveFrom, DateTime(2027, 1, 1));
      expect(item.effectiveTo, isNull);
      expect(item.isApplied, isFalse);
    });

    test('the details know the company and what can be done', () {
      final detail = appraisalDetail(canApprove: true, excluded: true);

      expect(detail.companyId, 1);
      expect(detail.companyName, 'Tanvir Constructions');
      expect(detail.changeAmount, 4000);
      expect(detail.isSkippedFromPolicy, isTrue);
      expect(detail.canEdit, isTrue);
      expect(detail.canApprove, isTrue);
      expect(detail.canReject, isFalse);
    });

    test('an HR appraisal reads its approval and where it stands', () {
      final draft = appraisalDetail(signoff: 'draft', canSubmit: true);
      expect(draft.signatoryStatus, 'draft');
      expect(draft.workflowStatus, isNull);
      expect(draft.canSubmit, isTrue);
      expect(draft.signatoryDetails, isNull);

      final approved = appraisalDetail(signoff: 'approved');
      expect(approved.signatoryStatus, 'approved');
      expect(approved.workflowStatus, 'scheduled');
    });

    test('without the approval fields the workflow follows is_applied', () {
      final old = appraisalDetail(applied: true);
      expect(old.signatoryStatus, isNull);
      expect(old.workflowStatus, 'applied');
    });

    test('only the moved assignments are flagged as changed', () {
      final byLabel = {for (final c in appraisalDetail().changes) c.label: c};

      expect(byLabel['Designation']!.changed, isTrue);
      expect(byLabel['Working Location']!.changed, isTrue);
      expect(byLabel['Salary Structure']!.changed, isFalse);
      expect(byLabel['Department']!.changed, isFalse);
    });

    test('a decrement shows its own type', () {
      final detail = appraisalDetail(type: 'decrement');

      expect(detail.isDecrement, isTrue);
      expect(detail.appraisalTypeDisplay, 'Decrement');
    });

    test('the preview adds or takes the percentage, never below zero', () {
      final up = SalaryAppraisalPreview.of(
        salary: 40000,
        percentage: 10,
        decrement: false,
      )!;
      expect(up.changeAmount, 4000);
      expect(up.finalSalary, 44000);

      final down = SalaryAppraisalPreview.of(
        salary: 40000,
        percentage: 25,
        decrement: true,
      )!;
      expect(down.changeAmount, 10000);
      expect(down.finalSalary, 30000);

      final over = SalaryAppraisalPreview.of(
        salary: 40000,
        percentage: 150,
        decrement: true,
      )!;
      expect(over.finalSalary, 0);

      expect(
        SalaryAppraisalPreview.of(
          salary: 40000,
          percentage: 0,
          decrement: false,
        ),
        isNull,
      );
      expect(
        SalaryAppraisalPreview.of(
          salary: null,
          percentage: 5,
          decrement: false,
        ),
        isNull,
      );
    });

    test(
      'the preview from a final salary derives direction and percentage',
      () {
        final up = SalaryAppraisalPreview.toward(
          salary: 23000,
          finalSalary: 40000,
        )!;
        expect(up.decrement, isFalse);
        expect(up.changeAmount, 17000);
        expect(up.finalSalary, 40000);
        expect(up.percentage, 73.91);

        final down = SalaryAppraisalPreview.toward(
          salary: 10000,
          finalSalary: 9000,
        )!;
        expect(down.decrement, isTrue);
        expect(down.changeAmount, 1000);
        expect(down.percentage, 10);

        // Zero is a real final salary (a 100% decrement).
        expect(
          SalaryAppraisalPreview.toward(
            salary: 10000,
            finalSalary: 0,
          )!.decrement,
          isTrue,
        );
        expect(
          SalaryAppraisalPreview.toward(salary: 10000, finalSalary: 10000),
          isNull,
        );
        expect(
          SalaryAppraisalPreview.toward(salary: 10000, finalSalary: -1),
          isNull,
        );
        expect(
          SalaryAppraisalPreview.toward(salary: 0, finalSalary: 500),
          isNull,
        );
        expect(
          SalaryAppraisalPreview.toward(salary: 10000, finalSalary: null),
          isNull,
        );
      },
    );

    test(
      'static utils capitalise the labels and lowercase the type values',
      () {
        final utils = SalaryAppraisalStaticUtils.fromJson({
          'companies': [
            {'id': 1, 'name': 'A'},
          ],
          'appraisal_types': {
            'INCREMENT': 'INCREMENT',
            'decrement': 'DECREMENT',
          },
          'approval_status': {'Pending': 'Pending'},
        });

        expect(utils.companies.single.id, 1);
        expect(choiceValues(utils.appraisalTypes), ['increment', 'decrement']);
        expect(utils.appraisalTypes.map((c) => c.label), [
          'Increment',
          'Decrement',
        ]);
        expect(choiceValues(utils.approvalStatuses), ['Pending']);
      },
    );

    test('each feature sends its status filter under its own name', () {
      expect(SalaryAppraisalRecordEndpoints.hr.statusParam, 'status');
      expect(
        SalaryAppraisalRecordEndpoints.automated.statusParam,
        'approval_status',
      );
    });
  });

  group('HrSalaryAppraisalProvider', () {
    test(
      'selects the first company, loads its employees and the list',
      () async {
        final repo = FakeHrSalaryAppraisalRepository();
        final provider = HrSalaryAppraisalProvider(repository: repo);

        await provider.fetchUtils();

        expect(provider.selectedCompanyId, 1);
        expect(provider.listStatus, DataUiStatus.loaded);
        expect(provider.items, hasLength(2));
        expect(provider.filterEmployees, hasLength(2));
        expect(repo.listQueries.single['company_id'], 1);
        expect(repo.optionQueries.single['employees'], isTrue);
        expect(choiceValues(provider.appraisalTypes), [
          'increment',
          'decrement',
        ]);
        // HR's appraisals are applied or scheduled; there is no approval.
        expect(choiceValues(provider.statuses), [
          'draft',
          'pending',
          'approved',
          'rejected',
          'applied',
          'scheduled',
        ]);
      },
    );

    test('every filter and the search are sent', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('TCL002');
      await provider.selectAppraisalType('decrement');
      await provider.selectActionType('promotion');
      await provider.selectStatus('draft');
      await provider.handleSearch(' bilal ');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'TCL002');
      expect(last['appraisal_type'], 'decrement');
      expect(last['action_type'], 'promotion');
      expect(last['status'], 'draft');
      expect(last['search'], 'bilal');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('changing company drops the employee filter and reloads', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('TCL001');

      await provider.selectCompany(2);

      expect(provider.selectedEmployeeId, isNull);
      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['employee_id'], isNull);
    });

    test('resetting goes back to the first company, unfiltered', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectCompany(2);
      await provider.selectAppraisalType('increment');
      await provider.selectStatus('scheduled');
      await provider.handleSearch('x');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 1);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('an employee search goes to the server', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      await provider.searchFilterEmployees('bilal');

      expect(repo.optionQueries.last['employee_search'], 'bilal');
      expect(provider.filterEmployees.single.employeeId, 'TCL002');
    });

    test(
      'an empty page is the empty state, a failure the backend message',
      () async {
        final repo = FakeHrSalaryAppraisalRepository()..records = [];
        final provider = HrSalaryAppraisalProvider(repository: repo);
        await provider.fetchUtils();
        expect(provider.listStatus, DataUiStatus.empty);

        repo.listError = apiError('Company Id is required');
        await provider.fetchRecords(page: 1);
        expect(provider.listStatus, DataUiStatus.error);
        expect(provider.listError, 'Company Id is required');
      },
    );

    test('the page size is kept when paging', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      await provider.changePageSize(50);
      await provider.goToFirstPage();

      expect(provider.pageSize, 50);
      expect(repo.listQueries.last['page'], 1);
    });

    testWidgets('creating returns the new id and reloads page one', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      final id = await provider.createRecord({'employee': 'TCL001'});

      expect(id, 99);
      expect(repo.created.single, {'employee': 'TCL001'});
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create returns null and reloads nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..mutationError = apiError('Employee already has an open appraisal');
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();
      final listCalls = repo.listQueries.length;

      final id = await provider.createRecord({'employee': 'TCL001'});

      expect(id, isNull);
      expect(provider.createStatus, DataUiStatus.error);
      expect(repo.created, isEmpty);
      expect(repo.listQueries, hasLength(listCalls));
      await _settleToasts(tester);
    });

    testWidgets('the report is for the selected company and employee', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('TCL002');

      final pdf = await provider.downloadReport(excel: false);
      final excel = await provider.downloadReport(excel: true);

      expect(pdf?.fileName, 'report.pdf');
      expect(excel?.fileName, 'report.xlsx');
      expect(repo.reports, [
        (excel: false, companyId: 1, employeeId: 'TCL002'),
        (excel: true, companyId: 1, employeeId: 'TCL002'),
      ]);
      expect(provider.exportStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('a refused report is an error, not a download', (tester) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..mutationError = apiError('No salary change history found');
      final provider = HrSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      final result = await provider.downloadReport(excel: false);

      expect(result, isNull);
      expect(provider.exportStatus, DataUiStatus.error);
      await _settleToasts(tester);
    });
  });

  group('AutoSalaryAppraisalProvider', () {
    test('the status filter offers the approval statuses', () async {
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalProvider(repository: repo);

      await provider.fetchUtils();

      expect(choiceValues(provider.statuses), [
        'Pending',
        'Approved',
        'Rejected',
      ]);
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    test('the approval status is sent as the status filter', () async {
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('Pending');

      expect(repo.listQueries.last['status'], 'Pending');
    });

    test('resetting the state forgets the loaded statuses', () async {
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus('Pending');

      provider.resetDataAndState();

      expect(provider.selectedStatus, isNull);
      expect(provider.items, isEmpty);
      expect(provider.utilsStatus, DataUiStatus.initial);
    });

    test('the record\'s audit history is fetched by id', () async {
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalProvider(repository: repo);

      await provider.fetchHistoryById(id: 21);

      expect(repo.historyRequests, [21]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });
  });

  group('HrSalaryAppraisalDetailsProvider', () {
    test('loads the record', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);

      await provider.fetchDetails(21);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 21);
    });

    test('a failed load carries the backend message', () async {
      final repo = FakeHrSalaryAppraisalRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);

      await provider.fetchDetails(21);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    testWidgets('updating sends the changes and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      final ok = await provider.updateRecord(21, {'change_by': '12.00'});

      expect(ok, isTrue);
      expect(repo.updated.single.data, {'change_by': '12.00'});
      expect(repo.detailRequests, [21, 21]);
      await _settleToasts(tester);
    });

    testWidgets('a refused update keeps the record as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..mutationError = apiError('Cannot update an applied appraisal');
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      final ok = await provider.updateRecord(21, {'change_by': '12.00'});

      expect(ok, isFalse);
      expect(repo.updated, isEmpty);
      // Nothing changed on the server, so nothing is read again.
      expect(repo.detailRequests, [21]);
      expect(provider.details?.id, 21);
      await _settleToasts(tester);
    });

    testWidgets('deleting reports success without reloading the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      final ok = await provider.deleteRecord(21);

      expect(ok, isTrue);
      expect(repo.deleted, [21]);
      // Nothing is left to show, so nothing is fetched again.
      expect(repo.detailRequests, [21]);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete is false', (tester) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..mutationError = apiError('Cannot delete an applied appraisal');
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);

      expect(await provider.deleteRecord(21), isFalse);
      await _settleToasts(tester);
    });
  });

  group('submitting an HR appraisal', () {
    testWidgets('sends the draft and reloads the record', (tester) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(signoff: 'draft', canSubmit: true);
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      final ok = await provider.submitRecord(21);

      expect(ok, isTrue);
      expect(repo.submitted, [21]);
      expect(provider.details?.signatoryStatus, 'pending');
      await _settleToasts(tester);
    });

    testWidgets('a refusal leaves it a draft', (tester) async {
      await _withToasts(tester);
      final repo = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(signoff: 'draft', canSubmit: true);
      final provider = HrSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);
      repo.mutationError = apiError('No signatory layers are configured');

      final ok = await provider.submitRecord(21);

      expect(ok, isFalse);
      expect(provider.details?.signatoryStatus, 'draft');
      await _settleToasts(tester);
    });
  });

  group('AutoSalaryAppraisalDetailsProvider', () {
    testWidgets('approving sends the adjustments and reloads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);
      expect(provider.details?.canApprove, isTrue);

      final ok = await provider.approveRecord(21, {'change_by': '8.00'});

      expect(ok, isTrue);
      expect(repo.approved.single.data, {'change_by': '8.00'});
      // The record is read again, so the page shows the decision.
      expect(provider.details?.approvalStatus, 'Approved');
      expect(provider.details?.canApprove, isFalse);
      await _settleToasts(tester);
    });

    testWidgets('rejecting reloads the record as rejected', (tester) async {
      await _withToasts(tester);
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = AutoSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      final ok = await provider.rejectRecord(21);

      expect(ok, isTrue);
      expect(repo.rejected, [21]);
      expect(provider.details?.approvalStatus, 'Rejected');
      await _settleToasts(tester);
    });

    testWidgets('a refused decision leaves the record as it was', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeAutoSalaryAppraisalRepository()
        ..mutationError = apiError('Only a pending appraisal can be decided');
      final provider = AutoSalaryAppraisalDetailsProvider(repository: repo);
      await provider.fetchDetails(21);

      expect(await provider.approveRecord(21, {}), isFalse);
      expect(await provider.rejectRecord(21), isFalse);
      expect(provider.details?.approvalStatus, 'Pending');
      await _settleToasts(tester);
    });
  });

  group('SalaryIncrementFormProvider over the appraisal repositories', () {
    test('HR\'s repository also tells what an employee is paid', () async {
      final repo = FakeHrSalaryAppraisalRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
        withEmployees: true,
      );

      await provider.load();
      await provider.loadCurrentSalary(employeeId: 'TCL001');

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.employees, hasLength(2));
      expect(repo.salaryQueries, ['TCL001']);
      expect(provider.currentSalary?.amount, 40000);
    });

    test('the automated approval has no salary to ask for', () async {
      final repo = FakeAutoSalaryAppraisalRepository();
      final provider = SalaryIncrementFormProvider(
        repository: repo,
        companyId: 1,
      );

      await provider.load();
      await provider.loadCurrentSalary(employeeId: 'TCL001');

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.designations, hasLength(2));
      expect(provider.currentSalaryStatus, DataUiStatus.initial);
      expect(provider.currentSalary, isNull);
    });
  });
}
