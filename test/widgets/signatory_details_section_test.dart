import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/signatory_details_model.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/widgets/sections/signatory_details_section.dart';
import 'package:toastification/toastification.dart';

SignatoryDetailModel _entry(
  int pk, {
  String name = 'Approver',
  String status = 'Pending',
  String layerStatus = 'Pending',
  int layer = 1,
  String? layerName,
  bool canApprove = false,
  bool canReject = false,
  bool canOverrideApprove = false,
  bool canOverrideReject = false,
}) => SignatoryDetailModel(
  pk: pk,
  layerFinalStatus: layerStatus,
  sequenceNo: layer,
  status: status,
  role: 'Signatory',
  layerName: layerName,
  canApprove: canApprove,
  canReject: canReject,
  canOverrideApprove: canOverrideApprove,
  canOverrideReject: canOverrideReject,
  sequenceApproverInformation: SequenceApproverInformation(
    id: 'TCL$pk',
    fullName: name,
    departmentName: null,
    designationTitle: null,
    comments: '',
    layerStatus: status,
  ),
  actionByInformation: ActionByInformation(
    fullName: null,
    id: null,
    departmentName: null,
    designationTitle: null,
  ),
  actionAt: 'N/A',
  extraInformation: ExtraInformation(
    originalApproverEmployeeId: 'TCL$pk',
    originalApproverName: name,
    originalApproverCompany: '',
    originalActionByEmployeeId: null,
    originalActionByName: null,
  ),
);

/// Records the decisions the section makes instead of calling a backend.
class _Recorder {
  final List<String> calls = [];
  bool succeed = true;

  SignatoryDecision _decide(String name) => (entry, comments) async {
    calls.add('$name:${entry.pk}:$comments');
    return succeed;
  };

  SignatoryDecisions get decisions => SignatoryDecisions(
    approve: _decide('approve'),
    reject: _decide('reject'),
    overrideApprove: _decide('overrideApprove'),
    overrideReject: _decide('overrideReject'),
  );
}

SignatoryDetailsSection _section({
  required Map<int, List<SignatoryDetailModel>> layers,
  required _Recorder recorder,
  VoidCallback? refresh,
  String? reportedStatus,
  SignatoryHistory? history,
  String title = 'Signatories',
}) => SignatoryDetailsSection.custom(
  decisions: recorder.decisions,
  title: title,
  signatories: layers,
  reportedStatus: reportedStatus,
  history: history,
  refreshData: refresh ?? () {},
);

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The section's body on its own page.
Future<void> _pumpBody(WidgetTester tester, Widget section) async {
  _useTallView(tester);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(home: Scaffold(body: section)),
    ),
  );
}

