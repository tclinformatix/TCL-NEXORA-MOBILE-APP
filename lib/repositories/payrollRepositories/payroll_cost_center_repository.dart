import '../../models/payroll/payroll_cost_center_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// Employee cost centres for payroll — an **ERP** client
/// (`accounting/payroll-employee-cost-center/`), unlike the rest of the payroll
/// feature. Reads take the HRM company id as `company_reference_id`; writes are
/// keyed on the ERP company uuid the unassigned read echoes back.
class PayrollCostCenterRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollCostCenterRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  ApiException _failure(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  /// Employees needing a cost centre, plus the cost centres available.
  Future<PayrollCostCenterUnassigned> fetchUnassigned(int companyId) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollCostCenterUnassigned,
      queryParams: {'company_reference_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to load employees');
    }
    return PayrollCostCenterUnassigned.fromJson(
      decoded is Map<String, dynamic> ? decoded : {},
    );
  }

  /// The assignments already made.
  Future<List<PayrollCostCenterAssignment>> fetchAssignments(
    int companyId,
  ) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollCostCenterAssignments,
      queryParams: {'company_reference_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to load existing assignments',
      );
    }
    return PayrollCostCenterAssignment.listOf(decoded);
  }

  /// Assigns many employees at once. All-or-nothing: a refusal writes nothing.
  /// Answers how many assignments were saved.
  Future<int> bulkAssign({
    required String erpCompanyId,
    required List<Map<String, dynamic>> assignments,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.payrollCostCenterBulkAssign,
      data: {'company': erpCompanyId, 'assignments': assignments},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to assign cost centres',
      );
    }
    if (decoded is! Map) return assignments.length;
    int count(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return count(decoded['created']) + count(decoded['updated']);
  }

  /// Changes where an employee is charged.
  Future<void> updateAssignment(String id, String costCenterId) async {
    final response = await _apiService.put(
      ApiEndpoints.payrollCostCenterUpdateAssignment(id),
      {'cost_center': costCenterId},
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to update the assignment',
      );
    }
  }

  /// Drops the assignment; the employee falls back to their location.
  Future<void> deactivateAssignment(String id) async {
    final response = await _apiService.post(
      ApiEndpoints.payrollCostCenterDeactivateAssignment(id),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isOk(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to remove the assignment',
      );
    }
  }
}
