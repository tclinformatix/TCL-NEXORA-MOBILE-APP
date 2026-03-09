import 'dart:developer';

import 'package:nexora/models/audit_history_models.dart';

import '../../models/accounting_journal_type_models.dart';
import '../../models/journal_history_by_id_response.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class AccountingJournalRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AccountingJournalRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp
  }) : _apiService = apiService;

  Future<AccountingJournalUtilsModel?> fetchUtils({String? companyUuid}) async {
    final response = await _apiService.get(
        "${ApiEndpoints.accountingJournalEntriesUtils}${companyUuid != null ? '?company_id=$companyUuid': ''}",
        requiresAuth: true,
        backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AccountingJournalUtilsModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<List<JournalModel>> fetchJournals({String? companyUuid}) async {
    final response = await _apiService.get(
      "${ApiEndpoints.accountingJournalFetch}${companyUuid != null ? '?company_id=$companyUuid': ''}",
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return (decoded as List).map((e) => JournalModel.fromJson(e)).toList(growable: false);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch journals',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<JournalModel?> createJournal({
    required Map<String, dynamic> data
  }) async {
    data.removeWhere((key, value) => value == null);
    log(data.toString(), name: 'AccountingJournalRepository.createJournal');
    final response = await _apiService.post(
      ApiEndpoints.accountingJournalCreate,
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return JournalModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to create journal',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<JournalModel?> updateJournal({
    required String journalUuid,
    required Map<String, dynamic> data
  }) async {
    final response = await _apiService.put(
      ApiEndpoints.accountingJournalUpdate(journalUuid),
      data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return JournalModel.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to update journal',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteJournal({required String journalUuid}) async {
    final response = await _apiService.delete(
      ApiEndpoints.accountingJournalDelete(journalUuid),
      requiresAuth: true,
      backend: backend
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return _apiService.extractMessage(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to delete journal',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryResponse> fetchJournalsModelHistory({
    required String companyUuid,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalHistory,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryResponse.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch journal history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse<JournalHistoryByIdResponse>> fetchJournalHistoryById({required String journalUuid}) async {
    final response = await _apiService.get(
      ApiEndpoints.accountingJournalHistoryById(journalUuid),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: JournalHistoryByIdResponse.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to fetch journal history by id',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}