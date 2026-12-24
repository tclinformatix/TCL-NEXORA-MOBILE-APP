import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_working_location_transfer_details_screen.dart';
import 'package:nexora/screens/employees/employee_working_location_transfer_management_screen.dart';
import 'package:nexora/screens/employees/my_working_location_transfer_request_details_screen.dart';
import 'package:nexora/screens/employees/my_working_location_transfer_requests_screen.dart';
import 'package:nexora/screens/employees/working_location_transfer_details_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/working_location_transfer_fixtures.dart';

const _hrFeature = 'employee-working-location-transfer-management';
const _selfFeature = 'employee-working-location-transfer-request';

const _hrDetails = EmployeeWorkingLocationTransferDetailsScreen(
  args: WorkingLocationTransferDetailsArgs(transferId: 1, companyId: 7),
);

Future<void> _create(WidgetTester tester) async {
  await tester.tap(find.text('Create Transfer'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// Taps create and lets a toast it raises show: a toast cannot be asserted after
/// `pumpAndSettle`, which only returns once it has closed.
Future<void> _createAndWatchToast(WidgetTester tester) async {
  await tester.tap(find.text('Create Transfer'));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// HR's FAB holds model history as well as create, so create is behind it.
Future<void> _openHrCreate(WidgetTester tester) async {
  await expandTransferFab(tester);
  await tester.tap(find.byTooltip('New Transfer Request'));
  await tester.pumpAndSettle();
}

void main() {
  group('my working location transfers', () {
    testWidgets('lists the signed-in employee\'s transfers as cards', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
      );

      expect(find.text('My Working Location Transfers'), findsOneWidget);
      // Each card shows where the employee moves from and to.
      expect(find.text('From'), findsNWidgets(2));
      expect(find.text('To'), findsNWidgets(2));
      expect(find.text('Head Office'), findsNWidgets(2));
      expect(find.text('Annex'), findsNWidgets(2));
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      // Whose transfer it is would be redundant on a self-service card.
      expect(find.text('Jane Doe (EMP-001)'), findsNothing);
    });

    testWidgets('asks for the list unscoped: no company, no employee', (
      tester,
    ) async {
      final fakes = await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
      );

      final query = fakes.my.listQueries.single;
      expect(query['company_id'], isNull);
      expect(query['employee_id'], isNull);
      expect(query['page'], 1);
      expect(query['page_size'], 30);
    });

    testWidgets('has no search field, since the endpoint cannot search', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
      );

      expect(find.byType(CustomTextFormField), findsNothing);
      expect(find.byTooltip('Transfer Filters'), findsOneWidget);
    });

    testWidgets('opens a transfer by its id', (tester) async {
      final fakes = await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
      );

      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();

      expect(
        fakes.pushed.last.name,
        AppRoutes.myWorkingLocationTransferRequestDetails,
      );
      expect(fakes.pushed.last.arguments, 2);
    });

    testWidgets('an empty list says so and offers to create', (tester) async {
      final fakes = TransferFakes()..my.transfers = [];
      await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
        fakes: fakes,
      );

      expect(find.text('No Working Location Transfers'), findsOneWidget);
      expect(find.text('New Transfer Request'), findsOneWidget);
    });

    testWidgets('a list error is shown with a retry', (tester) async {
      final fakes = TransferFakes()
        ..my.listError = transferError('The list is unavailable');
      await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
        fakes: fakes,
      );

      expect(find.text('The list is unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('without the view permission it shows the no-permission view', (
      tester,
    ) async {
      final fakes = await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
        denied: {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.my.listQueries, isEmpty);
    });

    testWidgets('without the create permission there is no create button', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const MyWorkingLocationTransferRequestsScreen(),
        denied: {'create'},
      );

      expect(find.byTooltip('New Transfer Request'), findsNothing);
    });

    group('create', () {
      testWidgets('sends the destination, date and reason, then opens it', (
        tester,
      ) async {
        final fakes = await openTransfers(
          tester,
          const MyWorkingLocationTransferRequestsScreen(),
        );

        await tester.tap(find.byTooltip('New Transfer Request'));
        await tester.pumpAndSettle();
        expect(find.text('New Working Location Transfer'), findsOneWidget);

        await pickTransfer(
          tester,
          'Select Destination Location',
          'Annex (AN-02)',
        );
        await tester.enterText(
          transferField('Reason & Justification'),
          '  Closer to the project site ',
        );
        await _create(tester);

        final data = fakes.my.created.single;
        expect(data.transferredLocationId, 2);
        expect(data.reason, 'Closer to the project site');
        expect(data.employeeId, isNull);
        final now = DateTime.now();
        expect(data.transferDate, DateTime(now.year, now.month, now.day));
        expect(
          fakes.pushed.last.name,
          AppRoutes.myWorkingLocationTransferRequestDetails,
        );
        expect(fakes.pushed.last.arguments, 99);
        await settleTransferToasts(tester);
      });

      testWidgets('lists the locations of the employee\'s company', (
        tester,
      ) async {
        final fakes = await openTransfers(
          tester,
          const MyWorkingLocationTransferRequestsScreen(),
        );

        await tester.tap(find.byTooltip('New Transfer Request'));
        await tester.pumpAndSettle();

        expect(fakes.my.locationQueries.last['company_id'], 7);
      });

      testWidgets('asks for a destination and a reason before sending', (
        tester,
      ) async {
        final fakes = await openTransfers(
          tester,
          const MyWorkingLocationTransferRequestsScreen(),
        );
        await tester.tap(find.byTooltip('New Transfer Request'));
        await tester.pumpAndSettle();

        await _createAndWatchToast(tester);
        expect(
          find.text('Please select the destination working location'),
          findsOneWidget,
        );
        expect(fakes.my.created, isEmpty);
        await settleTransferToasts(tester);

        await pickTransfer(
          tester,
          'Select Destination Location',
          'Depot (DP-03)',
        );
        await _createAndWatchToast(tester);
        expect(
          find.text('Please give the reason for the transfer'),
          findsOneWidget,
        );
        expect(fakes.my.created, isEmpty);
        await settleTransferToasts(tester);
      });

      testWidgets('a refusal is toasted and the form keeps what was typed', (
        tester,
      ) async {
        final fakes = TransferFakes()
          ..my.mutationError = transferError(
            'A working location transfer request already exists in Draft status.',
          );
        await openTransfers(
          tester,
          const MyWorkingLocationTransferRequestsScreen(),
          fakes: fakes,
        );
        await tester.tap(find.byTooltip('New Transfer Request'));
        await tester.pumpAndSettle();
        await pickTransfer(
          tester,
          'Select Destination Location',
          'Annex (AN-02)',
        );
        await tester.enterText(transferField('Reason & Justification'), 'Why');

        await tester.tap(find.text('Create Transfer'));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(
          find.text(
            'A working location transfer request already exists in Draft status.',
          ),
          findsOneWidget,
        );
        expect(fakes.pushed, isEmpty);
        await settleTransferToasts(tester);

        // Still open with the destination and reason, so a retry needs no
        // retyping.
        expect(find.text('Create Transfer'), findsOneWidget);
        expect(find.text('Annex (AN-02)'), findsOneWidget);
        expect(find.text('Why'), findsOneWidget);
        fakes.my.mutationError = null;
        await _create(tester);

        expect(fakes.pushed, hasLength(1));
        expect(find.text('Create Transfer'), findsNothing);
        await settleTransferToasts(tester);
      });
    });
  });

  group('employee working location transfer management', () {
    testWidgets('lists every employee\'s transfers, with whose they are', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      expect(find.text('Jane Doe (EMP-001)'), findsNWidgets(2));
      expect(find.text('Cook • Kitchen'), findsNWidgets(2));
    });

    testWidgets('scopes the list on the first company', (tester) async {
      final fakes = await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      expect(fakes.employee.listQueries.single['company_id'], 7);
      expect(find.text('Alpha Foods'), findsOneWidget);
    });

    testWidgets('has a search field that searches by name or ID', (
      tester,
    ) async {
      final fakes = await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      await tester.enterText(find.byType(TextField).first, 'jane');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(fakes.employee.listQueries.last['search'], 'jane');
    });

    testWidgets('opens a transfer with its company', (tester) async {
      final fakes = await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();

      expect(
        fakes.pushed.last.name,
        AppRoutes.employeeWorkingLocationTransferDetails,
      );
      final args =
          fakes.pushed.last.arguments as WorkingLocationTransferDetailsArgs;
      expect(args.transferId, 2);
      expect(args.companyId, 7);
    });

    testWidgets('a card\'s menu opens that transfer\'s audit history', (
      tester,
    ) async {
      final fakes = await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      await tester.tap(
        find.byWidgetPredicate((w) => w is PopupMenuButton).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(fakes.employee.historyRequests, ['2']);
    });

    testWidgets('without audit-view the card has no history menu', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
        deniedPairs: {'$_hrFeature|audit-view'},
      );

      expect(find.byWidgetPredicate((w) => w is PopupMenuButton), findsNothing);
    });

    testWidgets('model history sits next to create with audit-view-model', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
      );

      await expandTransferFab(tester);
      expect(find.byTooltip('View Transfer Audit History'), findsOneWidget);
      expect(find.byTooltip('New Transfer Request'), findsOneWidget);
    });

    testWidgets('without audit-view-model create is a lone button', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
        deniedPairs: {'$_hrFeature|audit-view-model'},
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('New Transfer Request'), findsOneWidget);
    });

    testWidgets('the HR page is gated on its own view permission', (
      tester,
    ) async {
      await openTransfers(
        tester,
        const EmployeeWorkingLocationTransferManagementScreen(),
        deniedPairs: {'$_hrFeature|view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
    });

    group('create', () {
      testWidgets('files the transfer for the picked employee', (tester) async {
        final fakes = await openTransfers(
          tester,
          const EmployeeWorkingLocationTransferManagementScreen(),
        );

        await _openHrCreate(tester);
        await pickTransfer(tester, 'Select Employee', 'John Roe (EMP-002)');
        await pickTransfer(
          tester,
          'Select Destination Location',
          'Depot (DP-03)',
        );
        await tester.enterText(
          transferField('Reason & Justification'),
          'Site reopened',
        );
        await _create(tester);

        final data = fakes.employee.created.single;
        expect(data.employeeId, 'EMP-002');
        expect(data.transferredLocationId, 3);
        expect(data.reason, 'Site reopened');
        final args =
            fakes.pushed.last.arguments as WorkingLocationTransferDetailsArgs;
        expect(args.transferId, 99);
        expect(args.companyId, 7);
        await settleTransferToasts(tester);
      });

      testWidgets('needs an employee first', (tester) async {
        final fakes = await openTransfers(
          tester,
          const EmployeeWorkingLocationTransferManagementScreen(),
        );
        await _openHrCreate(tester);

        await _createAndWatchToast(tester);

        expect(find.text('Please select an employee'), findsOneWidget);
        expect(fakes.employee.created, isEmpty);
        await settleTransferToasts(tester);
      });

      testWidgets('shows the company it files under, read-only', (
        tester,
      ) async {
        await openTransfers(
          tester,
          const EmployeeWorkingLocationTransferManagementScreen(),
        );
        await _openHrCreate(tester);

        expect(find.text('Alpha Foods'), findsWidgets);
      });
    });
  });

  group('my transfer details', () {
    testWidgets('a draft offers cancel, submit and edit', (tester) async {
      await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
      );

      expect(find.text('Transfer #1'), findsOneWidget);
      expect(find.text('Head Office (HQ-01)'), findsOneWidget);
      expect(find.text('Annex (AN-02)'), findsOneWidget);
      expect(find.text('Closer to the project site'), findsOneWidget);
      // Whose transfer it is would be redundant on the employee's own page.
      expect(find.text('Employee ID'), findsNothing);

      await expandTransferFab(tester);
      expect(find.byTooltip('Cancel Transfer'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
      expect(find.byTooltip('Edit Transfer'), findsOneWidget);
      expect(find.byTooltip('View Audit History'), findsNothing);
    });

    testWidgets('a submitted transfer offers nothing to do', (tester) async {
      final fakes = TransferFakes()
        ..my.detail = transferDetail(status: 'Pending');
      await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
        fakes: fakes,
      );

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a permission the user lacks hides its action', (tester) async {
      await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
        deniedPairs: {'$_selfFeature|update'},
      );

      await expandTransferFab(tester);
      expect(find.byTooltip('Edit Transfer'), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
    });

    testWidgets('submit asks first, then submits', (tester) async {
      final fakes = await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
      );

      await expandTransferFab(tester);
      await tester.tap(find.byTooltip('Submit for Approval'));
      await tester.pumpAndSettle();
      expect(fakes.my.submitted, isEmpty);

      await tester.tap(transferDialogButton('Submit'));
      await tester.pumpAndSettle();

      expect(fakes.my.submitted, [1]);
      await settleTransferToasts(tester);
    });

    testWidgets('cancel asks first, then cancels', (tester) async {
      final fakes = await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
      );

      await expandTransferFab(tester);
      await tester.tap(find.byTooltip('Cancel Transfer'));
      await tester.pumpAndSettle();
      expect(fakes.my.cancelled, isEmpty);

      await tester.tap(transferDialogButton('Cancel Transfer'));
      await tester.pumpAndSettle();

      expect(fakes.my.cancelled, [1]);
      await settleTransferToasts(tester);
    });

    testWidgets('edit prefills the transfer and saves a change', (
      tester,
    ) async {
      final fakes = await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
      );

      await expandTransferFab(tester);
      await tester.tap(find.byTooltip('Edit Transfer'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Working Location Transfer'), findsOneWidget);
      // Where the employee works now is shown, and fixed.
      expect(find.text('Current Location'), findsWidgets);
      final reason = tester.widget<TextField>(
        transferField('Reason & Justification'),
      );
      expect(reason.controller!.text, 'Closer to the project site');

      await tester.enterText(
        transferField('Reason & Justification'),
        'A better reason',
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final (id, data) = fakes.my.updated.single;
      expect(id, 1);
      expect(data.reason, 'A better reason');
      expect(data.transferredLocationId, 2);
      expect(data.employeeId, isNull);
      // The company came from the user's own, since the list was never loaded.
      expect(fakes.my.locationQueries.last['company_id'], 7);
      await settleTransferToasts(tester);
    });

    testWidgets('a detail error is shown with a retry', (tester) async {
      final fakes = TransferFakes()
        ..my.detailError = transferError('Permission Denied');
      await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
        fakes: fakes,
      );

      expect(find.text('Permission Denied'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('without the view permission it shows the no-permission view', (
      tester,
    ) async {
      final fakes = await openTransferDetails(
        tester,
        const MyWorkingLocationTransferRequestDetailsScreen(transferId: 1),
        denied: {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.my.detailRequests, isEmpty);
    });
  });

  group('employee transfer details (HR)', () {
    testWidgets('shows whose transfer it is and who filed it', (tester) async {
      await openTransferDetails(tester, _hrDetails);

      expect(find.text('Employee ID'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('Initiated By'), findsOneWidget);
    });

    testWidgets('adds the audit history next to the draft actions', (
      tester,
    ) async {
      await openTransferDetails(tester, _hrDetails);

      await expandTransferFab(tester);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      expect(find.byTooltip('Cancel Transfer'), findsOneWidget);
    });

    testWidgets('HR may still cancel a pending transfer', (tester) async {
      final fakes = TransferFakes()
        ..employee.detail = transferDetail(status: 'Pending', canCancel: true);
      await openTransferDetails(tester, _hrDetails, fakes: fakes);

      await expandTransferFab(tester);
      expect(find.byTooltip('Cancel Transfer'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsNothing);
      expect(find.byTooltip('Edit Transfer'), findsNothing);
    });

    testWidgets('edit lists the locations of the company the list showed', (
      tester,
    ) async {
      final fakes = await openTransferDetails(tester, _hrDetails);

      await expandTransferFab(tester);
      await tester.tap(find.byTooltip('Edit Transfer'));
      await tester.pumpAndSettle();

      expect(fakes.employee.locationQueries.last['company_id'], 7);
      // The employee is whose it is, not something to pick again.
      expect(find.text('Select Employee'), findsNothing);
      expect(find.text('Employee'), findsWidgets);
    });

    testWidgets('edit saves without an employee in the payload', (
      tester,
    ) async {
      final fakes = await openTransferDetails(tester, _hrDetails);

      await expandTransferFab(tester);
      await tester.tap(find.byTooltip('Edit Transfer'));
      await tester.pumpAndSettle();
      await pickTransfer(tester, 'Annex (AN-02)', 'Depot (DP-03)');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final (_, data) = fakes.employee.updated.single;
      expect(data.transferredLocationId, 3);
      expect(data.employeeId, isNull);
      await settleTransferToasts(tester);
    });
  });
}
