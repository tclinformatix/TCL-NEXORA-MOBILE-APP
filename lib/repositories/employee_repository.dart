import 'dart:convert';

import 'package:nexora/utils/custom_debug_print.dart';

import '../models/employee_model.dart';
import '../services/api_service.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';

class EmployeeRepository {
  final ApiService _apiService;

  EmployeeRepository({required ApiService apiService}) : _apiService = apiService;

  Future<List<EmployeeModel>> fetchAllEmployees({int? companyId}) async {
    final endpoint = companyId == null
        ? ApiEndpoints.fetchAllEmployees
        : '${ApiEndpoints.fetchAllEmployees}?company_id=$companyId';

    final response = await _apiService.get(endpoint, requiresAuth: true);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _safeDecode(response.data);
      customDebugPrint("Employee fetch response:\n ${decoded.toString()}");
      final list = _extractList(decoded);
      // customDebugPrint(list.isNotEmpty ? "Employee[0]: ${list.first}" : "No employees found");
      return list.map(EmployeeModel.fromJson).toList();
    }

    final decoded = _safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to fetch employees',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Future<Map<String, dynamic>> fetchEmployeeNewcomerTerminationCount({
    required String startDate,
    required String endDate,
    int? companyId,
    int? locationId,
    List<String>? statusFilter,
    required bool includeNewcomers,
    required bool includeSeparations,
  }) async {
    final queryParameters = <String, String>{
      'start_date': startDate,
      'end_date': endDate,
      'include_newcomers': includeNewcomers.toString(),
      'include_separations': includeSeparations.toString(),
    };

    if (companyId != null) {
      queryParameters['company_id'] = companyId.toString();
    }
    if (locationId != null) {
      queryParameters['location_id'] = locationId.toString();
    }
    if (statusFilter != null && statusFilter.isNotEmpty) {
      queryParameters['status_filter'] = statusFilter.join(',');
    }

    final endpoint = Uri(
      path: ApiEndpoints.employeeNewcomerTerminationCount,
      queryParameters: queryParameters,
    ).toString();

    final response = await _apiService.get(endpoint, requiresAuth: true);

    final decoded = _safeDecode(response.data);
    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return decoded.cast<String, dynamic>();
      return <String, dynamic>{};
    }

    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to generate report',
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
