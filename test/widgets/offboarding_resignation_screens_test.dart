import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/offboarding/employee_resignation_details_screen.dart';
import 'package:nexora/screens/offboarding/employee_resignation_management_screen.dart';
import 'package:nexora/screens/offboarding/modals/resignation_form_modal.dart';
import 'package:nexora/screens/offboarding/my_resignation_request_details_screen.dart';
import 'package:nexora/screens/offboarding/my_resignation_requests_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/offboarding_app.dart';
import '../helpers/offboarding_fixtures.dart';

const _onlyCreate = {'audit-view-model'};

Future<void> _create(WidgetTester tester) async {
  await tester.tap(find.text('Create Request'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

void main() {
  group('my resignation requests', () {
    testWidgets('lists the signed-in employee\'s requests as cards', (
      tester,
    ) async {
      await openOffboarding(tester, const MyResignationRequestsScreen());

      expect(find.text('My Resignation Requests'), findsOneWidget);
      expect(find.text('Better Opportunity'), findsOneWidget);
      expect(find.text('Personal Reasons'), findsOneWidget);
      expect(find.text('Draft'), findsNWidgets(2));
      // Whose request it is would be redundant on a self-service card.
      expect(find.text('Jane Doe (EMP-001)'), findsNothing);
    });

    testWidgets('asks for the list unscoped: no company, no employee', (
      tester,
    ) async {
      final fakes = await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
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
      await openOffboarding(tester, const MyResignationRequestsScreen());

      expect(find.byType(CustomTextFormField), findsNothing);
      expect(find.byTooltip('Resignation Filters'), findsOneWidget);
    });

    testWidgets('says so when there are none', (tester) async {
      await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()..resignations = [],
        ),
      );

      expect(find.text('No Resignation Requests'), findsOneWidget);
      expect(
        find.text('You have not filed any resignation requests yet.'),
        findsOneWidget,
      );
      expect(find.text('New Resignation Request'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()
            ..listError = offboardingError('The server is down'),
        ),
      );

      expect(find.text('The server is down'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Better Opportunity'), findsNothing);
      expect(fakes.my.listQueries, isEmpty);
    });

    testWidgets('without create permission there is no create button', (
      tester,
    ) async {
      await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        denied: const {'create'},
      );

      expect(find.byTooltip('New Resignation Request'), findsNothing);
      expect(find.text('Better Opportunity'), findsOneWidget);
    });

    testWidgets('an account with no company cannot file one', (tester) async {
      await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()..companies = const [],
        ),
      );

      expect(find.byTooltip('New Resignation Request'), findsNothing);
      expect(find.text('Better Opportunity'), findsOneWidget);
    });

    testWidgets('tapping a card opens that request', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
      );

      await tester.tap(find.text('Better Opportunity'));
      await tester.pumpAndSettle();

      expect(fakes.pushed.last.name, AppRoutes.myResignationRequestDetails);
      expect(fakes.pushed.last.arguments, 2);
    });

    testWidgets('the status filter is sent to the server', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
      );

      await openOffboardingFilters(tester, 'Resignation Filters');
      await pickOffboarding(tester, 'All Statuses', 'Pending');

      expect(fakes.my.listQueries.last['status'], 'pending');
      expect(fakes.my.listQueries.last['page'], 1);
    });

    testWidgets('a filter that matches nothing says so', (tester) async {
      final fakes = OffboardingFakes();
      await openOffboarding(
        tester,
        const MyResignationRequestsScreen(),
        fakes: fakes,
      );
      fakes.my.resignations = [];

      await openOffboardingFilters(tester, 'Resignation Filters');
      await pickOffboarding(tester, 'All Statuses', 'Approved');

      expect(find.text('No Results Found'), findsOneWidget);
    });

    group('create', () {
      testWidgets('sends the reason and the first policy, then opens it', (
        tester,
      ) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        expect(find.text('New Resignation Request'), findsOneWidget);
        // The first policy is picked for you, and its days come with it.
        expect(find.text('Standard (30 Days)'), findsOneWidget);

        await pickOffboarding(tester, 'Select Reason', 'Better Opportunity');
        await _create(tester);

        final data = fakes.my.created.single;
        expect(data.reason, 'better_opportunity');
        expect(data.policyId, 3);
        expect(data.noticeDays, 30);
        expect(data.employeeId, isNull);
        expect(fakes.pushed.last.name, AppRoutes.myResignationRequestDetails);
        expect(fakes.pushed.last.arguments, 101);
        await settleOffboardingToasts(tester);
      });

      testWidgets('the policy asked for is the employee\'s company\'s', (
        tester,
      ) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();

        expect(fakes.my.policyQueries.last['company_id'], 7);
      });

      testWidgets('the notice length is the policy\'s, read-only', (
        tester,
      ) async {
        await openOffboarding(tester, const MyResignationRequestsScreen());

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();

        final days = tester.widget<TextField>(
          offboardingField('Notice Period (Days) — set by the policy'),
        );
        expect(days.readOnly, isTrue);
        expect(days.controller?.text, '30');
      });

      testWidgets('nothing is sent without a reason', (tester) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        await _create(tester);

        expect(fakes.my.created, isEmpty);
        expect(find.byType(ResignationFormModal), findsOneWidget);
        await settleOffboardingToasts(tester);
      });

      testWidgets('the reason "Other" needs its details', (tester) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );
        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        await pickOffboarding(tester, 'Select Reason', 'Other');

        await _create(tester);
        expect(fakes.my.created, isEmpty);
        await settleOffboardingToasts(tester);

        await tester.enterText(
          offboardingField('Reason Details'),
          'Family matters',
        );
        await _create(tester);

        expect(fakes.my.created.single.reason, 'other');
        expect(fakes.my.created.single.reasonDetails, 'Family matters');
        await settleOffboardingToasts(tester);
      });

      testWidgets('a policy in lieu of notice asks for its amount', (
        tester,
      ) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );
        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        expect(offboardingField('Payment In Lieu Amount (৳)'), findsNothing);

        await pickOffboarding(tester, 'Select Reason', 'Personal Reasons');
        await pickOffboarding(
          tester,
          'Standard (30 Days)',
          'Payment in Lieu (15 Days)',
        );
        expect(offboardingField('Payment In Lieu Amount (৳)'), findsOneWidget);

        await _create(tester);
        expect(fakes.my.created, isEmpty);
        await settleOffboardingToasts(tester);

        await tester.enterText(
          offboardingField('Payment In Lieu Amount (৳)'),
          '2500',
        );
        await _create(tester);

        final data = fakes.my.created.single;
        expect(data.policyId, 4);
        expect(data.noticeDays, 15);
        expect(data.paymentInLieu, 2500);
        await settleOffboardingToasts(tester);
      });

      testWidgets('a refused create keeps the form and what was picked', (
        tester,
      ) async {
        final fakes = await openOffboarding(
          tester,
          const MyResignationRequestsScreen(),
        );
        fakes.my.mutationError = offboardingError('You already have one open');
        final pushedBefore = fakes.pushed.length;

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        await pickOffboarding(tester, 'Select Reason', 'Personal Reasons');
        final picked = find.text('Personal Reasons').evaluate().length;
        await _create(tester);

        expect(fakes.my.created, isEmpty);
        expect(fakes.pushed.length, pushedBefore);
        await settleOffboardingToasts(tester);

        // The form is still open with the reason picked, so a retry needs no
        // retyping.
        expect(find.text('Create Request'), findsOneWidget);
        expect(find.text('Personal Reasons'), findsNWidgets(picked));
        fakes.my.mutationError = null;
        await _create(tester);

        expect(fakes.my.created, hasLength(1));
        expect(fakes.pushed.length, pushedBefore + 1);
        expect(find.text('Create Request'), findsNothing);
        await settleOffboardingToasts(tester);
      });
    });
  });

  group('employee resignation management', () {
    testWidgets('lists every employee\'s requests with who filed them', (
      tester,
    ) async {
      await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      expect(find.text('Employee Resignation Management'), findsOneWidget);
      // The company the list is showing.
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Jane Doe (EMP-001)'), findsNWidgets(2));
      expect(find.text('Cook • Kitchen'), findsNWidgets(2));
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      final query = fakes.employee.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['employee_id'], isNull);
      expect(query['status'], isNull);
      expect(query['page_size'], 30);
    });

    testWidgets('a request HR filed is marked', (tester) async {
      await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
        fakes: OffboardingFakes(
          employee: FakeEmployeeResignationRepository()
            ..resignations = [resignationItem(id: 1, createdByHr: true)],
        ),
      );

      expect(find.text('Filed by HR'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.employee.listQueries, isEmpty);
    });

    testWidgets('search is debounced and sent', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      await tester.enterText(find.byType(TextField).first, 'jane');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(fakes.employee.listQueries.last['search'], 'jane');
    });

    testWidgets('the company switch asks for the other company\'s list', (
      tester,
    ) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      await openOffboardingFilters(tester, 'Resignation Filters');
      await pickOffboarding(tester, 'Tanvir Constructions', 'Tanvir Textiles');

      expect(fakes.employee.listQueries.last['company_id'], 8);
      expect(fakes.employee.employeeQueries.last['company_id'], 8);
      expect(fakes.employee.policyQueries.last['company_id'], 8);
    });

    testWidgets('reason and status filters are sent', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      await openOffboardingFilters(tester, 'Resignation Filters');
      await pickOffboarding(tester, 'All Reasons', 'Other');
      await pickOffboarding(tester, 'All Statuses', 'Draft');

      final last = fakes.employee.listQueries.last;
      expect(last['reason'], 'other');
      expect(last['status'], 'draft');
    });

    testWidgets('the employee filter is sent', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      await openOffboardingFilters(tester, 'Resignation Filters');
      await pickOffboarding(tester, 'All Employees', 'John Roe (EMP-002)');

      expect(fakes.employee.listQueries.last['employee_id'], 'EMP-002');
    });

    testWidgets('the card menu has the request\'s history', (tester) async {
      final fakes = await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      await tester.tap(offboardingMenuButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('View History'), findsOneWidget);

      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(find.text('Resignation History'), findsOneWidget);
      expect(fakes.employee.historyRequests, [2]);
    });

    testWidgets('has no card menu without the audit permission', (
      tester,
    ) async {
      await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
        denied: const {'audit-view'},
      );

      expect(offboardingMenuButtons, findsNothing);
    });

    testWidgets('the model history sits next to create', (tester) async {
      await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
      );

      expect(find.byType(ExpandableFab), findsOneWidget);
      await expandOffboardingFab(tester);
      expect(find.byTooltip('View Resignation Audit History'), findsOneWidget);
      expect(find.byTooltip('New Resignation Request'), findsOneWidget);
    });

    testWidgets('without it create is the one button', (tester) async {
      await openOffboarding(
        tester,
        const EmployeeResignationManagementScreen(),
        denied: _onlyCreate,
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('New Resignation Request'), findsOneWidget);
    });

    group('create', () {
      testWidgets('files it for the picked employee, then opens it', (
        tester,
      ) async {
        final fakes = await openOffboarding(
          tester,
          const EmployeeResignationManagementScreen(),
          denied: _onlyCreate,
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        // The company the form files under is shown, and fixed.
        expect(find.text('Tanvir Constructions'), findsWidgets);

        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
        await pickOffboarding(tester, 'Select Reason', 'Personal Reasons');
        await _create(tester);

        final data = fakes.employee.created.single;
        expect(data.employeeId, 'EMP-001');
        expect(data.reason, 'personal_reasons');
        expect(fakes.employee.employeeQueries.last['company_id'], 7);
        expect(fakes.pushed.last.name, AppRoutes.employeeResignationDetails);
        expect(fakes.pushed.last.arguments, 101);
        await settleOffboardingToasts(tester);
      });

      testWidgets('HR may agree another notice length', (tester) async {
        final fakes = await openOffboarding(
          tester,
          const EmployeeResignationManagementScreen(),
          denied: _onlyCreate,
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        final days = tester.widget<TextField>(
          offboardingField('Notice Period (Days)'),
        );
        expect(days.readOnly, isFalse);

        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
        await pickOffboarding(tester, 'Select Reason', 'Personal Reasons');
        await tester.enterText(offboardingField('Notice Period (Days)'), '10');
        await _create(tester);

        expect(fakes.employee.created.single.noticeDays, 10);
        await settleOffboardingToasts(tester);
      });

      testWidgets('nothing is sent without an employee', (tester) async {
        final fakes = await openOffboarding(
          tester,
          const EmployeeResignationManagementScreen(),
          denied: _onlyCreate,
        );

        await tester.tap(find.byTooltip('New Resignation Request'));
        await tester.pumpAndSettle();
        await pickOffboarding(tester, 'Select Reason', 'Personal Reasons');
        await _create(tester);

        expect(fakes.employee.created, isEmpty);
        expect(find.byType(ResignationFormModal), findsOneWidget);
        await settleOffboardingToasts(tester);
      });
    });
  });

  group('my resignation details', () {
    testWidgets('shows the request and what can be done with a draft', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
      );

      expect(find.text('Resignation #1'), findsOneWidget);
      expect(find.text('Personal Reasons'), findsWidgets);
      expect(find.text('Moving to another city'), findsOneWidget);
      expect(find.text('Happy to hand over'), findsOneWidget);
      expect(find.text('No document attached.'), findsOneWidget);
      // Whose it is would be redundant on the employee's own page.
      expect(find.text('Employee ID'), findsNothing);
      expect(find.byType(ExpandableFab), findsOneWidget);
    });

    testWidgets('the notice figures are laid out', (tester) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
      );

      expect(find.text('Notice Period Policy'), findsOneWidget);
      expect(find.text('30 Days'), findsNWidgets(2));
      expect(find.text('24 Nov 2026'), findsOneWidget);
      // The exit date is the day after the last working day.
      expect(find.text('Becomes Resigned On'), findsOneWidget);
      expect(find.text('25 Nov 2026'), findsOneWidget);
      expect(find.text('Employee'), findsOneWidget);
    });

    testWidgets('the payment in lieu shows whenever there is one', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()
            ..detail = resignationDetail(payment: '2500.00'),
        ),
      );

      expect(find.text('Payment In Lieu'), findsOneWidget);
      expect(find.text('৳2,500.00'), findsOneWidget);
    });

    testWidgets('no payment, no row', (tester) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
      );

      expect(find.text('Payment In Lieu'), findsNothing);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()
            ..detailError = offboardingError('Not found', statusCode: 404),
        ),
      );

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.my.detailRequests, isEmpty);
    });

    testWidgets('a request in approval can no longer be changed', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
        fakes: OffboardingFakes(
          my: FakeMyResignationRepository()
            ..detail = resignationDetail(
              status: 'pending',
              canEdit: false,
              canCancel: false,
              canSubmit: false,
            ),
        ),
      );

      expect(find.text('Pending'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('each action needs its permission and the flag', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const MyResignationRequestDetailsScreen(resignationId: 1),
        denied: const {'cancel', 'update'},
      );

      // Only submit is left, so the lone button is the plain FAB.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
      expect(find.byTooltip('Cancel Request'), findsNothing);
      expect(find.byTooltip('Edit Request'), findsNothing);
    });

    group('workflow', () {
      testWidgets('submit asks first, then submits and moves the status on', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        expect(find.text('Submit Resignation Request'), findsOneWidget);
        expect(fakes.my.submitted, isEmpty);

        await tester.tap(offboardingDialogButton('Submit'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.my.submitted, [1]);
        expect(find.text('Pending'), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);
        // The list behind it is told, so it is not stale when you go back.
        expect(fakes.my.listQueries, isNotEmpty);
        await settleOffboardingToasts(tester);
      });

      testWidgets('backing out of the confirmation submits nothing', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(fakes.my.submitted, isEmpty);
      });

      testWidgets('cancel names the request, asks first, then cancels', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Cancel Request'));
        await tester.pumpAndSettle();
        expect(find.text('Cancel Resignation Request'), findsOneWidget);
        expect(fakes.my.cancelled, isEmpty);

        await tester.tap(offboardingDialogButton('Cancel Request'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.my.cancelled, [1]);
        expect(find.text('Cancelled'), findsOneWidget);
        await settleOffboardingToasts(tester);
      });

      testWidgets('a refused submit says why and re-reads the request', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );
        fakes.my.mutationError = offboardingError('Already submitted');
        final reads = fakes.my.detailRequests.length;

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        await tester.tap(offboardingDialogButton('Submit'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.my.submitted, isEmpty);
        expect(fakes.my.detailRequests.length, reads + 1);
        await settleOffboardingToasts(tester);
      });
    });

    group('edit', () {
      testWidgets('starts from the request and sends what changed', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Request'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Resignation Request'), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);

        await tester.enterText(
          offboardingField('Reason Details'),
          'A better offer',
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final (id, data) = fakes.my.updated.single;
        expect(id, 1);
        expect(data.reason, 'personal_reasons');
        expect(data.reasonDetails, 'A better offer');
        expect(data.policyId, 3);
        // The start date it already had is kept, though it is now in the past.
        expect(data.startDate, DateTime(2026, 10, 25));
        await settleOffboardingToasts(tester);
      });

      testWidgets('the policy asked for is the request\'s company\'s', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Request'));
        await tester.pumpAndSettle();

        // The details answer's company, not the employee's first.
        expect(fakes.my.policyQueries.last['company_id'], 7);
      });

      testWidgets('reasons that cannot load keep the form closed', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          const MyResignationRequestDetailsScreen(resignationId: 1),
        );
        fakes.my.utilsError = offboardingError('No reasons for you');

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Request'));
        await tester.pumpAndSettle();

        expect(find.byType(ResignationFormModal), findsNothing);
        await settleOffboardingToasts(tester);
      });
    });
  });

  group('employee resignation details', () {
    testWidgets('shows whose request it is', (tester) async {
      await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
      );

      expect(find.text('Resignation #1'), findsOneWidget);
      expect(find.text('Employee ID'), findsOneWidget);
      expect(find.text('EMP-001'), findsOneWidget);
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Cook'), findsOneWidget);
    });

    testWidgets('the audit history sits next to the workflow actions', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
      );

      await expandOffboardingFab(tester);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      expect(find.byTooltip('Edit Request'), findsOneWidget);
    });

    testWidgets('opening the history asks for this request\'s', (tester) async {
      final fakes = await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
      );

      await expandOffboardingFab(tester);
      await tester.tap(find.byTooltip('View Audit History'));
      await tester.pumpAndSettle();

      expect(find.text('Resignation History'), findsOneWidget);
      expect(fakes.employee.historyRequests, [1]);
    });

    testWidgets('without the audit permission there is no history', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
        denied: const {'audit-view'},
      );

      await expandOffboardingFab(tester);
      expect(find.byTooltip('View Audit History'), findsNothing);
    });

    testWidgets('HR\'s edit names the employee and lets HR set the days', (
      tester,
    ) async {
      final fakes = await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
      );

      await expandOffboardingFab(tester);
      await tester.tap(find.byTooltip('Edit Request'));
      await tester.pumpAndSettle();
      expect(find.text('Jane Doe (EMP-001)'), findsWidgets);
      expect(
        tester
            .widget<TextField>(offboardingField('Notice Period (Days)'))
            .readOnly,
        isFalse,
      );

      await tester.enterText(offboardingField('Notice Period (Days)'), '0');
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final (id, data) = fakes.employee.updated.single;
      expect(id, 1);
      expect(data.noticeDays, 0);
      // Leaving at once is a real answer, not an empty field.
      expect(data.toFields(isUpdate: true)['actual_notice_period_days'], '0');
      await settleOffboardingToasts(tester);
    });

    testWidgets('update is withheld without the permission', (tester) async {
      await openOffboardingDetails(
        tester,
        const EmployeeResignationDetailsScreen(resignationId: 1),
        deniedPairs: {
          '${PermissionFeature.employeeResignationManagement}|update',
        },
      );

      await expandOffboardingFab(tester);
      expect(find.byTooltip('Edit Request'), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
    });
  });
}
