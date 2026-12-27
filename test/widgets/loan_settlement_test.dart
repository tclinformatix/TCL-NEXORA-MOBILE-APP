import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/loan/utils/loan_utils.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../integration_test/flows/app_flows.dart';
import '../helpers/fake_server.dart';
import '../helpers/loan_fixtures.dart';

Map<String, dynamic> _settlement({
  String status = 'DRAFT',
  String type = 'FULL',
  List<Map<String, dynamic>> receipts = const [],
  List<Map<String, dynamic>> attachments = const [],
  Map<String, dynamic>? signatories,
}) => {
  'id': 5,
  'loan': 41,
  'employee_id': 'TCL-0001',
  'employee_full_name': 'Rahim Uddin',
  'loan_type_name': 'Car Loan',
  'loan_balance': '60000.00',
  'settlement_type': type,
  'settlement_type_label': type == 'FULL' ? 'Settle in Full' : 'Part Payment',
  'amount': '60500.00',
  'settlement_date': '2026-12-27',
  'status': status,
  'status_label': 'Status $status',
  'amount_received': '0.00',
  'can_edit': status == 'DRAFT',
  'can_cancel': status == 'PENDING',
  'loan_details': {
    'loan_amount': '100000.00',
    'total_paid': '40000.00',
    'installment_amount': '10000.00',
  },
  'quote': {
    'date': '2026-12-27',
    'interest_enabled': true,
    'principal_outstanding': '60000.00',
    'interest_due': '500.00',
    'payoff': '60500.00',
  },
  'receipts': receipts,
  'attachments': attachments,
  'signatory_details': signatories,
};

Map<String, dynamic> _quote({
  bool canSettle = true,
  int? openId,
  String undisbursed = '0.00',
}) => {
  'date': '2026-12-27',
  'interest_enabled': true,
  'principal_outstanding': '60000.00',
  'interest_due': '500.00',
  'payoff': '60500.00',
  'full_payoff': '60500.00',
  'can_settle': canSettle,
  'undisbursed': undisbursed,
  'open_settlement_id': openId,
};

Future<void> _push(WidgetTester tester, String route, Object arguments) async {
  AppRoutes.navigatorKey.currentState!.pushNamed(route, arguments: arguments);
  await settle(tester);
}

Iterable<RecordedRequest> _sent(FakeServer s, String method, String path) =>
    s.requests.where((r) => r.method == method && r.path.endsWith(path));

/// Scrolls [finder] into view first: the sheets and pages are taller than the
/// phone.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

/// Scrolls the page or sheet on top until [finder] is on screen.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  bool up = false,
}) async {
  await tester.dragUntilVisible(
    finder,
    find.byType(CustomScrollView).last,
    Offset(0, up ? 200 : -200),
  );
  await settle(tester);
}

/// The loan's Settlements tab, answering with [settlements] and [quote].
Future<FakeServer> _openLoan(
  WidgetTester tester, {
  List<Map<String, dynamic>> settlements = const [],
  Map<String, dynamic>? quote,
}) async {
  final s = await startApp(
    tester,
    signedIn: true,
    configure: (s) => s
      ..on(
        'GET',
        ApiEndpoints.myLoanDetails('41'),
        (_) => FakeResponse(200, loanDetailsJson(id: 41, status: 'ACTIVE')),
      )
      ..on(
        'GET',
        ApiEndpoints.myLoanSettlementsFetchAll,
        (_) => FakeResponse(200, {
          'count': settlements.length,
          'total_pages': 1,
          'results': settlements,
        }),
      )
      ..on(
        'GET',
        ApiEndpoints.myLoanSettlementQuote,
        (_) => FakeResponse(200, quote ?? _quote()),
      )
      ..on(
        'POST',
        ApiEndpoints.myLoanSettlementCreate,
        (_) => FakeResponse(201, _settlement()),
      )
      ..on(
        'GET',
        ApiEndpoints.myLoanSettlementDetails('5'),
        (_) => FakeResponse(200, _settlement()),
      ),
  );
  await _push(
    tester,
    AppRoutes.myLoanDetails,
    const MyLoanDetailsArgs(loanId: 41, companyId: 7),
  );
  await tester.tap(find.text('Settlements'));
  await settle(tester);
  return s;
}

Future<FakeServer> _openSettlement(
  WidgetTester tester,
  Map<String, dynamic> Function() answer, {
  bool own = true,
}) async {
  final s = await startApp(
    tester,
    signedIn: true,
    configure: (s) {
      s.on(
        'GET',
        own
            ? ApiEndpoints.myLoanSettlementDetails('5')
            : ApiEndpoints.loanSettlementDetails('5'),
        (_) => FakeResponse(200, answer()),
      );
      for (final path in [
        ApiEndpoints.myLoanSettlementSubmit('5'),
        ApiEndpoints.myLoanSettlementCancel('5'),
      ]) {
        s.on('POST', path, (_) => const FakeResponse(200, {'id': 5}));
      }
    },
  );
  await _push(
    tester,
    own ? AppRoutes.myLoanSettlementDetails : AppRoutes.loanSettlementDetails,
    5,
  );
  return s;
}

