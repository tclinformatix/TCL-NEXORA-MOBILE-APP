import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/screens/accounting/tabs/currency.dart';
import 'package:nexora/screens/accounting/tabs/fx_rates.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

class _Repository extends Fake implements AcountingConfigurationRepository {}

/// The five accounting tabs share one provider.
void main() {
  late AccountingConfigurationProvider provider;

  Future<void> show(WidgetTester tester, Widget tab) async {
    provider = AccountingConfigurationProvider(repository: _Repository());
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(home: DefaultTabController(length: 5, child: tab)),
      ),
    );
    await tester.pump();
  }

  testWidgets('a tab ignores what only another tab shows', (tester) async {
    await show(tester, Currency(refresh: () {}));
    provider.setPermissions(viewPermission: true);
    await tester.pump();
    final tab = tester.element(find.byType(Currency));

    provider.setSelectedCurrencyFilter(
      CurrencyModel(
        id: 1,
        companyUuid: 'c-1',
        code: 'BDT',
        name: 'Taka',
        symbol: '৳',
        precision: 2,
      ),
    );
    expect(tab.dirty, isFalse);
  });

  testWidgets('a tab follows what it does show', (tester) async {
    await show(tester, FxRates(refresh: () {}));
    expect(find.byType(NoPermissionDialog), findsOneWidget);

    provider.setPermissions(viewPermission: true);
    await tester.pump();
    expect(find.byType(NoPermissionDialog), findsNothing);
  });
}
