import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/emergency_advance_payout_models.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/emergency_advance_payout_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/emergency_advance_payouts_screen.dart'
    show EmergencyAdvancePayoutsArgs;
import 'package:nexora/screens/salaryAdvance/modals/emergency_advance_bulk_modal.dart';
import 'package:nexora/screens/salaryAdvance/utils/emergency_open_records_banner.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_emergency_advance_repository.dart';

/// Hosts a button that opens the sheet and records what it pops with.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  EmergencyAdvanceBulkResult? result;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final popped =
                await showModalBottomSheet<EmergencyAdvanceBulkResult>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  requestFocus: false,
                  builder: (_) => const EmergencyAdvanceBulkModal(
                    companyId: 1,
                    companyName: 'Tanvir Constructions Limited',
                  ),
                );
            setState(() => result = popped);
          },
          child: const Text('Open'),
        ),
      ),
    );
  }
}

Future<void> _openSheet(
  WidgetTester tester,
  FakeEmergencyAdvanceRepository repo,
) async {
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Provider<EmergencyAdvancePayoutRepository>.value(
      value: repo,
      child: const ToastificationWrapper(child: MaterialApp(home: _Host())),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Finder _reasonField() => find.byWidgetPredicate(
  (w) =>
      w is TextField &&
      w.decoration?.hintText == 'Why do these employees need the money now?',
);

Finder _amountField() => find.byWidgetPredicate(
  (w) =>
      w is TextField && (w.decoration?.hintText ?? '').contains('uggested'),
);

Future<void> _pickFirstLine(WidgetTester tester) async {
  await tester.tap(find.text('Select Employee'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Syed Niloy (TCL10126)'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Select the salary this is against'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('November 2026'));
  await tester.pumpAndSettle();
}

ElevatedButton _record(WidgetTester tester) => tester.widget<ElevatedButton>(
  find.ancestor(
    of: find.textContaining('Record Request'),
    matching: find.bySubtype<ElevatedButton>(),
  ),
);

Future<void> _check(WidgetTester tester) async {
  await tester.tap(find.text('Check Requests'));
  await tester.pumpAndSettle();
}

void main() {
  group('bulk sheet', () {
    testWidgets('starts with one line and asks for a check before recording', (
      tester,
    ) async {
      await _openSheet(tester, FakeEmergencyAdvanceRepository());

      expect(find.text('Record Several Requests'), findsOneWidget);
      expect(find.text('Tanvir Constructions Limited'), findsOneWidget);
      expect(find.text('Request 1'), findsOneWidget);
      expect(
        find.text('Pick an employee and a pay period on a line to begin.'),
        findsOneWidget,
      );
      expect(_record(tester).onPressed, isNull);
    });

    testWidgets('checking shows what the line would become', (tester) async {
      final repo = FakeEmergencyAdvanceRepository();
      await _openSheet(tester, repo);
      await _pickFirstLine(tester);
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();

      expect(
        find.textContaining('Check the requests to see each one'),
        findsOneWidget,
      );
      await _check(tester);

      expect(repo.bulkPreviewCalls.single['rows'], hasLength(1));
      expect(
        find.text('Resolves through payroll disbursement'),
        findsOneWidget,
      );
      expect(find.text('Predicted max ৳48,500.00'), findsOneWidget);
      expect(find.textContaining('1 request ready to record'), findsOneWidget);
      expect(_record(tester).onPressed, isNotNull);
    });

    testWidgets('recording sends the rows with the shared reason and pops', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository();
      await _openSheet(tester, repo);
      await _pickFirstLine(tester);
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();
      await _check(tester);

      await tester.tap(find.textContaining('Record Request'));
      await tester.pumpAndSettle();

      expect(repo.bulkCreateCalls.single['reason'], 'Medical bill');
      expect(repo.bulkCreateCalls.single['companyId'], 1);
      final result = tester.state<_HostState>(find.byType(_Host)).result;
      expect(result?.count, 1);
    });

    testWidgets(
      'a line that cannot be recorded says why and blocks recording',
      (tester) async {
        final repo = FakeEmergencyAdvanceRepository()
          ..bulkBlockedEmployees = {'TCL10126'};
        await _openSheet(tester, repo);
        await _pickFirstLine(tester);
        await tester.enterText(_reasonField(), 'Medical bill');
        await tester.pump();
        await _check(tester);

        expect(find.text('Cannot be recorded'), findsOneWidget);
        expect(
          find.text('Nothing is left to pay on this salary.'),
          findsOneWidget,
        );
        expect(find.textContaining('1 cannot be recorded'), findsOneWidget);
        expect(_record(tester).onPressed, isNull);
      },
    );

    testWidgets('an amount above the prediction is confirmed on its line', (
      tester,
    ) async {
      final repo = FakeEmergencyAdvanceRepository();
      await _openSheet(tester, repo);
      await _pickFirstLine(tester);
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.enterText(_amountField(), '60000');
      await tester.pump();
      await _check(tester);

      expect(find.text('Record this amount anyway'), findsOneWidget);
      expect(
        find.textContaining('above the predicted maximum need confirming'),
        findsOneWidget,
      );
      expect(_record(tester).onPressed, isNull);

      await tester.tap(find.text('Record this amount anyway'));
      await tester.pump();
      expect(_record(tester).onPressed, isNotNull);

      await tester.tap(find.textContaining('Record Request'));
      await tester.pumpAndSettle();
      final row = (repo.bulkCreateCalls.single['rows'] as List).single as Map;
      expect(row['amount'], '60000');
      expect(row['acknowledge_over_cap'], isTrue);
    });

    testWidgets('editing after a check asks for a new one', (tester) async {
      await _openSheet(tester, FakeEmergencyAdvanceRepository());
      await _pickFirstLine(tester);
      await tester.enterText(_reasonField(), 'Medical bill');
      await tester.pump();
      await _check(tester);
      expect(_record(tester).onPressed, isNotNull);

      await tester.enterText(_amountField(), '1000');
      await tester.pump();

      expect(_record(tester).onPressed, isNull);
      expect(find.text('Check Requests'), findsOneWidget);
    });

    testWidgets('requests can be added and removed', (tester) async {
      await _openSheet(tester, FakeEmergencyAdvanceRepository());

      await tester.tap(find.text('Add another'));
      await tester.pump();
      expect(find.text('Request 2'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove request 2'));
      await tester.pump();
      expect(find.text('Request 2'), findsNothing);
    });
  });

  group('open records banner', () {
    Future<void> pump(
      WidgetTester tester,
      FakeEmergencyAdvanceRepository repo, {
      EmergencyBannerFocus focus = EmergencyBannerFocus.advance,
      Object? Function()? onOpened,
    }) async {
      Object? opened;
      await tester.pumpWidget(
        Provider<EmergencyAdvancePayoutRepository>.value(
          value: repo,
          child: ToastificationWrapper(
            child: MaterialApp(
              navigatorKey: AppRoutes.navigatorKey,
              routes: {
                AppRoutes.emergencyAdvancePayouts: (context) {
                  opened = ModalRoute.of(context)!.settings.arguments;
                  return Scaffold(
                    body: Text(
                      'emergency list '
                      '${(opened as EmergencyAdvancePayoutsArgs).nextAction}',
                    ),
                  );
                },
              },
              home: Scaffold(
                body: EmergencyOpenRecordsBanner(companyId: 1, focus: focus),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('names what waits on an advance page', (tester) async {
      final repo = FakeEmergencyAdvanceRepository();
      await pump(tester, repo);

      expect(repo.summaryCalls.single['companyId'], 1);
      // Summary: to_disburse 1, needs_advance 2, payable_now 3 — the advance
      // page leaves out what is paid from payroll.
      expect(
        find.text('3 emergency requests waiting for money'),
        findsOneWidget,
      );
      expect(find.text('1 advance to disburse'), findsOneWidget);
      expect(
        find.text('2 waiting for an advance to be raised'),
        findsOneWidget,
      );
      expect(find.textContaining('to pay from payroll'), findsNothing);
    });

    testWidgets('a payroll page names the payable ones instead', (
      tester,
    ) async {
      await pump(
        tester,
        FakeEmergencyAdvanceRepository(),
        focus: EmergencyBannerFocus.payroll,
      );

      expect(find.text('3 to pay from payroll'), findsOneWidget);
      expect(find.textContaining('advance'), findsNothing);
    });

    testWidgets('a chip opens the emergency list on that next step', (
      tester,
    ) async {
      await pump(tester, FakeEmergencyAdvanceRepository());

      await tester.tap(find.text('1 advance to disburse'));
      await tester.pumpAndSettle();

      expect(find.text('emergency list DISBURSE_ADVANCE'), findsOneWidget);
    });

    testWidgets('says nothing when nothing is open', (tester) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..summaryJson = {
          ...FakeEmergencyAdvanceRepository().summaryJson,
          'payable_now': 0,
          'needs_advance': 0,
          'to_disburse': 0,
        };
      await pump(tester, repo);

      expect(find.textContaining('emergency request'), findsNothing);
    });

    testWidgets('says nothing when the summary is refused', (tester) async {
      final repo = FakeEmergencyAdvanceRepository()
        ..summaryError = StateError('403');
      await pump(tester, repo);

      expect(find.textContaining('emergency request'), findsNothing);
    });
  });
}
