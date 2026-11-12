import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/salary_advance_management_models.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_details_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/modals/salary_advance_disburse_modal.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

SalaryAdvanceListItemModel _item(
  int id,
  String name, {
  String amount = '5000.00',
  String status = 'APPROVED',
  String disbursed = '0.00',
  String? left,
}) => SalaryAdvanceListItemModel.fromJson({
  'id': id,
  'employee_id': 'TCL$id',
  'employee_name': name,
  'advance_amount': amount,
  'status': status,
  'disbursed_total': disbursed,
  if (left != null) 'outstanding_to_disburse': left,
});

class _FakeRepository implements SalaryAdvanceManagementRepository {
  final batches = <Map<String, dynamic>>[];

  @override
  Future<SalaryAdvanceDisburseBatchResult> disburseBatch(
    Map<String, dynamic> data,
  ) async {
    batches.add(data);
    return SalaryAdvanceDisburseBatchResult.fromJson({
      'message': 'Disbursed',
      'count': (data['items'] as List).length,
    });
  }

  @override
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async => const [];

  @override
  Future<List<SalaryAdvanceErpChequeBookModel>> fetchErpChequeBooks({
    required int companyId,
    String? bankAccountId,
  }) async => [
    SalaryAdvanceErpChequeBookModel(
      id: 'cb-1',
      chequeBookNo: 'CB-0001',
      availableLeaves: 20,
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _tallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The test font is far wider than the real one: ignore overflow only.
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

void main() {
  group('bulk disburse', () {
    Future<_FakeRepository> openBulk(
      WidgetTester tester,
      List<SalaryAdvanceListItemModel> items,
    ) async {
      _tallPhone(tester);
      final repo = _FakeRepository();
      final provider = SalaryAdvanceManagementProvider(repository: repo);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: ToastificationWrapper(
            child: MaterialApp(
              navigatorKey: AppRoutes.navigatorKey,
              home: Scaffold(
                body: SalaryAdvanceBulkDisburseModal(
                  companyId: 1,
                  items: items,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('lists what is left per advance and pays all of it by default '
        'in one voucher', (tester) async {
      final repo = await openBulk(tester, [
        _item(1, 'Ahsanul Shanto'),
        _item(
          2,
          'Syed Niloy',
          amount: '8000.00',
          status: 'PARTIALLY_DISBURSED',
          disbursed: '5000.00',
          left: '3000.00',
        ),
      ]);

      expect(find.textContaining('Paying now ৳8,000.00'), findsOneWidget);
      expect(find.textContaining('1 voucher for this batch'), findsOneWidget);
      expect(
        find.textContaining('Left to disburse: ৳5,000.00'),
        findsOneWidget,
      );
      // A part-paid advance offers only the balance.
      expect(
        find.textContaining('Left to disburse: ৳3,000.00'),
        findsOneWidget,
      );

      await tester.tap(find.text('Disburse Selected (2)'));
      await tester.pumpAndSettle();

      final payload = repo.batches.single;
      expect(payload['items'], [
        {'id': 1, 'disbursed_amount': '5000.00'},
        {'id': 2, 'disbursed_amount': '3000.00'},
      ]);
      // Advances open on cash, as the web's advance pages do.
      expect(payload['payment_method'], 'CASH');
      await _settleToasts(tester);
    });

    testWidgets('a lowered amount is sent for that row and the rest is left '
        'to pay later', (tester) async {
      final repo = await openBulk(tester, [
        _item(1, 'Ahsanul Shanto'),
        _item(2, 'Syed Niloy', amount: '3000.00'),
      ]);

      await tester.enterText(find.byType(TextField).first, '1250.50');
      await tester.pump();

      expect(find.text('Left after: ৳3,749.50'), findsOneWidget);
      expect(find.textContaining('Paying now ৳4,250.50'), findsOneWidget);

      await tester.tap(find.text('Disburse Selected (2)'));
      await tester.pumpAndSettle();

      expect(repo.batches.single['items'], [
        {'id': 1, 'disbursed_amount': '1250.50'},
        {'id': 2, 'disbursed_amount': '3000.00'},
      ]);
      await _settleToasts(tester);
    });

    testWidgets('an amount over what is left is refused before the batch is '
        'sent', (tester) async {
      final repo = await openBulk(tester, [_item(1, 'Ahsanul Shanto')]);

      await tester.enterText(find.byType(TextField).first, '6000');
      await tester.pump();
      expect(find.text('Only ৳5,000.00 is left'), findsOneWidget);

      await tester.tap(find.text('Disburse Selected (1)'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(repo.batches, isEmpty);
      expect(
        find.text('Ahsanul Shanto: Only ৳5,000.00 is left'),
        findsOneWidget,
      );
      await _settleToasts(tester);
    });

    testWidgets('a server that sends no balance is taken to owe the whole '
        'advance', (tester) async {
      final repo = await openBulk(tester, [
        SalaryAdvanceListItemModel.fromJson({
          'id': 3,
          'employee_id': 'TCL3',
          'employee_name': 'Older Server',
          'advance_amount': '2000.00',
          'status': 'APPROVED',
        }),
      ]);

      await tester.tap(find.text('Disburse Selected (1)'));
      await tester.pumpAndSettle();

      expect(repo.batches.single['items'], [
        {'id': 3, 'disbursed_amount': '2000.00'},
      ]);
      await _settleToasts(tester);
    });
  });

  group('single disburse', () {
    testWidgets('a cheque goes in a nested object, which is what the server '
        'reads', (tester) async {
      _tallPhone(tester);
      final provider = SalaryAdvanceDetailsProvider(
        repository: _FakeRepository(),
      );
      Map<String, dynamic>? sent;
      await tester.pumpWidget(
        ToastificationWrapper(
          child: MaterialApp(
            navigatorKey: AppRoutes.navigatorKey,
            home: Scaffold(
              body: SalaryAdvanceDisburseModal(
                companyId: 1,
                employeeName: 'Ahsanul Shanto',
                employeeId: 'TCL10125',
                outstanding: '3000.00',
                pickers: provider,
                onSubmit: (payload) async {
                  sent = payload;
                  return true;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Still to disburse: ৳3,000.00'), findsOneWidget);
      expect(
        find.text('Lower it to pay part now and the rest later.'),
        findsOneWidget,
      );
      await tester.enterText(_field('Amount'), '1000');

      await tester.tap(find.text('Cheque'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Cheque Book'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('CB-0001'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirm Disbursement'));
      await tester.pumpAndSettle();

      final payload = sent!;
      expect(payload['disbursed_amount'], '1000');
      expect(payload['payment_method'], 'CHEQUE');
      // Not flat: a flat cheque_book_id would be ignored.
      expect(payload.containsKey('cheque_book_id'), isFalse);
      final cheque = payload['cheque'] as Map<String, dynamic>;
      expect(cheque['cheque_book_id'], 'cb-1');
      expect(cheque['payee_name'], 'Ahsanul Shanto');
      expect(cheque['cheque_number'], '');
      expect(cheque['is_post_dated'], isFalse);
      await _settleToasts(tester);
    });

    testWidgets('the recovery note says when salary recovery starts', (
      tester,
    ) async {
      _tallPhone(tester);
      await tester.pumpWidget(
        ToastificationWrapper(
          child: MaterialApp(
            home: Scaffold(
              body: SalaryAdvanceDisburseModal(
                companyId: 1,
                employeeName: 'Ahsanul Shanto',
                employeeId: 'TCL10125',
                outstanding: '3000.00',
                pickers: SalaryAdvanceDetailsProvider(
                  repository: _FakeRepository(),
                ),
                recoveryNote: 'Payroll recovers what has been disbursed so far',
                onSubmit: (_) async => true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Payroll recovers what has been disbursed so far'),
        findsOneWidget,
      );
    });
  });
}
