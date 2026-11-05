import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_settings_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

class PayrollSettingsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollSettingsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  /// The create / update views answer a failed validation with the
  /// serializer's own `{"field": ["message"]}` map and no `error` key, which
  /// `extractMessage` does not read — so flatten it here rather than lose the
  /// reason ("Round tax cannot be enabled when auto tax calculation is
  /// disabled.").
  String? _fieldErrors(dynamic decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final parts = <String>[];
    decoded.forEach((key, value) {
      final text = value is List
          ? value.map((e) => e.toString()).join(' ')
          : value.toString();
      if (text.trim().isEmpty) return;
      parts.add(text);
    });
    return parts.isEmpty ? null : parts.join('\n');
  }

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message:
          _apiService.extractMessage(decoded) ??
          (statusCode == 400 ? _fieldErrors(decoded) : null) ??
          fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// `GET payroll-settings/utils/?static=true`: companies plus the frequency,
  /// currency and exemption choices.
  Future<PayrollSettingsUtils> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.payrollSettingsUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch payroll settings utils',
      );
    }
    return PayrollSettingsUtils.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// Returns `null` when the company has no payroll settings yet.
  ///
  /// The backend's answer for that is not a clean one: the view does a bare
  /// `PayrollSettings.objects.get(...)` with no `DoesNotExist` handler and no
  /// project-wide exception handler to catch it, so an unconfigured company
  /// gets a **500** carrying an HTML page rather than a 404. The web page
  /// treats every failure as "not configured" for the same reason. Here a 404
  /// and a 5xx *without* a JSON error message mean "no settings"; anything
  /// that does carry a message is a real failure and is thrown.
  Future<PayrollSettingsModel?> fetchSettings({required int companyId}) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollSettingsFetch,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    final status = response.statusCode;

    if (_isOk(status)) {
      if (decoded is! Map<String, dynamic> || decoded['id'] == null) {
        return null;
      }
      return PayrollSettingsModel.fromJson(decoded);
    }

    if (status == 404) return null;
    final message = decoded is Map<String, dynamic>
        ? _apiService.extractMessage(decoded)
        : null;
    if (status != null && status >= 500 && message == null) return null;

    throw _failure(status, decoded, 'Failed to fetch payroll settings');
  }

  /// `POST create/`. [body] is the whole record (company included).
  Future<PayrollSettingsModel> createSettings(Map<String, dynamic> body) async {
    final response = await _apiService.post(
      ApiEndpoints.payrollSettingsCreate,
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create payroll settings',
      );
    }
    return PayrollSettingsModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `PATCH {id}/update/`. The view builds its serializer **without**
  /// `partial=True`, so the body has to be the whole record, not a diff.
  Future<PayrollSettingsModel> updateSettings(
    String pk,
    Map<String, dynamic> body,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.payrollSettingsUpdate(pk),
      data: body,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update payroll settings',
      );
    }
    return PayrollSettingsModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// `DELETE {id}/delete/`: the company goes back to "not configured" (and its
  /// fiscal-year update tasks are removed). Answers 204.
  Future<String?> deleteSettings(String pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.payrollSettingsDelete(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to reset payroll settings',
      );
    }
    return decoded is Map<String, dynamic>
        ? _apiService.extractMessage(decoded)
        : null;
  }

  Future<AuditHistoryByIdResponse<PayrollSettingsHistoryByIdData>>
  fetchHistoryById(String pk) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollSettingsHistoryById(pk),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch payroll settings history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid payroll settings history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: PayrollSettingsHistoryByIdData.fromJson,
    );
  }
}
