import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/working_location_transfer_models.dart';
import 'package:nexora/providers/employeeProviders/employee_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/my_working_location_transfers_provider.dart';
import 'package:nexora/providers/employeeProviders/working_location_transfer_details_providers.dart';
import 'package:nexora/providers/employeeProviders/working_location_transfer_form_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/working_location_transfer_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

WorkingLocationTransferFormData _form({String? employeeId}) =>
    WorkingLocationTransferFormData(
      employeeId: employeeId,
      transferredLocationId: 2,
      transferDate: DateTime(2026, 11, 15),
      reason: 'Closer to the project site',
    );

void main() {
  group('my transfers list', () {
    test('loads the utils and the list, scoped on nothing', () async {
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransfersProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.items.map((t) => t.id), [2, 1]);
      expect(provider.formCompanyId, 7);
      final query = repo.listQueries.single;
      expect(query['company_id'], isNull);
      expect(query['employee_id'], isNull);
      expect(query['search'], '');
      expect(query['page'], 1);
      expect(query['page_size'], 30);
    });

    test('the built-in statuses stand in until the utils answer', () {
      final provider = MyWorkingLocationTransfersProvider(
        repository: FakeMyTransferRepository(),
      );
      expect(provider.statuses, workingLocationTransferDefaultStatuses);
    });

    test('an account with no company still gets its list', () async {
      final repo = FakeMyTransferRepository()..companies = const [];
      final provider = MyWorkingLocationTransfersProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.formCompanyId, isNull);
      expect(provider.listStatus, DataUiStatus.loaded);
    });

    test('filters by the capitalised status key', () async {
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransfersProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectStatus('Pending');

      expect(repo.listQueries.last['status'], 'Pending');
      expect(repo.listQueries.last['page'], 1);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('a failed utils call is an error, not an empty list', () async {
      final repo = FakeMyTransferRepository()
        ..utilsError = transferError('Utils are down');
      final provider = MyWorkingLocationTransfersProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Utils are down');
      expect(repo.listQueries, isEmpty);
    });

    test('a failed list call keeps the utils and reports the error', () async {
      final repo = FakeMyTransferRepository()
        ..listError = transferError('No list for you');
      final provider = MyWorkingLocationTransfersProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'No list for you');
    });

    test('an empty list is the empty state', () async {
      final repo = FakeMyTransferRepository()..transfers = [];
      final provider = MyWorkingLocationTransfersProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    testWidgets('create toasts, refreshes and returns the new id', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransfersProvider(repository: repo);
      await provider.fetchUtils();

      final id = await provider.createTransfer(_form());

      expect(id, 99);
      expect(repo.created.single.transferredLocationId, 2);
      // The list was asked for again.
      expect(repo.listQueries.length, 2);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a refused create returns null and leaves the list alone', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransfersProvider(repository: repo);
      await provider.fetchUtils();
      repo.mutationError = transferError(
        'A working location transfer request already exists in Draft status.',
      );

      final id = await provider.createTransfer(_form());

      expect(id, isNull);
      expect(provider.createStatus, DataUiStatus.error);
      expect(repo.listQueries.length, 1);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('employee transfers list (HR)', () {
    late FakeEmployeeTransferRepository repo;
    late EmployeeWorkingLocationTransfersProvider provider;

    setUp(() {
      repo = FakeEmployeeTransferRepository();
      provider = EmployeeWorkingLocationTransfersProvider(repository: repo);
    });

    test('auto-selects the first company and scopes the list on it', () async {
      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedCompany!.name, 'Alpha Foods');
      expect(repo.listQueries.single['company_id'], 7);
    });

    test('loads the employee and both location filter lists', () async {
      await provider.fetchUtils();

      expect(provider.filterEmployees.map((e) => e.employeeId), [
        'EMP-001',
        'EMP-002',
      ]);
      expect(provider.filterCurrentLocations, isNotEmpty);
      expect(provider.filterTransferredLocations, isNotEmpty);
      expect(repo.employeeQueries.single['company_id'], 7);
      // One location call per location filter.
      expect(repo.locationQueries.length, 2);
    });

    test('every filter and the search reach the list query', () async {
      await provider.fetchUtils();

      await provider.selectEmployee('EMP-002');
      await provider.selectCurrentLocation(1);
      await provider.selectTransferredLocation(2);
      await provider.selectStatus('Approved');
      await provider.handleSearch('  jane ');

      final query = repo.listQueries.last;
      expect(query['company_id'], 7);
      expect(query['employee_id'], 'EMP-002');
      expect(query['current_location'], 1);
      expect(query['transferred_location'], 2);
      expect(query['status'], 'Approved');
      expect(query['search'], 'jane');
      expect(query['page'], 1);
    });

    test(
      'changing the company drops the employee and location picks',
      () async {
        await provider.fetchUtils();
        await provider.selectEmployee('EMP-002');
        await provider.selectCurrentLocation(1);
        await provider.selectTransferredLocation(2);

        await provider.selectCompany(8);

        expect(provider.selectedEmployeeId, isNull);
        expect(provider.selectedCurrentLocationId, isNull);
        expect(provider.selectedTransferredLocationId, isNull);
        final query = repo.listQueries.last;
        expect(query['company_id'], 8);
        expect(query['employee_id'], isNull);
        expect(query['current_location'], isNull);
        expect(repo.employeeQueries.last['company_id'], 8);
      },
    );

    test('resetting the filters returns to the first company', () async {
      await provider.fetchUtils();
      await provider.selectCompany(8);
      await provider.selectStatus('Pending');
      await provider.handleSearch('x');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 7);
      expect(provider.selectedStatus, isNull);
      expect(provider.searchQuery, '');
      expect(provider.hasActiveFilters, isFalse);
    });

    test(
      'a search of the employee filter is server-side, per company',
      () async {
        await provider.fetchUtils();

        await provider.searchFilterEmployees('jo');

        expect(repo.employeeQueries.last['search'], 'jo');
        expect(repo.employeeQueries.last['company_id'], 7);
      },
    );

    test('model and record audit permissions are checked', () {
      final requests = provider.permissionRequests.map((r) => r.action);
      expect(
        requests,
        containsAll(['view', 'create', 'audit-view', 'audit-view-model']),
      );
      expect(provider.permissionRequests.map((r) => r.feature).toSet(), {
        'employee-working-location-transfer-management',
      });
    });

    testWidgets('create files the transfer for the picked employee', (
      tester,
    ) async {
      await _withToasts(tester);
      await provider.fetchUtils();

      final id = await provider.createTransfer(_form(employeeId: 'EMP-002'));

      expect(id, 99);
      expect(repo.created.single.employeeId, 'EMP-002');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('details', () {

    test('transfer: a slow reply for an earlier row does not replace the current one', () async {
      final repo = FakeEmployeeTransferRepository();
      final provider = EmployeeWorkingLocationTransferDetailsProvider(repository: repo);
      repo.detailsById[1] = transferDetail(id: 1);
      repo.detailsById[2] = transferDetail(id: 2);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      await provider.fetchDetails(2, force: true);
      expect(provider.details?.id, 2);
      slow.complete();
      await first;
      expect(provider.details?.id, 2);
      expect(provider.detailsStatus, DataUiStatus.loaded);
    });

    test('transfer: a reset drops the reply still on its way', () async {
      final repo = FakeEmployeeTransferRepository();
      final provider = EmployeeWorkingLocationTransferDetailsProvider(repository: repo);
      final slow = repo.detailGates[1] = Completer<void>();
      final first = provider.fetchDetails(1);
      provider.resetState();
      slow.complete();
      await first;
      expect(provider.details, isNull);
      expect(provider.detailsStatus, DataUiStatus.initial);
    });
    testWidgets('a mutation re-reads the record, a refusal too', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeTransferRepository();
      final provider = EmployeeWorkingLocationTransferDetailsProvider(
        repository: repo,
      );
      await provider.fetchDetails(1);
      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(repo.detailRequests, [1]);

      expect(await provider.updateTransfer(1, _form()), isTrue);
      expect(repo.updated.single.$1, 1);
      expect(repo.detailRequests, [1, 1]);

      repo.mutationError = transferError('Only draft status can be submitted');
      expect(await provider.submitTransfer(1), isFalse);
      expect(repo.submitted, isEmpty);
      expect(repo.detailRequests, [1, 1, 1]);
      // The page keeps its record through a refused action.
      expect(provider.detailsStatus, DataUiStatus.loaded);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('cancel and submit reach the repository', (tester) async {
      await _withToasts(tester);
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransferDetailsProvider(
        repository: repo,
      );

      expect(await provider.cancelTransfer(3), isTrue);
      expect(await provider.submitTransfer(4), isTrue);

      expect(repo.cancelled, [3]);
      expect(repo.submitted, [4]);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    });

    test('a quiet refetch that fails keeps the old record', () async {
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransferDetailsProvider(
        repository: repo,
      );
      await provider.fetchDetails(1);

      repo.detailError = transferError('gone');
      await provider.fetchDetails(1, force: true, quiet: true);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details, isNotNull);
    });

    test('a loud fetch that fails reports it', () async {
      final repo = FakeMyTransferRepository()
        ..detailError = transferError('Not yours', statusCode: 400);
      final provider = MyWorkingLocationTransferDetailsProvider(
        repository: repo,
      );

      await provider.fetchDetails(1);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not yours');
    });

    test('the fallback company is the first one, fetched once', () async {
      final repo = FakeMyTransferRepository();
      final provider = MyWorkingLocationTransferDetailsProvider(
        repository: repo,
      );

      expect(await provider.loadFallbackCompanyId(), 7);
      repo.companies = const [];
      expect(await provider.loadFallbackCompanyId(), 7);
    });

    test('only the HR details provider asks for the record audit trail', () {
      final hr = EmployeeWorkingLocationTransferDetailsProvider(
        repository: FakeEmployeeTransferRepository(),
      );
      final self = MyWorkingLocationTransferDetailsProvider(
        repository: FakeMyTransferRepository(),
      );

      expect(
        hr.permissionRequests.map((r) => r.action),
        contains('audit-view'),
      );
      expect(
        self.permissionRequests.map((r) => r.action),
        isNot(contains('audit-view')),
      );
    });
  });

  group('form options', () {
    test('load the first page of locations, and employees for HR', () async {
      final repo = FakeEmployeeTransferRepository();
      final provider = WorkingLocationTransferFormProvider(
        locationSource: repo,
        employeeSource: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.loaded);
      expect(provider.locations.map((l) => l.name), ['Annex', 'Depot']);
      expect(provider.employees, hasLength(2));
      expect(provider.hasEmployeeLookup, isTrue);
    });

    test('the employee form has no employee lookup', () async {
      final repo = FakeMyTransferRepository();
      final provider = WorkingLocationTransferFormProvider(
        locationSource: repo,
        companyId: 7,
      );

      await provider.load();

      expect(provider.hasEmployeeLookup, isFalse);
      expect(provider.employees, isEmpty);
    });

    test('with no company the form says so instead of loading', () async {
      final repo = FakeMyTransferRepository();
      final provider = WorkingLocationTransferFormProvider(
        locationSource: repo,
        companyId: null,
      );

      await provider.load();

      expect(provider.status, DataUiStatus.error);
      expect(provider.error, contains('No company'));
      expect(repo.locationQueries, isEmpty);
    });

    test('a location search is sent to the server', () async {
      final repo = FakeMyTransferRepository();
      final provider = WorkingLocationTransferFormProvider(
        locationSource: repo,
        companyId: 7,
      );
      await provider.load();

      await provider.searchLocations('dep');

      expect(repo.locationQueries.last['search'], 'dep');
    });
  });
}
