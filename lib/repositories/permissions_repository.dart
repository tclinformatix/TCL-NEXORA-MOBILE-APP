
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/utils/api_exception.dart';

import '../models/feature_models.dart';
import '../services/api_service.dart';
import '../utils/api_endpoints.dart';

class PermissionsRepository {

  final ApiService _apiService;
  final BackendSource backend;

  PermissionsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm
  }) : _apiService = apiService;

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
    final cacheBusterTimestamp = DateTime.now().millisecondsSinceEpoch;
    final endpoint = userId == null
        ? "${ApiEndpoints.fetchAllFeaturePermissions}?cb=$cacheBusterTimestamp"
        : '${ApiEndpoints.fetchAllFeaturePermissions}?user_id=$userId&cb=$cacheBusterTimestamp';

    final response = await _apiService.get(endpoint, requiresAuth: true, backend: backend);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _apiService.safeDecode(response.data);
      // log("$userId permissions:\n${response.data.toString()}", name: 'PermissionsRepository.fetchAllFeaturePermissions.success');
      final featurePermissions = _extractFeaturePermissions(decoded);
      List<PrimaryFeatureModel> primaryFeatures = featurePermissions.entries
        .where((e) => featurePriorities.containsKey(e.key))
        .map((e) {
        return PrimaryFeatureModel.fromJsonWithKey(e.key, e.value);
      }).toList();
      primaryFeatures.sort((a, b) => a.priority.compareTo(b.priority));
      return primaryFeatures;
    }

    final decoded = _apiService.safeDecode(response.data);
    throw ApiException(
      statusCode: response.statusCode,
      message: _apiService.extractMessage(decoded) ?? 'Failed to fetch feature permissions',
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

  Future<PermissionResult> checkPermission({
    required PermissionCheckRequest request,
    required String userId,
    String? companyId,
  }) async {
    final requestData = {
      'user_name': userId,
      'company_id': companyId ?? '',
    };
    requestData.addAll(request.toJson());

    final response = await _apiService.post(
      ApiEndpoints.checkSpecificPermission,
      data: {
        'user_name': userId,
        'company_id': companyId,
        'feature_name': request.feature,
        'action_name': request.action,
      },
      requiresAuth: true,
      backend: backend,
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _apiService.safeDecode(response.data);
      return PermissionResult.fromJson(decoded);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to check permission',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
  }) async {
    // log(requests.map((e) => e.toJson()).toList(growable: false).toString(), name: 'PermissionsRepository.bulkCheckPermissions.requests');
    final response = await _apiService.post(
      ApiEndpoints.checkBulkPermissions,
      data: {
        'user_name': userId,
        'company_id': companyId,
        'checks': requests.map((e) => e.toJson()).toList(growable: false),
        'user_id': userId,
      },
      requiresAuth: true,
      backend: backend,
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      final decoded = _apiService.safeDecode(response.data);

      final results = decoded is Map ? decoded['results'] : null;
      if (results is! List) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'The server did not answer the permission check',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }

      return results
          .whereType<Map>()
          .map((e) => PermissionResult.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to check permissions',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }
}