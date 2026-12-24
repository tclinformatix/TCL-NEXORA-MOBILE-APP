import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/offboarding/termination_models.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/offboarding/employee_termination_details_screen.dart';
import 'package:nexora/screens/offboarding/employee_termination_management_screen.dart';
import 'package:nexora/screens/offboarding/modals/termination_form_modal.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/offboarding_app.dart';
import '../helpers/offboarding_fixtures.dart';

const _onlyCreate = {'audit-view-model'};

Future<void> _create(WidgetTester tester) async {
  await tester.tap(find.text('Create Termination'));
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

Future<void> _openCreateForm(WidgetTester tester) async {
  await tester.tap(find.byTooltip('New Termination'));
  await tester.pumpAndSettle();
}

const Widget _list = EmployeeTerminationManagementScreen();

Widget _details({int id = 1, int? companyId = 7}) =>
    EmployeeTerminationDetailsScreen(terminationId: id, companyId: companyId);

void main() {
  group('employee termination management', () {
    testWidgets('lists the company\'s terminations as cards', (tester) async {
      await openOffboarding(tester, _list);

      expect(find.text('Employee Termination Management'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Termination by Company'), findsNWidgets(2));
      expect(find.text('Jane Doe (EMP-001)'), findsNWidgets(2));
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(
        find.textContaining('Performance Issues', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('HR Department', findRichText: true),
        findsNWidgets(2),
      );
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final fakes = await openOffboarding(tester, _list);

      final query = fakes.termination.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['employee_id'], isNull);
      expect(query['type'], isNull);
      expect(query['status'], isNull);
      expect(query['page_size'], 30);
    });

    testWidgets('says so when there are none, and offers to create', (
      tester,
    ) async {
      await openOffboarding(
        tester,
        _list,
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()..terminations = [],
        ),
      );

      expect(find.text('No Terminations'), findsOneWidget);
      expect(
        find.text('No terminations have been filed for this company.'),
        findsOneWidget,
      );
      expect(find.text('New Termination'), findsOneWidget);
    });

    testWidgets('an account with no company has nothing to list or file', (
      tester,
    ) async {
      final fakes = await openOffboarding(
        tester,
        _list,
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..companies = const [],
        ),
      );

      expect(find.text('No Terminations'), findsOneWidget);
      expect(find.byTooltip('New Termination'), findsNothing);
      expect(fakes.termination.listQueries, isEmpty);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      await openOffboarding(
        tester,
        _list,
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..listError = offboardingError('The server is down'),
        ),
      );

      expect(find.text('The server is down'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final fakes = await openOffboarding(
        tester,
        _list,
        denied: const {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(fakes.termination.listQueries, isEmpty);
    });

    testWidgets('search is debounced and sent', (tester) async {
      final fakes = await openOffboarding(tester, _list);

      await tester.enterText(find.byType(TextField).first, 'jane');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(fakes.termination.listQueries.last['search'], 'jane');
    });

    testWidgets('the company switch asks for the other company\'s list', (
      tester,
    ) async {
      final fakes = await openOffboarding(tester, _list);

      await openOffboardingFilters(tester, 'Termination Filters');
      await pickOffboarding(tester, 'Tanvir Constructions', 'Tanvir Textiles');

      expect(fakes.termination.listQueries.last['company_id'], 8);
      expect(fakes.termination.employeeQueries.last['company_id'], 8);
      expect(fakes.termination.policyQueries.last['company_id'], 8);
    });

    testWidgets('type, reason, initiator and status filters are sent', (
      tester,
    ) async {
      final fakes = await openOffboarding(tester, _list);

      await openOffboardingFilters(tester, 'Termination Filters');
      await pickOffboarding(tester, 'All Types', 'Mutual Agreement');
      await pickOffboarding(tester, 'All Reasons', 'Misconduct');
      await pickOffboarding(tester, 'All Initiators', 'Management');
      await pickOffboarding(tester, 'All Statuses', 'Pending');

      final last = fakes.termination.listQueries.last;
      expect(last['type'], 'mutual_agreement');
      expect(last['reason'], 'misconduct');
      expect(last['initiated_by'], 'management');
      expect(last['status'], 'pending');
    });

    testWidgets('the employee filter is sent', (tester) async {
      final fakes = await openOffboarding(tester, _list);

      await openOffboardingFilters(tester, 'Termination Filters');
      await pickOffboarding(tester, 'All Employees', 'John Roe (EMP-002)');

      expect(fakes.termination.listQueries.last['employee_id'], 'EMP-002');
    });

    testWidgets('tapping a card opens it, with the company it was listed in', (
      tester,
    ) async {
      final fakes = await openOffboarding(tester, _list);

      await tester.tap(find.text('Pending'));
      await tester.pumpAndSettle();

      expect(fakes.pushed.last.name, AppRoutes.employeeTerminationDetails);
      final args = fakes.pushed.last.arguments as TerminationDetailsArgs;
      expect(args.terminationId, 2);
      // A termination's own answer carries no company.
      expect(args.companyId, 7);
    });

    testWidgets('the card menu has the termination\'s history', (tester) async {
      final fakes = await openOffboarding(tester, _list);

      await tester.tap(offboardingMenuButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(find.text('Termination History'), findsOneWidget);
      expect(fakes.termination.historyRequests, [2]);
    });

    testWidgets('has no card menu without the audit permission', (
      tester,
    ) async {
      await openOffboarding(tester, _list, denied: const {'audit-view'});

      expect(offboardingMenuButtons, findsNothing);
    });

    testWidgets('the model history sits next to create', (tester) async {
      await openOffboarding(tester, _list);

      await expandOffboardingFab(tester);

      expect(find.byTooltip('View Termination Audit History'), findsOneWidget);
      expect(find.byTooltip('New Termination'), findsOneWidget);
    });

    testWidgets('without create permission there is no create button', (
      tester,
    ) async {
      await openOffboarding(
        tester,
        _list,
        denied: const {'create', 'audit-view-model'},
      );

      expect(find.byTooltip('New Termination'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    group('create', () {
      testWidgets('starts on the web\'s defaults', (tester) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);

        await _openCreateForm(tester);

        expect(find.text('New Termination'), findsOneWidget);
        expect(find.text('Termination by Company'), findsWidgets);
        expect(find.text('Performance Issues'), findsWidgets);
        expect(find.text('HR Department'), findsWidgets);
        // The first policy, with its days.
        expect(find.text('Standard (30 Days)'), findsOneWidget);
        expect(fakes.termination.policyQueries.last['company_id'], 7);
        expect(fakes.termination.employeeQueries.last['company_id'], 7);
      });

      testWidgets('files it for the picked employee, then opens it', (
        tester,
      ) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);

        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
        await _create(tester);

        final data = fakes.termination.created.single;
        expect(data.employeeId, 'EMP-001');
        expect(data.type, 'termination_by_company');
        expect(data.reason, 'performance_issues');
        expect(data.initiatedBy, 'hr_department');
        expect(data.policyId, 3);
        expect(data.noticeDays, 30);
        expect(data.settlementAmount, isNull);
        expect(data.employeeAgreement, isFalse);
        expect(fakes.pushed.last.name, AppRoutes.employeeTerminationDetails);
        final args = fakes.pushed.last.arguments as TerminationDetailsArgs;
        expect(args.terminationId, 101);
        expect(args.companyId, 7);
        await settleOffboardingToasts(tester);
      });

      testWidgets('nothing is sent without an employee', (tester) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);

        await _openCreateForm(tester);
        await _create(tester);

        expect(fakes.termination.created, isEmpty);
        expect(find.byType(TerminationFormModal), findsOneWidget);
        await settleOffboardingToasts(tester);
      });

      testWidgets('the reason "Other" needs its details', (tester) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);
        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
        await pickOffboarding(tester, 'Performance Issues', 'Other');

        await _create(tester);
        expect(fakes.termination.created, isEmpty);
        await settleOffboardingToasts(tester);

        await tester.enterText(
          offboardingField('Reason Details'),
          'Restructuring',
        );
        await _create(tester);

        final data = fakes.termination.created.single;
        expect(data.reason, 'other');
        expect(data.reasonDetails, 'Restructuring');
        await settleOffboardingToasts(tester);
      });

      testWidgets('more than a year of notice is refused', (tester) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);
        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');

        await tester.enterText(
          offboardingField('Actual Notice Period (Days)'),
          '400',
        );
        await _create(tester);

        expect(fakes.termination.created, isEmpty);
        await settleOffboardingToasts(tester);
      });

      testWidgets('an emptied notice length leaves the policy\'s in force', (
        tester,
      ) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);
        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');

        await tester.enterText(
          offboardingField('Actual Notice Period (Days)'),
          '',
        );
        await _create(tester);

        expect(fakes.termination.created.single.noticeDays, isNull);
        await settleOffboardingToasts(tester);
      });

      testWidgets('the optional amounts and comments are sent when filled', (
        tester,
      ) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);
        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');

        await tester.enterText(
          offboardingField('Payment In Lieu Amount (optional)'),
          '500',
        );
        await tester.enterText(
          offboardingField('Employee Comments (optional)'),
          'Noted',
        );
        await _create(tester);

        final data = fakes.termination.created.single;
        expect(data.paymentInLieu, 500);
        expect(data.employeeComments, 'Noted');
        await settleOffboardingToasts(tester);
      });

      group('a mutual kind', () {
        Future<OffboardingFakes> openMutual(WidgetTester tester) async {
          final fakes = await openOffboarding(
            tester,
            _list,
            denied: _onlyCreate,
          );
          await _openCreateForm(tester);
          await pickOffboarding(
            tester,
            'Select Employee',
            'Jane Doe (EMP-001)',
          );
          await pickOffboarding(
            tester,
            'Termination by Company',
            'Mutual Agreement',
          );
          return fakes;
        }

        testWidgets('asks for a settlement', (tester) async {
          final fakes = await openMutual(tester);
          // The optional label turns into the required one.
          expect(offboardingField('Settlement Amount'), findsOneWidget);
          expect(
            offboardingField('Settlement Amount (optional)'),
            findsNothing,
          );

          await tester.tap(find.byType(CheckboxListTile));
          await tester.pumpAndSettle();
          await _create(tester);

          expect(fakes.termination.created, isEmpty);
          await settleOffboardingToasts(tester);
        });

        testWidgets('asks for the employee\'s agreement', (tester) async {
          final fakes = await openMutual(tester);

          await tester.enterText(
            offboardingField('Settlement Amount'),
            '15000',
          );
          await _create(tester);

          expect(fakes.termination.created, isEmpty);
          await settleOffboardingToasts(tester);
        });

        testWidgets('is filed with both', (tester) async {
          final fakes = await openMutual(tester);

          await tester.enterText(
            offboardingField('Settlement Amount'),
            '15000',
          );
          await tester.tap(find.byType(CheckboxListTile));
          await tester.pumpAndSettle();
          await _create(tester);

          final data = fakes.termination.created.single;
          expect(data.type, 'mutual_agreement');
          expect(data.settlementAmount, 15000);
          expect(data.employeeAgreement, isTrue);
          await settleOffboardingToasts(tester);
        });
      });

      testWidgets('a refused create keeps the form and what was picked', (
        tester,
      ) async {
        final fakes = await openOffboarding(tester, _list, denied: _onlyCreate);
        fakes.termination.mutationError = offboardingError(
          'A resignation is open for this employee',
        );
        final pushedBefore = fakes.pushed.length;

        await _openCreateForm(tester);
        await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
        final picked = find.text('Jane Doe (EMP-001)').evaluate().length;
        await _create(tester);

        expect(fakes.termination.created, isEmpty);
        expect(fakes.pushed.length, pushedBefore);
        await settleOffboardingToasts(tester);

        // Still open with the employee picked, so a retry needs no retyping.
        expect(find.text('Create Termination'), findsOneWidget);
        expect(find.text('Jane Doe (EMP-001)'), findsNWidgets(picked));
        fakes.termination.mutationError = null;
        await _create(tester);

        expect(fakes.termination.created, hasLength(1));
        expect(fakes.pushed.length, pushedBefore + 1);
        expect(find.text('Create Termination'), findsNothing);
        await settleOffboardingToasts(tester);
      });
    });
  });

  group('employee termination details', () {
    testWidgets('shows the termination and whose it is', (tester) async {
      await openOffboardingDetails(tester, _details());

      expect(find.text('Termination #1'), findsOneWidget);
      expect(find.text('Termination by Company'), findsWidgets);
      expect(find.text('Performance Issues'), findsOneWidget);
      expect(find.text('hr.admin'), findsOneWidget);
      expect(find.text('Employee ID'), findsOneWidget);
      expect(find.text('Repeated misses'), findsOneWidget);
      expect(find.text('Noted'), findsOneWidget);
    });

    testWidgets('the dates and the notice are laid out', (tester) async {
      await openOffboardingDetails(tester, _details());

      expect(find.text('24 Nov 2026'), findsOneWidget);
      // "Becomes Terminated On" (the day after the last working day) and the
      // server's "Effective Date" fall on the same day here.
      expect(find.text('25 Nov 2026'), findsNWidgets(2));
      expect(find.text('30 Days'), findsNWidgets(2));
    });

    testWidgets('the money and the agreement are laid out', (tester) async {
      await openOffboardingDetails(tester, _details());

      expect(find.text('Financial & Agreement'), findsOneWidget);
      expect(find.text('Pending Acknowledgment'), findsOneWidget);
      expect(find.text('No document attached.'), findsNWidgets(2));
    });

    testWidgets('an agreed termination shows its settlement', (tester) async {
      await openOffboardingDetails(
        tester,
        _details(),
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..detail = terminationDetail(
              type: 'mutual_agreement',
              typeDisplay: 'Mutual Agreement',
              agreement: true,
              settlement: '15000.00',
            ),
        ),
      );

      expect(find.text('৳15,000.00'), findsOneWidget);
      expect(find.text('Acknowledged'), findsOneWidget);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      await openOffboardingDetails(
        tester,
        _details(),
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..detailError = offboardingError('Not found', statusCode: 404),
        ),
      );

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is shown', (tester) async {
      await openOffboardingDetails(tester, _details(), denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Termination #1'), findsNothing);
    });

    testWidgets('a draft offers every action', (tester) async {
      await openOffboardingDetails(tester, _details());

      await expandOffboardingFab(tester);

      expect(find.byTooltip('View Audit History'), findsOneWidget);
      expect(find.byTooltip('Cancel Termination'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
      expect(find.byTooltip('Edit Termination'), findsOneWidget);
    });

    testWidgets('a pending one can only be cancelled', (tester) async {
      await openOffboardingDetails(
        tester,
        _details(),
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..detail = terminationDetail(
              status: 'pending',
              canEdit: false,
              canSubmit: false,
            ),
        ),
      );

      await expandOffboardingFab(tester);

      expect(find.byTooltip('Cancel Termination'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsNothing);
      expect(find.byTooltip('Edit Termination'), findsNothing);
    });

    testWidgets('an approved one has nothing left but its history', (
      tester,
    ) async {
      await openOffboardingDetails(
        tester,
        _details(),
        fakes: OffboardingFakes(
          termination: FakeEmployeeTerminationRepository()
            ..detail = terminationDetail(
              status: 'approved',
              canEdit: false,
              canSubmit: false,
              canCancel: false,
            ),
        ),
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
    });

    testWidgets('each action needs its permission', (tester) async {
      await openOffboardingDetails(
        tester,
        _details(),
        denied: const {'audit-view', 'cancel', 'update'},
      );

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
    });

    testWidgets('history is asked for this termination', (tester) async {
      final fakes = await openOffboardingDetails(tester, _details());

      await expandOffboardingFab(tester);
      await tester.tap(find.byTooltip('View Audit History'));
      await tester.pumpAndSettle();

      expect(find.text('Termination History'), findsOneWidget);
      expect(fakes.termination.historyRequests, [1]);
    });

    group('workflow', () {
      testWidgets('submit asks first, then submits and moves the status on', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        expect(find.text('Submit Termination'), findsOneWidget);
        expect(fakes.termination.submitted, isEmpty);

        await tester.tap(offboardingDialogButton('Submit'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.termination.submitted, [1]);
        expect(find.text('Pending'), findsOneWidget);
        // Pending can still be cancelled, but no longer submitted or edited
        // (the menu is still open from the tap that submitted).
        expect(find.byTooltip('Submit for Approval'), findsNothing);
        expect(find.byTooltip('Cancel Termination'), findsOneWidget);
        await settleOffboardingToasts(tester);
      });

      testWidgets('cancel names the employee, asks first, then cancels', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Cancel Termination'));
        await tester.pumpAndSettle();
        expect(
          find.text('Jane Doe (EMP-001) — Termination by Company'),
          findsOneWidget,
        );
        expect(fakes.termination.cancelled, isEmpty);

        await tester.tap(offboardingDialogButton('Cancel Termination').last);
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.termination.cancelled, [1]);
        expect(find.text('Cancelled'), findsOneWidget);
        await settleOffboardingToasts(tester);
      });

      testWidgets('backing out of the confirmation changes nothing', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(fakes.termination.submitted, isEmpty);
      });

      testWidgets('a refused submit says why and keeps the record', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());
        fakes.termination.mutationError = offboardingError(
          'Mutual terminations need the employee\'s agreement',
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Submit for Approval'));
        await tester.pumpAndSettle();
        await tester.tap(offboardingDialogButton('Submit'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        expect(fakes.termination.submitted, isEmpty);
        expect(find.text('Termination #1'), findsOneWidget);
        await settleOffboardingToasts(tester);
      });
    });

    group('edit', () {
      testWidgets('starts from the termination and sends what changed', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Termination'), findsOneWidget);
        // Whose it is shows, and can't be changed.
        expect(find.text('Jane Doe (EMP-001)'), findsWidgets);
        expect(find.text('Select Employee'), findsNothing);

        await tester.enterText(
          offboardingField('Reason Details'),
          'Repeated misses, again',
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final (id, data) = fakes.termination.updated.single;
        expect(id, 1);
        expect(data.type, 'termination_by_company');
        expect(data.reasonDetails, 'Repeated misses, again');
        expect(data.policyId, 3);
        expect(data.employeeId, isNull);
        expect(data.startDate, DateTime(2026, 10, 25));
        // The company the list was in scopes the policies.
        expect(fakes.termination.policyQueries.last['company_id'], 7);
        await settleOffboardingToasts(tester);
      });

      testWidgets('turning it into a mutual kind needs the settlement', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();
        await pickOffboarding(
          tester,
          'Termination by Company',
          'Mutual Agreement',
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(fakes.termination.updated, isEmpty);
        await settleOffboardingToasts(tester);
      });

      testWidgets('a mutual termination starts from its amount and consent', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          _details(),
          fakes: OffboardingFakes(
            termination: FakeEmployeeTerminationRepository()
              ..detail = terminationDetail(
                type: 'mutual_agreement',
                typeDisplay: 'Mutual Agreement',
                agreement: true,
                settlement: '15000.00',
              ),
          ),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final data = fakes.termination.updated.single.$2;
        expect(data.settlementAmount, 15000);
        expect(data.employeeAgreement, isTrue);
        await settleOffboardingToasts(tester);
      });

      testWidgets('clearing a field really clears it on the server', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(
          tester,
          _details(),
          fakes: OffboardingFakes(
            termination: FakeEmployeeTerminationRepository()
              ..detail = terminationDetail(settlement: '100.00'),
          ),
        );

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();
        await tester.enterText(offboardingField('Reason Details'), '');
        await tester.enterText(
          offboardingField('Settlement Amount (optional)'),
          '',
        );
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));

        final fields = fakes.termination.updated.single.$2.toFields(
          isUpdate: true,
        );
        expect(fields['reason_details'], '');
        expect(fields['settlement_amount'], '');
        await settleOffboardingToasts(tester);
      });

      testWidgets('without a company the form says so', (tester) async {
        await openOffboardingDetails(tester, _details(companyId: null));

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();

        expect(
          find.text('No company is selected for this form.'),
          findsOneWidget,
        );
      });

      testWidgets('choices that cannot load keep the form closed', (
        tester,
      ) async {
        final fakes = await openOffboardingDetails(tester, _details());
        fakes.termination.utilsError = offboardingError('No options for you');

        await expandOffboardingFab(tester);
        await tester.tap(find.byTooltip('Edit Termination'));
        await tester.pumpAndSettle();

        expect(find.byType(TerminationFormModal), findsNothing);
        await settleOffboardingToasts(tester);
      });
    });
  });
}
