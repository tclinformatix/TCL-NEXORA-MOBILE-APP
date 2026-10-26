import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_export_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';
import 'package:nexora/providers/employeeProviders/add_employee_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/add_employee_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:nexora/screens/employees/modals/employee_bulk_modals.dart';
import 'package:nexora/screens/employees/utils/employee_widgets.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so let it appear a few frames at a time.
Future<void> _showToasts(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A form field by its label (the label is rich text, with a " *" when required).
Finder _field(String label) =>
    find.byWidgetPredicate((w) => w is CustomTextFormField && w.label == label);

Finder _rich(String text) => find.textContaining(text, findRichText: true);

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

/// Everything except the "add" action, so the action button is a plain one.
const _onlyAdd = {
  'audit-view-model',
  'export',
  'excel_export',
  'bulk-upload-excel',
};

/// The more-menu of the first employee card (the app bar has menus of its own).
final _cardMenu = find
    .descendant(
      of: find.byType(EmployeeListCard),
      matching: find.byType(PopupMenuButton<void>),
    )
    .first;

Future<void> _openExportReport(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Export Employee Report'));
  await tester.pumpAndSettle();
}

/// An entry of the app bar's Bulk menu.
Future<void> _openBulkAction(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Bulk'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

AddEmployeeProvider _wizard(WidgetTester tester) =>
    tester.element(find.byType(AddEmployeeScreen)).read<AddEmployeeProvider>();

Future<void> _openWizard(
  WidgetTester tester, {
  EmployeeFakes? fakes,
  Set<String> denied = const {},
}) async {
  await openEmployees(
    tester,
    const AddEmployeeScreen(),
    fakes: fakes,
    denied: denied,
  );
}

void main() {
  group('employee list', () {
    testWidgets('lists the Active employees of the first company', (
      tester,
    ) async {
      final fakes = await openEmployees(tester, const EmployeeListScreen());

      expect(find.text('Employee List'), findsOneWidget);
      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('Jane Doe'), findsOneWidget);
      expect(find.text('John Smith'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('Cook · Kitchen · Head Office'), findsOneWidget);
      expect(find.text('Manager · HR · Head Office'), findsOneWidget);
      // Resigned staff are behind the status filter.
      expect(find.text('Mary Major'), findsNothing);
      final query = fakes.employees.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['status'], 'Active');
      expect(query['page'], 1);
    });

    testWidgets('a card shows who, where, how to reach and since when', (
      tester,
    ) async {
      await openEmployees(tester, const EmployeeListScreen());
      final jane = find.ancestor(
        of: find.text('Jane Doe'),
        matching: find.byType(EmployeeListCard),
      );

      expect(
        find.descendant(of: jane, matching: find.text('EMP-001')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: jane, matching: find.text('Active')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: jane,
          matching: find.text('Cook · Kitchen · Head Office'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: jane, matching: _rich('Phone: 01711111111')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: jane, matching: _rich('Joined: 01 Mar 2024')),
        findsOneWidget,
      );
    });

    testWidgets('a card stacks the ID chip, the name and the placement', (
      tester,
    ) async {
      await openEmployees(tester, const EmployeeListScreen());
      final jane = find.ancestor(
        of: find.text('Jane Doe'),
        matching: find.byType(EmployeeListCard),
      );
      double top(Finder finder) =>
          tester.getTopLeft(find.descendant(of: jane, matching: finder)).dy;
      double left(Finder finder) =>
          tester.getTopLeft(find.descendant(of: jane, matching: finder)).dx;

      expect(top(find.text('EMP-001')), lessThan(top(find.text('Jane Doe'))));
      expect(
        top(find.text('Jane Doe')),
        lessThan(top(find.text('Cook · Kitchen · Head Office'))),
      );
      // Chips at either end of one row, over a name that lines up with them.
      expect(top(find.text('Active')), closeTo(top(find.text('EMP-001')), 4));
      expect(
        left(find.text('Active')),
        greaterThan(left(find.text('EMP-001'))),
      );
      expect(
        left(find.text('Jane Doe')),
        closeTo(left(find.text('EMP-001')), 12),
      );
      // The phone and joining date sit below, on the tinted panel.
      expect(
        top(_rich('Phone: 01711111111')),
        greaterThan(top(find.text('Cook · Kitchen · Head Office'))),
      );
      // (The test font is wide, so the two may wrap onto separate lines.)
      expect(
        top(_rich('Joined: 01 Mar 2024')),
        greaterThanOrEqualTo(top(_rich('Phone: 01711111111'))),
      );
    });

    test('the placement leaves out what an employee has none of', () {
      expect(employeePlacement(employeeItem()), 'Cook · Kitchen · Head Office');
      expect(
        employeePlacement(employeeItem(department: '', location: ' ')),
        'Cook',
      );
      expect(
        employeePlacement(
          employeeItem(designation: '', department: '', location: ''),
        ),
        '—',
      );
    });

    testWidgets('search waits for a pause, then asks the server', (
      tester,
    ) async {
      final fakes = await openEmployees(tester, const EmployeeListScreen());

      await tester.enterText(
        find.descendant(
          of: find.byType(CustomTextFormField),
          matching: find.byType(TextField),
        ),
        'john',
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(fakes.employees.listQueries, hasLength(1));

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(fakes.employees.listQueries.last['search'], 'john');
      expect(find.text('John Smith'), findsOneWidget);
      expect(find.text('Jane Doe'), findsNothing);
    });

    testWidgets('the filter drawer lists the lookups and sends a pick', (
      tester,
    ) async {
      final fakes = await openEmployees(tester, const EmployeeListScreen());

      await openEmployeeFilters(tester);
      expect(_rich('Working Location'), findsOneWidget);
      expect(_rich('Designation'), findsWidgets);
      expect(_rich('Status'), findsWidgets);
      expect(_rich('Department'), findsWidgets);

      await pickEmployee(tester, 'All Locations', 'Factory - FAC');

      expect(fakes.employees.listQueries.last['location_id'], 2);
      expect(fakes.employees.listQueries.last['page'], 1);
    });

    testWidgets('the status filter can show everyone', (tester) async {
      final fakes = await openEmployees(tester, const EmployeeListScreen());

      await openEmployeeFilters(tester);
      await pickEmployee(tester, 'Active', 'All Statuses');

      expect(fakes.employees.listQueries.last['status'], isNull);
      expect(find.text('Mary Major'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await openEmployees(
        tester,
        const EmployeeListScreen(),
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Jane Doe'), findsNothing);
      expect(fakes.employees.listQueries, isEmpty);
      expect(find.byTooltip('Employee Filters'), findsNothing);
    });

    testWidgets('a failed load shows the backend\'s message and retries', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.employees.nextListError = employeeError('The server is down');
      await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

      expect(find.text('The server is down'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Jane Doe'), findsOneWidget);
    });

    testWidgets('a failed filter load can be retried', (tester) async {
      final fakes = EmployeeFakes();
      fakes.employees.utilsError = employeeError('Not allowed');
      await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

      expect(find.text('Not allowed'), findsOneWidget);
      expect(fakes.employees.listQueries, isEmpty);

      fakes.employees.utilsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Jane Doe'), findsOneWidget);
    });

    testWidgets('an empty company says so and offers to add', (tester) async {
      final fakes = EmployeeFakes();
      fakes.employees.employees = [];
      await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

      expect(find.text('No Employees'), findsOneWidget);
      expect(
        find.text('This company has no Active employees.'),
        findsOneWidget,
      );
      expect(find.text('Add Employee'), findsOneWidget);
    });

    testWidgets('an account with no company has no list', (tester) async {
      final fakes = EmployeeFakes();
      fakes.employees.utils = const EmployeeListUtils(
        companies: [],
        statuses: {'Active': 'Active'},
      );
      await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

      expect(
        find.textContaining('No company is available for your account'),
        findsOneWidget,
      );
      expect(fakes.employees.listQueries, isEmpty);
    });

    testWidgets('a search that matches nothing says so', (tester) async {
      await openEmployees(tester, const EmployeeListScreen());

      await tester.enterText(
        find.descendant(
          of: find.byType(CustomTextFormField),
          matching: find.byType(TextField),
        ),
        'zzz',
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(find.text('No Results Found'), findsOneWidget);
    });

    group('actions', () {
      testWidgets('with every permission the button opens two actions', (
        tester,
      ) async {
        await openEmployees(tester, const EmployeeListScreen());

        expect(find.byType(ExpandableFab), findsOneWidget);
        await expandEmployeeFab(tester);

        expect(find.byTooltip('Add Employee'), findsOneWidget);
        expect(find.byTooltip('View Employee Audit History'), findsOneWidget);
        // Export and Bulk live in the app bar, not behind the button.
        expect(find.byTooltip('Export Employee Report'), findsOneWidget);
        expect(find.byTooltip('Bulk Upload Employees'), findsNothing);
        expect(find.byTooltip('Bulk Upload History'), findsNothing);
      });

      testWidgets('the app bar has analytics, a lone Export and a Bulk menu', (
        tester,
      ) async {
        await openEmployees(tester, const EmployeeListScreen());
        final bar = find.byType(SliverAppBar);
        Finder inBar(Finder finder) =>
            find.descendant(of: bar, matching: finder);

        final analytics = inBar(find.byTooltip('Analytics'));
        final export = inBar(find.byTooltip('Export Employee Report'));
        final bulk = inBar(find.byTooltip('Bulk'));
        expect(analytics, findsOneWidget);
        expect(export, findsOneWidget);
        expect(bulk, findsOneWidget);
        // Left to right: analytics, export, then the menu at the edge.
        expect(
          tester.getCenter(analytics).dx,
          lessThan(tester.getCenter(export).dx),
        );
        expect(
          tester.getCenter(export).dx,
          lessThan(tester.getCenter(bulk).dx),
        );
        // Both are plain icon buttons; the bulk actions are behind the menu.
        expect(
          inBar(find.byIcon(Icons.file_download_outlined)),
          findsOneWidget,
        );
        expect(inBar(find.byIcon(Icons.layers_outlined)), findsOneWidget);
        expect(inBar(find.text('Bulk')), findsNothing);
        expect(inBar(find.text('Bulk Upload Employees')), findsNothing);
        expect(inBar(find.text('Bulk Upload History')), findsNothing);
      });

      testWidgets('the Bulk menu offers the upload and its history', (
        tester,
      ) async {
        await openEmployees(tester, const EmployeeListScreen());

        await tester.tap(find.byTooltip('Bulk'));
        await tester.pumpAndSettle();

        final upload = find.text('Bulk Upload Employees');
        final history = find.text('Bulk Upload History');
        expect(upload, findsOneWidget);
        expect(history, findsOneWidget);
        expect(
          tester.getCenter(upload).dy,
          lessThan(tester.getCenter(history).dy),
        );
        // The menu drops down from the button.
        expect(
          tester.getTopLeft(upload).dy,
          greaterThan(tester.getBottomLeft(find.byTooltip('Bulk')).dy),
        );
      });

      testWidgets('without the export right there is no Export button', (
        tester,
      ) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: const {'export', 'excel_export'},
        );

        expect(find.byTooltip('Export Employee Report'), findsNothing);
        expect(find.byTooltip('Bulk'), findsOneWidget);
      });

      testWidgets('with only the right to add it is a plain button', (
        tester,
      ) async {
        final fakes = await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: _onlyAdd,
        );

        expect(find.byType(ExpandableFab), findsNothing);
        await tester.tap(find.byTooltip('Add Employee'));
        await tester.pumpAndSettle();

        expect(fakes.pushed.last.name, AppRoutes.employeesAddEmployee);
      });

      testWidgets('with no right to act there is no button at all', (
        tester,
      ) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: {..._onlyAdd, 'create'},
        );

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.text('Jane Doe'), findsOneWidget);
      });

      testWidgets('analytics is offered to those who may see it', (
        tester,
      ) async {
        await openEmployees(tester, const EmployeeListScreen());
        expect(find.byTooltip('Analytics'), findsOneWidget);
      });

      testWidgets('and hidden from those who may not', (tester) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          deniedPairs: const {'employee-list|analysis'},
        );
        expect(find.byTooltip('Analytics'), findsNothing);
      });
    });

    group('a card', () {
      testWidgets('the menu holds attendance reports, history and delete', (
        tester,
      ) async {
        await openEmployees(tester, const EmployeeListScreen());

        await tester.tap(_cardMenu);
        await tester.pumpAndSettle();

        expect(find.text('Attendance Reports'), findsOneWidget);
        expect(find.text('View History'), findsOneWidget);
        expect(find.text('Delete Employee'), findsOneWidget);
      });

      testWidgets('the menu only offers what is permitted', (tester) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: const {'delete', 'audit-view'},
        );

        await tester.tap(_cardMenu);
        await tester.pumpAndSettle();

        expect(find.text('Attendance Reports'), findsOneWidget);
        expect(find.text('View History'), findsNothing);
        expect(find.text('Delete Employee'), findsNothing);
      });

      testWidgets('deleting asks first, then removes the card', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());

        await tester.tap(_cardMenu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Employee'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Delete Jane Doe (EMP-001)?'),
          findsOneWidget,
        );

        await tester.tap(_dialogButton('Cancel'));
        await tester.pumpAndSettle();
        expect(fakes.employees.deleted, isEmpty);

        await tester.tap(_cardMenu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Employee'));
        await tester.pumpAndSettle();
        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.employees.deleted, ['EMP-001']);
        expect(find.text('Jane Doe'), findsNothing);
        expect(find.text('John Smith'), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('the history is asked for by employee id', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());

        await tester.tap(_cardMenu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('View History'));
        await tester.pumpAndSettle();

        expect(fakes.employees.historyRequests, ['EMP-001']);
        expect(find.text('Employee History'), findsOneWidget);
      });

      testWidgets('a tap opens the profile', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());

        await tester.tap(find.text('Jane Doe'));
        await tester.pumpAndSettle();

        expect(fakes.employees.detailRequests, ['EMP-001']);
        expect(find.text('Employee Profile'), findsOneWidget);
        expect(find.text('Employment'), findsOneWidget);
        expect(find.text('Acme Ltd'), findsWidgets);
        expect(find.text('Factory'), findsOneWidget);
        expect(find.text('jane@acme.test'), findsOneWidget);
        expect(find.text('Rahim Doe'), findsOneWidget);
        expect(find.text('01822222222'), findsOneWidget);
        expect(find.text('Father'), findsOneWidget);
      });

      testWidgets('a resigned employee\'s profile shows the date', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.employees.detail = employeeDetail(
          status: 'Resigned',
          resignedDate: '2026-09-30',
        );
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

        await tester.tap(find.text('Jane Doe'));
        await tester.pumpAndSettle();

        expect(find.text('Resignation Date'), findsOneWidget);
        expect(find.text('30 Sep 2026'), findsOneWidget);
      });

      testWidgets('a profile that fails to load says so and retries', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.employees.detailError = employeeError('Employee not found');
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

        await tester.tap(find.text('Jane Doe'));
        await tester.pumpAndSettle();
        expect(find.text('Employee not found'), findsOneWidget);

        fakes.employees.detailError = null;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('Rahim Doe'), findsOneWidget);
      });
    });

    group('export', () {
      testWidgets('opens on the list\'s company and status', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());

        await _openExportReport(tester);

        expect(find.text('Export Employee Report'), findsOneWidget);
        expect(fakes.employees.exportOptionRequests, [7]);
        expect(find.text('Employee Summary'), findsOneWidget);
        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Export Excel'), findsOneWidget);
      });

      testWidgets('exports the report with the scope', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());
        await _openExportReport(tester);

        await tester.tap(find.text('Export PDF'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final request = fakes.employees.exports.single;
        expect(request.format, EmployeeExportFormat.pdf);
        expect(request.companyId, 7);
        expect(request.reportType, 'employee_summary');
        expect(request.statuses, ['Active']);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a format without permission is not offered', (tester) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: const {'excel_export'},
        );
        await _openExportReport(tester);

        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Export Excel'), findsNothing);
      });

      testWidgets('the custom report asks for columns first', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());
        await _openExportReport(tester);
        await pickEmployee(tester, 'Employee Summary', 'Custom Report');

        expect(find.byTooltip('Always included'), findsWidgets);

        await tester.tap(find.text('Export Excel'));
        await _showToasts(tester);

        expect(
          find.text('Please select at least one column for the custom report'),
          findsOneWidget,
        );
        expect(fakes.employees.exports, isEmpty);
        await settleEmployeeToasts(tester);
      });
    });

    group('bulk upload', () {
      testWidgets('offers the template and waits for a file', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());

        await _openBulkAction(tester, 'Bulk Upload Employees');

        expect(find.text('Bulk Upload Employees'), findsOneWidget);
        expect(fakes.bulk.optionRequests, [7]);
        expect(find.text('Fill in one row per employee.'), findsOneWidget);
        expect(find.text('Download Excel Template'), findsOneWidget);
        final upload = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Upload & Check'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(upload.onPressed, isNull);
      });

      testWidgets('downloads the template', (tester) async {
        final fakes = await openEmployees(tester, const EmployeeListScreen());
        await _openBulkAction(tester, 'Bulk Upload Employees');

        await tester.tap(find.text('Download Excel Template'));
        await _showToasts(tester);

        expect(fakes.bulk.templateDownloads, 1);
        expect(
          find.text('Template saved to your Downloads folder'),
          findsOneWidget,
        );
        await settleEmployeeToasts(tester);
      });

      testWidgets('options that fail to load can be retried', (tester) async {
        final fakes = EmployeeFakes();
        fakes.bulk.optionsError = employeeError('Not allowed');
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);
        await _openBulkAction(tester, 'Bulk Upload Employees');

        expect(find.text('Not allowed'), findsOneWidget);

        fakes.bulk.optionsError = null;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('Download Excel Template'), findsOneWidget);
      });

      testWidgets('without the permission there is no Bulk menu', (
        tester,
      ) async {
        await openEmployees(
          tester,
          const EmployeeListScreen(),
          denied: const {'bulk-upload-excel'},
        );

        expect(find.byTooltip('Bulk'), findsNothing);
        expect(find.byTooltip('Export Employee Report'), findsOneWidget);
        await expandEmployeeFab(tester);
        expect(find.byTooltip('Add Employee'), findsOneWidget);
      });
    });

    group('bulk upload history', () {
      testWidgets('lists the past uploads with their counts', (tester) async {
        final fakes = EmployeeFakes();
        fakes.bulk.history = [
          bulkJob(
            id: 'b',
            status: 'COMPLETED',
            statusDisplay: 'Completed',
            total: 6,
            valid: 6,
            committed: 6,
            filename: 'staff.xlsx',
            createdBy: 'Admin User',
          ),
          bulkJob(
            id: 'a',
            status: 'FAILED',
            statusDisplay: 'Failed',
            filename: 'old.xlsx',
            message: 'The workbook is empty',
          ),
        ];
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);

        await _openBulkAction(tester, 'Bulk Upload History');

        expect(find.text('Employee Bulk Upload History'), findsOneWidget);
        expect(find.text('staff.xlsx'), findsOneWidget);
        expect(find.text('old.xlsx'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.textContaining('Admin User'), findsOneWidget);
        expect(find.text('The workbook is empty'), findsOneWidget);
        expect(fakes.bulk.historyRequests.single['company_id'], 7);
      });

      testWidgets('no uploads is the empty state', (tester) async {
        await openEmployees(tester, const EmployeeListScreen());

        await _openBulkAction(tester, 'Bulk Upload History');

        expect(find.text('No bulk uploads yet'), findsOneWidget);
      });

      testWidgets('a checked upload can be imported from here', (tester) async {
        final fakes = EmployeeFakes();
        fakes.bulk.history = [
          bulkJob(
            id: 'a',
            status: 'VALIDATED',
            statusDisplay: 'Validated',
            total: 5,
            valid: 4,
            invalid: 1,
            filename: 'staff.xlsx',
          ),
        ];
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);
        await _openBulkAction(tester, 'Bulk Upload History');

        await tester.tap(find.text('Import 4 valid'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(fakes.bulk.commits.single.jobId, 'a');
        await settleEmployeeToasts(tester);
      });

      testWidgets('rejected rows can be shown', (tester) async {
        final fakes = EmployeeFakes();
        fakes.bulk.history = [
          bulkJob(
            id: 'a',
            status: 'PARTIAL',
            statusDisplay: 'Partial',
            total: 5,
            committed: 4,
            invalid: 1,
            filename: 'staff.xlsx',
          ),
        ];
        fakes.bulk.rows = [bulkRow(rowNumber: 4, key: 'EMP-010')];
        await openEmployees(tester, const EmployeeListScreen(), fakes: fakes);
        await _openBulkAction(tester, 'Bulk Upload History');

        await tester.tap(find.text('Show rows'));
        await tester.pumpAndSettle();

        expect(find.text('Row 4 • EMP-010'), findsOneWidget);
        expect(find.text('Department not found'), findsOneWidget);
        expect(find.text('Error report'), findsOneWidget);
      });
    });

    testWidgets('the upload dialog reviews rows that need attention', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      fakes.bulk.rows = [
        bulkRow(rowNumber: 2, errors: const ['Department not found']),
        bulkRow(id: 2, rowNumber: 7, key: null, errors: const ['Bad phone']),
      ];
      await openEmployees(
        tester,
        const Scaffold(body: EmployeeBulkRowsList(jobId: 'job-1')),
        fakes: fakes,
      );

      expect(find.text('Rows that need attention (2)'), findsOneWidget);
      expect(find.text('Row 2 • EMP-010'), findsOneWidget);
      expect(find.text('Row 7'), findsOneWidget);
      expect(find.text('Bad phone'), findsOneWidget);
    });
  });

  group('add employee', () {
    testWidgets('opens on the basic step with the first company', (
      tester,
    ) async {
      await _openWizard(tester);

      expect(find.text('Add Employee'), findsOneWidget);
      expect(find.text('0 of 7 required steps done'), findsOneWidget);
      expect(find.text('1. Basic Info'), findsOneWidget);
      expect(find.text('Placement'), findsOneWidget);
      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('Company, placement and dates'), findsWidgets);
    });

    testWidgets('without view permission there is no form', (tester) async {
      final fakes = await openEmployees(
        tester,
        const AddEmployeeScreen(),
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Placement'), findsNothing);
      expect(fakes.employees.listQueries, isEmpty);
    });

    testWidgets('a form that fails to load can be retried', (tester) async {
      final fakes = EmployeeFakes();
      fakes.employees.utilsError = employeeError('Not allowed');
      await _openWizard(tester, fakes: fakes);
      expect(find.text('Not allowed'), findsOneWidget);

      fakes.employees.utilsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Placement'), findsOneWidget);
    });

    testWidgets('Create is locked until the required steps are done', (
      tester,
    ) async {
      await _openWizard(tester);

      final create = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Create Employee'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(create.onPressed, isNull);
    });

    testWidgets('the progress sits above the buttons, left of Skip', (
      tester,
    ) async {
      await _openWizard(tester);
      final progress = find.text('0/7 required steps done');
      expect(progress, findsOneWidget);
      // Not inside any button, and a required step has no Skip.
      expect(
        find.descendant(
          of: find.bySubtype<ButtonStyleButton>(),
          matching: progress,
        ),
        findsNothing,
      );
      expect(find.text('Skip'), findsNothing);

      _wizard(tester).goToStep(AddEmployeeStep.bank);
      await tester.pumpAndSettle();

      expect(progress, findsOneWidget);
      final text = tester.getRect(progress);
      final skip = tester.getRect(find.text('Skip'));
      final create = tester.getRect(find.text('Create Employee'));
      expect(text.left, lessThan(skip.left));
      expect(skip.right, greaterThan(tester.view.physicalSize.width - 40));
      expect(text.bottom, lessThan(create.top));
      expect(skip.bottom, lessThan(create.top));
    });

    testWidgets('Back and Next flank Create, which takes the rest', (
      tester,
    ) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.personal);
      await tester.pumpAndSettle();

      Rect button(String label) => tester.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      final back = button('Back');
      final create = button('Create Employee');
      final next = button('Next');

      expect(back.right, lessThan(create.left));
      expect(create.right, lessThan(next.left));
      expect(back.center.dy, closeTo(create.center.dy, 1));
      expect(next.center.dy, closeTo(create.center.dy, 1));
      expect(create.width, greaterThan(back.width));
      expect(create.width, greaterThan(next.width));
    });

    testWidgets('on the last step Create has Back and no Next', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.police);
      await tester.pumpAndSettle();

      expect(find.text('Next'), findsNothing);
      expect(
        tester.getRect(find.text('Back')).right,
        lessThan(tester.getRect(find.text('Create Employee')).left),
      );
    });

    testWidgets('typing writes into the draft', (tester) async {
      await _openWizard(tester);

      await tester.enterText(employeeField('First Name'), 'Rahim');
      await tester.pump();

      expect(_wizard(tester).draft.firstName, 'Rahim');
    });

    testWidgets('a location generates the employee id', (tester) async {
      final fakes = await openEmployees(tester, const AddEmployeeScreen());

      await pickEmployee(
        tester,
        'Select Appointment Location',
        'Head Office - HO',
      );

      expect(fakes.form.idQueries.single['location_id'], 1);
      expect(_wizard(tester).draft.employeeId, 'TCL-0001');
      final id = tester.widget<TextField>(employeeField('Employee ID'));
      expect(id.controller?.text, 'TCL-0001');
      expect(id.readOnly, isTrue);
    });

    testWidgets('an exit status asks for its date', (tester) async {
      await _openWizard(tester);
      expect(_field('Resignation Date'), findsNothing);

      await pickEmployee(tester, 'Active', 'Resigned');

      expect(_field('Resignation Date'), findsOneWidget);
    });

    testWidgets('Next is refused while the step is incomplete', (tester) async {
      await _openWizard(tester);

      await tester.tap(find.text('Next'));
      await _showToasts(tester);

      expect(_wizard(tester).step, AddEmployeeStep.basic);
      expect(
        find.textContaining('Please fill in required fields'),
        findsOneWidget,
      );
      await settleEmployeeToasts(tester);
    });

    testWidgets('Next moves on once the step is in order', (tester) async {
      await _openWizard(tester);
      fillValidEmployee(_wizard(tester).draft);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(_wizard(tester).step, AddEmployeeStep.personal);
      expect(
        find.text('Date of birth, gender and marital status'),
        findsWidgets,
      );
      expect(_field("Father's Name"), findsOneWidget);
    });

    testWidgets('Back returns, and is off on the first step', (tester) async {
      await _openWizard(tester);
      final back = find.ancestor(
        of: find.text('Back'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.widget<ButtonStyleButton>(back).onPressed, isNull);

      _wizard(tester).goToStep(AddEmployeeStep.personal);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      expect(_wizard(tester).step, AddEmployeeStep.basic);
    });

    testWidgets('a step chip jumps to its step', (tester) async {
      await _openWizard(tester);

      await tester.tap(find.text('2. Personal'));
      await tester.pumpAndSettle();

      expect(_wizard(tester).step, AddEmployeeStep.personal);
    });

    testWidgets('a married employee has a spouse field', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.personal);
      await tester.pumpAndSettle();
      expect(_field("Spouse's Name (optional)"), findsNothing);

      await pickEmployee(tester, 'Single', 'Married');

      expect(_field("Spouse's Name (optional)"), findsOneWidget);
    });

    testWidgets('same as present copies the address across', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.contact);
      await tester.pumpAndSettle();

      await tester.enterText(
        employeeField('Present Address'),
        'House 1, Dhaka',
      );
      await tester.tap(find.text('Same as present address'));
      await tester.pumpAndSettle();

      final permanent = tester.widget<TextField>(
        employeeField('Permanent Address'),
      );
      expect(permanent.controller?.text, 'House 1, Dhaka');
      expect(permanent.readOnly, isTrue);
    });

    testWidgets('emergency contacts can be added and removed', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.contact);
      await tester.pumpAndSettle();
      expect(find.text('Emergency Contacts (1/5)'), findsOneWidget);
      expect(find.byTooltip('Remove contact'), findsNothing);

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Emergency Contacts (2/5)'), findsOneWidget);
      expect(find.text('Emergency Contact #2'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove contact').last);
      await tester.pumpAndSettle();
      expect(find.text('Emergency Contacts (1/5)'), findsOneWidget);
      expect(find.text('Emergency Contact #2'), findsNothing);
    });

    testWidgets('the contact step offers no sixth emergency contact', (
      tester,
    ) async {
      await _openWizard(tester);
      final provider = _wizard(tester);
      for (var i = 0; i < 4; i++) {
        provider.draft.addEmergencyContact();
      }
      provider.goToStep(AddEmployeeStep.contact);
      await tester.pumpAndSettle();

      expect(find.text('Emergency Contacts (5/5)'), findsOneWidget);
      expect(find.text('Add'), findsNothing);
    });

    testWidgets('a degree decides which certificates are asked for', (
      tester,
    ) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.education);
      await tester.pumpAndSettle();

      expect(_rich('Bachelor Certificate'), findsOneWidget);
      expect(_rich('Master Certificate'), findsNothing);

      await pickEmployee(tester, 'Bachelor', 'SSC');

      expect(_rich('SSC Certificate'), findsOneWidget);
      expect(_rich('Bachelor Certificate'), findsNothing);
    });

    testWidgets('a picked document is listed and can be removed', (
      tester,
    ) async {
      await _openWizard(tester);
      final provider = _wizard(tester);
      provider.goToStep(AddEmployeeStep.nationality);
      provider.edit(
        (d) => d.nationalIdCopy = TestEmployeeFile('nid-front.pdf'),
      );
      await tester.pumpAndSettle();

      expect(find.text('nid-front.pdf'), findsOneWidget);
      expect(find.text('Choose Another File'), findsOneWidget);
    });

    testWidgets('a salary override of the wrong kind is not offered', (
      tester,
    ) async {
      await _openWizard(tester);
      final provider = _wizard(tester);
      provider.goToStep(AddEmployeeStep.salary);
      await tester.pumpAndSettle();
      expect(_field('Custom Base Salary'), findsOneWidget);
      expect(_field('Custom Hourly Rate'), findsOneWidget);

      provider.setSalaryStructure(12);
      await tester.pumpAndSettle();

      expect(_field('Custom Base Salary'), findsNothing);
      expect(_field('Custom Hourly Rate'), findsOneWidget);
    });

    testWidgets('the schedule step shows the shared period', (tester) async {
      await _openWizard(tester);
      final provider = _wizard(tester);
      fillValidEmployee(provider.draft);
      provider.goToStep(AddEmployeeStep.schedule);
      await tester.pumpAndSettle();

      expect(find.textContaining('Runs from 01 Feb 2026'), findsOneWidget);
      expect(find.text('Current schedule'), findsOneWidget);
      expect(
        find.text('Change the period in Salary Structure'),
        findsOneWidget,
      );
    });

    testWidgets('a missing shift list is explained', (tester) async {
      final fakes = EmployeeFakes();
      fakes.form.shiftsError = employeeError('Nope');
      await _openWizard(tester, fakes: fakes);
      _wizard(tester).goToStep(AddEmployeeStep.schedule);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('The work shifts could not be loaded'),
        findsOneWidget,
      );
    });

    testWidgets('an optional step can be skipped', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.bank);
      await tester.pumpAndSettle();
      expect(find.text('Optional'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(_wizard(tester).step, AddEmployeeStep.medical);
    });

    testWidgets('a required step has no Skip', (tester) async {
      await _openWizard(tester);

      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('the last step has no Next', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.police);
      await tester.pumpAndSettle();

      expect(find.text('Next'), findsNothing);
      expect(find.text('Skip'), findsOneWidget);
    });

    testWidgets('a police case asks for its description', (tester) async {
      await _openWizard(tester);
      _wizard(tester).goToStep(AddEmployeeStep.police);
      await tester.pumpAndSettle();
      expect(_field('Case Description'), findsNothing);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(_field('Case Description'), findsOneWidget);
    });

    group('creating', () {
      Future<EmployeeFakes> filled(
        WidgetTester tester, {
        EmployeeFakes? fakes,
        Set<String> denied = const {},
      }) async {
        final f = fakes ?? EmployeeFakes();
        await _openWizard(tester, fakes: f, denied: denied);
        final provider = _wizard(tester);
        fillValidEmployee(provider.draft);
        provider.setSalaryStructure(11);
        await tester.pumpAndSettle();
        return f;
      }

      testWidgets('a finished form unlocks Create and shows 7 of 7', (
        tester,
      ) async {
        await filled(tester);

        expect(find.text('7 of 7 required steps done'), findsOneWidget);
        expect(find.text('7/7 required steps done'), findsOneWidget);
        final create = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Create Employee'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(create.onPressed, isNotNull);
      });

      testWidgets('without the permission it says so', (tester) async {
        await filled(tester, denied: const {'create'});

        expect(find.text('You cannot create employees'), findsOneWidget);
      });

      testWidgets('creating confirms and offers another', (tester) async {
        final fakes = await filled(tester);

        await tester.tap(find.text('Create Employee'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.form.created.single.fields['employee_id'], 'TCL-0001');
        expect(find.text('Employee Created'), findsOneWidget);
        expect(find.textContaining('Rahim Uddin'), findsOneWidget);
        expect(
          find.textContaining('(TCL-0001) has been added.'),
          findsOneWidget,
        );
        await settleEmployeeToasts(tester);
      });

      testWidgets('Add Another starts a blank form', (tester) async {
        await filled(tester);
        await tester.tap(find.text('Create Employee'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        await tester.tap(find.text('Add Another'));
        await tester.pumpAndSettle();

        expect(find.text('Employee Created'), findsNothing);
        expect(_wizard(tester).draft.firstName, isEmpty);
        expect(_wizard(tester).step, AddEmployeeStep.basic);
        final first = tester.widget<TextField>(employeeField('First Name'));
        expect(first.controller?.text, isEmpty);
        expect(find.text('0 of 7 required steps done'), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('the employee list is the other way on', (tester) async {
        final fakes = await filled(tester);
        await tester.tap(find.text('Create Employee'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        await tester.tap(find.text('Employee List'));
        await tester.pumpAndSettle();

        expect(fakes.pushed.last.name, AppRoutes.employeesEmployeeList);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a contact that could not be added is named', (tester) async {
        final fakes = EmployeeFakes();
        fakes.form.contactErrors['Amina'] = employeeError(
          'Number already in use',
        );
        await filled(tester, fakes: fakes);
        final provider = _wizard(tester);
        provider.addEmergencyContact();
        provider.draft.emergencyContacts.last
          ..name = 'Amina'
          ..relationship = 'Mother'
          ..number = '01911112222';

        await tester.tap(find.text('Create Employee'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(find.text('Employee Created'), findsOneWidget);
        expect(find.text('• Amina: Number already in use'), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a refusal points at the step and keeps the form', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.form.createError = employeeError(
          'message: Validation failed | section: nationality_information | '
          'errors.employee_national_id: Already registered',
        );
        await filled(tester, fakes: fakes);

        await tester.tap(find.text('Create Employee'));
        await _showToasts(tester);

        expect(find.text('Employee Created'), findsNothing);
        expect(_wizard(tester).step, AddEmployeeStep.nationality);
        expect(
          find.text('Nationality: National ID: Already registered'),
          findsOneWidget,
        );
        expect(_wizard(tester).draft.firstName, 'Rahim');
        await settleEmployeeToasts(tester);
        await tester.pumpAndSettle();
        expect(_field('National ID'), findsOneWidget);
      });
    });
  });

  group('permissions', () {
    test('the registry keys the screens rely on', () {
      expect(PermissionFeature.employee, 'employee');
      expect(PermissionFeature.addEmployee, 'add-employee');
      expect(PermissionAction.bulkUploadExcel, 'bulk-upload-excel');
    });
  });
}
