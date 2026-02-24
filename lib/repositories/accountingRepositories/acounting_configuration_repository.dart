import 'dart:developer';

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
}