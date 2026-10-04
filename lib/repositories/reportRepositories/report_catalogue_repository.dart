import '../../models/reports/report_catalogue_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_exception.dart';

class ReportCatalogueRepository {
  final ApiService _apiService;

  ReportCatalogueRepository({required ApiService apiService})
    : _apiService = apiService;

  Future<ReportCatalogueResponse> fetchCatalogue({
    required String endpoint,
    required BackendSource backend,
  }) async {
    final response = await _apiService.get(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    final statusCode = response.statusCode;
    if (statusCode != null &&
        statusCode >= 200 &&
        statusCode < 300 &&
        decoded is Map) {
      return ReportCatalogueResponse.fromJson(
        decoded.cast<String, dynamic>(),
      );
    }
    throw ApiException(
      statusCode: statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          'Failed to load the reports catalogue',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}
