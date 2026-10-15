import 'dart:developer';

import 'package:nexora/utils/api_exception.dart';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';

/// Approve / reject / override calls for tasks decided in ERP's signatory engine.
///
/// ERP's own features (requisitions, vouchers, budgets) are decided on the ERP
/// host. HRM's features (salary advances, investments, ...) are decided in the
/// same engine but reached through HRM's bridge, which has its own routes and
/// asks for a little more on an override. The caller says which with
/// `backendOverride`; everything the two share is below.
class ErpSignatoryApprovalsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ErpSignatoryApprovalsRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  bool _isHrm(BackendSource? backendOverride) =>
      (backendOverride ?? backend) == BackendSource.hrm;

  Future<void> approve(
    String approvalPk,
    String comments, {
    BackendSource? backendOverride,
  }) {
    final hrm = _isHrm(backendOverride);
    return _post(
      hrm
          ? ApiEndpoints.hrmSignatoryApprove(approvalPk)
          : ApiEndpoints.erpSignatoryApprove(approvalPk),
      <String, String>{'comments': comments},
      hrm ? BackendSource.hrm : BackendSource.erp,
      'Failed to approve',
    );
  }

  Future<void> reject(
    String approvalPk,
    String comments, {
    BackendSource? backendOverride,
  }) {
    final hrm = _isHrm(backendOverride);
    return _post(
      hrm
          ? ApiEndpoints.hrmSignatoryReject(approvalPk)
          : ApiEndpoints.erpSignatoryReject(approvalPk),
      <String, String>{'comments': comments},
      hrm ? BackendSource.hrm : BackendSource.erp,
      'Failed to reject',
    );
  }

  /// ERP's content-type id for a model name. ERP only: an HRM record already
  /// carries its content-type id in `signatory_details`.
  Future<List<SignatoryApprovalTaskContentType>> getTaskContentTypes({
    String? modelName,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.erpSignatoryTaskContentTypes,
      queryParams: modelName != null
          ? <String, String>{'model_name': modelName}
          : null,
      requiresAuth: true,
      backend: BackendSource.erp,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
      if (decoded is! List<dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid Signatory Approval task content types response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      } else {
        return decoded
            .map(
              (e) => SignatoryApprovalTaskContentType.fromJson(
                e as Map<String, dynamic>,
              ),
            )
            .toList(growable: false);
      }
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ??
            'Failed to get Signatory Approval task content types',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  /// [taskTypeId] is ERP's content-type id. [taskType] is HRM's workflow key
  /// (`salary_advance`, ...) and is required, by HRM only, to find the mirrored
  /// task; ERP resolves the task from the content type alone.
  Future<void> overrideApprove(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
    String? taskType,
  }) => _override(
    approve: true,
    taskTypeId: taskTypeId,
    taskObjectId: taskObjectId,
    comments: comments,
    backendOverride: backendOverride,
    taskType: taskType,
  );

  Future<void> overrideReject(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
    String? taskType,
  }) => _override(
    approve: false,
    taskTypeId: taskTypeId,
    taskObjectId: taskObjectId,
    comments: comments,
    backendOverride: backendOverride,
    taskType: taskType,
  );

  Future<void> _override({
    required bool approve,
    required String taskTypeId,
    required String taskObjectId,
    required String comments,
    required BackendSource? backendOverride,
    required String? taskType,
  }) {
    final hrm = _isHrm(backendOverride);
    final requestData = <String, String>{
      'task_content_type_id': taskTypeId,
      'task_object_id': taskObjectId,
      'comments': comments,
      if (hrm && taskType != null) 'task_type': taskType,
    };

    log(
      requestData.toString(),
      name: approve
          ? 'SignatoryRepository.overrideApprove.request'
          : 'SignatoryRepository.overrideReject.request',
    );

    final endpoint = hrm
        ? (approve
              ? ApiEndpoints.hrmSignatoryOverrideApprove
              : ApiEndpoints.hrmSignatoryOverrideReject)
        : (approve
              ? ApiEndpoints.erpSignatoryOverrideApprove
              : ApiEndpoints.erpSignatoryOverrideReject);

    return _post(
      endpoint,
      requestData,
      hrm ? BackendSource.hrm : BackendSource.erp,
      approve ? 'Failed to override approve' : 'Failed to override reject',
    );
  }

  Future<void> _post(
    String endpoint,
    Map<String, dynamic> data,
    BackendSource source,
    String fallbackMessage,
  ) async {
    final response = await _apiService.post(
      endpoint,
      data: data,
      requiresAuth: true,
      backend: source,
    );

    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;

    final decoded = _apiService.safeDecode(response.data);
    throw ApiException(
      statusCode: status,
      message: _apiService.extractMessage(decoded) ?? fallbackMessage,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }
}

class SignatoryApprovalTaskContentType {
  final String id;
  final String modelName;

  SignatoryApprovalTaskContentType({required this.id, required this.modelName});

  factory SignatoryApprovalTaskContentType.fromJson(Map<String, dynamic> json) {
    return SignatoryApprovalTaskContentType(
      id: json['id']?.toString() ?? '',
      modelName: json['model_name']?.toString() ?? '',
    );
  }
}
