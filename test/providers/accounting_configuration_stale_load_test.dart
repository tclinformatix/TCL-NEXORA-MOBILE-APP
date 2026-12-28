import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

class _Repository extends Fake implements AcountingConfigurationRepository {
  final currencies = <String, Completer<List<CurrencyModel>>>{};

  @override
  Future<AccountingConfig> fetchConfig(String primaryKey) async =>
      throw ApiException(statusCode: 404);

  @override
  Future<List<CurrencyModel>> fetchCurrencies(String companyUuid) =>
      currencies.putIfAbsent(companyUuid, Completer.new).future;

  @override
  Future<List<FiscalYearModel>> fetchFiscalYears({
    required String companyUuid,
  }) async => const [];

  @override
  Future<List<FiscalPeriodModel>> fetchFiscalPeriods({
    required String companyUuid,
  }) async => const [];
}

void main() {
  test('a slow answer for the company just left is dropped', () async {
    final repository = _Repository();
    final provider = AccountingConfigurationProvider(repository: repository);
    Future<void> settle() => Future<void>.delayed(Duration.zero);

    unawaited(provider.selectCompany('a'));
    await settle();
    unawaited(provider.selectCompany('b'));
    await settle();

    repository.currencies['b']!.complete(const []);
    await settle();
    repository.currencies['a']!.completeError(
      ApiException(message: 'company a failed'),
    );
    await settle();

    expect(provider.currenciesStatus, DataUiStatus.loaded);
    expect(provider.currenciesError, isNull);
    provider.dispose();
  });
}
