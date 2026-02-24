import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/accounting_config_company_model.dart';
import 'package:nexora/models/accounting_config_model.dart';
import 'package:nexora/models/accounting_config_utils_model.dart';
import 'package:nexora/models/currency_model.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

enum AccountingConfigurationStatus { initial, loading, loaded, empty, error }

class AccountingConfigurationProvider extends ChangeNotifier {
  final AcountingConfigurationRepository _repository;

  AccountingConfigurationProvider({required AcountingConfigurationRepository repository})
      : _repository = repository;

  AccountingConfigurationStatus _utilsStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _configStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _currenciesStatus = AccountingConfigurationStatus.initial;

  String? _utilsError;
  String? _currenciesError;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  List<FiscalYearModel> _fiscalYearsFromUtils = const [];
  List<List<String>> _entityTypesFromUtils = const [];



  String? _configError;
  AccountingConfig? _config;

  String? _selectedCompanyUuid;

  List<CurrencyModel> _currencies = const [];

  AccountingConfigurationStatus get utilsStatus => _utilsStatus;
  AccountingConfigurationStatus get configStatus => _configStatus;
  AccountingConfigurationStatus get currenciesStatus => _currenciesStatus;

  String? get utilsError => _utilsError;
  String? get configError => _configError;
  String? get currenciesError => _currenciesError;

  List<AccountingConfigCompanyModel> get companies => _companiesFromUtils;
  List<FiscalYearModel> get fiscalYears => _fiscalYearsFromUtils;
  List<List<String>> get entityTypes => _entityTypesFromUtils;

  AccountingConfig? get config => _config;

  String? get selectedCompanyUuid => _selectedCompanyUuid;
  AccountingConfigCompanyModel? get selectedCompany {
    final uuid = _selectedCompanyUuid;
    if (uuid == null) return null;
    try {
      return _companiesFromUtils.firstWhere((c) => c.id == uuid);
    } catch (_) {
      return null;
    }
  }

  List<CurrencyModel> get currencies => _currencies;

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == AccountingConfigurationStatus.loading || _utilsStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _utilsStatus = AccountingConfigurationStatus.loading;
    _utilsError = null;
    notifyListeners();