/// The section opened the way every screen opens it: as the modal.
Future<void> _openModal(
  WidgetTester tester,
  SignatoryDetailsSection section,
) async {
  _useTallView(tester);
  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showSignatoryModal(context, section),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

SignatoryHistory _history() => SignatoryHistory(
  rounds: [
    SignatoryHistoryRound(
      round: 2,
      layers: {
        1: [
          _entry(
            21,
            name: 'Round Two Approver',
            status: 'Rejected',
            layerStatus: 'Rejected',
          ),
        ],
      },
    ),
    SignatoryHistoryRound(
      round: 1,
      layers: {
        1: [
          _entry(
            11,
            name: 'Round One Approver',
            status: 'Approved',
            layerStatus: 'Approved',
          ),
        ],
      },
    ),
  ],
);

Finder get _dialog => find.byType(AlertDialog);

/// The dialog's confirm button (an `ElevatedButton.icon`), distinct from the
/// section's own action buttons that share its label.
Finder get _confirmButton =>
    find.descendant(of: _dialog, matching: find.bySubtype<ElevatedButton>());

Finder get _commentField =>
    find.descendant(of: _dialog, matching: find.byType(TextFormField));

void main() {
  group('which decisions are offered', () {
    testWidgets('only the ones the server flagged for this entry', (
      tester,
    ) async {
      await _pumpBody(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [
              _entry(1, name: 'Alice', canApprove: true, canReject: true),
              _entry(2, name: 'Bob', canOverrideApprove: true),
              _entry(3, name: 'Carol'),
            ],
          },
        ),
      );

      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Override Approve'), findsOneWidget);
      expect(find.text('Override Reject'), findsNothing);
    });

    testWidgets('none at all when the server flagged nothing', (tester) async {
      await _pumpBody(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, name: 'Alice')],
          },
        ),
      );

      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('none in a view-only section, whatever the flags say', (
      tester,
    ) async {
      await _pumpBody(
        tester,
        SignatoryDetailsSection.viewOnly(
          title: 'Signatories',
          signatories: {
            1: [
              _entry(
                1,
                name: 'Alice',
                canApprove: true,
                canReject: true,
                canOverrideApprove: true,
                canOverrideReject: true,
              ),
            ],
          },
        ),
      );

      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
    });

    testWidgets('no per-approver audit button', (tester) async {
      await _pumpBody(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, name: 'Alice', canApprove: true)],
          },
        ),
      );

      expect(find.byIcon(Icons.history_rounded), findsNothing);
      expect(find.byTooltip('Approver audit history'), findsNothing);
    });
  });

  group('deciding', () {
    testWidgets('approving sends the entry and the comment, then refreshes', (
      tester,
    ) async {
      final recorder = _Recorder();
      var refreshes = 0;
      await _pumpBody(
        tester,
        _section(
          recorder: recorder,
          refresh: () => refreshes++,
          layers: {
            1: [_entry(7, canApprove: true)],
          },
        ),
      );

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(_dialog, findsOneWidget);

      await tester.enterText(_commentField, '  fine by me  ');
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, ['approve:7:fine by me']);
      expect(refreshes, 1);
      expect(_dialog, findsNothing);
    });

    testWidgets('approving needs no comment', (tester) async {
      final recorder = _Recorder();
      await _pumpBody(
        tester,
        _section(
          recorder: recorder,
          layers: {
            1: [_entry(7, canApprove: true)],
          },
        ),
      );

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, ['approve:7:']);
    });

    testWidgets('rejecting is refused until a comment is written', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpBody(
        tester,
        _section(
          recorder: recorder,
          layers: {
            1: [_entry(7, canReject: true)],
          },
        ),
      );

      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, isEmpty);
      expect(find.text('Please enter a comment'), findsOneWidget);
      expect(_dialog, findsOneWidget);

      await tester.enterText(_commentField, 'not eligible');
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, ['reject:7:not eligible']);
    });

    testWidgets('an override is named as one and routed to its own decision', (
      tester,
    ) async {
      final recorder = _Recorder();
      await _pumpBody(
        tester,
        _section(
          recorder: recorder,
          layers: {
            1: [_entry(9, canOverrideReject: true)],
          },
        ),
      );

      await tester.tap(find.text('Override Reject'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: _dialog, matching: find.text('Override Reject')),
        findsWidgets,
      );
      expect(
        find.textContaining('override reject this signatory entry'),
        findsOneWidget,
      );

      await tester.enterText(_commentField, 'wrong cost centre');
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, ['overrideReject:9:wrong cost centre']);
    });

    testWidgets(
      'a decision the server refuses keeps the dialog open and does not refresh',
      (tester) async {
        final recorder = _Recorder()..succeed = false;
        var refreshes = 0;
        await _pumpBody(
          tester,
          _section(
            recorder: recorder,
            refresh: () => refreshes++,
            layers: {
              1: [_entry(7, canApprove: true)],
            },
          ),
        );

        await tester.tap(find.text('Approve'));
        await tester.pumpAndSettle();
        await tester.tap(_confirmButton);
        await tester.pumpAndSettle();

        expect(recorder.calls, ['approve:7:']);
        expect(refreshes, 0);
        expect(_dialog, findsOneWidget);
      },
    );

    testWidgets('cancelling decides nothing', (tester) async {
      final recorder = _Recorder();
      await _pumpBody(
        tester,
        _section(
          recorder: recorder,
          layers: {
            1: [_entry(7, canApprove: true)],
          },
        ),
      );

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(recorder.calls, isEmpty);
      expect(_dialog, findsNothing);
    });
  });

  group('layout', () {
    testWidgets('counts the layers that have been decided', (tester) async {
      await _pumpBody(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, status: 'Approved', layerStatus: 'Approved')],
            2: [_entry(2, layer: 2)],
          },
        ),
      );

      expect(find.text('1/2 layers'), findsOneWidget);
    });

    testWidgets('names a layer the way its backend does, else by number', (
      tester,
    ) async {
      await _pumpBody(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, layerName: 'Line Manager Approval')],
            2: [_entry(2, layer: 2), _entry(3, layer: 2)],
          },
        ),
      );

      expect(find.text('Line Manager Approval  ·  1 approver'), findsOneWidget);
      expect(find.text('Layer 2  ·  2 approvers'), findsOneWidget);
    });

    testWidgets('says so when there is no chain', (tester) async {
      await _pumpBody(
        tester,
        _section(recorder: _Recorder(), layers: const {}),
      );

      expect(find.text('No Signatories Found'), findsOneWidget);
      expect(find.text('0/0 layers'), findsOneWidget);
    });
  });

  group('the modal', () {
    testWidgets('titles itself and shows the overall status the backend gave', (
      tester,
    ) async {
      await _openModal(
        tester,
        _section(
          title: 'Salary Advance Signatories',
          reportedStatus: 'Approved',
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, layerStatus: 'Pending')],
          },
        ),
      );

      expect(find.text('Salary Advance Signatories'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
    });

    testWidgets('falls back to the last layer\'s status without one', (
      tester,
    ) async {
      await _openModal(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1, status: 'Approved', layerStatus: 'Approved')],
            2: [
              _entry(2, layer: 2, layerStatus: 'Rejected', status: 'Rejected'),
            ],
          },
        ),
      );

      // Layer 2's own chip also reads Rejected; the header adds a second one.
      expect(find.text('Rejected'), findsNWidgets(2));
      expect(find.text('Approved'), findsNWidgets(1));
    });

    testWidgets('offers history only for a record that has some', (
      tester,
    ) async {
      await _openModal(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1)],
          },
        ),
      );

      expect(find.text('History'), findsNothing);
    });

    testWidgets(
      'history opens inside the same modal, newest round first, and goes back',
      (tester) async {
        await _openModal(
          tester,
          _section(
            recorder: _Recorder(),
            history: _history(),
            layers: {
              1: [_entry(1, name: 'Current Approver')],
            },
          ),
        );

        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        // One sheet, not a second one stacked on the first.
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Signatories History — Round 2'), findsOneWidget);
        expect(find.text('Round Two Approver'), findsOneWidget);
        expect(find.text('Round 2 of 2'), findsOneWidget);

        await tester.tap(find.text('Previous'));
        await tester.pumpAndSettle();
        expect(find.text('Signatories History — Round 1'), findsOneWidget);
        expect(find.text('Round One Approver'), findsOneWidget);
        expect(find.text('Round 1 of 2'), findsOneWidget);

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Signatories History — Round 2'), findsOneWidget);

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Current Approver'), findsOneWidget);
        expect(find.byType(BottomSheet), findsOneWidget);
      },
    );

    testWidgets(
      'a record with an empty history says it has no earlier rounds',
      (tester) async {
        await _openModal(
          tester,
          _section(
            recorder: _Recorder(),
            history: const SignatoryHistory(rounds: []),
            layers: {
              1: [_entry(1)],
            },
          ),
        );

        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();

        expect(find.text('No history data available'), findsOneWidget);
        expect(find.text('Previous'), findsNothing);
      },
    );

    testWidgets('the header title follows the page on show', (tester) async {
      await _openModal(
        tester,
        _section(
          recorder: _Recorder(),
          history: _history(),
          layers: {
            1: [_entry(1)],
          },
        ),
      );

      expect(find.text('Signatory Approval'), findsOneWidget);
      expect(find.text('Signatory Approval History'), findsNothing);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Signatory Approval History'), findsOneWidget);
      expect(find.text('Signatory Approval'), findsNothing);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Signatory Approval'), findsOneWidget);
      expect(find.text('Signatory Approval History'), findsNothing);
    });

    testWidgets('close from the chain closes the whole modal', (tester) async {
      await _openModal(
        tester,
        _section(
          recorder: _Recorder(),
          layers: {
            1: [_entry(1)],
          },
        ),
      );

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets(
      'close from the history closes the whole modal, not just that page',
      (tester) async {
        await _openModal(
          tester,
          _section(
            recorder: _Recorder(),
            history: _history(),
            layers: {
              1: [_entry(1)],
            },
          ),
        );

        await tester.tap(find.text('History'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        expect(find.byType(BottomSheet), findsNothing);
        // Not a blank modal left behind: the screen under it is back.
        expect(find.text('open'), findsOneWidget);
      },
    );

    testWidgets('a decision closes the modal and then refreshes the screen', (
      tester,
    ) async {
      final recorder = _Recorder();
      var refreshes = 0;
      await _openModal(
        tester,
        _section(
          recorder: recorder,
          refresh: () => refreshes++,
          layers: {
            1: [_entry(7, canApprove: true)],
          },
        ),
      );

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(recorder.calls, ['approve:7:']);
      expect(find.byType(BottomSheet), findsNothing);
      expect(refreshes, 1);
    });

    testWidgets('a refused decision leaves the modal open', (tester) async {
      final recorder = _Recorder()..succeed = false;
      await _openModal(
        tester,
        _section(
          recorder: recorder,
          layers: {
            1: [_entry(7, canApprove: true)],
          },
        ),
      );

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
    });
  });
}
