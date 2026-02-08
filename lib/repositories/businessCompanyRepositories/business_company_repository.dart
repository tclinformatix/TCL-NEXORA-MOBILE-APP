
import 'dart:convert';

import '../../models/company_department_model.dart';
import '../../models/company_location_model.dart';
import '../../models/company_model.dart';
import '../../models/designation_model.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class BusinessCompanyRepository {
  final ApiService _apiService;
  final BackendSource backend;

  BusinessCompanyRepository({required ApiService apiService, this.backend = BackendSource.hrm}) : _apiService = apiService;

  Future<List<CompanyModel>> fetchAllCompanies() async {
    final response = await _apiService.get(ApiEndpoints.fetchAllCompanies, requiresAuth: true, backend: backend);
    return _mapList(response.data, CompanyModel.fromJson, fallbackMessage: 'Failed to fetch companies', statusCode: response.statusCode);
  }

  Future<List<CompanyLocationModel>> fetchAllLocations() async {
    final response = await _apiService.get(ApiEndpoints.fetchAllLocations, requiresAuth: true, backend: backend);
    return _mapList(response.data, CompanyLocationModel.fromJson, fallbackMessage: 'Failed to fetch locations', statusCode: response.statusCode);
  }

  Future<List<CompanyDepartmentModel>> fetchAllDepartments() async {
    final response = await _apiService.get(ApiEndpoints.fetchAllDepartments, requiresAuth: true, backend: backend);
    return _mapList(response.data, CompanyDepartmentModel.fromJson, fallbackMessage: 'Failed to fetch departments', statusCode: response.statusCode);
  }

  Future<List<DesignationModel>> fetchAllDesignations() async {
    final response = await _apiService.get(ApiEndpoints.fetchAllDesignations, requiresAuth: true, backend: backend);
    return _mapList(response.data, DesignationModel.fromJson, fallbackMessage: 'Failed to fetch designations', statusCode: response.statusCode);
  }

  List<T> _mapList<T>(
    dynamic body,
    T Function(Map<String, dynamic>) mapper, {
    required String fallbackMessage,
    required int? statusCode,
  }) {
    final decoded = _safeDecode(body);

    if (statusCode != null && statusCode >= 200 && statusCode < 300) {
      final list = _extractList(decoded);
      return list.map(mapper).toList();
    }

    throw ApiException(
      statusCode: statusCode,
      message: _extractMessage(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  dynamic _safeDecode(dynamic body) {
    if (body == null) return null;
    if (body is List) return body;
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return body.cast<String, dynamic>();
    if (body is String) {
      if (body.isEmpty) return null;
      try {
        return jsonDecode(body);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _extractList(dynamic decoded) {
    if (decoded is List) {
      return decoded
          .whereType<dynamic>()
          .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
          .toList();
    }

    if (decoded is Map<String, dynamic>) {
      final results = decoded['results'];
      if (results is List) {
        return results
            .whereType<dynamic>()
            .map((e) => e is Map<String, dynamic> ? e : (e as Map).cast<String, dynamic>())
            .toList();
      }
    }

    return <Map<String, dynamic>>[];
  }

  String? _extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return error;
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    return null;
  }
}
