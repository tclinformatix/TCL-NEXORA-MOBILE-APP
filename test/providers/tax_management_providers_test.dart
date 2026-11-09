import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/manual_tax_models.dart';
import 'package:nexora/models/payroll/tax_bracket_models.dart';
import 'package:nexora/models/payroll/tax_summary_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/manual_tax_provider.dart';
import 'package:nexora/providers/payrollProviders/tax_bracket_provider.dart';
import 'package:nexora/providers/payrollProviders/tax_summary_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/tax_summary_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/tax_management_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// A tree with toasts and a permissions provider that denies [denied] actions,
/// and the context to run `checkActionPermissions` with.
Future<BuildContext> _pumpApp(
  WidgetTester tester, {
  Set<String> denied = const {},
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    ),
  );
  return captured;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('TaxBracketProvider', () {
    test('selects the first company and loads its brackets', () async {
      final repo = FakeTaxBracketRepository();
      final provider = TaxBracketProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 7);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.brackets.map((b) => b.id), [3, 2, 1]);
      expect(repo.listQueries.single, {
        'company_id': 7,
        'gender': null,
        'search': null,
        'page': null,
        'page_size': 20,
      });
    });

    test('no brackets is the empty state, not an error', () async {
      final provider = TaxBracketProvider(
        repository: FakeTaxBracketRepository(brackets: []),
      );
      await provider.fetchUtils();
      expect(provider.listStatus, DataUiStatus.empty);
    });

    test('a failed utils call is reported and asks for no list', () async {
      final repo = FakeTaxBracketRepository()
        ..utilsError = apiError('Not allowed');
      final provider = TaxBracketProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Not allowed');
      expect(repo.listQueries, isEmpty);
    });

    test('gender and search are sent, and page one asked', () async {
      final repo = FakeTaxBracketRepository();
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectGender('female');
      await provider.handleSearch('rest');

      expect(repo.listQueries.last['gender'], 'female');
      expect(repo.listQueries.last['search'], 'rest');
      expect(repo.listQueries.last['page'], isNull);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('a filter set to what it already is asks for nothing', () async {
      final repo = FakeTaxBracketRepository();
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      await provider.selectGender(null);
      await provider.handleSearch('');
      await provider.selectCompany(7);

      expect(repo.listQueries, hasLength(asked));
    });

    test(
      'reset clears the filters and goes back to the first company',
      () async {
        final repo = FakeTaxBracketRepository();
        final provider = TaxBracketProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectCompany(8);
        await provider.selectGender('male');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 7);
        expect(provider.selectedGender, isNull);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['gender'], isNull);
      },
    );

    test('pages move through the list and the size is kept', () async {
      final repo = FakeTaxBracketRepository(
        brackets: [for (var i = 45; i >= 1; i--) taxBracket(id: i)],
      );
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();

      expect(provider.totalPages, 3);
      await provider.goToNextPage();
      expect(provider.currentPage, 2);
      await provider.goToLastPage();
      expect(provider.currentPage, 3);
      await provider.goToFirstPage();
      expect(provider.currentPage, 1);
      await provider.jumpToPage(99);
      expect(provider.currentPage, 1);

      await provider.changePageSize(50);
      expect(provider.pageSize, 50);
      expect(repo.listQueries.last['page'], 1);
      expect(repo.listQueries.last['page_size'], 50);
    });

    test('only the latest list request lands', () async {
      final repo = FakeTaxBracketRepository()..deferList = true;
      final provider = TaxBracketProvider(repository: repo);
      final utils = provider.fetchUtils();
      await Future<void>.delayed(Duration.zero);

      final slow = provider.selectGender('male');
      final fast = provider.selectGender('female');
      await Future<void>.delayed(Duration.zero);
      // Answer the newest first, then the stale one.
      repo.pending[2].complete(
        const TaxBracketListResponse(
          count: 0,
          totalPages: 1,
          currentPage: 1,
          pageSize: 20,
          results: [],
        ),
      );
      repo.pending[1].complete(repo.page(1, 20));
      repo.pending[0].complete(repo.page(1, 20));
      await Future.wait([utils, slow, fast]);

      expect(provider.brackets, isEmpty);
      expect(provider.listStatus, DataUiStatus.empty);
    });

    testWidgets('create goes back to the first page', (tester) async {
      await _withToasts(tester);
      final repo = FakeTaxBracketRepository();
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();

      final ok = await provider.createBracket({'bracket_name': 'New'});

      expect(ok, isTrue);
      expect(repo.created.single['bracket_name'], 'New');
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports false and refetches nothing', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeTaxBracketRepository();
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;
      repo.mutationError = apiError(
        'Tax bracket range overlaps with existing bracket',
      );

      final ok = await provider.createBracket({});

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });

    testWidgets('update stays on its page; deleting a last row steps back', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeTaxBracketRepository(
        brackets: [for (var i = 21; i >= 1; i--) taxBracket(id: i)],
      );
      final provider = TaxBracketProvider(repository: repo);
      await provider.fetchUtils();
      await provider.goToNextPage();
      expect(provider.brackets, hasLength(1));

      expect(await provider.updateBracket(1, {'tax_rate': '5.00'}), isTrue);
      expect(repo.updated.single.id, 1);
      expect(repo.listQueries.last['page'], 2);

      expect(await provider.deleteBracket(1), isTrue);
      expect(repo.deleted, [1]);
      expect(repo.listQueries.last['page'], 1);
      await _settleToasts(tester);
    });

    test(
      'history is requested by the record\'s id and cleared on demand',
      () async {
        final repo = FakeTaxBracketRepository();
        final provider = TaxBracketProvider(repository: repo);

        await provider.fetchHistoryById(id: 3);

        expect(repo.historyRequests, [3]);
        expect(provider.historyById, isNotNull);
        expect(provider.historyByIdStatus, DataUiStatus.empty);

        provider.clearHistoryById();
        expect(provider.historyById, isNull);
        expect(provider.historyByIdStatus, DataUiStatus.initial);
      },
    );
  });

  group('ManualTaxProvider', () {
    test('loads the list and all four pickers in one options call', () async {
      final repo = FakeManualTaxRepository();
      final provider = ManualTaxProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.selectedCompanyId, 7);
      expect(provider.manualTaxes.map((m) => m.id), [2, 1]);
      expect(repo.optionQueries, hasLength(1));
      expect(
        repo.optionQueries.single.kinds,
        ManualTaxOptionKind.values.toSet(),
      );
      expect(provider.locationOptions.items, hasLength(2));
      expect(provider.employeeOptions.items, hasLength(3));
    });

    test('every filter is sent to the list', () async {
      final repo = FakeManualTaxRepository();
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();

      await provider.selectLocation(1);
      await provider.selectDepartment(10);
      await provider.selectDesignation(20);
      await provider.selectEmployee('EMP-001');
      await provider.handleSearch('amin');

      expect(repo.listQueries.last, {
        'company_id': 7,
        'location_id': 1,
        'department_id': 10,
        'designation_id': 20,
        'employee_id': 'EMP-001',
        'search': 'amin',
        'page': null,
        'page_size': 20,
      });
      expect(provider.hasActiveFilters, isTrue);
    });

    test(
      'a location empties the department and employee and reloads their lists',
      () async {
        final repo = FakeManualTaxRepository();
        final provider = ManualTaxProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectDepartment(10);
        await provider.selectEmployee('EMP-001');
        repo.optionQueries.clear();

        await provider.selectLocation(2);

        expect(provider.selectedDepartmentId, isNull);
        expect(provider.selectedEmployeeId, isNull);
        final reload = repo.optionQueries.single;
        expect(reload.kinds, {
          ManualTaxOptionKind.department,
          ManualTaxOptionKind.employee,
        });
        expect(reload.locationId, 2);
        expect(reload.departmentId, isNull);
      },
    );

    test(
      'a department empties the employee and reloads only that list',
      () async {
        final repo = FakeManualTaxRepository();
        final provider = ManualTaxProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectLocation(2);
        await provider.selectEmployee('EMP-002');
        repo.optionQueries.clear();

        await provider.selectDepartment(11);

        expect(provider.selectedEmployeeId, isNull);
        final reload = repo.optionQueries.single;
        expect(reload.kinds, {ManualTaxOptionKind.employee});
        expect(reload.locationId, 2);
        expect(reload.departmentId, 11);
        // The location survives.
        expect(provider.selectedLocationId, 2);
      },
    );

    test('a new company empties every scope filter', () async {
      final repo = FakeManualTaxRepository();
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectLocation(1);
      await provider.selectDesignation(20);
      await provider.handleSearch('rina');

      await provider.selectCompany(8);

      expect(provider.selectedLocationId, isNull);
      expect(provider.selectedDesignationId, isNull);
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['location_id'], isNull);
      // The search carries over.
      expect(repo.listQueries.last['search'], 'rina');
    });

    test('searching a picker asks the server for that one list', () async {
      final repo = FakeManualTaxRepository();
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectLocation(1);
      repo.optionQueries.clear();

      await provider.searchEmployees('rina');

      final query = repo.optionQueries.single;
      expect(query.kinds, {ManualTaxOptionKind.employee});
      expect(query.search, 'rina');
      // An employee search stays inside the chosen location.
      expect(query.locationId, 1);
    });

    test('load more appends the next page of a picker', () async {
      final repo = FakeManualTaxRepository()
        ..employees = optionPage(
          defaultEmployees,
          next: 'https://x/utils/?employees_page=2',
        );
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();
      expect(provider.employeeOptions.hasMore, isTrue);
      repo.employees = optionPage([defaultEmployees.first]);

      await provider.loadMoreEmployees();

      expect(repo.optionQueries.last.pageParams, {'employees_page': '2'});
      expect(provider.employeeOptions.items, hasLength(4));
      expect(provider.employeeOptions.hasMore, isFalse);
    });

    test(
      'the form\'s employees are the company\'s, not narrowed by the filters',
      () async {
        final repo = FakeManualTaxRepository();
        final provider = ManualTaxProvider(repository: repo);
        await provider.fetchUtils();
        await provider.selectLocation(1);
        await provider.selectDepartment(10);
        repo.optionQueries.clear();

        await provider.loadFormEmployees();

        final query = repo.optionQueries.single;
        expect(query.kinds, {ManualTaxOptionKind.employee});
        expect(query.locationId, isNull);
        expect(query.departmentId, isNull);
        expect(provider.formEmployeeOptions.items, hasLength(3));
      },
    );

    testWidgets('create, update and delete refetch the list', (tester) async {
      await _withToasts(tester);
      final repo = FakeManualTaxRepository();
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();

      expect(
        await provider.createManualTax({
          'company': 7,
          'employee': 'EMP-003',
          'amount': '10.00',
        }),
        isTrue,
      );
      expect(repo.created.single['employee'], 'EMP-003');
      expect(repo.listQueries.last['page'], 1);

      expect(await provider.updateManualTax(2, {'amount': '20.00'}), isTrue);
      expect(repo.updated.single.id, 2);
      expect(repo.updated.single.data, {'amount': '20.00'});

      expect(await provider.deleteManualTax(2), isTrue);
      expect(repo.deleted, [2]);
      await _settleToasts(tester);
    });

    testWidgets('a refused create reports false', (tester) async {
      await _withToasts(tester);
      final repo = FakeManualTaxRepository()
        ..mutationError = apiError(
          'A tax record for this employee already exists.',
        );
      final provider = ManualTaxProvider(repository: repo);
      await provider.fetchUtils();
      final asked = repo.listQueries.length;

      expect(await provider.createManualTax({}), isFalse);
      expect(repo.listQueries, hasLength(asked));
      await _settleToasts(tester);
    });
  });

  group('TaxSummaryProvider', () {
    test('loads the first company\'s runs and the location picker', () async {
      final repo = FakeTaxSummaryRepository();
      final provider = TaxSummaryProvider(repository: repo);

      await provider.fetchUtils();

      expect(provider.runs.map((r) => r.id), [2, 1]);
      expect(repo.listQueries.single['company_id'], 7);
      expect(repo.locationQueries.single.companyId, 7);
      expect(provider.locationOptions.items, hasLength(2));
    });

    test('the fiscal range goes to the server as plain dates', () async {
      final repo = FakeTaxSummaryRepository();
      final provider = TaxSummaryProvider(repository: repo);
      await provider.fetchUtils();

      await provider.setFiscalRange(
        start: DateTime(2026, 7, 1),
        end: DateTime(2027, 6, 30),
      );

      expect(repo.listQueries.last['fiscal_start'], '2026-07-01');
      expect(repo.listQueries.last['fiscal_end'], '2027-06-30');
      expect(provider.hasFiscalRange, isTrue);
      expect(provider.hasActiveFilters, isTrue);
    });

    test('one fiscal date alone is not a range', () async {
      final provider = TaxSummaryProvider(
        repository: FakeTaxSummaryRepository(),
      );
      await provider.fetchUtils();

      await provider.setFiscalRange(start: DateTime(2026, 7, 1));

      expect(provider.hasFiscalRange, isFalse);
    });

    test('a new company empties the location but keeps the dates', () async {
      final repo = FakeTaxSummaryRepository();
      final provider = TaxSummaryProvider(repository: repo);
      await provider.fetchUtils();
      await provider.selectLocation(2);
      await provider.setFiscalRange(
        start: DateTime(2026, 7, 1),
        end: DateTime(2027, 6, 30),
      );

      await provider.selectCompany(8);

      expect(provider.selectedLocationId, isNull);
      expect(provider.fiscalStart, DateTime(2026, 7, 1));
      expect(repo.listQueries.last['company_id'], 8);
      expect(repo.listQueries.last['fiscal_start'], '2026-07-01');
      expect(repo.locationQueries.last.companyId, 8);
    });

    test('reset clears everything back to the first company', () async {
      final provider = TaxSummaryProvider(
        repository: FakeTaxSummaryRepository(),
      );
      await provider.fetchUtils();
      await provider.selectCompany(8);
      await provider.setFiscalRange(
        start: DateTime(2026, 7, 1),
        end: DateTime(2027, 6, 30),
      );
      await provider.handleSearch('oct');

      await provider.resetFilters();

      expect(provider.selectedCompanyId, 7);
      expect(provider.fiscalStart, isNull);
      expect(provider.hasActiveFilters, isFalse);
    });

    test(
      'a run summary, its employees and one employee load into their own slices',
      () async {
        final repo = FakeTaxSummaryRepository();
        final provider = TaxSummaryProvider(repository: repo);

        await provider.fetchRunSummary(2);
        await provider.fetchEmployeesWithTax(2);
        await provider.fetchEmployeeDetails(runId: 2, employeeId: 'EMP-001');

        expect(provider.runSummary!.totalTaxDeducted, 23500.5);
        expect(provider.employeesWithTax!.employees, hasLength(2));
        expect(provider.employeesStatus, DataUiStatus.loaded);
        expect(provider.employeeDetails!.employeeId, 'EMP-001');
        expect(repo.detailsRequests.single, (runId: 2, employeeId: 'EMP-001'));
      },
    );

    test(
      'a failed summary is that slice\'s error and a retry clears it',
      () async {
        final repo = FakeTaxSummaryRepository()
          ..summaryError = apiError('Not found');
        final provider = TaxSummaryProvider(repository: repo);

        await provider.fetchRunSummary(2);
        expect(provider.runSummaryStatus, DataUiStatus.error);
        expect(provider.runSummaryError, 'Not found');
        expect(provider.runSummary, isNull);

        repo.summaryError = null;
        await provider.fetchRunSummary(2);
        expect(provider.runSummaryStatus, DataUiStatus.loaded);
      },
    );

    test(
      'a summary that lands after another was asked for is dropped',
      () async {
        final repo = FakeTaxSummaryRepository();
        final provider = TaxSummaryProvider(repository: repo);
        repo.summaryGate = Completer<TaxPayrollRunSummary>();
        final stale = provider.fetchRunSummary(1);
        final stalePending = repo.summaryGate!;
        repo.summaryGate = null;

        await provider.fetchRunSummary(2);
        stalePending.complete(
          TaxPayrollRunSummary.fromJson({
            ...runSummaryJson(),
            'total_tax_deducted': '1.00',
          }),
        );
        await stale;

        expect(provider.runSummary!.totalTaxDeducted, 23500.5);
      },
    );

    test('the fiscal summary needs a company and both dates', () async {
      final repo = FakeTaxSummaryRepository();
      final provider = TaxSummaryProvider(repository: repo);
      await provider.fetchUtils();

      await provider.fetchFiscalSummary();
      expect(repo.fiscalRequests, isEmpty);

      await provider.setFiscalRange(
        start: DateTime(2026, 7, 1),
        end: DateTime(2027, 6, 30),
      );
      await provider.fetchFiscalSummary();

      expect(repo.fiscalRequests.single, (
        start: '2026-07-01',
        end: '2027-06-30',
      ));
      expect(provider.fiscalSummary!.runsCount, 3);
    });

    group('exports', () {
      Future<TaxSummaryProvider> ready(
        WidgetTester tester,
        FakeTaxSummaryRepository repo, {
        Set<String> denied = const {},
      }) async {
        final context = await _pumpApp(tester, denied: denied);
        final provider = TaxSummaryProvider(repository: repo);
        await provider.checkActionPermissions(context: context);
        await provider.fetchUtils();
        return provider;
      }

      testWidgets('a run export asks for the right URL and names the file', (
        tester,
      ) async {
        final repo = FakeTaxSummaryRepository();
        final provider = await ready(tester, repo);

        final result = await provider.exportRunSummary(
          runId: 2,
          format: TaxExportFormat.excel,
          withEmployees: true,
        );

        expect(result, isNotNull);
        expect(
          repo.downloads.single.url,
          'run/2?company_id=7&f=excel&employees=true',
        );
        expect(repo.downloads.single.name, 'tax_payroll_run_2');
        expect(provider.isExporting, isFalse);
        await _settleToasts(tester);
      });

      testWidgets('without the format\'s permission nothing is downloaded', (
        tester,
      ) async {
        final repo = FakeTaxSummaryRepository();
        final provider = await ready(
          tester,
          repo,
          denied: const {'export', 'excel_export'},
        );

        final result = await provider.exportRunSummary(
          runId: 2,
          format: TaxExportFormat.pdf,
        );

        expect(result, isNull);
        expect(repo.downloads, isEmpty);
        await _settleToasts(tester);
      });

      testWidgets('a failed download is toasted and the busy key is released', (
        tester,
      ) async {
        final repo = FakeTaxSummaryRepository()
          ..downloadError = apiError('Failed to export payroll run summary');
        final provider = await ready(tester, repo);

        final result = await provider.exportEmployeeDetails(
          runId: 2,
          employeeId: 'EMP-001',
          format: TaxExportFormat.pdf,
        );

        expect(result, isNull);
        expect(provider.exportingKey, isNull);
        await _settleToasts(tester);
      });

      testWidgets('the fiscal export needs the range', (tester) async {
        final repo = FakeTaxSummaryRepository();
        final provider = await ready(tester, repo);

        expect(await provider.exportFiscalSummary(TaxExportFormat.pdf), isNull);
        await provider.setFiscalRange(
          start: DateTime(2026, 7, 1),
          end: DateTime(2027, 6, 30),
        );
        expect(
          await provider.exportFiscalSummary(TaxExportFormat.pdf),
          isNotNull,
        );

        expect(
          repo.downloads.single.url,
          'fiscal?company_id=7&from=2026-07-01&to=2027-06-30&f=pdf',
        );
        await _settleToasts(tester);
      });
    });
  });
}
