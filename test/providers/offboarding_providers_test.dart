import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/offboarding/offboarding_common_models.dart';
import 'package:nexora/models/offboarding/resignation_models.dart';
import 'package:nexora/models/offboarding/termination_models.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_termination_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_terminations_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_form_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policies_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policy_details_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/offboarding_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

ResignationFormData _resignationForm({String? employeeId}) =>
    ResignationFormData(
      employeeId: employeeId,
      reason: 'personal_reasons',
      policyId: 3,
      noticeDays: 30,
      startDate: DateTime(2026, 10, 25),
    );

TerminationFormData _terminationForm() => TerminationFormData(
  employeeId: 'EMP-001',
  type: 'termination_by_company',
  reason: 'performance_issues',
  initiatedBy: 'hr_department',
  policyId: 3,
  startDate: DateTime(2026, 10, 25),
);

void main() {
  group('my resignations list', () {
    test('loads the utils and the list, scoped on nothing', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.map((r) => r.id), [2, 1]);
      expect(provider.reasons.keys, contains('personal_reasons'));
      expect(provider.formCompanyId, 7);
      final query = repo.listQueries.single;
      expect(query['company_id'], isNull);
      expect(query['employee_id'], isNull);
      expect(query['notice_period_type'], isNull);
      expect(query['page'], 1);
      expect(query['page_size'], 30);
    });

    test('the built-in statuses stand in until the utils answer', () {
      final provider = MyResignationsProvider(
        repository: FakeMyResignationRepository(),
      );
      expect(provider.statuses, offboardingDefaultStatuses);
    });

    test('an account with no company still gets its list', () async {
      final repo = FakeMyResignationRepository()..companies = const [];
      final provider = MyResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.formCompanyId, isNull);
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    test('no resignations is the empty state, not an error', () async {
      final provider = MyResignationsProvider(
        repository: FakeMyResignationRepository()..resignations = [],
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeMyResignationRepository()
        ..utilsError = offboardingError('Not allowed');
      final provider = MyResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call is a list error', () async {
      final repo = FakeMyResignationRepository()
        ..listError = offboardingError('Boom');
      final provider = MyResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Boom');
    });

    test('status and reason are sent and start over at page one', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('pending');
      expect(repo.listQueries.last['status'], 'pending');
      expect(repo.listQueries.last['page'], 1);

      await provider.selectReason('other');
      expect(repo.listQueries.last['reason'], 'other');
      expect(repo.listQueries.last['status'], 'pending');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('picking the same filter again does not refetch', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus('draft');
      final asked = repo.listQueries.length;

      await provider.selectStatus('draft');

      expect(repo.listQueries.length, asked);
    });

    test('reset clears every filter', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus('draft');
      await provider.selectReason('other');

      await provider.resetFilters();

      expect(provider.hasActiveFilters, isFalse);
      expect(repo.listQueries.last['status'], isNull);
      expect(repo.listQueries.last['reason'], isNull);
    });

    test('search is trimmed and can be cleared', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.handleSearch('  jane ');
      expect(repo.listQueries.last['search'], 'jane');
      expect(provider.hasActiveFilters, isTrue);

      await provider.clearSearch();
      expect(repo.listQueries.last['search'], anyOf(isNull, isEmpty));
    });

    test('the next page keeps the filters', () async {
      final repo = FakeMyResignationRepository()
        ..resignations = List.generate(45, (i) => resignationItem(id: i + 1));
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectStatus('DRAFT');
      repo.listQueries.clear();

      await provider.list.loadMore();

      expect(repo.listQueries.single['page'], 2);
      expect(repo.listQueries.single['status'], 'DRAFT');
    });

    test('the list starts at page one', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 30);
    });

    testWidgets('create returns the new id and reloads the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository();
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final id = await provider.createResignation(_resignationForm());

      expect(id, 101);
      expect(repo.created, hasLength(1));
      expect(repo.listQueries.length, asked + 1);
      expect(provider.createStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('a refused create returns null and does not reload', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository()
        ..mutationError = offboardingError('You already have an open one');
      final provider = MyResignationsProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final id = await provider.createResignation(_resignationForm());

      expect(id, isNull);
      expect(provider.createStatus, DataUiStatus.error);
      expect(repo.listQueries.length, asked);
      await _settleToasts(tester);
    });

    test('resetting forgets everything', () async {
      final provider = MyResignationsProvider(
        repository: FakeMyResignationRepository(),
      );
      await provider.fetchUtils();
      await provider.selectStatus('draft');

      provider.resetDataAndState();

      expect(provider.items, isEmpty);
      expect(provider.utilsStatus, DataUiStatus.initial);
      expect(provider.selectedStatus, isNull);
    });
  });

  group('employee resignations list', () {
    test('selects the first company and loads its lookups and list', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedCompany?.name, 'Tanvir Constructions');
      expect(provider.items.map((r) => r.id), [2, 1]);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.employeeQueries.single['company_id'], 7);
      expect(repo.policyQueries.single['company_id'], 7);
      expect(provider.filterEmployees, hasLength(2));
      expect(provider.filterPolicies, hasLength(2));
    });

    test('employee, policy and reason filters are sent', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('EMP-002');
      await provider.selectPolicy(4);
      await provider.selectReason('other');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'EMP-002');
      expect(last['notice_period_type'], 4);
      expect(last['reason'], 'other');
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'changing company drops the employee and policy, which are the company\'s',
      () async {
        final repo = FakeEmployeeResignationRepository();
        final provider = EmployeeResignationsProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectEmployee('EMP-002');
        await provider.selectPolicy(4);

        await provider.selectCompany(8);

        expect(provider.selectedCompanyId, 8);
        expect(provider.selectedEmployeeId, isNull);
        expect(provider.selectedPolicyId, isNull);
        expect(repo.listQueries.last['company_id'], 8);
        expect(repo.listQueries.last['employee_id'], isNull);
        expect(repo.employeeQueries.last['company_id'], 8);
        expect(repo.policyQueries.last['company_id'], 8);
      },
    );

    test('reset goes back to the first company with nothing picked', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectCompany(8);
      await provider.selectEmployee('EMP-002');
      await provider.selectStatus('draft');
      await provider.handleSearch('x');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedEmployeeId, isNull);
      expect(provider.hasActiveFilters, isFalse);
      expect(repo.listQueries.last['company_id'], 7);
      expect(repo.listQueries.last['search'], anyOf(isNull, isEmpty));
    });

    test('the lookups search the server for the selected company', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.searchFilterEmployees('jan');
      await provider.searchFilterPolicies('lie');

      expect(repo.employeeQueries.last['search'], 'jan');
      expect(repo.policyQueries.last['search'], 'lie');
      expect(repo.employeeQueries.last['company_id'], 7);
    });

    test('a lookup with no matches shows no options', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);
      await provider.fetchUtils();
      repo.employees = const [];

      await provider.searchFilterEmployees('nobody');

      expect(provider.filterEmployees, isEmpty);
    });

    test('an account with no company still gets its list, unscoped', () async {
      final repo = FakeEmployeeResignationRepository()..companies = const [];
      final provider = EmployeeResignationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, isNull);
      expect(repo.employeeQueries, isEmpty);
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    testWidgets('create on an employee\'s behalf returns the id', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);
      await provider.fetchUtils();

      final id = await provider.createResignation(
        _resignationForm(employeeId: 'EMP-001'),
      );

      expect(id, 101);
      expect(repo.created.single.employeeId, 'EMP-001');
      await _settleToasts(tester);
    });

    test('the audit history of a row is fetched by id', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationsProvider(repository: repo);

      await provider.fetchHistoryById(5);

      expect(repo.historyRequests, [5]);
      expect(provider.historyStatus, DataUiStatus.empty);
    });
  });

  group('resignation details', () {
    test('loads the record', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 1);
      expect(repo.detailRequests, [1]);
    });

    test('a failed load is an error with the backend\'s message', () async {
      final repo = FakeMyResignationRepository()
        ..detailError = offboardingError('Not found', statusCode: 404);
      final provider = MyResignationDetailsProvider(repository: repo);

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
      expect(provider.details, isNull);
    });

    test('a quiet re-read that fails keeps the record on screen', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);
      repo.detailError = offboardingError('Gone');

      await provider.fetchDetails(1, force: true, quiet: true);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.detailsError, isNull);
      expect(provider.details?.id, 1);
    });

    testWidgets('submit sends the id and shows what the server now says', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.submitResignation(1);

      expect(ok, isTrue);
      expect(repo.submitted, [1]);
      expect(provider.details?.status, 'pending');
      expect(provider.details?.canEdit, isFalse);
      expect(repo.detailRequests, [1, 1]);
      await _settleToasts(tester);
    });

    testWidgets('cancel sends the id and re-reads the record', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.cancelResignation(1);

      expect(ok, isTrue);
      expect(repo.cancelled, [1]);
      expect(provider.details?.status, 'cancelled');
      await _settleToasts(tester);
    });

    testWidgets('update sends the form and re-reads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.updateResignation(1, _resignationForm());

      expect(ok, isTrue);
      expect(repo.updated.single.$1, 1);
      expect(repo.detailRequests, [1, 1]);
      await _settleToasts(tester);
    });

    testWidgets('a refusal returns false but still re-reads the record', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);
      repo.mutationError = offboardingError('Already submitted');

      final ok = await provider.submitResignation(1);

      expect(ok, isFalse);
      expect(repo.submitted, isEmpty);
      expect(repo.detailRequests, [1, 1]);
      expect(provider.detailsStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    test('the reasons are fetched once and kept', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);

      final first = await provider.loadReasons();
      repo.reasons = const {'x': 'Changed'};
      final second = await provider.loadReasons();

      expect(first, defaultResignationReasons);
      expect(second, defaultResignationReasons);
    });

    testWidgets('reasons that can\'t load come back null', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyResignationRepository()
        ..utilsError = offboardingError('Nope');
      final provider = MyResignationDetailsProvider(repository: repo);

      expect(await provider.loadReasons(), isNull);
      await _settleToasts(tester);
    });

    test('the HR page reads the audit history of the record', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationDetailsProvider(repository: repo);

      await provider.fetchHistoryById(1);

      expect(repo.historyRequests, [1]);
    });

    test('resetting forgets the record and the reasons', () async {
      final repo = FakeMyResignationRepository();
      final provider = MyResignationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);
      await provider.loadReasons();

      provider.resetState();
      repo.reasons = const {'x': 'Changed'};

      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
      expect(await provider.loadReasons(), {'x': 'Changed'});
    });
  });

  group('terminations list', () {
    test('selects the first company and loads its lookups and list', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.items.map((t) => t.id), [2, 1]);
      expect(provider.choices.types.keys, contains('mutual_agreement'));
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.employeeQueries.single['company_id'], 7);
      expect(repo.policyQueries.single['company_id'], 7);
    });

    test('every filter is sent', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectEmployee('EMP-002');
      await provider.selectPolicy(4);
      await provider.selectType('mutual_agreement');
      await provider.selectReason('misconduct');
      await provider.selectInitiatedBy('management');
      await provider.selectStatus('pending');
      await provider.handleSearch('jane');

      final last = repo.listQueries.last;
      expect(last['employee_id'], 'EMP-002');
      expect(last['notice_period_type'], 4);
      expect(last['type'], 'mutual_agreement');
      expect(last['reason'], 'misconduct');
      expect(last['initiated_by'], 'management');
      expect(last['status'], 'pending');
      expect(last['search'], 'jane');
      expect(provider.hasActiveFilters, isTrue);
    });

    test('changing company drops the employee and policy', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectEmployee('EMP-002');
      await provider.selectPolicy(4);

      await provider.selectCompany(8);

      expect(provider.selectedEmployeeId, isNull);
      expect(provider.selectedPolicyId, isNull);
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.employeeQueries.last['company_id'], 8);
    });

    test('reset clears the filters and returns to the first company', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectCompany(8);
      await provider.selectType('mutual_agreement');
      await provider.handleSearch('x');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 7);
      expect(provider.hasActiveFilters, isFalse);
      expect(repo.listQueries.last['type'], isNull);
      expect(repo.listQueries.last['company_id'], 7);
    });

    test('the list needs a company: none means nothing to list', () async {
      final repo = FakeEmployeeTerminationRepository()..companies = const [];
      final provider = EmployeeTerminationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
      expect(repo.listQueries, isEmpty);
    });

    test('a failed utils call reports the backend\'s message', () async {
      final repo = FakeEmployeeTerminationRepository()
        ..utilsError = offboardingError('Not allowed');
      final provider = EmployeeTerminationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
    });

    test('a failed list call is a list error', () async {
      final repo = FakeEmployeeTerminationRepository()
        ..listError = offboardingError('Boom');
      final provider = EmployeeTerminationsProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Boom');
    });

    testWidgets('create returns the new id and reloads the list', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final id = await provider.createTermination(_terminationForm());

      expect(id, 101);
      expect(repo.created.single.employeeId, 'EMP-001');
      expect(repo.listQueries.length, asked + 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create returns null and does not reload', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository()
        ..mutationError = offboardingError('A resignation is open');
      final provider = EmployeeTerminationsProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final id = await provider.createTermination(_terminationForm());

      expect(id, isNull);
      expect(repo.listQueries.length, asked);
      await _settleToasts(tester);
    });

    test('the audit history of a row is fetched by id', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationsProvider(repository: repo);

      await provider.fetchHistoryById(3);

      expect(repo.historyRequests, [3]);
    });
  });

  group('termination details', () {

    test('termination: a slow reply for an earlier row does not replace the current one', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      repo.detailsById[1] = terminationDetail(id: 1);
      repo.detailsById[2] = terminationDetail(id: 2);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      await provider.fetchDetails(2, force: true);
      expect(provider.details?.id, 2);
      slow.complete();
      await first;
      expect(provider.details?.id, 2);
      expect(provider.detailsStatus, DataUiStatus.loaded);
    });

    test('termination: a reset drops the reply still on its way', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      provider.resetState();
      slow.complete();
      await first;
      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
    });

    test('resignation: a slow reply for an earlier row does not replace the current one', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationDetailsProvider(repository: repo);
      repo.detailsById[1] = resignationDetail(id: 1);
      repo.detailsById[2] = resignationDetail(id: 2);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      await provider.fetchDetails(2, force: true);
      expect(provider.details?.id, 2);
      slow.complete();
      await first;
      expect(provider.details?.id, 2);
      expect(provider.detailsStatus, DataUiStatus.loaded);
    });

    test('resignation: a reset drops the reply still on its way', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = EmployeeResignationDetailsProvider(repository: repo);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      provider.resetState();
      slow.complete();
      await first;
      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
    });
    test('loads the record', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.id, 1);
    });

    test('a failed load is an error, a quiet one is not', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);
      repo.detailError = offboardingError('Gone');

      await provider.fetchDetails(1, force: true, quiet: true);
      expect(provider.detailsStatus, DataUiStatus.loaded);

      await provider.fetchDetails(1, force: true);
      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Gone');
    });

    testWidgets('submit moves the record to pending', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.submitTermination(1);

      expect(ok, isTrue);
      expect(repo.submitted, [1]);
      expect(provider.details?.status, 'pending');
      await _settleToasts(tester);
    });

    testWidgets('cancel moves the record to cancelled', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.cancelTermination(1);

      expect(ok, isTrue);
      expect(repo.cancelled, [1]);
      expect(provider.details?.status, 'cancelled');
      await _settleToasts(tester);
    });

    testWidgets('update sends the form', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.updateTermination(1, _terminationForm());

      expect(ok, isTrue);
      expect(repo.updated.single.$1, 1);
      await _settleToasts(tester);
    });

    testWidgets('a refusal returns false', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);
      await provider.fetchDetails(1);
      repo.mutationError = offboardingError('Mutual terminations need consent');

      final ok = await provider.updateTermination(1, _terminationForm());

      expect(ok, isFalse);
      expect(repo.updated, isEmpty);
      await _settleToasts(tester);
    });

    test('the choices are fetched once and kept', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);

      final first = await provider.loadChoices();
      repo.choices = TerminationChoices.empty;
      final second = await provider.loadChoices();

      expect(first?.types, isNotEmpty);
      expect(second?.types, first?.types);
    });

    test('the audit history of the record is fetched by id', () async {
      final repo = FakeEmployeeTerminationRepository();
      final provider = EmployeeTerminationDetailsProvider(repository: repo);

      await provider.fetchHistoryById(1);

      expect(repo.historyRequests, [1]);
    });
  });

  group('policies list', () {
    test('selects the first company and loads its policies', () async {
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPoliciesProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.items.map((p) => p.id), [2, 1]);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.listQueries.single['page'], 1);
    });

    test('no policies is the empty state', () async {
      final provider = TerminationPoliciesProvider(
        repository: FakeTerminationPolicyRepository()..policies = [],
      );

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('an account with no company lists nothing', () async {
      final repo = FakeResignationPolicyRepository()..companies = const [];
      final provider = ResignationPoliciesProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
      expect(repo.listQueries, isEmpty);
    });

    test('failures are reported', () async {
      final repo = FakeResignationPolicyRepository()
        ..utilsError = offboardingError('Not allowed');
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();
      expect(provider.utilsError, 'Not allowed');

      final other = FakeResignationPolicyRepository()
        ..listError = offboardingError('Boom');
      final listing = ResignationPoliciesProvider(repository: other);
      await listing.fetchUtils();
      expect(listing.listStatus, DataUiStatus.error);
      expect(listing.listError, 'Boom');
    });

    test('company and search are sent', () async {
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectCompany(8);
      expect(repo.listQueries.last['company_id'], 8);

      await provider.handleSearch(' prob ');
      expect(repo.listQueries.last['search'], 'prob');
      expect(provider.hasActiveFilters, isTrue);

      await provider.resetFilters();
      expect(provider.selectedCompanyId, 7);
      expect(provider.hasActiveFilters, isFalse);
    });

    testWidgets(
      'create files the policy under the company and shows page one',
      (tester) async {
        await _withToasts(tester);
        final repo = FakeResignationPolicyRepository();
        final provider = ResignationPoliciesProvider(repository: repo);
        await provider.fetchUtils();

        final ok = await provider.createPolicy(
          companyId: 7,
          name: 'Senior',
          days: 60,
          description: 'Two months',
        );

        expect(ok, isTrue);
        expect(repo.created.single, {
          'company': 7,
          'notice_period_name': 'Senior',
          'notice_period_days': 60,
          'description': 'Two months',
        });
        expect(repo.listQueries.last['page'], 1);
        await _settleToasts(tester);
      },
    );

    testWidgets('a refused create does not reload the list', (tester) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository()
        ..mutationError = offboardingError('Name already exists');
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.createPolicy(
        companyId: 7,
        name: 'Standard',
        days: 30,
      );

      expect(ok, isFalse);
      expect(repo.listQueries.length, asked);
      await _settleToasts(tester);
    });

    testWidgets('update never sends the company and reloads the page', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeTerminationPolicyRepository();
      final provider = TerminationPoliciesProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.updatePolicy(
        1,
        name: 'Standard',
        days: 45,
        description: null,
      );

      expect(ok, isTrue);
      final (id, payload) = repo.updated.single;
      expect(id, 1);
      expect(payload.containsKey('company'), isFalse);
      expect(payload['notice_period_days'], 45);
      expect(repo.listQueries, hasLength(asked + 1));
      await _settleToasts(tester);
    });

    testWidgets('delete removes the policy and reloads', (tester) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.deletePolicy(2);

      expect(ok, isTrue);
      expect(repo.deleted, [2]);
      expect(provider.items.map((p) => p.id), [1]);
      await _settleToasts(tester);
    });

    testWidgets('a policy in use can\'t be deleted and stays listed', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository()
        ..mutationError = offboardingError('Policy is in use');
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      final ok = await provider.deletePolicy(1);

      expect(ok, isFalse);
      expect(repo.listQueries.length, asked);
      expect(provider.items.map((p) => p.id), [2, 1]);
      await _settleToasts(tester);
    });

    testWidgets('a refresh after a delete keeps the rows loaded', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository()
        ..policies = List.generate(31, (i) => policyModel(id: i + 1));
      final provider = ResignationPoliciesProvider(repository: repo);
      await provider.fetchUtils();
      await provider.list.loadMore();
      expect(provider.items, hasLength(31));

      await provider.deletePolicy(provider.items.last.id);

      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 60);
      expect(provider.items, hasLength(30));
      await _settleToasts(tester);
    });

    test('the audit history of a row is fetched by id', () async {
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPoliciesProvider(repository: repo);

      await provider.fetchHistoryById(1);

      expect(repo.historyRequests, [1]);
    });
  });

  group('policy details', () {
    test('loads the policy', () async {
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPolicyDetailsProvider(repository: repo);

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.linkedCount, 3);
    });

    test('a failed load reports the backend\'s message', () async {
      final repo = FakeTerminationPolicyRepository()
        ..detailError = offboardingError('Not found', statusCode: 404);
      final provider = TerminationPolicyDetailsProvider(repository: repo);

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    testWidgets('update re-reads the policy', (tester) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPolicyDetailsProvider(repository: repo);
      await provider.fetchDetails(1);

      final ok = await provider.updatePolicy(1, name: 'Standard', days: 40);

      expect(ok, isTrue);
      expect(repo.updated.single.$2.containsKey('company'), isFalse);
      expect(provider.detailsStatus, DataUiStatus.loaded);
      await _settleToasts(tester);
    });

    testWidgets('delete says whether it worked', (tester) async {
      await _withToasts(tester);
      final repo = FakeResignationPolicyRepository();
      final provider = ResignationPolicyDetailsProvider(repository: repo);

      expect(await provider.deletePolicy(2), isTrue);
      expect(repo.deleted, [2]);

      repo.mutationError = offboardingError('Policy is in use');
      expect(await provider.deletePolicy(1), isFalse);
      await _settleToasts(tester);
    });
  });

  group('form options', () {
    test('load the policies and the employees of the company', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = OffboardingFormProvider(
        policySource: repo,
        employeeSource: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.hasEmployeeLookup, isTrue);
      expect(provider.policies.map((p) => p.id), [3, 4]);
      expect(provider.employees.map((e) => e.employeeId), [
        'EMP-001',
        'EMP-002',
      ]);
      expect(repo.policyQueries.single['company_id'], 7);
    });

    test('the self-service form has no employee lookup', () async {
      final repo = FakeMyResignationRepository();
      final provider = OffboardingFormProvider(
        policySource: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.hasEmployeeLookup, isFalse);
      expect(provider.employees, isEmpty);
      expect(provider.policies, hasLength(2));
    });

    test('without a company the form says so instead of asking', () async {
      final repo = FakeMyResignationRepository();
      final provider = OffboardingFormProvider(
        policySource: repo,
        companyId: null,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.error);
      expect(provider.error, isNotNull);
      expect(repo.policyQueries, isEmpty);
    });

    test('searching asks the server for the company\'s matches', () async {
      final repo = FakeEmployeeResignationRepository();
      final provider = OffboardingFormProvider(
        policySource: repo,
        employeeSource: repo,
        companyId: 7,
      );
      await provider.load();

      await provider.searchPolicies('lie');
      await provider.searchEmployees('jan');

      expect(repo.policyQueries.last['search'], 'lie');
      expect(repo.employeeQueries.last['search'], 'jan');
      expect(repo.employeeQueries.last['company_id'], 7);
    });
  });
}