    try {
      final utils = await _repository.fetchUtils();
      _companiesFromUtils = utils?.accountingConfigCompanies ?? const [];
      _fiscalYearsFromUtils = utils?.fiscalYears ?? const [];
      _entityTypesFromUtils = utils?.entityTypes ?? const [];

      if (_selectedCompanyUuid == null && _companiesFromUtils.isNotEmpty) {
        _selectedCompanyUuid = _companiesFromUtils.first.id;
      }

      _utilsStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();

      if (_selectedCompanyUuid != null) {
        await fetchConfig(primaryKey: _selectedCompanyUuid!);
        await fetchCurrencies();
      }
    } on ApiException catch (e) {
      _utilsStatus = AccountingConfigurationStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = AccountingConfigurationStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchCurrencies() async {
    _currenciesStatus = AccountingConfigurationStatus.loading;
    _currenciesError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _currencies = const [];
        _currenciesStatus = AccountingConfigurationStatus.error;
        _currenciesError = 'No company selected';
        notifyListeners();
        return;
      }

      final currencies = await _repository.fetchCurrencies(companyUuid);
      _currencies = currencies;
      if(_currencies.isEmpty) {
        _currenciesStatus = AccountingConfigurationStatus.empty;
      }
      _currenciesStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _currencies = const [];
      _currenciesError = e.message ?? 'Failed to load currencies';
      _currenciesStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    } catch (_) {
      _currencies = const [];
      _currenciesError = 'Network error. Please check your connection and try again.';
      _currenciesStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    }
  }

  Future<void> selectCompany(String? uuid) async {
    _selectedCompanyUuid = uuid;
    notifyListeners();

    if (uuid == null) {
      _config = null;
      _configStatus = AccountingConfigurationStatus.initial;
      _configError = null;
      _currencies = const [];
      _currenciesError = null;
      notifyListeners();
      return;
    }

    await fetchConfig(primaryKey: uuid);
    await fetchCurrencies();
  }

  Future<void> fetchConfig({required String primaryKey}) async {
    _configStatus = AccountingConfigurationStatus.loading;
    _configError = null;
    notifyListeners();

    try {
      final config = await _repository.fetchConfig(primaryKey);
      _config = config;
      _configStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _config = null;
      if (e.statusCode == 404) {
        _configStatus = AccountingConfigurationStatus.empty;
        _configError = null;
      } else {
        _configStatus = AccountingConfigurationStatus.error;
        _configError = e.message ?? 'Failed to load configuration';
      }
      notifyListeners();
    } catch (_) {
      _config = null;
      _configStatus = AccountingConfigurationStatus.error;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> createConfig({required AccountingConfig config}) async {
    try {
      _configStatus = AccountingConfigurationStatus.loading;
      _configError = null;
      notifyListeners();

      final createdConfig = await _repository.createConfig(config);
      if (createdConfig.companyUuid != null) {
        await fetchConfig(primaryKey: createdConfig.companyUuid!);
      }
      _configStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();

      CustomToast.showToast('Configuration created successfully', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _configStatus = AccountingConfigurationStatus.error;
      _configError = e.message ?? 'Failed to create configuration';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    } catch (_) {
      _configStatus = AccountingConfigurationStatus.error;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    }
  }

  Future<bool> updateConfig({required String primaryKey, required AccountingConfig newConfig}) async {
    final existing = _config;
    if (existing == null) {
      log(
        'No existing configuration to update',
        name: 'AccountingConfigurationProvider.updateConfig',
      );
      CustomToast.showToast('No existing configuration to update', type: ToastType.warning);
      return false;
    }

    final diff = _diffConfig(existing, newConfig);
    if (diff == null) {
      CustomToast.showToast('No changes to update', type: ToastType.info);
      return true;
    }

    try {
      _configStatus = AccountingConfigurationStatus.loading;
      _configError = null;
      notifyListeners();

      await _repository.updateConfig(primaryKey, diff);
      CustomToast.showToast('Configuration updated successfully', type: ToastType.success);
      _configStatus = AccountingConfigurationStatus.loaded;
      await fetchConfig(primaryKey: primaryKey);

      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _configStatus = AccountingConfigurationStatus.error;
      _configError = e.message ?? 'Failed to update configuration';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    } catch (_) {
      _configStatus = AccountingConfigurationStatus.error;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    }
  }

  Future<bool> deleteConfig({required String primaryKey}) async {
    try {
      _configStatus = AccountingConfigurationStatus.loading;
      _configError = null;
      notifyListeners();

      await _repository.deleteConfig(primaryKey);
      CustomToast.showToast('Accounting configuration deleted successfully', type: ToastType.success);
      _configStatus = AccountingConfigurationStatus.empty;
      await fetchConfig(primaryKey: primaryKey);
      notifyListeners();
      return true;
    } catch (_) {
      _configStatus = AccountingConfigurationStatus.error;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    }
  }

  AccountingConfig? _diffConfig(AccountingConfig oldConfig, AccountingConfig newConfig) {
    bool changed = false;

    T? pick<T>(T? oldV, T? newV) {
      if (newV == oldV) return null;
      if (newV == "" && oldV == null) return null;
      if (newV == null && oldV == "") return null;
      changed = true;
      return newV;
    }

    final diff = AccountingConfig(
      primaryKey: null,
      companyUuid: oldConfig.companyUuid,
      companyName: null,
      codeFormat: pick(oldConfig.codeFormat, newConfig.codeFormat),
      spacingStrategy: pick(oldConfig.spacingStrategy, newConfig.spacingStrategy),
      getSpacingStrategyDisplay: null,
      maxHierarchyDepth: pick(oldConfig.maxHierarchyDepth, newConfig.maxHierarchyDepth),
      allowTransactionsOnHeader: pick(oldConfig.allowTransactionsOnHeader, newConfig.allowTransactionsOnHeader),
      coaType: pick(oldConfig.coaType, newConfig.coaType),
      syncDepth: pick(oldConfig.syncDepth, newConfig.syncDepth),
      coaEntityType: pick(oldConfig.coaEntityType, newConfig.coaEntityType),
      coaEntityTypeDisplay: null,
      enforceParentTypeMatch: pick(oldConfig.enforceParentTypeMatch, newConfig.enforceParentTypeMatch),
      fiscalYearStartMonth: pick(oldConfig.fiscalYearStartMonth, newConfig.fiscalYearStartMonth),
      fiscalYearStartDay: pick(oldConfig.fiscalYearStartDay, newConfig.fiscalYearStartDay),
      currency: pick(oldConfig.currency, newConfig.currency),
      currencyCode: pick(oldConfig.currencyCode, newConfig.currencyCode),
      enableMultiCurrency: pick(oldConfig.enableMultiCurrency, newConfig.enableMultiCurrency),
      industryTemplate: pick(oldConfig.industryTemplate, newConfig.industryTemplate),
      createdAt: oldConfig.createdAt,
      updatedAt: newConfig.updatedAt,
    );

    log(
      'diff: ${diff.toJson()}',
      name: 'AccountingConfigurationProvider.diffConfig',
    );

    if (!changed) return null;
    return diff;
  }
}
