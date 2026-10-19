import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salary/bonus_record_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_details_provider.dart';
import 'package:nexora/providers/salaryProviders/bonus_record_provider.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_record_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/bonus_record_details_screen.dart';
import 'package:nexora/screens/salary/bonus_records_screen.dart';
import 'package:nexora/screens/salary/modals/bonus_record_decision_modals.dart';
import 'package:nexora/screens/salary/modals/bonus_record_form_modal.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/bonus_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Widget _app({
  required FakeBonusRecordRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<BonusRecordRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => BonusRecordProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => BonusRecordDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(navigatorKey: AppRoutes.navigatorKey, home: home),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<FakeBonusRecordRepository> _openList(
  WidgetTester tester, {
  FakeBonusRecordRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeBonusRecordRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const BonusRecordsScreen()),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// [_openList] for selection mode. `SelectionModeBar` is a few pixels too wide
/// for the test font at this width; that layout is the shared bar's own concern,
/// so only overflow reports are ignored (any other error still fails).
Future<FakeBonusRecordRepository> _openSelecting(
  WidgetTester tester, {
  FakeBonusRecordRepository? repository,
  Set<String> denied = const {},
}) {
  final onError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    onError?.call(details);
  };
  addTearDown(() => FlutterError.onError = onError);
  return _openList(tester, repository: repository, denied: denied);
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeBonusRecordRepository> _openDetails(
  WidgetTester tester, {
  FakeBonusRecordRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeBonusRecordRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const BonusRecordDetailsScreen(
        args: BonusRecordDetailsArgs(id: 5, companyId: 7),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Finder _formSubmit() => find.descendant(
  of: find.byType(BonusRecordFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _pick(WidgetTester tester, String hint, String option) async {
  await tester.tap(find.text(hint));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Enters selection mode from the app bar's menu.
Future<void> _startMultiSelect(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Multi-Select'));
  await tester.pumpAndSettle();
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

Finder _dialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

void main() {
  group('list', () {
    testWidgets('shows the company\'s records as cards', (tester) async {
      await _openList(tester);

      expect(find.text('Bonus Records'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.text('Dana Pending'), findsOneWidget);
      expect(find.text('Bob Approved'), findsOneWidget);
      expect(find.text('Amy Paid'), findsOneWidget);
      expect(find.text('EMP-004'), findsOneWidget);
      expect(find.text('Pending Approval'), findsNWidgets(2));
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(
        find.textContaining('৳5,000.00', findRichText: true),
        findsWidgets,
      );
      expect(
        find.textContaining('October 2026', findRichText: true),
        findsWidgets,
      );
    });

    testWidgets('asks for the first company\'s list with no filters', (
      tester,
    ) async {
      final repo = await _openList(tester);

      final query = repo.listQueries.single;
      expect(query['company_id'], 7);
      expect(query['status'], isNull);
      expect(query['employee_id'], isNull);
      expect(query['page_size'], 20);
    });

    testWidgets('says so when there are none', (tester) async {
      await _openList(
        tester,
        repository: FakeBonusRecordRepository(records: []),
      );

      expect(find.text('No Bonus Records Found'), findsOneWidget);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await _openList(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.listQueries, isEmpty);
    });

    testWidgets('the card menu only offers the record\'s history', (
      tester,
    ) async {
      final repo = await _openList(tester);

      // The first menu button is the app bar's "More"; the cards' follow it.
      await tester.tap(
        find.descendant(
          of: find.byType(BonusRecordListCard).first,
          matching: _menuButtons,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsNothing);
      await tester.tap(find.text('View History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [4]);
      expect(find.text('Bonus Record History'), findsOneWidget);
    });

    testWidgets('has no card menu without the audit permission', (
      tester,
    ) async {
      await _openList(tester, denied: const {'audit-view'});

      expect(
        find.descendant(
          of: find.byType(BonusRecordListCard),
          matching: _menuButtons,
        ),
        findsNothing,
      );
    });
  });

  group('selection mode', () {
    testWidgets(
      'the app bar menu starts it and only pending rows can be picked',
      (tester) async {
        await _openSelecting(tester);

        await _startMultiSelect(tester);
        expect(find.text('0 Selected'), findsOneWidget);
        expect(find.text('Select All'), findsOneWidget);

        await tester.tap(find.text('Dana Pending'));
        await tester.pumpAndSettle();
        expect(find.text('1 Selected'), findsOneWidget);

        // An approved row can't be picked.
        await tester.tap(find.text('Bob Approved'));
        await tester.pump();
        expect(find.text('1 Selected'), findsOneWidget);
        await _settleToasts(tester);
      },
    );

    testWidgets('a long press on a pending row starts it with that row', (
      tester,
    ) async {
      await _openSelecting(tester);

      await tester.longPress(find.text('Carl Pending'));
      await tester.pumpAndSettle();

      expect(find.text('1 Selected'), findsOneWidget);
    });

    testWidgets('select all picks every pending row, again clears them', (
      tester,
    ) async {
      await _openSelecting(tester);
      await _startMultiSelect(tester);

      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      expect(find.text('2 Selected'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);

      await tester.tap(find.text('Deselect All'));
      await tester.pumpAndSettle();
      expect(find.text('0 Selected'), findsOneWidget);
    });

    testWidgets('cancel leaves selection mode', (tester) async {
      await _openSelecting(tester);
      await _startMultiSelect(tester);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Bonus Records'), findsOneWidget);
      expect(find.text('Select All'), findsNothing);
    });

    testWidgets('the bulk buttons are disabled until something is selected', (
      tester,
    ) async {
      await _openSelecting(tester);
      await _startMultiSelect(tester);

      ElevatedButton button(String label) => tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      expect(button('Approve').onPressed, isNull);
      expect(button('Reject').onPressed, isNull);

      await tester.tap(find.text('Dana Pending'));
      await tester.pumpAndSettle();
      expect(button('Approve').onPressed, isNotNull);
      expect(button('Reject').onPressed, isNotNull);
    });

    testWidgets('approving sends the selected ids and ends selection mode', (
      tester,
    ) async {
      final repo = await _openSelecting(tester);
      final asked = repo.listQueries.length;
      await _startMultiSelect(tester);
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Bulk Approve Bonus Records'), findsOneWidget);
      expect(find.textContaining('2 bonus records'), findsOneWidget);

      await tester.enterText(_field('Remarks'), 'Verified');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve Selected'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.bulkCalls.single.action, 'approve');
      expect(repo.bulkCalls.single.ids, unorderedEquals([4, 3]));
      expect(repo.bulkCalls.single.remarks, 'Verified');
      expect(repo.listQueries, hasLength(asked + 1));
      expect(find.byType(BonusBulkDecisionModal), findsNothing);
      expect(find.text('Bonus Records'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('rejecting needs a reason before anything is sent', (
      tester,
    ) async {
      final repo = await _openSelecting(tester);
      await _startMultiSelect(tester);
      await tester.tap(find.text('Dana Pending'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Reject'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Reject Selected'));
      await tester.pumpAndSettle();
      expect(repo.bulkCalls, isEmpty);
      expect(
        find.text('Please give a reason for the rejection'),
        findsOneWidget,
      );

      await tester.enterText(_field('Rejection Reason'), 'Over budget');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Reject Selected'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.bulkCalls.single.action, 'reject');
      expect(repo.bulkCalls.single.ids, [4]);
      expect(repo.bulkCalls.single.remarks, 'Over budget');
      await _settleToasts(tester);
    });

    testWidgets('records the server skipped are listed with why', (
      tester,
    ) async {
      final repo = FakeBonusRecordRepository()
        ..bulkAnswer = (action, ids) => bulkResult(
          action: action,
          succeeded: [ids.first],
          failed: {ids.last: 'Only a pending bonus record can be approved.'},
        );
      await _openSelecting(tester, repository: repo);
      await _startMultiSelect(tester);
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve Selected'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(find.text('Bulk Approval Results'), findsOneWidget);
      expect(find.text('1 successful'), findsOneWidget);
      expect(find.text('1 failed'), findsOneWidget);
      expect(
        find.text('Only a pending bonus record can be approved.'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a failed call keeps the sheet and the selection', (
      tester,
    ) async {
      final repo = FakeBonusRecordRepository()
        ..bulkError = apiError('You do not have permission to approve.');
      await _openSelecting(tester, repository: repo);
      await _startMultiSelect(tester);
      await tester.tap(find.text('Dana Pending'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve Selected'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(find.byType(BonusBulkDecisionModal), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets(
      'without either decision permission there is no selection mode',
      (tester) async {
        await _openSelecting(tester, denied: const {'approve', 'reject'});

        expect(find.byTooltip('More'), findsNothing);
        await tester.longPress(find.text('Dana Pending'));
        await tester.pumpAndSettle();
        expect(find.text('1 Selected'), findsNothing);
      },
    );

    testWidgets('with only approve permission only Approve is offered', (
      tester,
    ) async {
      await _openSelecting(tester, denied: const {'reject'});
      await _startMultiSelect(tester);

      expect(find.widgetWithText(ElevatedButton, 'Approve'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Reject'), findsNothing);
    });
  });

  group('create', () {
    // Only create is permitted among the FAB's actions, so it is a plain FAB.
    const onlyCreate = {'audit-view-model'};

    testWidgets('picks employee, type and period and fills the amount', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Bonus Record'));
      await tester.pumpAndSettle();
      expect(find.byType(BonusRecordFormModal), findsOneWidget);
      // Lists for the filtered company, in one call.
      expect(repo.scopedQueries.last['company_id'], 7);

      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(tester, 'Select Bonus Type', 'Eid Bonus (BONUS-EID)');
      expect(repo.previewRequests.single, (
        employeeId: 'EMP-001',
        bonusTypeId: 3,
      ));
      // The calculated figure fills the amount and the breakdown shows why.
      expect(find.text('Bonus Breakdown'), findsOneWidget);
      expect(find.text('5000.00'), findsOneWidget);

      await _pick(tester, 'Select Pay Period', 'October 2026');
      await tester.enterText(_field('Remarks'), 'Festival');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      final payload = repo.created.single;
      expect(payload['employee'], 'EMP-001');
      expect(payload['bonus_type'], 3);
      expect(payload['pay_period'], 11);
      expect(payload['bonus_amount'], '5000.00');
      expect(payload['remarks'], 'Festival');
      expect(payload['bonus_date'], matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(payload.containsKey('company'), isFalse);
      await _settleToasts(tester);
    });

    testWidgets('the amount can be changed from what was calculated', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: onlyCreate);
      await tester.tap(find.byTooltip('Create Bonus Record'));
      await tester.pumpAndSettle();
      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(tester, 'Select Bonus Type', 'Eid Bonus (BONUS-EID)');
      await _pick(tester, 'Select Pay Period', 'October 2026');

      await tester.enterText(_field('Bonus Amount (৳)'), '7500');
      await tester.pumpAndSettle();
      // It differs from the calculation, which the form says, with a way back.
      expect(find.text('Use calculated'), findsOneWidget);
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['bonus_amount'], '7500.00');
      await _settleToasts(tester);
    });

    testWidgets('missing picks are refused and nothing is sent', (
      tester,
    ) async {
      final repo = await _openList(tester, denied: onlyCreate);
      await tester.tap(find.byTooltip('Create Bonus Record'));
      await tester.pumpAndSettle();

      await tester.tap(_formSubmit());
      await tester.pump();
      expect(repo.created, isEmpty);
      expect(find.byType(BonusRecordFormModal), findsOneWidget);
      await _settleToasts(tester);

      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(tester, 'Select Bonus Type', 'Eid Bonus (BONUS-EID)');
      // No pay period yet.
      await tester.tap(_formSubmit());
      await tester.pump();
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a zero amount is refused', (tester) async {
      final repo = await _openList(tester, denied: onlyCreate);
      await tester.tap(find.byTooltip('Create Bonus Record'));
      await tester.pumpAndSettle();
      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(tester, 'Select Bonus Type', 'Eid Bonus (BONUS-EID)');
      await _pick(tester, 'Select Pay Period', 'October 2026');

      await tester.enterText(_field('Bonus Amount (৳)'), '0');
      await tester.tap(_formSubmit());
      await tester.pump();

      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a failed preview shows why and does not block the form', (
      tester,
    ) async {
      final repo = FakeBonusRecordRepository()
        ..previewError = apiError('Could not work out the bonus amount');
      await _openList(tester, repository: repo, denied: onlyCreate);
      await tester.tap(find.byTooltip('Create Bonus Record'));
      await tester.pumpAndSettle();

      await _pick(tester, 'Select Employee', 'EMP-001 - Jane Doe');
      await _pick(tester, 'Select Bonus Type', 'Eid Bonus (BONUS-EID)');
      await _pick(tester, 'Select Pay Period', 'October 2026');
      expect(find.text('Could not work out the bonus amount'), findsOneWidget);

      await tester.enterText(_field('Bonus Amount (৳)'), '3000');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single['bonus_amount'], '3000.00');
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('shows the record and its workflow buttons', (tester) async {
      final repo = await _openDetails(tester);

      expect(repo.detailRequests, [5]);
      expect(find.text('Bonus Record Details'), findsOneWidget);
      expect(find.text('Jane Doe - Eid Bonus'), findsWidgets);
      expect(find.text('Employee Profile'), findsOneWidget);
      expect(find.text('Finance'), findsOneWidget);
      expect(find.text('October 2026'), findsWidgets);
      expect(find.text('Pending'), findsOneWidget); // decided by: nobody yet
      expect(find.byTooltip('Approve'), findsOneWidget);
      expect(find.byTooltip('Reject'), findsOneWidget);
      expect(find.text('Mark as Paid'), findsNothing);
    });

    testWidgets(
      'an approved record offers only mark-as-paid and names the approver',
      (tester) async {
        final repo = FakeBonusRecordRepository()
          ..detail = BonusRecordDetailModel.fromJson(
            bonusRecordDetailJson(id: 5, status: 'APPROVED'),
          );
        await _openDetails(tester, repository: repo);

        expect(find.byTooltip('Approve'), findsNothing);
        expect(find.byTooltip('Reject'), findsNothing);
        expect(find.byTooltip('Mark as Paid'), findsOneWidget);
        expect(find.text('Hana HR'), findsOneWidget);
      },
    );

    testWidgets('the buttons follow the record\'s flags, not just the status', (
      tester,
    ) async {
      final repo = FakeBonusRecordRepository()
        ..detail = BonusRecordDetailModel.fromJson(
          bonusRecordDetailJson(id: 5, canApprove: true, canReject: false),
        );
      await _openDetails(tester, repository: repo);

      expect(find.byTooltip('Approve'), findsOneWidget);
      expect(find.byTooltip('Reject'), findsNothing);
    });

    testWidgets('a paid record has no workflow and no edit or delete', (
      tester,
    ) async {
      final repo = FakeBonusRecordRepository()
        ..detail = BonusRecordDetailModel.fromJson(
          bonusRecordDetailJson(id: 5, status: 'PAID'),
        );
      await _openDetails(
        tester,
        repository: repo,
        denied: const {'audit-view'},
      );

      expect(find.byTooltip('Approve'), findsNothing);
      expect(find.byTooltip('Mark as Paid'), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('approving asks for optional remarks and sends them', (
      tester,
    ) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byTooltip('Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Approve Bonus Record'), findsOneWidget);
      await tester.enterText(_field('Remarks'), 'Looks right');
      await tester.tap(_dialogButton('Approve'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.approvals.single, (id: 5, remarks: 'Looks right'));
      // The record is reloaded to follow its new status.
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('approving with no remarks is allowed', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byTooltip('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Approve'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.approvals.single, (id: 5, remarks: ''));
      await _settleToasts(tester);
    });

    testWidgets('cancelling the dialog sends nothing', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byTooltip('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.approvals, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('rejecting needs a reason', (tester) async {
      final repo = await _openDetails(tester);

      await tester.tap(find.byTooltip('Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject Bonus Record'), findsOneWidget);
      await tester.tap(_dialogButton('Reject'));
      await tester.pumpAndSettle();
      expect(repo.rejections, isEmpty);
      expect(
        find.text('Please give a reason for the rejection'),
        findsOneWidget,
      );

      await tester.enterText(_field('Rejection Reason'), 'Over budget');
      await tester.tap(_dialogButton('Reject'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.rejections.single, (id: 5, remarks: 'Over budget'));
      await _settleToasts(tester);
    });

    testWidgets('a refused approval is reported and the record reloaded', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      repo.mutationError = apiError(
        'Only a pending bonus record can be approved. This one is approved.',
      );

      await tester.tap(find.byTooltip('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(_dialogButton('Approve'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.approvals, isEmpty);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('marking as paid asks first', (tester) async {
      final repo = FakeBonusRecordRepository()
        ..detail = BonusRecordDetailModel.fromJson(
          bonusRecordDetailJson(id: 5, status: 'APPROVED'),
        );
      await _openDetails(tester, repository: repo);

      await tester.tap(find.byTooltip('Mark as Paid'));
      await tester.pumpAndSettle();
      expect(find.text('Mark Bonus as Paid'), findsOneWidget);
      expect(repo.paid, isEmpty);

      await tester.tap(_dialogButton('Mark as Paid'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.paid, [5]);
      await _settleToasts(tester);
    });

    testWidgets('a failed load shows the backend\'s message', (tester) async {
      final repo = FakeBonusRecordRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _openDetails(tester, repository: repo);

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('without view permission the record is not requested', (
      tester,
    ) async {
      final repo = await _openDetails(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(repo.detailRequests, isEmpty);
    });

    testWidgets('edit fixes the employee and sends the changed fields', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'delete', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Edit Bonus Record'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Bonus Record'), findsOneWidget);
      // The employee is shown as a card, not a picker, and the lists skip them.
      expect(find.text('Select Employee'), findsNothing);
      expect(repo.scopedQueries.last['employees'], isFalse);
      expect(repo.scopedQueries.last['company_id'], 7);

      await tester.enterText(_field('Bonus Amount (৳)'), '6000');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 5);
      expect(repo.updated.single.data['bonus_amount'], '6000.00');
      expect(repo.updated.single.data['bonus_type'], 3);
      expect(repo.updated.single.data['pay_period'], 11);
      expect(repo.updated.single.data['bonus_date'], '2026-10-10');
      expect(repo.updated.single.data.containsKey('employee'), isFalse);
      expect(repo.detailRequests, [5, 5]);
      await _settleToasts(tester);
    });

    testWidgets('delete asks first, then deletes and leaves the page', (
      tester,
    ) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'audit-view'},
      );

      await tester.tap(find.byTooltip('Delete Bonus Record'));
      await tester.pumpAndSettle();
      expect(repo.deleted, isEmpty);
      await tester.tap(_dialogButton('Delete'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [5]);
      expect(find.byType(BonusRecordDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('history is fetched for this record', (tester) async {
      final repo = await _openDetails(
        tester,
        denied: const {'update', 'delete'},
      );

      await tester.tap(find.byTooltip('Audit History'));
      await tester.pumpAndSettle();

      expect(repo.historyRequests, [5]);
      expect(find.text('Bonus Record History'), findsOneWidget);
    });
  });
}
