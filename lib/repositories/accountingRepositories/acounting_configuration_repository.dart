import 'dart:developer';

import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_history_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_utils_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class AcountingConfigurationRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AcountingConfigurationRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp
  }) :
        _apiService = apiService;

  Future<AccountingConfigUtilsModel?> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.accountingConfigurationUtils,
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingConfigUtilsModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<CurrencyHistoryByIdResponse>> fetchCurrencyModelHistoryById({
    required String companyUuid,
    required String currencyId,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingCurrenciesHistoryById(currencyId)}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid currency history response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }
      log(
        decoded.toString(),
        name: 'AccountingConfigurationRepository.fetchCurrencyModelHistoryById',
      );
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: CurrencyHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch currency history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<FxRateHistoryByIdResponse>> fetchFxRateModelHistoryById({
    required String companyUuid,
    required String fxRateId,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFxRatesHistoryById(fxRateId)}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid fx rate history response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }
      log(
        decoded.toString(),
        name: 'AccountingConfigurationRepository.fetchFxRateModelHistoryById',
      );
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: FxRateHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fx rate history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<FiscalYearHistoryByIdResponse>> fetchFiscalYearModelHistoryById({
    required String companyUuid,
    required String fiscalYearId,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFiscalYearHistoryById(fiscalYearId)}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid fiscal year history response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }
      log(
        decoded.toString(),
        name: 'AccountingConfigurationRepository.fetchFiscalYearModelHistoryById',
      );
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: FiscalYearHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal year history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<FiscalPeriodHistoryByIdResponse>> fetchFiscalPeriodModelHistoryById({
    required String companyUuid,
    required String fiscalPeriodId,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFiscalPeriodHistoryById(fiscalPeriodId)}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid fiscal period history response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }
      log(
        decoded.toString(),
        name: 'AccountingConfigurationRepository.fetchFiscalPeriodModelHistoryById',
      );
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: FiscalPeriodHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal period history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchCurrencyModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingCurrenciesHistory}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch currency history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchFxRateModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFxRatesHistory}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fx rate history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchFiscalYearModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFiscalYearHistory}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal year history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchFiscalPeriodModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFiscalPeriodHistory}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal period history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchCompanyAccountingConfigModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingConfigurationHistory}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch accounting configuration history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<CurrencyModel>> fetchCurrencies(String companyUuid) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingCurrenciesBaseUrl}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    log(
      decoded.toString(),
      name: 'AccountingConfigurationRepository.fetchCurrencies',
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is List) {
        return decoded.map((e) => CurrencyModel.fromJson(e)).toList();
      }
      else {
        return [CurrencyModel.fromJson(decoded)];
      }
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch currencies',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<CurrencyModel> createCurrency(CurrencyModel currency) async {
    final createMap = currency.toJson();
    createMap.remove('id');
    final response = await _apiService.post(
      ApiEndpoints.accountingCurrenciesCreate,
      createMap,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return CurrencyModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create currency',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<CurrencyModel> updateCurrency(CurrencyModel currency) async {
    final updateMap = currency.toJson();
    updateMap.remove('id');
    final response = await _apiService.put(
      ApiEndpoints.accountingCurrenciesUpdate(currency.id.toString()),
      updateMap,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);
    log(
      decoded.toString(),
      name: 'AccountingConfigurationRepository.updateCurrency',
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return CurrencyModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update currency',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteCurrency(int id) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingCurrenciesDelete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete currency',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AccountingConfigsResponseModel> fetchAllConfigs() async {
    final response = await _apiService.get(
      ApiEndpoints.accountingConfigurationGetConfigs,
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingConfigsResponseModel.fromData(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch configs',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AccountingConfig> fetchConfig(String primaryKey) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingConfigurationGetConfig(primaryKey),
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingConfig.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch config',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AccountingConfig> createConfig(AccountingConfig config) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingConfigurationCreateConfig,
      Map.fromEntries(
        config.toJson().entries
        .where((entry) => entry.value != null)
        .map((entry) => MapEntry(entry.key, entry.value!))
      ),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingConfig.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update config',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AccountingConfig> updateConfig(String primaryKey, AccountingConfig config) async {
    final response = await _apiService.put(
      ApiEndpoints.accountingConfigurationUpdateConfig(primaryKey),
      Map.fromEntries(
          config.toJson().entries
              .where((entry) => entry.value != null)
              .map((entry) => MapEntry(entry.key, entry.value!))
      ),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    log(
      decoded.toString(),
      name: 'AccountingConfigurationRepository.updateConfig',
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingConfig.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update config',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<void> deleteConfig(String primaryKey) async {
    await _apiService.delete(
      ApiEndpoints.accountingConfigurationDeleteConfig(primaryKey),
      requiresAuth: true,
      backend: backend,
    );

  }

  Future<List<FxRateModel>> fetchFxRates() async {
    final response = await _apiService.get(
      ApiEndpoints.accountingFxRatesFetchAll,
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is List) {
        return decoded.map((e) => FxRateModel.fromJson(e)).toList();
      }
      else {
        return [FxRateModel.fromJson(decoded)];
      }
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fx rates',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FxRateModel> fetchFxRate(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingFxRatesFetch(pk),
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FxRateModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fx rate',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FxRateModel> createFxRate(FxRateModel fxRate) async {
    final createFxData = fxRate.toJson();
    createFxData.remove('id');

    final response = await _apiService.post(
      ApiEndpoints.accountingFxRatesCreate,
      createFxData,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FxRateModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create fx rate',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FxRateModel> updateFxRate(String fxRateId, double rate) async {
    final response = await _apiService.put(
      ApiEndpoints.accountingFxRatesUpdate(fxRateId),
      {"rate": rate.toString()},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FxRateModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update fx rate',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteFxRate(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingFxRatesDelete(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete fx rate',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<FiscalYearModel>> fetchFiscalYears({required String companyUuid}) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingFiscalYearFetchAll}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is List) {
        return decoded.map((e) => FiscalYearModel.fromJson(e)).toList();
      } else {
        return [FiscalYearModel.fromJson(decoded)];
      }
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal years',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FiscalYearModel> createFiscalYear({
    required String companyUuid,
    required DateTime startDate,
    required DateTime endDate,
    required bool isActive,
    required bool isClosed,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingFiscalYearCreate,
      {
        'company': companyUuid,
        'start_date': startDate.toIso8601String().split('T').first,
        'end_date': endDate.toIso8601String().split('T').first,
        'is_active': isActive,
        'is_closed': isClosed,
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FiscalYearModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create fiscal year',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FiscalYearModel> updateFiscalYear({
    required String fiscalYearId,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
    bool? isClosed,
  }) async {
    final data = <String, dynamic>{};
    if (startDate != null) {
      data['start_date'] = startDate.toIso8601String().split('T').first;
    }
    if (endDate != null) {
      data['end_date'] = endDate.toIso8601String().split('T').first;
    }
    if (isActive != null) {
      data['is_active'] = isActive;
    }
    if (isClosed != null) {
      data['is_closed'] = isClosed;
    }

    final response = await _apiService.put(
      ApiEndpoints.accountingFiscalYearUpdate(fiscalYearId),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FiscalYearModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update fiscal year',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteFiscalYear({required String fiscalYearId}) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingFiscalYearDelete(fiscalYearId),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete fiscal year',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<FiscalPeriodModel>> fetchFiscalPeriods({required String companyUuid}) async {
    final response = await _apiService.get(
      "${ApiEndpoints
          .accountingFiscalPeriodFetchAll}?company_uuid=$companyUuid",
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is List) {
        return decoded.map((e) => FiscalPeriodModel.fromJson(e)).toList();
      } else {
        return [FiscalPeriodModel.fromJson(decoded)];
      }
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch fiscal periods',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FiscalPeriodModel> createFiscalPeriod({
    required String companyUuid,
    required String fiscalYearUuid,
    required DateTime startDate,
    required DateTime endDate,
    required String name,
    required FiscalPeriodStatus status,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.accountingFiscalPeriodCreate,
      {
        'company': companyUuid,
        'fiscal_year': fiscalYearUuid,
        'start_date': startDate.toIso8601String().split('T').first,
        'end_date': endDate.toIso8601String().split('T').first,
        'name': name,
        'status': status.name.toUpperCase(),
      },
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    log(
      response.toString(),
      name: 'AccountingConfigurationRepository.createFiscalPeriod',
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FiscalPeriodModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create fiscal period',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<FiscalPeriodModel> updateFiscalPeriod({
    required String fiscalPeriodUuid,
    required String fiscalYearUuid,
    DateTime? startDate,
    DateTime? endDate,
    String? name,
    FiscalPeriodStatus? status,
  }) async {
    if (startDate == null && endDate == null && name == null && status == null) {
      CustomToast.showToast('No changes to update');
    }

    final data = <String, dynamic>{
      'fiscal_year': fiscalYearUuid,
    };

    if (startDate != null) {
      data['start_date'] = startDate.toIso8601String().split('T').first;
    }
    if (endDate != null) {
      data['end_date'] = endDate.toIso8601String().split('T').first;
    }
    if (name != null) {
      data['name'] = name;
    }
    if (status != null) {
      data['status'] = status.name.toUpperCase();
    }

    final response = await _apiService.put(
      ApiEndpoints.accountingFiscalPeriodUpdate(fiscalPeriodUuid),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    log(
      response.toString(),
      name: 'AccountingConfigurationRepository.updateFiscalPeriod',
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return FiscalPeriodModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update fiscal period',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteFiscalPeriod({required String fiscalPeriodUuid}) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingFiscalPeriodDelete(fiscalPeriodUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete fiscal period',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}

