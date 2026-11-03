import 'package:nexora/models/attendance/attendance_settings_models.dart';

import '../../models/audit_history_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class AttendanceSettingsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  AttendanceSettingsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  Future<AttendanceSettingsUtils> fetchUtils({bool static_ = true}) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceSettingsUtils,
      queryParams: static_ ? {'static': true} : null,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceSettingsUtils.fromJson(
        decoded is Map<String, dynamic> ? decoded : {},
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance settings utils',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  static const String _noSettingsMessage =
      'No Attendance Settings configured for the given company.';

  /// Returns `null` when no attendance settings have been configured yet for
  /// the given company. The backend reports this inconsistently — sometimes
  /// via a 404 status, sometimes via a 200 response with only an `error`
  /// message and no `id`, and sometimes via a non-2xx status whose body still
  /// carries the same "no settings configured" message — so all three shapes
  /// are treated as "no settings" instead of an error.
  Future<AttendanceSettingsModel?> fetchSettings({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceSettingsFetch,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode == 404) return null;

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic> || decoded['id'] == null) {
        return null;
      }
      return AttendanceSettingsModel.fromJson(decoded);
    } else {
      final message = _apiService.extractMessage(decoded);
      if (message != null &&
          message.toLowerCase().contains(_noSettingsMessage.toLowerCase())) {
        return null;
      }
      throw ApiException(
        statusCode: response.statusCode,
        message: message ?? 'Failed to fetch attendance settings',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AttendanceSettingsModel> createSettings(
    AttendanceSettingsModel settings,
  ) async {
    final response = await _apiService.post(
      ApiEndpoints.attendanceSettingsCreate,
      data: settings.toJson(),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceSettingsModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to create attendance settings',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<AttendanceSettingsModel> updateSettings(
    String pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.attendanceSettingsUpdate(pk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      return AttendanceSettingsModel.fromJson(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to update attendance settings',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  Future<String?> deleteSettings(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.attendanceSettingsDelete(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is Map<String, dynamic>) {
        final success = decoded['success'];
        if (success is String && success.isNotEmpty) return success;
      }
      return _apiService.extractMessage(decoded);
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to delete attendance settings',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }

  // ── Per-location punch windows ──────────────────────────────────────────────

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// Every location of the company the user can see, each with its override
  /// (or `null` when it follows the company's punch window).
  Future<List<LocationPunchWindowRow>> fetchLocationPunchWindows({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceLocationSettingsList,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch location punch windows',
      );
    }
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(LocationPunchWindowRow.fromJson)
        .toList(growable: false);
  }

  Future<void> createLocationPunchWindow(Map<String, dynamic> data) async {
    final response = await _apiService.post(
      ApiEndpoints.attendanceLocationSettingsCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to save the location punch window',
      );
    }
  }

  Future<void> updateLocationPunchWindow(
    String pk,
    Map<String, dynamic> data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.attendanceLocationSettingsUpdate(pk),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to save the location punch window',
      );
    }
  }

  Future<void> deleteLocationPunchWindow(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.attendanceLocationSettingsDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to remove the location punch window',
      );
    }
  }

  Future<AuditHistoryByIdResponse<AttendanceSettingsHistoryByIdData>>
  fetchHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.attendanceSettingsHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid attendance settings history response',
        );
      }
      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: AttendanceSettingsHistoryByIdData.fromJson,
      );
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(decoded) ??
            'Failed to fetch attendance settings history',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
  }
}