void main() {
  group('asking for a settlement', () {
    testWidgets('in full: the server prices it, and the draft opens', (
      tester,
    ) async {
      final s = await _openLoan(tester);
      expect(find.text('No settlements yet'), findsOneWidget);
      await tester.tap(find.text('Settle Loan'));
      await settle(tester);

      expect(find.text('60,500.00'), findsOneWidget);
      expect(find.text('Amount'), findsNothing);
      await _tap(tester, find.text('Save Draft'));

      final body =
          _sent(s, 'POST', ApiEndpoints.myLoanSettlementCreate).single.body
              as Map;
      expect(body['loan'], 41);
      expect(body['settlement_type'], 'FULL');
      expect(body.containsKey('amount'), isFalse);
      expect(body.containsKey('reschedule_option'), isFalse);
      expect(find.text('Settlement #5'), findsOneWidget);
      await clearToasts(tester);
    });

    testWidgets('in part: what is left, and no more than is owed', (
      tester,
    ) async {
      final s = await _openLoan(tester);
      await tester.tap(find.text('Settle Loan'));
      await settle(tester);
      await tester.tap(find.text('Part payment'));
      await settle(tester);
      expect(
        _sent(
          s,
          'GET',
          ApiEndpoints.myLoanSettlementQuote,
        ).last.uri.queryParameters['settlement_type'],
        'PARTIAL',
      );

      final amount = find.byType(EditableText).at(1);
      await tester.enterText(amount, '60500');
      await settle(tester);
      expect(find.textContaining('That pays the whole loan'), findsOneWidget);
      ElevatedButton save() => tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Save Draft'),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await _scrollTo(tester, find.text('Save Draft'));
      expect(save().onPressed, isNull);

      await _scrollTo(tester, amount, up: true);
      await tester.enterText(amount, '20500');
      await settle(tester);
      // 500 of it is overdue interest, so 20,000 comes off the balance.
      expect(find.text('40,000.00'), findsOneWidget);
      await _tap(tester, find.text('Pay less each month'));
      await _scrollTo(tester, find.text('Save Draft'));
      await _tap(tester, find.text('Save Draft'));
      final body =
          _sent(s, 'POST', ApiEndpoints.myLoanSettlementCreate).single.body
              as Map;
      expect(body['settlement_type'], 'PARTIAL');
      expect(body['amount'], '20500');
      expect(body['reschedule_option'], 'PAY_LESS');
      await clearToasts(tester);
    });

    testWidgets('is refused up front when the loan cannot be settled', (
      tester,
    ) async {
      await _openLoan(tester, quote: _quote(undisbursed: '15000.00'));
      await tester.tap(find.text('Settle Loan'));
      await settle(tester);
      expect(
        find.textContaining('15,000.00 of this loan has not been paid out'),
        findsOneWidget,
      );
    });

    testWidgets('is not offered while one is open', (tester) async {
      await _openLoan(tester, settlements: [_settlement(status: 'PENDING')]);
      expect(find.text('Settle in Full #5'), findsOneWidget);
      expect(find.text('Settle Loan'), findsNothing);
    });
  });

  group("the employee's settlement", () {
    testWidgets('a draft is submitted, then can only be taken back', (
      tester,
    ) async {
      var status = 'DRAFT';
      final s = await _openSettlement(
        tester,
        () => _settlement(status: status),
      );
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      status = 'PENDING';
      await tester.tap(find.text('Submit'));
      await settle(tester);
      expect(
        _sent(s, 'POST', ApiEndpoints.myLoanSettlementSubmit('5')),
        isEmpty,
      );
      await tester.tap(find.text('Submit').last);
      await settle(tester);
      expect(
        _sent(s, 'POST', ApiEndpoints.myLoanSettlementSubmit('5')),
        hasLength(1),
      );
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Cancel Settlement'), findsOneWidget);
      await clearToasts(tester);
    });

    testWidgets('shows what was received, and what was voided and why', (
      tester,
    ) async {
      await _openSettlement(
        tester,
        () => _settlement(
          status: 'PARTIALLY_RECEIVED',
          receipts: [
            {
              'id': 1,
              'amount': '20000.00',
              'receipt_date': '2026-12-20',
              'payment_method_label': 'Cheque',
              'cheque_number': '77',
              'status': 'VOIDED',
              'status_label': 'Voided',
              'void_reason': 'Cheque bounced',
            },
          ],
        ),
      );
      await _scrollTo(tester, find.textContaining('Cheque bounced'));
      expect(find.text('Voided'), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
    });

    testWidgets('a closed one takes no more proof', (tester) async {
      await _openSettlement(
        tester,
        () => _settlement(
          status: 'COMPLETED',
          attachments: [
            {'id': 3, 'original_filename': 'slip.pdf', 'file_size': 10},
          ],
        ),
      );
      await _scrollTo(tester, find.text('slip.pdf'));
      expect(find.byTooltip('Remove file'), findsNothing);
      expect(find.textContaining('Add file'), findsNothing);
    });

    testWidgets("shows the server's refusal, and Retry loads it", (
      tester,
    ) async {
      var refuse = true;
      await startApp(
        tester,
        signedIn: true,
        configure: (s) => s.on(
          'GET',
          ApiEndpoints.myLoanSettlementDetails('5'),
          (_) => refuse
              ? const FakeResponse(400, {'error': 'Settlement not found.'})
              : FakeResponse(200, _settlement()),
        ),
      );
      await _push(tester, AppRoutes.myLoanSettlementDetails, 5);
      expect(find.text('Settlement not found.'), findsOneWidget);
      refuse = false;
      await tester.tap(find.text('Retry'));
      await settle(tester);
      expect(find.text('Status DRAFT'), findsOneWidget);
    });
  });

  testWidgets(
    'an approver reads who asked, and changes nothing but the chain',
    (tester) async {
      await _openSettlement(
        tester,
        () => _settlement(
          status: 'PENDING',
          signatories: {
            'overall_status': 'PENDING',
            'task_type': 'loan_settlement',
            'data': {
              '1': [
                {'pk': 1, 'status': 'PENDING'},
              ],
            },
          },
        ),
        own: false,
      );
      expect(find.byTooltip('Signatories'), findsOneWidget);
      expect(find.text('Cancel Settlement'), findsNothing);
      await _scrollTo(tester, find.text('Rahim Uddin (TCL-0001)'));
    },
  );
}
