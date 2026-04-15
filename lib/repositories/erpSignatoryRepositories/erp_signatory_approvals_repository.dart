import 'dart:developer';

import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';

class ErpSignatoryApprovalsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ErpSignatoryApprovalsRepository({
    required ApiService apiService, this.backend = BackendSource.erp})
      : _apiService = apiService;


  Future<void> approve(String signatoryLayerId, String comments) async {
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryApprove(signatoryLayerId),
      <String, String>{
        'comments': comments,
      },
      requiresAuth: true,
      backend: backend
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {

    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to approve',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<void> reject(String signatoryLayerId, String comments) async {
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryReject(signatoryLayerId),
      <String, String>{
        'comments': comments,
      },
      requiresAuth: true,
      backend: backend
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {

    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to reject',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<void> overrideApprove(String taskType, String taskObjectId, String comments) async {
    if (erpSignatoryApprovalTaskTypes[taskType] == null) {
      throw ApiException(
        message: 'Invalid task type',
      );
    }
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryOverrideApprove,
      <String, String>{
        "task_content_type_id": erpSignatoryApprovalTaskTypes[taskType]!,
        "task_object_id": taskObjectId,
        "comments": comments,
      },
      requiresAuth: true,
      backend: backend
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {

    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to override approve',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<void> overrideReject(String taskType, String taskObjectId, String comments) async {
    if (erpSignatoryApprovalTaskTypes[taskType] == null) {
      throw ApiException(
        message: 'Invalid task type',
      );
    }

    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryOverrideReject,
      <String, String>{
        "task_content_type_id": erpSignatoryApprovalTaskTypes[taskType]!,
        "task_object_id": taskObjectId,
        "comments": comments,
      },
      requiresAuth: true,
      backend: backend
    );

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {

    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to override reject',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse> getApprovalHistoryById(String signatoryLayerEntryId) async {
    final response = await _apiService.get(
      ApiEndpoints.erpSignatoryApprovalHistoryById(signatoryLayerEntryId),
      requiresAuth: true,
      backend: backend
    );

    log(response.data.toString(), name: 'ErpSignatoryApprovalsRepository.getApprovalHistoryById');

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null && response.statusCode! >= 200 && response.statusCode! < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'Invalid Signatory Approval history response',
          details: decoded is Map<String, dynamic> ? decoded : null,
        );
      }

      return AuditHistoryByIdResponse.fromJson(
        json: decoded,
        moduleDataParser: SignatoryApprovalHistoryByIdResponse.fromJson,
      );
    }
    else {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(response.data) ?? 'Failed to get Signatory Approval history',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  static final erpSignatoryApprovalTaskTypes = <String, String>{
    'journalentry': "36",
    'boqbudgetingheader': "61",
    'boqbudgetingversion': "63",
  };

}

class SignatoryApprovalHistoryByIdResponse {
  final String pk;
  final String taskObjectId;
  final int? sequence;
  final String? status;

  SignatoryApprovalHistoryByIdResponse({required this.pk, required this.taskObjectId, required this.sequence, required this.status});

  factory SignatoryApprovalHistoryByIdResponse.fromJson(Map<String, dynamic> json) {
    return SignatoryApprovalHistoryByIdResponse(
      pk: json['pk']?.toString() ?? '',
      taskObjectId: json['task_object_id']?.toString() ?? '',
      sequence: json['sequence'] as int?,
      status: json['status']?.toString(),
    );
  }
}
