import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_details_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_details_provider.dart';
import 'package:nexora/screens/salaryAdvance/utils/disbursement_void_flow.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:toastification/toastification.dart';

final _row = SalaryAdvanceDisbursementModel.fromJson({
  'id': 13,
  'disbursed_amount': '40000.00',
  'disbursement_date': '2026-11-10',
  'payment_method': 'BANK',
  'status': 'POSTED',
});

SalaryAdvanceVoidResult _result({List<String> needsAttention = const []}) =>
    SalaryAdvanceVoidResult.fromJson({
      'outcome': 'REVERSED',
      'needs_attention': needsAttention,
    });

const _siblings = [
  SharedVoucherSibling(
    disbursementId: 14,
    employeeId: 'TCL10126',
    employeeName: 'Syed Niloy',
    amount: '12000.00',
    disbursementDate: null,
  ),
];

/// A button that runs the flow and records whether it voided.
class _Host extends StatefulWidget {
  final Future<SalaryAdvanceVoidAttempt> Function({
    required String reason,
    required bool voidSiblings,
  })
  attempt;

  const _Host({required this.attempt});

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool? voided;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async {
            final result = await runDisbursementVoidFlow(
              context,
              row: _row,
              attempt: widget.attempt,
            );
            setState(() => voided = result);
          },
          child: const Text('Open'),
        ),
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  Future<SalaryAdvanceVoidAttempt> Function({
    required String reason,
    required bool voidSiblings,
  })
  attempt,
) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);

  await tester.pumpWidget(
    ToastificationWrapper(
      child: MaterialApp(home: _Host(attempt: attempt)),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder get _reasonField => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == 'Reason',
  ),
  matching: find.byType(TextField),
);

void main() {
  testWidgets('a void with no reason is not sent: the dialog stays open and '
      'says why', (tester) async {
    var calls = 0;
    await _pump(tester, ({required reason, required voidSiblings}) async {
      calls++;
      return SalaryAdvanceVoidAttempt.success(_result());
    });

    await tester.tap(find.text('Void'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      find.text('Give a reason for voiding this disbursement'),
      findsOneWidget,
    );
    expect(find.text('Void Disbursement'), findsOneWidget);
    expect(calls, 0);
    await _settleToasts(tester);
  });

  testWidgets('a reason is sent with the void', (tester) async {
    String? sent;
    await _pump(tester, ({required reason, required voidSiblings}) async {
      sent = reason;
      return SalaryAdvanceVoidAttempt.success(_result());
    });

    await tester.enterText(_reasonField, '  Paid twice  ');
    await tester.tap(find.text('Void'));
    await tester.pumpAndSettle();

    expect(sent, 'Paid twice');
    expect(tester.state<_HostState>(find.byType(_Host)).voided, isTrue);
  });

  testWidgets('a batch voucher names the others on it and voids them all once '
      'confirmed', (tester) async {
    final calls = <bool>[];
    await _pump(tester, ({required reason, required voidSiblings}) async {
      calls.add(voidSiblings);
      return voidSiblings
          ? SalaryAdvanceVoidAttempt.success(_result())
          : const SalaryAdvanceVoidAttempt.needsConfirmation(
              'paid together',
              voucherNo: 'JV-9',
              siblings: _siblings,
            );
    });

    await tester.enterText(_reasonField, 'Wrong account');
    await tester.tap(find.text('Void'));
    await tester.pumpAndSettle();

    // Everyone who goes down with it, and what each was paid.
    expect(find.text('Void All 2 Disbursements?'), findsOneWidget);
    expect(
      find.textContaining('with 1 other. A voucher is reversed whole'),
      findsOneWidget,
    );
    expect(find.textContaining('(JV-9)'), findsOneWidget);
    expect(find.text('This disbursement'), findsOneWidget);
    expect(find.text('Syed Niloy'), findsOneWidget);
    expect(find.text('TCL10126'), findsOneWidget);
    expect(find.text('৳12,000.00'), findsOneWidget);
    expect(calls, [false]);

    await tester.tap(find.text('Void All 2'));
    await tester.pumpAndSettle();

    expect(calls, [false, true]);
    expect(tester.state<_HostState>(find.byType(_Host)).voided, isTrue);
  });

  testWidgets('backing out of the confirmation voids nothing', (tester) async {
    final calls = <bool>[];
    await _pump(tester, ({required reason, required voidSiblings}) async {
      calls.add(voidSiblings);
      return const SalaryAdvanceVoidAttempt.needsConfirmation(
        'paid together',
        siblings: _siblings,
      );
    });

    await tester.enterText(_reasonField, 'Wrong account');
    await tester.tap(find.text('Void'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(calls, [false]);
    expect(tester.state<_HostState>(find.byType(_Host)).voided, isFalse);
  });

  testWidgets('a refusal that lists nobody falls back to the backend wording', (
    tester,
  ) async {
    await _pump(tester, ({required reason, required voidSiblings}) async {
      return voidSiblings
          ? SalaryAdvanceVoidAttempt.success(_result())
          : const SalaryAdvanceVoidAttempt.needsConfirmation(
              'It shares voucher JV-1 with 2 others.',
            );
    });

    await tester.enterText(_reasonField, 'Wrong account');
    await tester.tap(find.text('Void'));
    await tester.pumpAndSettle();

    expect(
      find.text('Void Every Disbursement On This Voucher?'),
      findsOneWidget,
    );
    expect(find.text('It shares voucher JV-1 with 2 others.'), findsOneWidget);
  });

  testWidgets('what the void could not do itself is shown to be acted on', (
    tester,
  ) async {
    await _pump(tester, ({required reason, required voidSiblings}) async {
      return SalaryAdvanceVoidAttempt.success(
        _result(needsAttention: ['Cheque 7164544 was already presented.']),
      );
    });

    await tester.enterText(_reasonField, 'Wrong account');
    await tester.tap(find.text('Void'));
    await tester.pumpAndSettle();

    expect(find.text('Needs Attention'), findsOneWidget);
    expect(find.text('Cheque 7164544 was already presented.'), findsOneWidget);
  });
}
