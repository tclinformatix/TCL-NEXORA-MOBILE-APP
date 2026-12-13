import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/accounting/accounting_config_currency_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_period_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_year_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fxrate_form_modal.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:provider/provider.dart';

import 'golden_frames.dart';

final _usd = CurrencyModel(
  id: 1,
  companyUuid: 'c-1',
  code: 'USD',
  name: 'US Dollar',
  symbol: r'$',
  precision: 2,
);
final _bdt = CurrencyModel(
  id: 2,
  companyUuid: 'c-1',
  code: 'BDT',
  name: 'Taka',
  symbol: '৳',
  precision: 2,
);
final _fy = FiscalYearModel(
  id: 'fy-26',
  companyId: 'c-1',
  companyName: 'Acme',
  startDate: DateTime(2026, 1, 1),
  endDate: DateTime(2026, 12, 31),
  isActive: true,
  isClosed: false,
  fiscalPeriods: const [],
);

class _Repo extends Fake implements AcountingConfigurationRepository {
  @override
  Future<List<FiscalYearModel>> fetchFiscalYears({
    required String companyUuid,
  }) async => [_fy];

  @override
  Future<List<FiscalPeriodModel>> fetchFiscalPeriods({
    required String companyUuid,
  }) async => const [];
}

void main() {
  late AccountingConfigurationProvider provider;

  setUp(() async {
    provider = AccountingConfigurationProvider(repository: _Repo());
    await provider.selectCompany('c-1');
  });

  Widget withProvider(Widget modal) =>
      ChangeNotifierProvider.value(value: provider, child: modal);

  goldenTest(
    'currency form',
    fileName: 'currency_form',
    builder: () => GoldenTestGroup(
      children: [
        GoldenTestScenario(
          name: 'create',
          child: screenGroup(
            () => withProvider(
              const AccountingConfigCurrencyFormModal(
                mode: AccountingConfigurationCurrencyFormMode.create,
              ),
            ),
            sizes: const [phone],
          ),
        ),
        GoldenTestScenario(
          name: 'edit',
          child: screenGroup(
            () => withProvider(
              AccountingConfigCurrencyFormModal(
                mode: AccountingConfigurationCurrencyFormMode.edit,
                initialCurrency: _usd,
              ),
            ),
            sizes: const [phone],
          ),
        ),
      ],
    ),
  );

  goldenTest(
    'FX rate form',
    fileName: 'fx_rate_form',
    builder: () => screenGroup(
      () => AccountingConfigurationFxRateFormModal(
        mode: AccountingConfigurationFxRateFormMode.edit,
        currencies: [_usd, _bdt],
        companyUuid: 'c-1',
        initialFxRate: FxRateModel(
          id: 'fx-1',
          fromCurrencyId: 1,
          toCurrencyId: 2,
          fromCurrencyCode: 'USD',
          toCurrencyCode: 'BDT',
          rate: '121.5',
          date: DateTime(2026, 1, 1),
          companyUuid: 'c-1',
        ),
      ),
    ),
  );

  goldenTest(
    'fiscal year form',
    fileName: 'fiscal_year_form',
    builder: () => screenGroup(
      () => withProvider(
        AccountingConfigurationFiscalYearFormModal(
          mode: AccountingConfigurationFiscalYearFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalYear: _fy,
        ),
      ),
    ),
  );

  goldenTest(
    'fiscal period form',
    fileName: 'fiscal_period_form',
    builder: () => screenGroup(
      () => withProvider(
        AccountingConfigurationFiscalPeriodFormModal(
          mode: AccountingConfigurationFiscalPeriodFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalPeriod: FiscalPeriodModel(
            id: 'p-1',
            fiscalYearId: 'fy-26',
            name: 'January 2026',
            startDate: DateTime(2026, 1, 1),
            endDate: DateTime(2026, 1, 31),
            status: FiscalPeriodStatus.open,
          ),
        ),
      ),
    ),
  );

  goldenTest(
    'configuration form',
    fileName: 'configuration_form',
    builder: () => screenGroup(
      () => AccountingConfigurationFormModal(
        mode: AccountingConfigurationFormMode.edit,
        currencies: [_usd, _bdt],
        coaEntityTypes: const [
          ['PROJECT', 'Project'],
        ],
        initialConfig: AccountingConfig(
          primaryKey: 'cfg-1',
          companyUuid: 'c-1',
          companyName: 'Acme',
          codeFormat: 'HIERARCHICAL',
          spacingStrategy: 'LARGE',
          getSpacingStrategyDisplay: null,
          maxHierarchyDepth: 5,
          allowTransactionsOnHeader: false,
          coaType: 'SINGLE',
          syncDepth: 0,
          coaEntityType: null,
          coaEntityTypeDisplay: null,
          enforceParentTypeMatch: false,
          fiscalYearStartMonth: 7,
          fiscalYearStartDay: 1,
          currency: 2,
          currencyCode: 'BDT',
          enableMultiCurrency: false,
          industryTemplate: '',
          createdAt: null,
          updatedAt: null,
        ),
      ),
    ),
  );
}
