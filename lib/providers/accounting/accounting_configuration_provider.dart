import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:nexora/models/accounting_config_company_model.dart';
import 'package:nexora/models/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting_config_history_models.dart';
import 'package:nexora/models/accounting_config_model.dart';
import 'package:nexora/models/currency_model.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

import '../../models/accounting_config_fiscal_models.dart';

enum AccountingConfigurationStatus { initial, loading, loaded, empty, error }

enum AccountingHistoryType {
  configuration,
  currency,
  fxRate,
  fiscalYear,
  fiscalPeriod,
}

enum AccountingHistoryByIdType {
  currency,
  fxRate,
  fiscalYear,
  fiscalPeriod,
}

class AccountingConfigurationProvider extends ChangeNotifier {
  final AcountingConfigurationRepository _repository;

  AccountingConfigurationProvider({required AcountingConfigurationRepository repository})
      : _repository = repository;

  AccountingConfigurationStatus _utilsStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _configStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _currenciesStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fxRatesStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalYearsStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalPeriodsStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _configHistoryStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _currencyHistoryStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fxRateHistoryStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalYearHistoryStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalPeriodHistoryStatus = AccountingConfigurationStatus.initial;

  AccountingConfigurationStatus _currencyHistoryByIdStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fxRateHistoryByIdStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.initial;
  AccountingConfigurationStatus _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.initial;

  String? _utilsError;
  String? _configError;
  String? _currenciesError;
  String? _fxRatesError;
  String? _fiscalYearsError;
  String? _fiscalPeriodsError;
  String? _configHistoryError;
  String? _currencyHistoryError;
  String? _fxRateHistoryError;
  String? _fiscalYearHistoryError;
  String? _fiscalPeriodHistoryError;

  String? _currencyHistoryByIdError;
  String? _fxRateHistoryByIdError;
  String? _fiscalYearHistoryByIdError;
  String? _fiscalPeriodHistoryByIdError;

  List<AccountingConfigCompanyModel> _companiesFromUtils = const [];
  List<FiscalYearModel> _fiscalYearsFromUtils = const [];
  List<List<String>> _entityTypesFromUtils = const [];

  String? _selectedCompanyUuid;
  CurrencyModel? _selectedCurrencyFilter;

  AccountingConfig? _config;
  List<CurrencyModel> _currencies = const [];
  List<FxRateModel> _fxRates = const [];
  List<FiscalYearModel> _fiscalYears = const [];
  List<FiscalPeriodModel> _fiscalPeriods = const [];

  AccountingConfigHistoryResponse? _configHistory;
  AccountingConfigHistoryResponse? _currencyHistory;
  AccountingConfigHistoryResponse? _fxRateHistory;
  AccountingConfigHistoryResponse? _fiscalYearHistory;
  AccountingConfigHistoryResponse? _fiscalPeriodHistory;

  AccountingConfigHistoryByIdResponse<CurrencyHistoryByIdResponse>? _currencyHistoryById;
  AccountingConfigHistoryByIdResponse<FxRateHistoryByIdResponse>? _fxRateHistoryById;
  AccountingConfigHistoryByIdResponse<FiscalYearHistoryByIdResponse>? _fiscalYearHistoryById;
  AccountingConfigHistoryByIdResponse<FiscalPeriodHistoryByIdResponse>? _fiscalPeriodHistoryById;

  String? _lastCurrencyHistoryById;
  String? _lastFxRateHistoryById;
  String? _lastFiscalYearHistoryById;
  String? _lastFiscalPeriodHistoryById;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  void setHasViewPermission(bool value) {
    _hasViewPermission = value;
    notifyListeners();
  }

  void setHasCreatePermission(bool value) {
    _hasCreatePermission = value;
    notifyListeners();
  }

  void setHasEditPermission(bool value) {
    _hasEditPermission = value;
    notifyListeners();
  }

  void setHasDeletePermission(bool value) {
    _hasDeletePermission = value;
    notifyListeners();
  }

  void setHasAuditViewPermission(bool value) {
    _hasAuditViewPermission = value;
    notifyListeners();
  }

  void setPermissions({
    bool? viewPermission,
    bool? createPermission,
    bool? editPermission,
    bool? deletePermission,
    bool? auditViewPermission,
  }) {
    _hasViewPermission = viewPermission ?? _hasViewPermission;
    _hasCreatePermission = createPermission ?? _hasCreatePermission;
    _hasEditPermission = editPermission ?? _hasEditPermission;
    _hasDeletePermission = deletePermission ?? _hasDeletePermission;
    _hasAuditViewPermission = auditViewPermission ?? _hasAuditViewPermission;
    notifyListeners();
  }

