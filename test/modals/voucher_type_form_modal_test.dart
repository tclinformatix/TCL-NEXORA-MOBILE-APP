import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/accounting/voucher_type_form_modal.dart';
import 'package:nexora/models/accounting/accounting_voucher_type_models.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/repositories/accountingRepositories/accounting_voucher_repository.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

Map<String, dynamic> _company(String id, String name) => {
  'id': id,
  'company_name': name,
};

/// Each company has its own currencies; no company means "the first one".
class _Repo extends Fake implements AccountingVoucherRepository {
  final asked = <String?>[];

  @override
  Future<AccountingVoucherUtilsModel?> fetchUtils({String? companyUuid}) async {
    asked.add(companyUuid);
    return AccountingVoucherUtilsModel.fromJson({
      'companies': [_company('c-1', 'Acme'), _company('c-2', 'Beta')],
      'company_currency': switch (companyUuid) {
        'c-2' => [
          {'id': 20, 'code': 'BDT', 'name': 'Taka'},
        ],
        _ => [
          {'id': 10, 'code': 'USD', 'name': 'US Dollar'},
        ],
      },
    });
  }
}

class _Launch {
  Object? result;
  bool closed = false;
}

void main() {
  late _Repo repo;
  late AccountingVoucherTypeProvider provider;

  setUp(() {
    repo = _Repo();
    provider = AccountingVoucherTypeProvider(repository: repo);
  });

  Future<_Launch> open(WidgetTester tester, Widget modal) async {
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // The list screen has loaded its own company (Acme) first.
    await provider.fetchUtils();
    final launch = _Launch();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: ToastificationWrapper(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    launch.result = await Navigator.push<Object?>(
                      context,
                      MaterialPageRoute(builder: (_) => Scaffold(body: modal)),
                    );
                    launch.closed = true;
                  },
                  child: const Text('launch'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('launch'));
    await tester.pumpAndSettle();
    return launch;
  }

  Finder field(String label, {int at = 0}) => find
      .descendant(
        of: find.byWidgetPredicate(
          (w) => w is CustomTextFormField && w.label == label,
        ),
        matching: find.byType(TextField),
      )
      .at(at);

  Future<void> tapText(
    WidgetTester tester,
    String text, {
    bool first = false,
  }) async {
    final f = first ? find.text(text).first : find.text(text).last;
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('create offers the chosen company\'s own currencies', (
    tester,
  ) async {
    final launch = await open(
      tester,
      const VoucherTypeFormModal(mode: VoucherTypeFormMode.create),
    );
    expect(find.text('Create Voucher Type'), findsOneWidget);
    // The first company is picked for the user, with its currencies loaded.
    expect(repo.asked, [null, 'c-1', null, 'c-1']);

    await tapText(tester, 'Acme', first: true);
    await tapText(tester, 'Beta');
    expect(repo.asked.last, 'c-2');

    await tapText(tester, 'Select currency');
    expect(find.text('BDT - Taka'), findsOneWidget);
    expect(
      find.text('USD - US Dollar'),
      findsNothing,
      reason: 'Acme\'s currency, not Beta\'s',
    );
    await tapText(tester, 'BDT - Taka');

    await tester.enterText(field('Voucher Type Name'), 'Bank Payment');
    await tapText(tester, 'General', first: true);
    await tapText(tester, 'Bank');

    expect(
      find.text(
        'No fields added. Click "Add Field" to define custom data fields.',
      ),
      findsOneWidget,
    );
    for (var i = 0; i < 3; i++) {
      await tapText(tester, 'Add Field');
    }
    await tester.enterText(field('Field name', at: 0), 'cheque_no');
    await tester.enterText(field('Value', at: 0), 'A-1');
    await tester.enterText(field('Field name', at: 1), 'copies');
    await tester.tap(find.text('Text').at(1));
    await tester.pumpAndSettle();
    await tapText(tester, 'Integer Number');
    await tester.enterText(field('Value', at: 1), '3');
    await tester.enterText(field('Field name', at: 2), 'rate');
    await tester.tap(find.text('Text').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Decimal Number');
    await tester.enterText(field('Value', at: 2), '1.5');

    await tapText(tester, 'Save Voucher Type');
    final v = launch.result as VoucherTypeModel;
    expect(
      [v.companyUuid, v.companyName, v.name, v.category, v.defaultCurrencyId],
      ['c-2', 'Beta', 'Bank Payment', 'BANK', 20],
    );
    expect(v.requiredFields, {
      'cheque_no': 'string',
      'copies': 'int',
      'rate': 'float',
    });
    expect(v.requiredFieldsValues, {
      'cheque_no': 'A-1',
      'copies': 3,
      'rate': 1.5,
    });
  });

  testWidgets('create needs a name, a currency and a named field', (
    tester,
  ) async {
    final launch = await open(
      tester,
      const VoucherTypeFormModal(mode: VoucherTypeFormMode.create),
    );
    await tapText(tester, 'Add Field');
    await tapText(tester, 'Save Voucher Type');

    expect(launch.closed, isFalse);
    expect(find.text('This field is required'), findsNWidgets(2));
    expect(find.text('Required'), findsOneWidget);

    // A field row can be taken away again.
    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsNothing);
  });

  testWidgets('edit loads the voucher\'s fields and keeps its id', (
    tester,
  ) async {
    final launch = await open(
      tester,
      VoucherTypeFormModal(
        mode: VoucherTypeFormMode.edit,
        initialVoucher: VoucherTypeModel(
          id: 'vt-1',
          companyUuid: 'c-2',
          companyName: 'Beta',
          code: 'BP',
          name: 'Bank Payment',
          category: 'BANK',
          allowManual: true,
          sequencePrefix: 'BP-',
          defaultCurrencyId: 20,
          defaultCurrencyName: 'Taka',
          requiredFields: const {'cheque_no': 'string'},
          requiredFieldsValues: const {'cheque_no': 'A-9'},
        ),
      ),
    );
    expect(find.text('Edit Voucher Type'), findsOneWidget);
    expect(repo.asked.last, 'c-2');
    expect(find.text('BDT - Taka'), findsOneWidget);
    expect(tester.widget<TextField>(field('Value')).controller!.text, 'A-9');

    await tester.enterText(field('Voucher Type Name'), 'Bank Pay');
    await tapText(tester, 'Save Voucher Type');
    final v = launch.result as VoucherTypeModel;
    expect(
      [v.id, v.code, v.sequencePrefix, v.name, v.category, v.defaultCurrencyId],
      ['vt-1', 'BP', 'BP-', 'Bank Pay', 'BANK', 20],
    );
    expect(v.requiredFieldsValues, {'cheque_no': 'A-9'});
  });

  testWidgets('view only closes', (tester) async {
    final launch = await open(
      tester,
      VoucherTypeFormModal(
        mode: VoucherTypeFormMode.view,
        initialVoucher: VoucherTypeModel(
          id: 'vt-1',
          companyUuid: 'c-1',
          companyName: 'Acme',
          code: 'GV',
          name: 'General',
          category: 'GENERAL',
          allowManual: true,
          sequencePrefix: 'GV-',
          defaultCurrencyId: 10,
          defaultCurrencyName: 'US Dollar',
          requiredFields: null,
          requiredFieldsValues: null,
        ),
      ),
    );
    expect(find.text('View Voucher Type Details'), findsOneWidget);
    expect(find.text('Save Voucher Type'), findsNothing);
    expect(find.text('Add Field'), findsNothing);
    await tapText(tester, 'Close');
    expect(launch.closed, isTrue);
    expect(launch.result, isNull);
  });
}
