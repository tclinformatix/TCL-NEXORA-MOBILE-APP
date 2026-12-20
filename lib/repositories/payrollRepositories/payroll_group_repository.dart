import 'package:dio/dio.dart' show CancelToken;
import '../../models/audit_history_models.dart';
import '../../models/payroll/payroll_group_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';

/// The `payroll-group` feature's client (`service_payroll/payroll-groups/`).
///
/// A group is a named set of employees to filter the payroll screens by. An
/// employee is in one group only: a save that would take someone from another
/// group answers 409 with the conflicts (see [PayrollGroupConflictException]) and
/// is resent with `move_existing` once the user agrees.
class PayrollGroupRepository {
  final ApiService _apiService;
  final BackendSource backend;

  PayrollGroupRepository({
    required ApiService apiService,
    this.backend = BackendSource.hrm,
  }) : _apiService = apiService;

  bool _isSuccess(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;

  ApiException _failure(
    int? statusCode,
    dynamic decoded,
    String fallbackMessage,
  ) {
    final conflicts = PayrollGroupConflict.listFrom(decoded);
    if (statusCode == 409 && conflicts.isNotEmpty) {
      return PayrollGroupConflictException(
        message: _apiService.extractMessage(decoded) ?? fallbackMessage,
        conflicts: conflicts,
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }
    return ApiException(
      statusCode: statusCode,
      message: _apiService.extractMessage(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  Map<String, dynamic> _map(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : {};

  /// `GET utils/?static=true` → the companies the user can see.
  Future<PayrollGroupUtilsResponse> fetchUtils() async {
    final response = await _apiService.get(
      ApiEndpoints.payrollGroupUtils,
      queryParams: {'static': true},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(response.statusCode, decoded, 'Failed to fetch filters');
    }
    return PayrollGroupUtilsResponse.fromJson(_map(decoded));
  }

  /// `GET fetch-all/`. [companyId] is required; [search] matches the group's
  /// name, description and its members' employee ids; [isActive] narrows by
  /// status.
  Future<PayrollGroupListResponseModel> fetchGroups({
    required int companyId,
    String? search,
    bool? isActive,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollGroupFetch,
      queryParams: {
        'company_id': companyId,
        if (search != null && search.isNotEmpty) 'search': search,
        'is_active': ?isActive,
        'page': ?page,
        'page_size': pageSize,
      },
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch payroll groups',
      );
    }
    return PayrollGroupListResponseModel.fromJson(_map(decoded));
  }

  /// `GET {pk}/` — one group with its members.
  Future<PayrollGroupModel> fetchGroup(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollGroupDetail(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the payroll group',
      );
    }
    return PayrollGroupModel.fromJson(_map(decoded));
  }

  /// `GET employees/?company_id=` — the company's active employees with the
  /// group each is in now (`include_inactive=true` lists the rest too). A plain
  /// list, not paged.
  Future<List<PayrollGroupEmployeeOption>> fetchEmployees(int companyId) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollGroupEmployees,
      queryParams: {'company_id': companyId},
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the employees',
      );
    }
    if (decoded is! List) return const [];
    return List.unmodifiable(
      decoded.whereType<Map<String, dynamic>>().map(
        PayrollGroupEmployeeOption.fromJson,
      ),
    );
  }

  /// `POST create/`.
  Future<PayrollGroupModel> createGroup(PayrollGroupFormData data) async {
    final response = await _apiService.post(
      ApiEndpoints.payrollGroupCreate,
      data: data.toJson(),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to create the payroll group',
      );
    }
    return PayrollGroupModel.fromJson(_map(decoded));
  }

  /// `PATCH {pk}/update/`: name, description, status and the whole member list.
  /// The company is not sent.
  Future<PayrollGroupModel> updateGroup(
    int pk,
    PayrollGroupFormData data,
  ) async {
    final response = await _apiService.patch(
      ApiEndpoints.payrollGroupUpdate(pk.toString()),
      data: data.toJson(forUpdate: true),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to update the payroll group',
      );
    }
    return PayrollGroupModel.fromJson(_map(decoded));
  }

  /// `DELETE {pk}/delete/` — the members are released, nothing else changes.
  Future<void> deleteGroup(int pk) async {
    final response = await _apiService.delete(
      ApiEndpoints.payrollGroupDelete(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        _apiService.safeDecode(response.data),
        'Failed to delete the payroll group',
      );
    }
  }

  /// `GET {pk}/history/` — one group's audit trail.
  Future<AuditHistoryByIdResponse<PayrollGroupHistoryByIdData>>
  fetchHistoryById(int pk) async {
    final response = await _apiService.get(
      ApiEndpoints.payrollGroupHistoryById(pk.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = _apiService.safeDecode(response.data);
    if (!_isSuccess(response.statusCode)) {
      throw _failure(
        response.statusCode,
        decoded,
        'Failed to fetch the payroll group history',
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid payroll group history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: decoded,
      moduleDataParser: PayrollGroupHistoryByIdData.fromJson,
    );
  }
}

/// A save refused because [conflicts] are already in another group.
class PayrollGroupConflictException extends ApiException {
  final List<PayrollGroupConflict> conflicts;

  PayrollGroupConflictException({
    required String message,
    required this.conflicts,
    super.details,
  }) : super(statusCode: 409);
}
