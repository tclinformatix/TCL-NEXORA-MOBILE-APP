import 'package:nexora/services/api_service.dart';

class PermissionsService {
  final ApiService _apiService;
  final BackendSource _backendSource;

  PermissionsService({
    required ApiService apiService,
    required BackendSource backendSource})
      : _apiService = apiService, _backendSource = backendSource;

  static checkSpecificPermission({
    required String userId,
    required String featureName,
    required String actionName,
    required String companyId,
  }) {

  }
}

