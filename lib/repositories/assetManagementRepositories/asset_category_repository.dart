import '../../services/api_service.dart';

class AssetCategoryRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AssetCategoryRepository({
    required ApiService apiService,
    required this.backend
  }) : _apiService = apiService;



}