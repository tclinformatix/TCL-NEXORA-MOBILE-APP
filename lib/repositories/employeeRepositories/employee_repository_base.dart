import 'package:flutter/foundation.dart' show protected;

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_exception.dart';
import '../common/http_repository_base.dart';

/// What the employee repositories add to [HttpRepositoryBase]: the record's
/// audit history. They differ only in the endpoints they call.
abstract class EmployeeRepositoryBase extends HttpRepositoryBase {
  EmployeeRepositoryBase({required super.apiService, super.backend});

  /// `GET {pk}/history/` — the record's audit trail.
  @protected
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> getHistory(
    String endpoint, {
    required String failureMessage,
  }) async {
    final response = await apiService.get(
      endpoint,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException(
        statusCode: status,
        message: apiService.extractMessage(decoded) ?? failureMessage,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(statusCode: status, message: failureMessage);
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: EmployeeHistoryByIdData.fromJson,
    );
  }
}

/// A repository that also saves files the server builds (the export report).
abstract class EmployeeDownloadingRepositoryBase extends EmployeeRepositoryBase
    with RepositoryDownloads {
  @override
  @protected
  final DownloadManager downloadManager;

  EmployeeDownloadingRepositoryBase({
    required super.apiService,
    required this.downloadManager,
    super.backend,
  });
}
