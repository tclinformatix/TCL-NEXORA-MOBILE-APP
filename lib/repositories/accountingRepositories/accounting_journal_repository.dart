import '../../models/accounting_journal_type_models.dart';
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
}