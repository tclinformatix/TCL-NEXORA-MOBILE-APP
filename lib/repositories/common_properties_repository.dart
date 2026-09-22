import '../models/common_properties_model.dart';
import '../services/api_service.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';

class CommonPropertiesRepository {
  final ApiService _apiService;

  const CommonPropertiesRepository({required ApiService apiService})
      : _apiService = apiService;

  Future<CommonProperties> fetchCommonProperties() async {
    final response = await _apiService.get(ApiEndpoints.commonProperties);
    final decoded = _apiService.safeDecode(response.data);
    final statusCode = response.statusCode ?? 0;

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ??
            'Failed to load company and user details',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid company and user details response',
      );
    }

    return CommonProperties.fromJson(decoded);
  }
}
