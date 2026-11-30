import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/providers/employeeProviders/employee_attendance_report_controller.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart'
    show AttendanceRecordType;
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/attendance/modals/export_report_modals.dart'
    show DateSelectionField;
import 'package:nexora/screens/employees/edit_employee_screen.dart';
import 'package:nexora/screens/employees/employee_details_screen.dart';
import 'package:nexora/screens/profile_picture_preview_screen.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart';

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

Finder _tab(String label) =>
    find.descendant(of: find.byType(TabBar), matching: find.text(label));

Future<void> _openTab(WidgetTester tester, String label) async {
  // The tabs scroll, and the test font is wide: bring the tab into view.
  await tester.ensureVisible(_tab(label));
  await tester.pumpAndSettle();
  await tester.tap(_tab(label));
  await tester.pumpAndSettle();
}

/// Opens Employee Details on top of a host page, so the page can pop itself
/// (deleting the employee does).
Future<EmployeeFakes> _openDetails(
  WidgetTester tester, {
  EmployeeFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForEmployees(tester);
  final f = fakes ?? EmployeeFakes();
  await tester.pumpWidget(
    employeeApp(
      f,
      denied: denied,
      deniedPairs: deniedPairs,
      home: Scaffold(
        body: Center(
          child: TextButton(
            key: const Key('open'),
            onPressed: () => AppRoutes.navigatorKey.currentState!.push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const EmployeeDetailsScreen(employeeId: 'EMP-001'),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
  return f;
}

void main() {
  group('Employee Details', () {
    group('the page', () {
      testWidgets('has a tab for each section', (tester) async {
        await _openDetails(tester);

        for (final section in EmployeeSection.values) {
          expect(_tab(section.label), findsOneWidget, reason: section.label);
        }
        expect(find.text('Employee Details'), findsOneWidget);
      });

      testWidgets('opens on Basic Info with the employee at the top', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        expect(fakes.details.detailRequests, ['EMP-001']);
        expect(find.text('Jane Doe'), findsWidgets);
        expect(find.text('Cook · Kitchen · Factory'), findsOneWidget);
        expect(find.text('Employment'), findsOneWidget);
        expect(find.text('Personal Information'), findsOneWidget);
        expect(find.text('Rahim Doe'), findsOneWidget);
        expect(find.text('Status History'), findsOneWidget);
        expect(find.textContaining('By Admin User'), findsOneWidget);
      });

      testWidgets('opens the photo on its own, with Change Photo', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.details.detailJson = {
          ...fakes.details.detailJson,
          'employee_photo_url': 'https://example.com/jane.png',
        };
        await _openDetails(tester, fakes: fakes);

        await tester.tap(find.byType(Hero).first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.byType(ProfilePicturePreviewScreen), findsOneWidget);
        expect(find.text('Change Photo'), findsOneWidget);
      });

      testWidgets('offers no Change Photo without the right to update', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.details.detailJson = {
          ...fakes.details.detailJson,
          'employee_photo_url': 'https://example.com/jane.png',
        };
        await _openDetails(tester, fakes: fakes, denied: const {'update'});

        await tester.tap(find.byType(Hero).first);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(find.byType(ProfilePicturePreviewScreen), findsOneWidget);
        expect(find.text('Change Photo'), findsNothing);
      });

      testWidgets('reads a section only when it is opened', (tester) async {
        final fakes = await _openDetails(tester);
        expect(fakes.details.recordRequests, ['personal:EMP-001']);

        await _openTab(tester, 'Contact & Address');

        expect(
          fakes.details.recordRequests,
          containsAll(['contact:EMP-001', 'emergency:EMP-001']),
        );
        expect(fakes.details.recordRequests, isNot(contains('bank:EMP-001')));
        expect(find.text('jane@home.test'), findsOneWidget);
        expect(find.text('01822222222'), findsOneWidget);
      });

      testWidgets('shows the documents a record has', (tester) async {
        await _openDetails(tester);

        await _openTab(tester, 'Nationality & ID');

        expect(find.text('1234567890'), findsOneWidget);
        expect(find.text('National ID Copy'), findsOneWidget);
        expect(find.text('nid.pdf'), findsOneWidget);
        expect(find.text('No document attached.'), findsWidgets);
      });

      testWidgets('says when the employee has no such record', (tester) async {
        await _openDetails(tester);

        await _openTab(tester, 'Bank Details');

        expect(find.text('No bank account is on file.'), findsOneWidget);
        expect(find.text('Add Bank Details'), findsOneWidget);
      });

      testWidgets('offers no way to add it without the right to create', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'create'});

        await _openTab(tester, 'Bank Details');

        expect(find.text('No bank account is on file.'), findsOneWidget);
        expect(find.text('Add Bank Details'), findsNothing);
      });

      testWidgets('a record that fails to load says so and retries', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.details.recordErrors[EmployeeSubsection.bank] = employeeError(
          'Server error',
          statusCode: 500,
        );
        await _openDetails(tester, fakes: fakes);
        await _openTab(tester, 'Bank Details');
        expect(find.text('Server error'), findsOneWidget);

        fakes.details.recordErrors.clear();
        fakes.details.records[EmployeeSubsection.bank] = {
          'bank_name': 'City Bank',
          'branch_name': 'Gulshan',
        };
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('City Bank'), findsOneWidget);
      });

      testWidgets('an employee that cannot be read says so and retries', (
        tester,
      ) async {
        final fakes = EmployeeFakes();
        fakes.details.detailError = employeeError(
          'Employee not found',
          statusCode: 404,
        );
        await _openDetails(tester, fakes: fakes);
        expect(find.text('Employee not found'), findsOneWidget);
        expect(find.byType(TabBar), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);

        fakes.details.detailError = null;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.byType(TabBar), findsOneWidget);
        expect(find.text('Employment'), findsOneWidget);
      });

      testWidgets('without the right to view there is only the refusal', (
        tester,
      ) async {
        final fakes = await _openDetails(tester, denied: const {'view'});

        expect(find.byType(NoPermissionDialog), findsOneWidget);
        expect(fakes.details.detailRequests, isEmpty);
        expect(find.byType(FloatingActionButton), findsNothing);
      });
    });

    group('history', () {
      testWidgets('a record\'s heading has a menu with both histories', (
        tester,
      ) async {
        await _openDetails(tester);

        await tester.tap(find.byTooltip('Employment history'));
        await tester.pumpAndSettle();

        expect(find.text('History'), findsOneWidget);
        expect(find.text('Audit History'), findsOneWidget);
      });

      testWidgets('History reads the trail of that record', (tester) async {
        final fakes = await _openDetails(tester);

        await tester.tap(find.byTooltip('Personal Information history'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(fakes.details.historyRequests, ['personal:EMP-001']);
        expect(find.text('Personal Information History'), findsOneWidget);
      });

      testWidgets('the work schedule\'s trail is asked for by its own id', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Work Schedule');

        await tester.tap(find.byTooltip('Work Schedule history'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(fakes.details.historyRequests, ['schedule:9']);
      });

      testWidgets('only the history that is permitted is offered', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'audit-view'});

        await tester.tap(find.byTooltip('Employment history'));
        await tester.pumpAndSettle();

        expect(find.text('History'), findsNothing);
        expect(find.text('Audit History'), findsOneWidget);
      });

      testWidgets('with neither permitted there is no history button', (
        tester,
      ) async {
        await _openDetails(
          tester,
          denied: const {'audit-view', 'audit-view-model'},
        );

        expect(find.byTooltip('Employment history'), findsNothing);
        expect(find.byTooltip('Personal Information history'), findsNothing);
      });

      testWidgets('the emergency contacts have a history of their own', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Contact & Address');

        expect(find.byTooltip('Contact & Address history'), findsOneWidget);
        expect(find.byTooltip('Emergency Contacts history'), findsOneWidget);

        await tester.tap(find.byTooltip('Emergency contact options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(fakes.details.historyRequests, ['emergency:1']);
      });
    });

    group('emergency contacts', () {
      testWidgets('are listed with how many may be filed', (tester) async {
        await _openDetails(tester);

        await _openTab(tester, 'Contact & Address');

        expect(find.text('Rahim Doe'), findsOneWidget);
        expect(find.text('Father'), findsOneWidget);
        expect(find.text('1/5'), findsOneWidget);
      });

      testWidgets('one is added from the heading', (tester) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Contact & Address');

        await tester.tap(find.byTooltip('Add Emergency Contact'));
        await tester.pumpAndSettle();
        expect(find.text('Add Emergency Contact'), findsOneWidget);

        await tester.enterText(employeeField('Name'), 'Salma Begum');
        await pickEmployee(tester, 'Select Relationship', 'Mother');
        await tester.enterText(employeeField('Contact Number'), '01933333333');
        await tester.tap(find.text('Add Contact'));
        await tester.pumpAndSettle();

        final write = fakes.details.writes.single;
        expect(write.kind, 'create');
        expect(write.fields['employee_id'], 'EMP-001');
        expect(write.fields['employee_emergency_contact_name'], 'Salma Begum');
        expect(
          write.fields['employee_emergency_contact_relationship'],
          'Mother',
        );
        expect(find.text('Salma Begum'), findsOneWidget);
        expect(find.text('2/5'), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a number that is already one of theirs is not filed', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Contact & Address');

        await tester.tap(find.byTooltip('Add Emergency Contact'));
        await tester.pumpAndSettle();
        await tester.enterText(employeeField('Name'), 'Salma Begum');
        await pickEmployee(tester, 'Select Relationship', 'Mother');
        await tester.enterText(employeeField('Contact Number'), '01711111111');
        await tester.tap(find.text('Add Contact'));
        await tester.pump();

        expect(fakes.details.writes, isEmpty);
        expect(find.text('Add Emergency Contact'), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('no more than five can be filed', (tester) async {
        final fakes = EmployeeFakes();
        fakes.details.emergency = [
          for (var i = 1; i <= 5; i++)
            emergencyContactJson(
              id: i,
              name: 'Contact $i',
              number: '0182222222$i',
            ),
        ];
        await _openDetails(tester, fakes: fakes);

        await _openTab(tester, 'Contact & Address');

        expect(find.text('5/5'), findsOneWidget);
        expect(find.byTooltip('Add Emergency Contact'), findsNothing);
      });

      testWidgets('one is removed after asking', (tester) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Contact & Address');

        await tester.tap(find.byTooltip('Emergency contact options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(find.text('Remove Emergency Contact'), findsOneWidget);

        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.details.writes.single.kind, 'delete');
        expect(fakes.details.writes.single.id, '1');
        expect(find.text('Rahim Doe'), findsNothing);
        await settleEmployeeToasts(tester);
      });

      testWidgets('without the rights there is nothing to do to one', (
        tester,
      ) async {
        await _openDetails(
          tester,
          denied: const {'create', 'update', 'delete', 'audit-view'},
        );

        await _openTab(tester, 'Contact & Address');

        expect(find.text('Rahim Doe'), findsOneWidget);
        expect(find.byTooltip('Emergency contact options'), findsNothing);
        expect(find.byTooltip('Add Emergency Contact'), findsNothing);
      });
    });

    group('the action button', () {
      testWidgets('holds edit, delete, export payroll and attendance reports', (
        tester,
      ) async {
        await _openDetails(tester);

        await expandEmployeeFab(tester);

        expect(find.byTooltip('Edit Employee'), findsOneWidget);
        expect(find.byTooltip('Delete Employee'), findsOneWidget);
        expect(find.byTooltip('Export Payroll'), findsOneWidget);
        expect(find.byTooltip('Attendance Reports'), findsOneWidget);
      });

      testWidgets('offers only what is permitted', (tester) async {
        await _openDetails(tester, denied: const {'delete', 'update'});

        await expandEmployeeFab(tester);

        expect(find.byTooltip('Edit Employee'), findsNothing);
        expect(find.byTooltip('Delete Employee'), findsNothing);
        expect(find.byTooltip('Export Payroll'), findsOneWidget);
        expect(find.byTooltip('Attendance Reports'), findsOneWidget);
      });

      testWidgets('is a plain button when only one thing may be done', (
        tester,
      ) async {
        await _openDetails(
          tester,
          denied: const {'update', 'delete', 'export', 'excel_export'},
        );

        expect(find.byType(ExpandableFab), findsNothing);
        expect(find.byTooltip('Attendance Reports'), findsOneWidget);
      });

      testWidgets('Edit opens the form on the first step', (tester) async {
        final fakes = await _openDetails(tester);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Edit Employee'));
        await tester.pumpAndSettle();

        expect(fakes.pushed.last.name, AppRoutes.employeesEditEmployee);
        final args = fakes.pushed.last.arguments as EmployeeEditArgs;
        expect(args.employeeId, 'EMP-001');
        expect(args.step, AddEmployeeStep.basic);
      });

      testWidgets('a record\'s edit button opens the form on its step', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await tester.tap(find.byTooltip('Edit Personal Information'));
        await tester.pumpAndSettle();

        final args = fakes.pushed.last.arguments as EmployeeEditArgs;
        expect(args.step, AddEmployeeStep.personal);
      });

      testWidgets('adding a missing record opens the form on its step', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);
        await _openTab(tester, 'Bank Details');

        await tester.tap(find.text('Add Bank Details'));
        await tester.pumpAndSettle();

        final args = fakes.pushed.last.arguments as EmployeeEditArgs;
        expect(args.step, AddEmployeeStep.bank);
      });

      testWidgets('no edit buttons without the right to update', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'update'});

        expect(find.byTooltip('Edit Personal Information'), findsNothing);
        expect(find.byTooltip('Edit Employment'), findsNothing);
      });

      testWidgets('Delete asks first, then removes the employee and leaves', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Delete Employee'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Delete Jane Doe (EMP-001)?'),
          findsOneWidget,
        );

        await tester.tap(_dialogButton('Cancel'));
        await tester.pumpAndSettle();
        expect(fakes.details.deleted, isEmpty);

        // The menu stays open behind the dialog.
        await tester.tap(find.byTooltip('Delete Employee'));
        await tester.pumpAndSettle();
        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.details.deleted, ['EMP-001']);
        expect(find.byType(EmployeeDetailsScreen), findsNothing);
        await settleEmployeeToasts(tester);
      });

      testWidgets('a refused delete keeps the page', (tester) async {
        final fakes = EmployeeFakes();
        fakes.details.deleteError = employeeError('Employee is in use');
        await _openDetails(tester, fakes: fakes);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Delete Employee'));
        await tester.pumpAndSettle();
        await tester.tap(_dialogButton('Delete'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(find.byType(EmployeeDetailsScreen), findsOneWidget);
        await settleEmployeeToasts(tester);
      });

      testWidgets('Export Payroll saves the month\'s statement', (
        tester,
      ) async {
        final fakes = await _openDetails(tester);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Export Payroll'));
        await tester.pumpAndSettle();
        expect(find.text('Export Payroll Statement'), findsOneWidget);
        expect(find.text('PDF'), findsOneWidget);
        expect(find.text('Excel'), findsOneWidget);

        await tester.tap(find.text('Excel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export Statement'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final export = fakes.details.exports.single;
        expect(export.companyId, 7);
        expect(export.employeeId, 'EMP-001');
        expect(export.query['file_format'], 'excel');
        expect(find.text('Export Payroll Statement'), findsNothing);
        await settleEmployeeToasts(tester);
      });

      testWidgets('Export Payroll offers only the formats permitted', (
        tester,
      ) async {
        await _openDetails(tester, denied: const {'excel_export'});

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Export Payroll'));
        await tester.pumpAndSettle();

        expect(find.text('PDF'), findsNothing);
        expect(find.text('Excel'), findsNothing);
        expect(find.text('Export Statement'), findsOneWidget);
      });

      testWidgets('Attendance Reports opens the same sheet as Attendance', (
        tester,
      ) async {
        await _openDetails(tester);
        // The report tiles are fixed-ratio cells: the wide test font needs room.
        tester.view.physicalSize = const Size(1000, 4000);
        await tester.pumpAndSettle();

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Attendance Reports'));
        await tester.pumpAndSettle();

        expect(find.text('Select Report Type'), findsOneWidget);
        expect(find.text('Jane Doe'), findsWidgets);
        expect(find.byType(DateSelectionField), findsOneWidget);
        expect(find.text('Daily Report'), findsOneWidget);
        expect(find.text('Weekly Report'), findsOneWidget);
        expect(find.text('Monthly Report'), findsOneWidget);
        expect(find.text('Custom Range'), findsOneWidget);
      });
    });
  });

  group('the employee\'s attendance reports', () {
    testWidgets('are downloaded through the employee router\'s repository', (
      tester,
    ) async {
      final fakes = EmployeeFakes();
      await tester.pumpWidget(
        const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
      );
      final controller = EmployeeAttendanceReportController(
        repository: fakes.reports,
        reportCompanyId: 7,
        reportCompanyName: 'Acme Ltd',
        canExportPdf: true,
        canExportExcel: false,
      );

      await controller.downloadReport(
        type: AttendanceRecordType.dailyPdf,
        companyId: 7,
        employeeId: 'EMP-001',
        date: DateTime(2026, 10, 1),
      );

      expect(fakes.reports.downloads.single, (
        type: AttendanceRecordType.dailyPdf,
        companyId: 7,
        employeeId: 'EMP-001',
      ));
      expect(controller.isDownloadingReport, isFalse);
      expect(controller.canExportExcel, isFalse);
      await settleEmployeeToasts(tester);
      controller.dispose();
    });
  });
}