  AccountingConfigurationStatus get utilsStatus => _utilsStatus;
  AccountingConfigurationStatus get configStatus => _configStatus;
  AccountingConfigurationStatus get currenciesStatus => _currenciesStatus;
  AccountingConfigurationStatus get fxRatesStatus => _fxRatesStatus;
  AccountingConfigurationStatus get fiscalYearsStatus => _fiscalYearsStatus;
  AccountingConfigurationStatus get fiscalPeriodsStatus => _fiscalPeriodsStatus;
  AccountingConfigurationStatus get configHistoryStatus => _configHistoryStatus;
  AccountingConfigurationStatus get currencyHistoryStatus => _currencyHistoryStatus;
  AccountingConfigurationStatus get fxRateHistoryStatus => _fxRateHistoryStatus;
  AccountingConfigurationStatus get fiscalYearHistoryStatus => _fiscalYearHistoryStatus;
  AccountingConfigurationStatus get fiscalPeriodHistoryStatus => _fiscalPeriodHistoryStatus;

  AccountingConfigurationStatus get currencyHistoryByIdStatus => _currencyHistoryByIdStatus;
  AccountingConfigurationStatus get fxRateHistoryByIdStatus => _fxRateHistoryByIdStatus;
  AccountingConfigurationStatus get fiscalYearHistoryByIdStatus => _fiscalYearHistoryByIdStatus;
  AccountingConfigurationStatus get fiscalPeriodHistoryByIdStatus => _fiscalPeriodHistoryByIdStatus;

  String? get utilsError => _utilsError;
  String? get configError => _configError;
  String? get currenciesError => _currenciesError;
  String? get fxRatesError => _fxRatesError;
  String? get fiscalYearsError => _fiscalYearsError;
  String? get fiscalPeriodsError => _fiscalPeriodsError;
  String? get configHistoryError => _configHistoryError;
  String? get currencyHistoryError => _currencyHistoryError;
  String? get fxRateHistoryError => _fxRateHistoryError;
  String? get fiscalYearHistoryError => _fiscalYearHistoryError;
  String? get fiscalPeriodHistoryError => _fiscalPeriodHistoryError;

  String? get currencyHistoryByIdError => _currencyHistoryByIdError;
  String? get fxRateHistoryByIdError => _fxRateHistoryByIdError;
  String? get fiscalYearHistoryByIdError => _fiscalYearHistoryByIdError;
  String? get fiscalPeriodHistoryByIdError => _fiscalPeriodHistoryByIdError;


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

