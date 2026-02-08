import 'dart:convert';

import 'package:nexora/models/feature_models.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../utils/api_endpoints.dart';

class AppShellDrawerRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AppShellDrawerRepository({required ApiService apiService, this.backend = BackendSource.hrm}) : _apiService = apiService;

  Future<List<PrimaryFeatureModel>> buildAllFeatures() async {
    int primaryCount = 0;
    int secondaryCount = 0;
    final primaryFeatures = <PrimaryFeatureModel>[];
    for (final entry in featurePriorities.entries) {
      final groupKey = entry.key;
      final children = entry.value['children'];
      if (children is Map) {
        primaryCount++;
        primaryFeatures.add(
          PrimaryFeatureModel(
            key: groupKey,
            priority: entry.value['priority'],
            icon: entry.value['icon'],
            id: primaryCount,
            label: entry.value['label'],
            hasPermission: true,
            children: children.entries.map((entry) {
              secondaryCount++;
              final name = entry.key;
              final priority = entry.value['priority'] as int;
              final label = entry.value['label'] as String;

              return SecondaryFeatureModel(
                id: secondaryCount,
                priority: priority,
                name: name,
                hasPermission: true,
                label: label,
              );
            }).toList()
          )
        );
      }
    }

    return primaryFeatures;
  }

  Future<List<PrimaryFeatureModel>> fetchAllFeaturePermissions({String? userId}) async {
    final endpoint = userId == null
        ? ApiEndpoints.fetchAllFeaturePermissions
        : '${ApiEndpoints.fetchAllFeaturePermissions}?user_id=$userId';

    final response = await _apiService.get(endpoint, requiresAuth: true, backend: backend);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _safeDecode(response.data);
      final featurePermissions = _extractFeaturePermissions(decoded);
      List<PrimaryFeatureModel> primaryFeatures = featurePermissions.entries.map((e) {
        return PrimaryFeatureModel.fromJsonWithKey(e.key, e.value);
      }).toList();
      primaryFeatures.sort((a, b) => a.priority.compareTo(b.priority));
      return primaryFeatures;
    }

    final decoded = _safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message: _extractMessage(decoded) ?? 'Failed to fetch feature permissions',
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, Map<String, dynamic>> _extractFeaturePermissions(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final fp = decoded['feature_permissions'];
      if (fp is Map) {
        return fp.map((key, value) {
          if (value is Map<String, dynamic>) return MapEntry(key.toString(), value);
          if (value is Map) return MapEntry(key.toString(), value.cast<String, dynamic>());
          return MapEntry(key.toString(), <String, dynamic>{});
        });
      }
    }
    return <String, Map<String, dynamic>>{};
  }

  String? _extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return error;
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
      final detail = decoded['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
    }
    return null;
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
}