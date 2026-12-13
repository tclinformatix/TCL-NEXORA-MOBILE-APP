import 'dart:developer';

import 'package:nexora/models/accounting/configuration/accounting_config_company_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_history_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

import '../../models/accounting/configuration/accounting_config_fiscal_models.dart';
import '../../models/audit_history_models.dart';
import '../../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class AccountingConfigurationProvider extends SafeChangeNotifier {
  final AcountingConfigurationRepository _repository;

  AccountingConfigurationProvider({required AcountingConfigurationRepository repository})
      : _repository = repository;

  DataUiStatus _permissionStatus = DataUiStatus.initial;
  DataUiStatus _utilsStatus = DataUiStatus.initial;
  DataUiStatus _configStatus = DataUiStatus.initial;
  DataUiStatus _currenciesStatus = DataUiStatus.initial;
  DataUiStatus _fxRatesStatus = DataUiStatus.initial;
  DataUiStatus _fiscalYearsStatus = DataUiStatus.initial;
  DataUiStatus _fiscalPeriodsStatus = DataUiStatus.initial;

  DataUiStatus _currencyHistoryByIdStatus = DataUiStatus.initial;
  DataUiStatus _fxRateHistoryByIdStatus = DataUiStatus.initial;
  DataUiStatus _fiscalYearHistoryByIdStatus = DataUiStatus.initial;
  DataUiStatus _fiscalPeriodHistoryByIdStatus = DataUiStatus.initial;

  String? _utilsError;
  String? _configError;
  String? _currenciesError;
  String? _fxRatesError;
  String? _fiscalYearsError;
  String? _fiscalPeriodsError;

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

  AuditHistoryByIdResponse<CurrencyHistoryByIdResponse>? _currencyHistoryById;
  AuditHistoryByIdResponse<FxRateHistoryByIdResponse>? _fxRateHistoryById;
  AuditHistoryByIdResponse<FiscalYearHistoryByIdResponse>? _fiscalYearHistoryById;
  AuditHistoryByIdResponse<FiscalPeriodHistoryByIdResponse>? _fiscalPeriodHistoryById;

  String? _lastCurrencyHistoryById;
  String? _lastFxRateHistoryById;
  String? _lastFiscalYearHistoryById;
  String? _lastFiscalPeriodHistoryById;

  bool _hasViewPermission = false;
  bool _hasCreatePermission = false;
  bool _hasEditPermission = false;
  bool _hasDeletePermission = false;
  bool _hasAuditViewPermission = false;

  int _tabIndex = 0;

  bool get hasViewPermission => _hasViewPermission;
  bool get hasCreatePermission => _hasCreatePermission;
  bool get hasEditPermission => _hasEditPermission;
  bool get hasDeletePermission => _hasDeletePermission;
  bool get hasAuditViewPermission => _hasAuditViewPermission;

  int get tabIndex => _tabIndex;

  void setHasViewPermission(bool value) {
    _hasViewPermission = value;
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void setHasCreatePermission(bool value) {
    _hasCreatePermission = value;
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void setHasEditPermission(bool value) {
    _hasEditPermission = value;
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void setHasDeletePermission(bool value) {
    _hasDeletePermission = value;
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  void setHasAuditViewPermission(bool value) {
    _hasAuditViewPermission = value;
    _permissionStatus = DataUiStatus.loaded;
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
    _permissionStatus = DataUiStatus.loaded;
    notifyListeners();
  }

  DataUiStatus get permissionStatus => _permissionStatus;

  DataUiStatus get utilsStatus => _utilsStatus;
  DataUiStatus get configStatus => _configStatus;
  DataUiStatus get currenciesStatus => _currenciesStatus;
  DataUiStatus get fxRatesStatus => _fxRatesStatus;
  DataUiStatus get fiscalYearsStatus => _fiscalYearsStatus;
  DataUiStatus get fiscalPeriodsStatus => _fiscalPeriodsStatus;

  DataUiStatus get currencyHistoryByIdStatus => _currencyHistoryByIdStatus;
  DataUiStatus get fxRateHistoryByIdStatus => _fxRateHistoryByIdStatus;
  DataUiStatus get fiscalYearHistoryByIdStatus => _fiscalYearHistoryByIdStatus;
  DataUiStatus get fiscalPeriodHistoryByIdStatus => _fiscalPeriodHistoryByIdStatus;

  String? get utilsError => _utilsError;
  String? get configError => _configError;
  String? get currenciesError => _currenciesError;
  String? get fxRatesError => _fxRatesError;
  String? get fiscalYearsError => _fiscalYearsError;
  String? get fiscalPeriodsError => _fiscalPeriodsError;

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

  void updateTabIndex(int index) {
    _tabIndex = index;
    notifyListeners();
  }

  CurrencyModel? get selectedCurrencyFilter => _selectedCurrencyFilter;

  /// How many filters the drawer has set (search excluded); the filter
  /// button's badge shows it.
  int get activeFilterCount => (_selectedCurrencyFilter != null ? 1 : 0);

  List<CurrencyModel> get currencies => _currencies;
  List<FxRateModel> get fxRates => _fxRates;
  List<FiscalYearModel> get fiscalYearsByCompany => _fiscalYears;
  List<FiscalPeriodModel> get fiscalPeriodsByCompany => _fiscalPeriods;

  AuditHistoryByIdResponse<CurrencyHistoryByIdResponse>? get currencyHistoryById => _currencyHistoryById;
  AuditHistoryByIdResponse<FxRateHistoryByIdResponse>? get fxRateHistoryById => _fxRateHistoryById;
  AuditHistoryByIdResponse<FiscalYearHistoryByIdResponse>? get fiscalYearHistoryById => _fiscalYearHistoryById;
  AuditHistoryByIdResponse<FiscalPeriodHistoryByIdResponse>? get fiscalPeriodHistoryById => _fiscalPeriodHistoryById;

  DataUiStatus historyByIdStatus() {
    return switch (_tabIndex) {
      1 => _currencyHistoryByIdStatus,
      2 => _fxRateHistoryByIdStatus,
      3 => _fiscalYearHistoryByIdStatus,
      4 => _fiscalPeriodHistoryByIdStatus,
      _ => DataUiStatus.initial,
    };
  }

  String? historyByIdError() {
    return switch (_tabIndex) {
      1 => _currencyHistoryByIdError,
      2 => _fxRateHistoryByIdError,
      3 => _fiscalYearHistoryByIdError,
      4 => _fiscalPeriodHistoryByIdError,
      _ => null,
    };
  }

  AuditHistoryByIdResponse<dynamic>? historyById() {
    return switch (_tabIndex) {
      1 => _currencyHistoryById,
      2 => _fxRateHistoryById,
      3 => _fiscalYearHistoryById,
      4 => _fiscalPeriodHistoryById,
      _ => null,
    };
  }

  Future<void> fetchHistoryById({required String id, bool force = false}) async {
    return switch (_tabIndex) {
      1 => fetchCurrencyHistoryById(currencyId: id, force: force),
      2 => fetchFxRateHistoryById(fxRateId: id, force: force),
      3 => fetchFiscalYearHistoryById(fiscalYearId: id, force: force),
      4 => fetchFiscalPeriodHistoryById(fiscalPeriodId: id, force: force),
      _ => null,
    };
  }

  Future<void> fetchCurrencyHistoryById({required String currencyId, bool force = false}) async {
    if (!force && (_currencyHistoryByIdStatus == DataUiStatus.loading || 
        (_currencyHistoryByIdStatus == DataUiStatus.loaded && _lastCurrencyHistoryById == currencyId))) {
      return;
    }

    _lastCurrencyHistoryById = currencyId;
    _currencyHistoryByIdStatus = DataUiStatus.loading;
    _currencyHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _currencyHistoryById = null;
        _currencyHistoryByIdStatus = DataUiStatus.error;
        _currencyHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchCurrencyModelHistoryById(companyUuid: companyUuid, currencyId: currencyId);
      _currencyHistoryById = result;
      _currencyHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _currencyHistoryById = null;
      _currencyHistoryByIdStatus = DataUiStatus.error;
      _currencyHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _currencyHistoryById = null;
      _currencyHistoryByIdStatus = DataUiStatus.error;
      _currencyHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFxRateHistoryById({required String fxRateId, bool force = false}) async {
    if (!force && (_fxRateHistoryByIdStatus == DataUiStatus.loading || 
        (_fxRateHistoryByIdStatus == DataUiStatus.loaded && _lastFxRateHistoryById == fxRateId))) {
      return;
    }

    _lastFxRateHistoryById = fxRateId;
    _fxRateHistoryByIdStatus = DataUiStatus.loading;
    _fxRateHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fxRateHistoryById = null;
        _fxRateHistoryByIdStatus = DataUiStatus.error;
        _fxRateHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFxRateModelHistoryById(companyUuid: companyUuid, fxRateId: fxRateId);
      _fxRateHistoryById = result;
      _fxRateHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fxRateHistoryById = null;
      _fxRateHistoryByIdStatus = DataUiStatus.error;
      _fxRateHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fxRateHistoryById = null;
      _fxRateHistoryByIdStatus = DataUiStatus.error;
      _fxRateHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalYearHistoryById({required String fiscalYearId, bool force = false}) async {
    if (!force && (_fiscalYearHistoryByIdStatus == DataUiStatus.loading || 
        (_fiscalYearHistoryByIdStatus == DataUiStatus.loaded && _lastFiscalYearHistoryById == fiscalYearId))) {
      return;
    }

    _lastFiscalYearHistoryById = fiscalYearId;
    _fiscalYearHistoryByIdStatus = DataUiStatus.loading;
    _fiscalYearHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalYearHistoryById = null;
        _fiscalYearHistoryByIdStatus = DataUiStatus.error;
        _fiscalYearHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFiscalYearModelHistoryById(companyUuid: companyUuid, fiscalYearId: fiscalYearId);
      _fiscalYearHistoryById = result;
      _fiscalYearHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalYearHistoryById = null;
      _fiscalYearHistoryByIdStatus = DataUiStatus.error;
      _fiscalYearHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fiscalYearHistoryById = null;
      _fiscalYearHistoryByIdStatus = DataUiStatus.error;
      _fiscalYearHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalPeriodHistoryById({required String fiscalPeriodId, bool force = false}) async {
    if (!force && (_fiscalPeriodHistoryByIdStatus == DataUiStatus.loading || 
        (_fiscalPeriodHistoryByIdStatus == DataUiStatus.loaded && _lastFiscalPeriodHistoryById == fiscalPeriodId))) {
      return;
    }

    _lastFiscalPeriodHistoryById = fiscalPeriodId;
    _fiscalPeriodHistoryByIdStatus = DataUiStatus.loading;
    _fiscalPeriodHistoryByIdError = null;
    notifyListeners();

    try {
      final companyUuid = _selectedCompanyUuid;
      if (companyUuid == null) {
        _fiscalPeriodHistoryById = null;
        _fiscalPeriodHistoryByIdStatus = DataUiStatus.error;
        _fiscalPeriodHistoryByIdError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFiscalPeriodModelHistoryById(companyUuid: companyUuid, fiscalPeriodId: fiscalPeriodId);
      _fiscalPeriodHistoryById = result;
      _fiscalPeriodHistoryByIdStatus = result.history.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _fiscalPeriodHistoryById = null;
      _fiscalPeriodHistoryByIdStatus = DataUiStatus.error;
      _fiscalPeriodHistoryByIdError = e.message ?? 'Failed to load history';
      notifyListeners();
    } catch (_) {
      _fiscalPeriodHistoryById = null;
      _fiscalPeriodHistoryByIdStatus = DataUiStatus.error;
      _fiscalPeriodHistoryByIdError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  void clearHistoryById() {
    if (_tabIndex == 1) {
      _clearCurrencyHistoryById();
    } else if (_tabIndex == 2) {
      _clearFxRateHistoryById();
    } else if (_tabIndex == 3) {
      _clearFiscalYearHistoryById();
    } else if (_tabIndex == 4) {
      _clearFiscalPeriodHistoryById();
    }
  }

  void _clearCurrencyHistoryById() {
    _currencyHistoryById = null;
    _currencyHistoryByIdStatus = DataUiStatus.initial;
    _currencyHistoryByIdError = null;
    _lastCurrencyHistoryById = null;
    notifyListeners();
  }

  void _clearFxRateHistoryById() {
    _fxRateHistoryById = null;
    _fxRateHistoryByIdStatus = DataUiStatus.initial;
    _fxRateHistoryByIdError = null;
    _lastFxRateHistoryById = null;
    notifyListeners();
  }

  void _clearFiscalYearHistoryById() {
    _fiscalYearHistoryById = null;
    _fiscalYearHistoryByIdStatus = DataUiStatus.initial;
    _fiscalYearHistoryByIdError = null;
    _lastFiscalYearHistoryById = null;
    notifyListeners();
  }

  void _clearFiscalPeriodHistoryById() {
    _fiscalPeriodHistoryById = null;
    _fiscalPeriodHistoryByIdStatus = DataUiStatus.initial;
    _fiscalPeriodHistoryByIdError = null;
    _lastFiscalPeriodHistoryById = null;
    notifyListeners();
  }

  void setSelectedCurrencyFilter(CurrencyModel? currency) {
    _selectedCurrencyFilter = currency;
    notifyListeners();
  }

  Future<void> fetchUtils({bool force = false}) async {
    if (!force && (_utilsStatus == DataUiStatus.loading || _utilsStatus == DataUiStatus.loaded)) {
      return;
    }

    _utilsStatus = DataUiStatus.loading;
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

      _utilsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = e.message ?? 'Failed to load companies';
      notifyListeners();
    } catch (_) {
      _utilsStatus = DataUiStatus.error;
      _utilsError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchCurrencies() async {
    _currenciesStatus = DataUiStatus.loading;
    _currenciesError = null;
    notifyListeners();

    final companyUuid = _selectedCompanyUuid;
    try {
      if (companyUuid == null) {
        _currencies = const [];
        _currenciesStatus = DataUiStatus.error;
        _currenciesError = 'No company selected';
        notifyListeners();
        return;
      }

      final currencies = await _repository.fetchCurrencies(companyUuid);
      if (companyUuid != _selectedCompanyUuid) return;
      _currencies = currencies;
      if(_currencies.isEmpty) {
        _currenciesStatus = DataUiStatus.empty;
      }
      _currenciesStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (companyUuid != _selectedCompanyUuid) return;
      _currencies = const [];
      _currenciesError = e.message ?? 'Failed to load currencies';
      _currenciesStatus = DataUiStatus.error;
      notifyListeners();
    } catch (_) {
      if (companyUuid != _selectedCompanyUuid) return;
      _currencies = const [];
      _currenciesError = 'Network error. Please check your connection and try again.';
      _currenciesStatus = DataUiStatus.error;
      notifyListeners();
    }
  }

  Future<void> createCurrency({required CurrencyModel currency}) async {
    _currenciesStatus = DataUiStatus.loading;
    _currenciesError = null;
    notifyListeners();

    try {
      // final createdCurrency = await _repository.createCurrency(currency);
      await _repository.createCurrency(currency);
      CustomToast.showToast('Currency created successfully', type: ToastType.success);
      fetchCurrencies();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to create currency', type: ToastType.error);
      _currenciesStatus = DataUiStatus.error;
      _currenciesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _currenciesStatus = DataUiStatus.error;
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

    _currenciesStatus = DataUiStatus.loading;
    _currenciesError = null;
    notifyListeners();

    try {
      // final updatedCurrency = await _repository.updateCurrency(currency);
      await _repository.updateCurrency(currency);
      CustomToast.showToast('Currency updated successfully', type: ToastType.success);
      fetchCurrencies();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update currency', type: ToastType.error);
      _currenciesStatus = DataUiStatus.error;
      _currenciesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _currenciesStatus = DataUiStatus.error;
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
      _configStatus = DataUiStatus.initial;
      _configError = null;
      _currencies = const [];
      _currenciesStatus = DataUiStatus.initial;
      _currenciesError = null;
      _fxRatesStatus = DataUiStatus.initial;
      _fxRatesError = null;
      _fiscalYears = const [];
      _fiscalYearsStatus = DataUiStatus.initial;
      _fiscalPeriodsStatus = DataUiStatus.initial;
      _fiscalYearsError = null;
      notifyListeners();
      return;
    }

    await fetchConfig(primaryKey: uuid);
    await fetchCurrencies();
    await fetchFiscalYears();
    await fetchFiscalPeriods();
  }

  Future<void> fetchFiscalYears() async {
    _fiscalYearsStatus = DataUiStatus.loading;
    _fiscalYearsError = null;
    notifyListeners();

    final companyUuid = _selectedCompanyUuid;
    try {
      if (companyUuid == null) {
        _fiscalYears = const [];
        _fiscalYearsStatus = DataUiStatus.error;
        _fiscalYearsError = 'No company selected';
        notifyListeners();
        return;
      }

      final fiscalYears = await _repository.fetchFiscalYears(companyUuid: companyUuid);
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalYears = fiscalYears;
      if (_fiscalYears.isEmpty) {
        _fiscalYearsStatus = DataUiStatus.empty;
      } else {
        _fiscalYearsStatus = DataUiStatus.loaded;
      }
      notifyListeners();
    } on ApiException catch (e) {
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalYears = const [];
      _fiscalYearsError = e.message ?? 'Failed to load fiscal years';
      _fiscalYearsStatus = DataUiStatus.error;
      notifyListeners();
    } catch (_) {
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalYears = const [];
      _fiscalYearsError = 'Network error. Please check your connection and try again.';
      _fiscalYearsStatus = DataUiStatus.error;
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
    _fiscalYearsStatus = DataUiStatus.loading;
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
      _fiscalYearsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to create fiscal year', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalYearsStatus = DataUiStatus.loaded;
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
    _fiscalYearsStatus = DataUiStatus.loading;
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
      _fiscalYearsStatus = DataUiStatus.loaded;
      CustomToast.showToast(e.message ?? 'Failed to update fiscal year', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalYearsStatus = DataUiStatus.loaded;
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
    _configStatus = DataUiStatus.loading;
    _configError = null;
    notifyListeners();

    // An answer for a company the user has since left is dropped.
    final selected = _selectedCompanyUuid;
    try {
      final config = await _repository.fetchConfig(primaryKey);
      if (selected != _selectedCompanyUuid) return;
      _config = config;
      _configStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (selected != _selectedCompanyUuid) return;
      _config = null;
      if (e.statusCode == 404) {
        _configStatus = DataUiStatus.empty;
        _configError = null;
      } else {
        _configStatus = DataUiStatus.error;
        _configError = e.message ?? 'Failed to load configuration';
      }
      notifyListeners();
    } catch (_) {
      if (selected != _selectedCompanyUuid) return;
      _config = null;
      _configStatus = DataUiStatus.error;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<bool> createConfig({required AccountingConfig config}) async {
    try {
      _configStatus = DataUiStatus.loading;
      _configError = null;
      notifyListeners();

      final createdConfig = await _repository.createConfig(config);
      if (createdConfig.companyUuid != null) {
        await fetchConfig(primaryKey: createdConfig.companyUuid!);
      }
      _configStatus = DataUiStatus.loaded;
      notifyListeners();

      CustomToast.showToast('Configuration created successfully', type: ToastType.success);
      return true;
    } on ApiException catch (e) {
      _configStatus = DataUiStatus.loaded;
      _configError = e.message ?? 'Failed to create configuration';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    } catch (_) {
      _configStatus = DataUiStatus.loaded;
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
      _configStatus = DataUiStatus.loading;
      _configError = null;
      notifyListeners();

      await _repository.updateConfig(primaryKey, diff);
      CustomToast.showToast('Configuration updated successfully', type: ToastType.success);
      _configStatus = DataUiStatus.loaded;
      await fetchConfig(primaryKey: primaryKey);

      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _configStatus = DataUiStatus.loaded;
      _configError = e.message ?? 'Failed to update configuration';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    } catch (_) {
      _configStatus = DataUiStatus.loaded;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    }
  }

  Future<bool> deleteConfig({required String primaryKey}) async {
    try {
      _configStatus = DataUiStatus.loading;
      _configError = null;
      notifyListeners();

      await _repository.deleteConfig(primaryKey);
      CustomToast.showToast('Accounting configuration deleted successfully', type: ToastType.success);
      _configStatus = DataUiStatus.empty;
      await fetchConfig(primaryKey: primaryKey);
      notifyListeners();
      return true;
    } catch (_) {
      _configStatus = DataUiStatus.loaded;
      _configError = 'Network error. Please check your connection and try again.';
      notifyListeners();
      CustomToast.showToast(_configError!, type: ToastType.error);
      return false;
    }
  }

  Future<void> fetchFxRates() async {
    _fxRatesStatus = DataUiStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      final fxRates = await _repository.fetchFxRates();
      _fxRates = fxRates;
      if (_fxRates.isEmpty) {
        _fxRatesStatus = DataUiStatus.empty;
      } else {
        _fxRatesStatus = DataUiStatus.loaded;
      }
      notifyListeners();
    } on ApiException catch (e) {
      _fxRates = const [];
      _fxRatesError = e.message ?? 'Failed to load fx rates';
      _fxRatesStatus = DataUiStatus.error;
      notifyListeners();
    } catch (_) {
      _fxRates = const [];
      _fxRatesError = 'Network error. Please check your connection and try again.';
      _fxRatesStatus = DataUiStatus.error;
      notifyListeners();
    }
  }

  Future<FxRateModel?> createFxRate({required FxRateModel fxRate}) async {
    _fxRatesStatus = DataUiStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      final createdFxRate = await _repository.createFxRate(fxRate);
      CustomToast.showToast('Fx rate created successfully', type: ToastType.success);
      fetchFxRates();
      return createdFxRate;
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to create fx rate', type: ToastType.error);
      _fxRatesStatus = DataUiStatus.loaded;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error,
      );
      _fxRatesStatus = DataUiStatus.loaded;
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

    _fxRatesStatus = DataUiStatus.loading;
    _fxRatesError = null;
    notifyListeners();

    try {
      await _repository.updateFxRate(fxRateUuid, newRate);
      CustomToast.showToast('Fx rate updated successfully', type: ToastType.success);
      fetchFxRates();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to update fx rate', type: ToastType.error);
      _fxRatesStatus = DataUiStatus.loaded;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fxRatesStatus = DataUiStatus.loaded;
      _fxRatesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> deleteFxRate(String fxRateUuid) async {
    _fxRatesStatus = DataUiStatus.loading;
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
      _fxRatesStatus = DataUiStatus.loaded;
      _fxRatesError = e.message;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fxRatesStatus = DataUiStatus.loaded;
      _fxRatesError = 'Network error. Please check your connection and try again.';
      notifyListeners();
    }
  }

  Future<void> fetchFiscalPeriods() async {
    _fiscalPeriodsStatus = DataUiStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    final companyUuid = _selectedCompanyUuid;
    try {
      if (companyUuid == null) {
        _fiscalPeriods = const [];
        _fiscalPeriodsStatus = DataUiStatus.error;
        _fiscalPeriodsError = 'No company selected';
        notifyListeners();
        return;
      }

      final result = await _repository.fetchFiscalPeriods(companyUuid: companyUuid);
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalPeriods = result;
      if (_fiscalPeriods.isEmpty) {
        _fiscalPeriodsStatus = DataUiStatus.empty;
      }
      _fiscalPeriodsStatus = DataUiStatus.loaded;
      notifyListeners();
    } on ApiException catch (e) {
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalPeriods = const [];
      _fiscalPeriodsError = e.message ?? 'Failed to load fiscal periods';
      _fiscalPeriodsStatus = DataUiStatus.error;
      notifyListeners();
    } catch (_) {
      if (companyUuid != _selectedCompanyUuid) return;
      _fiscalPeriods = const [];
      _fiscalPeriodsError = 'Network error. Please check your connection and try again.';
      _fiscalPeriodsStatus = DataUiStatus.error;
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
    _fiscalPeriodsStatus = DataUiStatus.loading;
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
      _fiscalPeriodsStatus = DataUiStatus.loaded;
      // CustomToast.showToast(e.message ?? 'Failed to create fiscal period', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalPeriodsStatus = DataUiStatus.loaded;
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
    _fiscalPeriodsStatus = DataUiStatus.loading;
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
      _fiscalPeriodsStatus = DataUiStatus.loaded;
      // CustomToast.showToast(e.message ?? 'Failed to update fiscal period', type: ToastType.error);
      notifyListeners();
      rethrow;
    } catch (_) {
      _fiscalPeriodsStatus = DataUiStatus.loaded;
      CustomToast.showToast('Network error. Please check your connection and try again.', type: ToastType.error);
      notifyListeners();
    }
  }

  Future<void> deleteFiscalPeriod({required String fiscalPeriodUuid}) async {
    _fiscalPeriodsStatus = DataUiStatus.loading;
    _fiscalPeriodsError = null;
    notifyListeners();

    try {
      final message = await _repository.deleteFiscalPeriod(fiscalPeriodUuid: fiscalPeriodUuid);
      CustomToast.showToast(message ?? 'Fiscal period deleted successfully', type: ToastType.success);
      await fetchFiscalPeriods();
    } on ApiException catch (e) {
      CustomToast.showToast(e.message ?? 'Failed to delete fiscal period', type: ToastType.error);
      _fiscalPeriodsStatus = DataUiStatus.loaded;
      notifyListeners();
    } catch (_) {
      CustomToast.showToast(
        'Network error. Please check your connection and try again.',
        type: ToastType.error
      );
      _fiscalPeriodsStatus = DataUiStatus.loaded;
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