  Future<void> fetchCurrencyHistory({bool force = false}) async {
    if (!force && (_currencyHistoryStatus == AccountingConfigurationStatus.loading || _currencyHistoryStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _currencyHistoryStatus = AccountingConfigurationStatus.loading;
    _currencyHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _currencyHistory = null;
        _currencyHistoryStatus = AccountingConfigurationStatus.error;
        _currencyHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchCurrencyModelHistory(companyUuid: companyUuid);
      _currencyHistory = history;
      final hasAny = history.history.isNotEmpty;
      _currencyHistoryStatus = hasAny ? AccountingConfigurationStatus.loaded : AccountingConfigurationStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _currencyHistory = null;
      _currencyHistoryStatus = AccountingConfigurationStatus.error;
      _currencyHistoryError = e.message ?? 'Failed to load currency history';
      notifyListeners();
    } catch (_) {
      _currencyHistory = null;
      _currencyHistoryStatus = AccountingConfigurationStatus.error;
      _currencyHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFxRateHistory({bool force = false}) async {
    if (!force && (_fxRateHistoryStatus == AccountingConfigurationStatus.loading || _fxRateHistoryStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _fxRateHistoryStatus = AccountingConfigurationStatus.loading;
    _fxRateHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fxRateHistory = null;
        _fxRateHistoryStatus = AccountingConfigurationStatus.error;
        _fxRateHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchFxRateModelHistory(companyUuid: companyUuid);
      _fxRateHistory = history;
      final hasAny = history.history.isNotEmpty;
      _fxRateHistoryStatus = hasAny ? AccountingConfigurationStatus.loaded : AccountingConfigurationStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _fxRateHistory = null;
      _fxRateHistoryStatus = AccountingConfigurationStatus.error;
      _fxRateHistoryError = e.message ?? 'Failed to load fx rate history';
      notifyListeners();
    } catch (_) {
      _fxRateHistory = null;
      _fxRateHistoryStatus = AccountingConfigurationStatus.error;
      _fxRateHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalYearHistory({bool force = false}) async {
    if (!force && (_fiscalYearHistoryStatus == AccountingConfigurationStatus.loading || _fiscalYearHistoryStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _fiscalYearHistoryStatus = AccountingConfigurationStatus.loading;
    _fiscalYearHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalYearHistory = null;
        _fiscalYearHistoryStatus = AccountingConfigurationStatus.error;
        _fiscalYearHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchFiscalYearModelHistory(companyUuid: companyUuid);
      _fiscalYearHistory = history;
      final hasAny = history.history.isNotEmpty;
      _fiscalYearHistoryStatus = hasAny ? AccountingConfigurationStatus.loaded : AccountingConfigurationStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalYearHistory = null;
      _fiscalYearHistoryStatus = AccountingConfigurationStatus.error;
      _fiscalYearHistoryError = e.message ?? 'Failed to load fiscal year history';
      notifyListeners();
    } catch (_) {
      _fiscalYearHistory = null;
      _fiscalYearHistoryStatus = AccountingConfigurationStatus.error;
      _fiscalYearHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalPeriodHistory({bool force = false}) async {
    if (!force && (_fiscalPeriodHistoryStatus == AccountingConfigurationStatus.loading || _fiscalPeriodHistoryStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _fiscalPeriodHistoryStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalPeriodHistory = null;
        _fiscalPeriodHistoryStatus = AccountingConfigurationStatus.error;
        _fiscalPeriodHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchFiscalPeriodModelHistory(companyUuid: companyUuid);
      _fiscalPeriodHistory = history;
      final hasAny = history.history.isNotEmpty;
      _fiscalPeriodHistoryStatus = hasAny ? AccountingConfigurationStatus.loaded : AccountingConfigurationStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalPeriodHistory = null;
      _fiscalPeriodHistoryStatus = AccountingConfigurationStatus.error;
      _fiscalPeriodHistoryError = e.message ?? 'Failed to load fiscal period history';
      notifyListeners();
    } catch (_) {
      _fiscalPeriodHistory = null;
      _fiscalPeriodHistoryStatus = AccountingConfigurationStatus.error;
      _fiscalPeriodHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchConfigHistory({bool force = false}) async {
    if (!force && (_configHistoryStatus == AccountingConfigurationStatus.loading || _configHistoryStatus == AccountingConfigurationStatus.loaded)) {
      return;
    }

    _configHistoryStatus = AccountingConfigurationStatus.loading;
    _configHistoryError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _configHistory = null;
        _configHistoryStatus = AccountingConfigurationStatus.error;
        _configHistoryError = 'No company selected';
        notifyListeners();
        return;
      }

      final history = await _repository.fetchCompanyAccountingConfigModelHistory(companyUuid: companyUuid);
      _configHistory = history;

      final hasAny = history.history.isNotEmpty;
      _configHistoryStatus = hasAny ? AccountingConfigurationStatus.loaded : AccountingConfigurationStatus.empty;
      notifyListeners();
    } on ApiException catch (e) {
      _configHistory = null;
      _configHistoryStatus = AccountingConfigurationStatus.error;
      _configHistoryError = e.message ?? 'Failed to load configuration history';
      notifyListeners();
    } catch (_) {
      _configHistory = null;
      _configHistoryStatus = AccountingConfigurationStatus.error;
      _configHistoryError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  CurrencyModel? get selectedCurrencyFilter => _selectedCurrencyFilter;

  List<CurrencyModel> get currencies => _currencies;
  List<FxRateModel> get fxRates => _fxRates;
  List<FiscalYearModel> get fiscalYearsByCompany => _fiscalYears;
  List<FiscalPeriodModel> get fiscalPeriodsByCompany => _fiscalPeriods;

  AccountingConfigHistoryResponse? get configHistory => _configHistory;
  AccountingConfigHistoryResponse? get currencyHistory => _currencyHistory;
  AccountingConfigHistoryResponse? get fxRateHistory => _fxRateHistory;
  AccountingConfigHistoryResponse? get fiscalYearHistory => _fiscalYearHistory;
  AccountingConfigHistoryResponse? get fiscalPeriodHistory => _fiscalPeriodHistory;

  AccountingConfigHistoryByIdResponse<CurrencyHistoryByIdResponse>? get currencyHistoryById => _currencyHistoryById;
  AccountingConfigHistoryByIdResponse<FxRateHistoryByIdResponse>? get fxRateHistoryById => _fxRateHistoryById;
  AccountingConfigHistoryByIdResponse<FiscalYearHistoryByIdResponse>? get fiscalYearHistoryById => _fiscalYearHistoryById;
  AccountingConfigHistoryByIdResponse<FiscalPeriodHistoryByIdResponse>? get fiscalPeriodHistoryById => _fiscalPeriodHistoryById;

  AccountingConfigurationStatus historyByIdStatus(AccountingHistoryByIdType type) {
    return switch (type) {
      AccountingHistoryByIdType.currency => _currencyHistoryByIdStatus,
      AccountingHistoryByIdType.fxRate => _fxRateHistoryByIdStatus,
      AccountingHistoryByIdType.fiscalYear => _fiscalYearHistoryByIdStatus,
      AccountingHistoryByIdType.fiscalPeriod => _fiscalPeriodHistoryByIdStatus,
    };
  }

  String? historyByIdError(AccountingHistoryByIdType type) {
    return switch (type) {
      AccountingHistoryByIdType.currency => _currencyHistoryByIdError,
      AccountingHistoryByIdType.fxRate => _fxRateHistoryByIdError,
      AccountingHistoryByIdType.fiscalYear => _fiscalYearHistoryByIdError,
      AccountingHistoryByIdType.fiscalPeriod => _fiscalPeriodHistoryByIdError,
    };
  }

  AccountingConfigHistoryByIdResponse<dynamic>? historyById(AccountingHistoryByIdType type) {
    return switch (type) {
      AccountingHistoryByIdType.currency => _currencyHistoryById,
      AccountingHistoryByIdType.fxRate => _fxRateHistoryById,
      AccountingHistoryByIdType.fiscalYear => _fiscalYearHistoryById,
      AccountingHistoryByIdType.fiscalPeriod => _fiscalPeriodHistoryById,
    };
  }

  Future<void> fetchHistoryById(AccountingHistoryByIdType type, {required String id, bool force = false}) async {
    return switch (type) {
      AccountingHistoryByIdType.currency => fetchCurrencyHistoryById(currencyId: id, force: force),
      AccountingHistoryByIdType.fxRate => fetchFxRateHistoryById(fxRateId: id, force: force),
      AccountingHistoryByIdType.fiscalYear => fetchFiscalYearHistoryById(fiscalYearId: id, force: force),
      AccountingHistoryByIdType.fiscalPeriod => fetchFiscalPeriodHistoryById(fiscalPeriodId: id, force: force),
    };
  }

  Future<void> fetchCurrencyHistoryById({required String currencyId, bool force = false}) async {
    if (!force && (_currencyHistoryByIdStatus == AccountingConfigurationStatus.loading || 
        (_currencyHistoryByIdStatus == AccountingConfigurationStatus.loaded && _lastCurrencyHistoryById == currencyId))) {
      return;
    }

    _lastCurrencyHistoryById = currencyId;
    _currencyHistoryByIdStatus = AccountingConfigurationStatus.loading;
    _currencyHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _currencyHistoryById = null;
        _currencyHistoryByIdStatus = AccountingConfigurationStatus.error;
        _currencyHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchCurrencyModelHistoryById(companyUuid: companyUuid, currencyId: currencyId);
      _currencyHistoryById = result;
      _currencyHistoryByIdStatus = result.history.isEmpty ? AccountingConfigurationStatus.empty : AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _currencyHistoryById = null;
      _currencyHistoryByIdStatus = AccountingConfigurationStatus.error;
      _currencyHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _currencyHistoryById = null;
      _currencyHistoryByIdStatus = AccountingConfigurationStatus.error;
      _currencyHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFxRateHistoryById({required String fxRateId, bool force = false}) async {
    if (!force && (_fxRateHistoryByIdStatus == AccountingConfigurationStatus.loading || 
        (_fxRateHistoryByIdStatus == AccountingConfigurationStatus.loaded && _lastFxRateHistoryById == fxRateId))) {
      return;
    }

    _lastFxRateHistoryById = fxRateId;
    _fxRateHistoryByIdStatus = AccountingConfigurationStatus.loading;
    _fxRateHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fxRateHistoryById = null;
        _fxRateHistoryByIdStatus = AccountingConfigurationStatus.error;
        _fxRateHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFxRateModelHistoryById(companyUuid: companyUuid, fxRateId: fxRateId);
      _fxRateHistoryById = result;
      _fxRateHistoryByIdStatus = result.history.isEmpty ? AccountingConfigurationStatus.empty : AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fxRateHistoryById = null;
      _fxRateHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fxRateHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fxRateHistoryById = null;
      _fxRateHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fxRateHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalYearHistoryById({required String fiscalYearId, bool force = false}) async {
    if (!force && (_fiscalYearHistoryByIdStatus == AccountingConfigurationStatus.loading || 
        (_fiscalYearHistoryByIdStatus == AccountingConfigurationStatus.loaded && _lastFiscalYearHistoryById == fiscalYearId))) {
      return;
    }

    _lastFiscalYearHistoryById = fiscalYearId;
    _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.loading;
    _fiscalYearHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalYearHistoryById = null;
        _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.error;
        _fiscalYearHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFiscalYearModelHistoryById(companyUuid: companyUuid, fiscalYearId: fiscalYearId);
      _fiscalYearHistoryById = result;
      _fiscalYearHistoryByIdStatus = result.history.isEmpty ? AccountingConfigurationStatus.empty : AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalYearHistoryById = null;
      _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fiscalYearHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fiscalYearHistoryById = null;
      _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fiscalYearHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalPeriodHistoryById({required String fiscalPeriodId, bool force = false}) async {
    if (!force && (_fiscalPeriodHistoryByIdStatus == AccountingConfigurationStatus.loading || 
        (_fiscalPeriodHistoryByIdStatus == AccountingConfigurationStatus.loaded && _lastFiscalPeriodHistoryById == fiscalPeriodId))) {
      return;
    }

    _lastFiscalPeriodHistoryById = fiscalPeriodId;
    _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalPeriodHistoryById = null;
        _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.error;
        _fiscalPeriodHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFiscalPeriodModelHistoryById(companyUuid: companyUuid, fiscalPeriodId: fiscalPeriodId);
      _fiscalPeriodHistoryById = result;
      _fiscalPeriodHistoryByIdStatus = result.history.isEmpty ? AccountingConfigurationStatus.empty : AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalPeriodHistoryById = null;
      _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fiscalPeriodHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fiscalPeriodHistoryById = null;
      _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.error;
      _fiscalPeriodHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistoryById(AccountingHistoryByIdType type) {
    if (type == AccountingHistoryByIdType.currency) {
      _clearCurrencyHistoryById();
    } else if (type == AccountingHistoryByIdType.fxRate) {
      _clearFxRateHistoryById();
    } else if (type == AccountingHistoryByIdType.fiscalYear) {
      _clearFiscalYearHistoryById();
    } else if (type == AccountingHistoryByIdType.fiscalPeriod) {
      _clearFiscalPeriodHistoryById();
    }
  }

  void _clearCurrencyHistoryById() {
    _currencyHistoryById = null;
    _currencyHistoryByIdStatus = AccountingConfigurationStatus.initial;
    _currencyHistoryByIdError = null;
    _lastCurrencyHistoryById = null;
    notifyListeners();
  }

  void _clearFxRateHistoryById() {
    _fxRateHistoryById = null;
    _fxRateHistoryByIdStatus = AccountingConfigurationStatus.initial;
    _fxRateHistoryByIdError = null;
    _lastFxRateHistoryById = null;
    notifyListeners();
  }

  void _clearFiscalYearHistoryById() {
    _fiscalYearHistoryById = null;
    _fiscalYearHistoryByIdStatus = AccountingConfigurationStatus.initial;
    _fiscalYearHistoryByIdError = null;
    _lastFiscalYearHistoryById = null;
    notifyListeners();
  }

  void _clearFiscalPeriodHistoryById() {
    _fiscalPeriodHistoryById = null;
    _fiscalPeriodHistoryByIdStatus = AccountingConfigurationStatus.initial;
    _fiscalPeriodHistoryByIdError = null;
    _lastFiscalPeriodHistoryById = null;
    notifyListeners();
  }

  AccountingConfigHistoryResponse? historyByType(AccountingHistoryType type) {
    return switch (type) {
      AccountingHistoryType.configuration => _configHistory,
      AccountingHistoryType.currency => _currencyHistory,
      AccountingHistoryType.fxRate => _fxRateHistory,
      AccountingHistoryType.fiscalYear => _fiscalYearHistory,
      AccountingHistoryType.fiscalPeriod => _fiscalPeriodHistory,
    };
  }

  AccountingConfigurationStatus historyStatusByType(AccountingHistoryType type) {
    return switch (type) {
      AccountingHistoryType.configuration => _configHistoryStatus,
      AccountingHistoryType.currency => _currencyHistoryStatus,
      AccountingHistoryType.fxRate => _fxRateHistoryStatus,
      AccountingHistoryType.fiscalYear => _fiscalYearHistoryStatus,
      AccountingHistoryType.fiscalPeriod => _fiscalPeriodHistoryStatus,
    };
  }

  String? historyErrorByType(AccountingHistoryType type) {
    return switch (type) {
      AccountingHistoryType.configuration => _configHistoryError,
      AccountingHistoryType.currency => _currencyHistoryError,
      AccountingHistoryType.fxRate => _fxRateHistoryError,
      AccountingHistoryType.fiscalYear => _fiscalYearHistoryError,
      AccountingHistoryType.fiscalPeriod => _fiscalPeriodHistoryError,
    };
  }

  Future<void> fetchHistoryByType(AccountingHistoryType type, {bool force = false}) async {
    return switch (type) {
      AccountingHistoryType.configuration => fetchConfigHistory(force: force),
      AccountingHistoryType.currency => fetchCurrencyHistory(force: force),
      AccountingHistoryType.fxRate => fetchFxRateHistory(force: force),
      AccountingHistoryType.fiscalYear => fetchFiscalYearHistory(force: force),
      AccountingHistoryType.fiscalPeriod => fetchFiscalPeriodHistory(force: force),
    };
  }

  List<HistoryYear>? _historyYears(AccountingHistoryType type) {
    return historyByType(type)?.history;
  }

  HistoryYear? _findHistoryYear(AccountingHistoryType type, String year) {
    final years = _historyYears(type);
    if (years == null || years.isEmpty) return null;
    try {
      return years.firstWhere((e) => e.year == year);
    } catch (_) {
      return null;
    }
  }

  HistoryMonth? _findHistoryMonth(AccountingHistoryType type, {required String year, required String month}) {
    final y = _findHistoryYear(type, year);
    if (y == null) return null;
    try {
      return y.months.firstWhere((e) => e.month == month);
    } catch (_) {
      return null;
    }
  }

  HistoryDate? _findHistoryDate(AccountingHistoryType type, {required String year, required String month, required String date}) {
    final m = _findHistoryMonth(type, year: year, month: month);
    if (m == null) return null;
    try {
      return m.dates.firstWhere((e) => e.date == date);
    } catch (_) {
      return null;
    }
  }

  List<String> historyYearsByType(AccountingHistoryType type) {
    final years = _historyYears(type);
    if (years == null || years.isEmpty) return const [];
    return years.map((y) => y.year).toList();
  }

  List<String> historyMonthsByType(AccountingHistoryType type, String year) {
    final y = _findHistoryYear(type, year);
    if (y == null || y.months.isEmpty) return const [];
    return y.months.map((m) => m.month).toList();
  }

  List<String> historyDatesByType(AccountingHistoryType type, {required String year, required String month}) {
    final m = _findHistoryMonth(type, year: year, month: month);
    if (m == null || m.dates.isEmpty) return const [];
    return m.dates.map((d) => d.date).toList();
  }

  List<AccountingConfigHistoryEntry> historyEntriesByType(
    AccountingHistoryType type, {
    required String year,
    required String month,
    required String date,
  }) {
    return _findHistoryDate(type, year: year, month: month, date: date)?.entries ?? const [];
  }

  int historyCountForYearByType(AccountingHistoryType type, String year) {
    final years = _historyYears(type);
    if (years == null || years.isEmpty) return 0;
    try {
      return years.firstWhere((y) => y.year == year).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  int historyCountForMonthByType(AccountingHistoryType type, {required String year, required String month}) {
    final y = _findHistoryYear(type, year);
    if (y == null) return 0;
    try {
      return y.months.firstWhere((e) => e.month == month).totalEntries;
    } catch (_) {
      return 0;
    }
  }

  int historyCountForDateByType(AccountingHistoryType type, {required String year, required String month, required String date}) {
    return historyEntriesByType(type, year: year, month: month, date: date).length;
  }

  List<String> get historyYears {
    return historyYearsByType(AccountingHistoryType.configuration);
  }

  List<String> historyMonths(String year) {
    return historyMonthsByType(AccountingHistoryType.configuration, year);
  }

  List<String> historyDates({required String year, required String month}) {
    return historyDatesByType(AccountingHistoryType.configuration, year: year, month: month);
  }

  List<AccountingConfigHistoryEntry> historyEntries({
    required String year,
    required String month,
    required String date,
  }) {
    return historyEntriesByType(AccountingHistoryType.configuration, year: year, month: month, date: date);
  }

  int historyCountForYear(String year) {
    return historyCountForYearByType(AccountingHistoryType.configuration, year);
  }

  int historyCountForMonth({required String year, required String month}) {
    return historyCountForMonthByType(AccountingHistoryType.configuration, year: year, month: month);
  }

  int historyCountForDate({required String year, required String month, required String date}) {
    return historyCountForDateByType(AccountingHistoryType.configuration, year: year, month: month, date: date);
  }

  void setSelectedCurrencyFilter(CurrencyModel? currency) {
    _selectedCurrencyFilter = currency;
    notifyListeners();
  }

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

  Future<void> createCurrency({required CurrencyModel currency}) async {
    _currenciesStatus = AccountingConfigurationStatus.loading;
    _currenciesError = null;
    notifyListeners();

    try {
      // final createdCurrency = await _repository.createCurrency(currency);
      await _repository.createCurrency(currency);
      CustomToast.showToast('Currency created successfully', type: ToastType.success);
      fetchCurrencies();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to create currency', type: ToastType.error);
      _currenciesStatus = AccountingConfigurationStatus.error;
      _currenciesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _currenciesStatus = AccountingConfigurationStatus.error;
      _currenciesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> updateCurrency({required CurrencyModel existing, required CurrencyModel currency}) async {
    final diff = _diffCurrency(existing, currency);
    if (diff == null) {
      CustomToast.showToast('No changes to update', type: ToastType.info);
      return;
    }

    _currenciesStatus = AccountingConfigurationStatus.loading;
    _currenciesError = null;
    notifyListeners();

    try {
      // final updatedCurrency = await _repository.updateCurrency(currency);
      await _repository.updateCurrency(currency);
      CustomToast.showToast('Currency updated successfully', type: ToastType.success);
      fetchCurrencies();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update currency', type: ToastType.error);
      _currenciesStatus = AccountingConfigurationStatus.error;
      _currenciesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _currenciesStatus = AccountingConfigurationStatus.error;
      _currenciesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> deleteCurrency(int id) async {
    try {
      final message = await _repository.deleteCurrency(id);
      if (message != null) {
        CustomToast.showToast(message, type: ToastType.success);
      }
      fetchCurrencies();
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete currency', type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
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
      _currenciesStatus = AccountingConfigurationStatus.initial;
      _currenciesError = null;
      _fxRatesStatus = AccountingConfigurationStatus.initial;
      _fxRatesError = null;
      _fiscalYears = const [];
      _fiscalYearsStatus = AccountingConfigurationStatus.initial;
      _fiscalPeriodsStatus = AccountingConfigurationStatus.initial;
      _fiscalYearsError = null;
      _configHistory = null;
      _configHistoryStatus = AccountingConfigurationStatus.initial;
      _configHistoryError = null;
      notifyListeners();
      return;
    }

    await fetchConfig(primaryKey: uuid);
    await fetchCurrencies();
    await fetchFiscalYears();
    await fetchFiscalPeriods();
    await fetchConfigHistory(force: true);
  }

  Future<void> fetchFiscalYears() async {
    _fiscalYearsStatus = AccountingConfigurationStatus.loading;
    _fiscalYearsError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalYears = const [];
        _fiscalYearsStatus = AccountingConfigurationStatus.error;
        _fiscalYearsError = 'No company selected';
        notifyListeners();
        return;
      }

      final fiscalYears = await _repository.fetchFiscalYears(companyUuid: companyUuid);
      _fiscalYears = fiscalYears;
      if (_fiscalYears.isEmpty) {
        _fiscalYearsStatus = AccountingConfigurationStatus.empty;
      } else {
        _fiscalYearsStatus = AccountingConfigurationStatus.loaded;
      }
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalYears = const [];
      _fiscalYearsError = e.message ?? 'Failed to load fiscal years';
      _fiscalYearsStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    } catch (_) {
      _fiscalYears = const [];
      _fiscalYearsError = 'Network error. Please check your connection and try again.';
      _fiscalYearsStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    }
  }

  Future<FiscalYearModel?> createFiscalYear({
    required String companyUuid,
    required DateTime startDate,
    required DateTime endDate,
    required bool isActive,
    required bool isClosed,
  }) async {
    _fiscalYearsStatus = AccountingConfigurationStatus.loading;
    _fiscalYearsError = null;
    notifyListeners();

    try {
      final created = await _repository.createFiscalYear(
        companyUuid: companyUuid,
        startDate: startDate,
        endDate: endDate,
        isActive: isActive,
        isClosed: isClosed,
      );
      CustomToast.showToast('Fiscal year created successfully', type: ToastType.success);
      await fetchFiscalYears();
      return created;
    } on ApiException catch (e) {
      _fiscalYearsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create fiscal year', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalYearsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
      rethrow;
    }
  }

  Future<FiscalYearModel?> updateFiscalYear({
    required String fiscalYearId,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
    bool? isClosed,
  }) async {
    if (startDate == null && endDate == null && isActive == null && isClosed == null) {
      CustomToast.showToast('No changes to update', type: ToastType.info);
      return null;
    }
    _fiscalYearsStatus = AccountingConfigurationStatus.loading;
    _fiscalYearsError = null;
    notifyListeners();

    try {
      final updated = await _repository.updateFiscalYear(
        fiscalYearId: fiscalYearId,
        startDate: startDate,
        endDate: endDate,
        isActive: isActive,
        isClosed: isClosed,
      );
      CustomToast.showToast('Fiscal year updated successfully', type: ToastType.success);
      await fetchFiscalYears();
      return updated;
    } on ApiException catch (e) {
      _fiscalYearsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update fiscal year', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalYearsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteFiscalYear({required String fiscalYearId}) async {
    try {
      final message = await _repository.deleteFiscalYear(fiscalYearId: fiscalYearId);
      if (message != null) {
        CustomToast.showToast(message, type: ToastType.success);
      }
      await fetchFiscalYears();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to delete fiscal year', type: ToastType.error);
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
    }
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

  Future<void> fetchFxRates() async {
    _fxRatesStatus = AccountingConfigurationStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      final fxRates = await _repository.fetchFxRates();
      _fxRates = fxRates;
      if (_fxRates.isEmpty) {
        _fxRatesStatus = AccountingConfigurationStatus.empty;
      } else {
        _fxRatesStatus = AccountingConfigurationStatus.loaded;
      }
      notifyListeners();
    } on ApiException catch (e) {
      _fxRates = const [];
      _fxRatesError = e.message ?? 'Failed to load fx rates';
      _fxRatesStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    } catch (_) {
      _fxRates = const [];
      _fxRatesError = 'Network error. Please check your connection and try again.';
      _fxRatesStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    }
  }

  Future<FxRateModel?> createFxRate({required FxRateModel fxRate}) async {
    _fxRatesStatus = AccountingConfigurationStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      final createdFxRate = await _repository.createFxRate(fxRate);
      CustomToast.showToast('Fx rate created successfully', type: ToastType.success);
      fetchFxRates();
      return createdFxRate;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to create fx rate', type: ToastType.error);
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
    return null;
  }


  Future<void> updateFxRate({required String fxRateUuid, required double oldRate, required double newRate}) async {
    if (oldRate == newRate) {
      CustomToast.showToast('No changes to update', type: ToastType.info);
      return;
    }

    _fxRatesStatus = AccountingConfigurationStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      await _repository.updateFxRate(fxRateUuid, newRate);
      CustomToast.showToast('Fx rate updated successfully', type: ToastType.success);
      fetchFxRates();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update fx rate', type: ToastType.error);
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> deleteFxRate(String fxRateUuid) async {
    _fxRatesStatus = AccountingConfigurationStatus.loading;
    _fxRatesError = null;
    notifyListeners();


    try {
      final message = await _repository.deleteFxRate(fxRateUuid);
      if (message != null) {
        CustomToast.showToast(message, type: ToastType.success);
      }
      fetchFxRates();
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete fx rate', type: ToastType.error);
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fxRatesStatus = AccountingConfigurationStatus.error;
      _fxRatesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalPeriods() async {
    _fiscalPeriodsStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;

      if (companyUuid == null) {
        _fiscalPeriods = const [];
        _fiscalPeriodsStatus = AccountingConfigurationStatus.error;
        _fiscalPeriodsError = 'No company selected';
        notifyListeners();
        return;
      }

      _fiscalPeriods = await _repository.fetchFiscalPeriods(companyUuid: companyUuid);
      if (_fiscalPeriods.isEmpty) {
        _fiscalPeriodsStatus = AccountingConfigurationStatus.empty;
      }
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalPeriods = const [];
      _fiscalPeriodsError = e.message ?? 'Failed to load fiscal periods';
      _fiscalPeriodsStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    } catch (_) {
      _fiscalPeriods = const [];
      _fiscalPeriodsError = 'Network error. Please check your connection and try again.';
      _fiscalPeriodsStatus = AccountingConfigurationStatus.error;
      notifyListeners();
    }
  }

  Future<void> createFiscalPeriod({
    required String companyUuid,
    required String fiscalYearUuid,
    required DateTime startDate,
    required DateTime endDate,
    required String name,
    required FiscalPeriodStatus status,
  }) async {
    _fiscalPeriodsStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    try {
      await _repository.createFiscalPeriod(
        companyUuid: companyUuid,
        fiscalYearUuid: fiscalYearUuid,
        startDate: startDate,
        endDate: endDate,
        name: name,
        status: status,
      );
      CustomToast.showToast('Fiscal period created successfully', type: ToastType.success);
      await fetchFiscalPeriods();
    } on ApiException {
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      // CustomToast.showToast(e.message ?? 'Failed to create fiscal period', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void>updateFiscalPeriod({
    required String fiscalPeriodUuid,
    required String companyUuid,
    required String fiscalYearUuid,
    required DateTime startDate,
    required DateTime endDate,
    required String name,
    required FiscalPeriodStatus status,
  }) async {
    _fiscalPeriodsStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    try {
      await _repository.updateFiscalPeriod(
        fiscalPeriodUuid: fiscalPeriodUuid,
        fiscalYearUuid: fiscalYearUuid,
        startDate: startDate,
        endDate: endDate,
        name: name,
        status: status,
      );
      CustomToast.showToast('Fiscal period updated successfully', type: ToastType.success);
      await fetchFiscalPeriods();
    } on ApiException {
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      // CustomToast.showToast(e.message ?? 'Failed to update fiscal period', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteFiscalPeriod({required String fiscalPeriodUuid}) async {
    _fiscalPeriodsStatus = AccountingConfigurationStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    try {
      final message = await _repository.deleteFiscalPeriod(fiscalPeriodUuid: fiscalPeriodUuid);
      CustomToast.showToast(message ?? 'Fiscal period deleted successfully', type: ToastType.success);
      await fetchFiscalPeriods();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to delete fiscal period', type: ToastType.error);
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fiscalPeriodsStatus = AccountingConfigurationStatus.loaded;
      notifyListeners();
    }
  }

  AccountingConfig? _diffConfig(AccountingConfig oldConfig, AccountingConfig newConfig) {
    bool changed = false;

    T? compareAndPickNew<T>(T? oldV, T? newV) {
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
      codeFormat: compareAndPickNew(oldConfig.codeFormat, newConfig.codeFormat),
      spacingStrategy: compareAndPickNew(oldConfig.spacingStrategy, newConfig.spacingStrategy),
      getSpacingStrategyDisplay: null,
      maxHierarchyDepth: compareAndPickNew(oldConfig.maxHierarchyDepth, newConfig.maxHierarchyDepth),
      allowTransactionsOnHeader: compareAndPickNew(oldConfig.allowTransactionsOnHeader, newConfig.allowTransactionsOnHeader),
      coaType: compareAndPickNew(oldConfig.coaType, newConfig.coaType),
      syncDepth: compareAndPickNew(oldConfig.syncDepth, newConfig.syncDepth),
      coaEntityType: compareAndPickNew(oldConfig.coaEntityType, newConfig.coaEntityType),
      coaEntityTypeDisplay: null,
      enforceParentTypeMatch: compareAndPickNew(oldConfig.enforceParentTypeMatch, newConfig.enforceParentTypeMatch),
      fiscalYearStartMonth: compareAndPickNew(oldConfig.fiscalYearStartMonth, newConfig.fiscalYearStartMonth),
      fiscalYearStartDay: compareAndPickNew(oldConfig.fiscalYearStartDay, newConfig.fiscalYearStartDay),
      currency: compareAndPickNew(oldConfig.currency, newConfig.currency),
      currencyCode: compareAndPickNew(oldConfig.currencyCode, newConfig.currencyCode),
      enableMultiCurrency: compareAndPickNew(oldConfig.enableMultiCurrency, newConfig.enableMultiCurrency),
      industryTemplate: compareAndPickNew(oldConfig.industryTemplate, newConfig.industryTemplate),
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

  CurrencyModel? _diffCurrency(CurrencyModel oldCurrency, CurrencyModel newCurrency) {
    bool changed = false;

    T compareAndPickNew<T>(T oldV, T newV) {
      if (newV == oldV) return oldV;
      changed = true;
      return newV;
    }

    final diff = CurrencyModel(
      id: oldCurrency.id,
      companyUuid: oldCurrency.companyUuid,
      name: compareAndPickNew(oldCurrency.name, newCurrency.name),
      code: compareAndPickNew(oldCurrency.code, newCurrency.code),
      symbol: compareAndPickNew(oldCurrency.symbol, newCurrency.symbol),
      precision: compareAndPickNew(oldCurrency.precision, newCurrency.precision),
    );

    log(
      'diff: ${diff.toJson()}',
      name: 'AccountingConfigurationProvider.diffCurrency',
    );

    if (!changed) return null;
    return diff;
  }
}
