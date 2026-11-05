import '../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// The company's payroll disbursement defaults (`payroll/disbursement-settings/`)
/// and the three lists the form picks from.
class PayrollDisbursementSettingsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollDisbursementSettingsRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// The row, or — for a company that was never configured — the model
  /// defaults with `configured: false` and no `id`. It never answers 404.
  Future<PayrollDisbursementSettingsModel> fetchSettings({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollDisbursementSettingsFetch,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the disbursement defaults',
      );
    }
    return PayrollDisbursementSettingsModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// Creates the company's row, or updates it when [id] is the id the read
  /// handed back — "has this company been configured" is exactly "did the row
  /// we hold come with a primary key". The update is partial; [body] always
  /// carries the whole form.
  Future<PayrollDisbursementSettingsModel> saveSettings({
    required int? id,
    required Map<String, dynamic> body,
  }) async {
    final response = id == null
        ? await _apiService.post(
            ApiEndpoints.payrollDisbursementSettingsCreate,
            data: body,
            requiresAuth: true,
            backend: backend,
          )
        : await _apiService.patch(
            ApiEndpoints.payrollDisbursementSettingsUpdate(id.toString()),
            data: body,
            requiresAuth: true,
            backend: backend,
          );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to save the disbursement defaults',
      );
    }
    return PayrollDisbursementSettingsModel.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The company's bank advice layouts (`payroll-settings` view).
  Future<List<PayrollBankAdviceTemplateOption>> fetchAdviceTemplates({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.bankAdviceTemplates,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to load the bank advice layouts',
      );
    }
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(PayrollBankAdviceTemplateOption.fromJson)
        .toList(growable: false);
  }

  /// ERP bank accounts via the payroll run's proxy. That route is gated on
  /// `mark-as-pay` (on `payroll-disbursement` / `payroll-run-management`), not
  /// on `payroll-settings`, so a settings-only user is refused — the caller
  /// shows the message and the form stays usable.
  Future<List<SalaryAdvanceErpBankAccountModel>> fetchErpBankAccounts({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollRunErpBankAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to load the bank accounts',
      );
    }
    final raw = decoded is Map<String, dynamic>
        ? decoded['bank_accounts'] as List<dynamic>?
        : null;
    return (raw ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SalaryAdvanceErpBankAccountModel.fromJson)
        .toList(growable: false);
  }

  Future<List<SalaryAdvanceErpCashAccountModel>> fetchErpCashAccounts({
    required int companyId,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollRunErpCashAccounts,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);

    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to load the cash accounts',
      );
    }
    final raw = decoded is Map<String, dynamic>
        ? decoded['cash_accounts'] as List<dynamic>?
        : null;
    return (raw ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SalaryAdvanceErpCashAccountModel.fromJson)
        .toList(growable: false);
  }
}
