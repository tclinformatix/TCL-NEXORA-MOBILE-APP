import 'dart:developer';

import 'package:nexora/models/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting_config_model.dart';
import 'package:nexora/models/accounting_config_utils_model.dart';
import 'package:nexora/models/currency_model.dart';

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
}