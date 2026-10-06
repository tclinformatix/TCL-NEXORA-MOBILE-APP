import 'dart:developer';

import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/utils/api_exception.dart';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';

class ErpSignatoryApprovalsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ErpSignatoryApprovalsRepository({
    required ApiService apiService,
    this.backend = BackendSource.erp,
  }) : _apiService = apiService;

  Future<void> approve(
    String signatoryLayerId,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryApprove(signatoryLayerId),
      data: <String, String>{'comments': comments},
      requiresAuth: true,
      backend: backendOverride ?? backend,
    );

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ?? 'Failed to approve',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<void> reject(
    String signatoryLayerId,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryReject(signatoryLayerId),
      data: <String, String>{'comments': comments},
      requiresAuth: true,
      backend: backendOverride ?? backend,
    );

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ?? 'Failed to reject',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<List<SignatoryApprovalTaskContentType>> getTaskContentTypes({
    String? modelName,
    BackendSource? backendOverride,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.erpSignatoryTaskContentTypes,
      queryParams: modelName != null
          ? <String, String>{'model_name': modelName}
          : null,
      requiresAuth: true,
      backend: backendOverride ?? backend,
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

  Future<void> overrideApprove(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    // if (erpSignatoryApprovalTaskTypes[taskTypeId] == null) {
    //   throw ApiException(
    //     message: 'Invalid task type',
    //   );
    // }

    final requestData = <String, String>{
      "task_content_type_id": taskTypeId,
      "task_object_id": taskObjectId,
      "comments": comments,
    };

    log(
      requestData.toString(),
      name: 'SignatoryRepository.overrideApprove.request',
    );

    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryOverrideApprove,
      data: requestData,
      requiresAuth: true,
      backend: backendOverride ?? backend,
    );

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ??
            'Failed to override approve',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<void> overrideReject(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    final requestData = <String, String>{
      "task_content_type_id": taskTypeId,
      "task_object_id": taskObjectId,
      "comments": comments,
    };

    log(
      requestData.toString(),
      name: 'SignatoryRepository.overrideReject.request',
    );

    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryOverrideReject,
      data: requestData,
      requiresAuth: true,
      backend: backendOverride ?? backend,
    );

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ??
            'Failed to override reject',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }

  Future<AuditHistoryByIdResponse> getApprovalHistoryById(
    String signatoryLayerEntryId, {
    BackendSource? backendOverride,
  }) async {
    final response = await _apiService.get(
      ApiEndpoints.erpSignatoryApprovalHistoryById(signatoryLayerEntryId),
      requiresAuth: true,
      backend: backendOverride ?? backend,
    );

    final decoded = _apiService.safeDecode(response.data);

    if (response.statusCode != null &&
        response.statusCode! >= 200 &&
        response.statusCode! < 300) {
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
    } else {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            _apiService.extractMessage(response.data) ??
            'Failed to get Signatory Approval history',
        details: response.data is Map<String, dynamic> ? response.data : null,
      );
    }
  }
}

class SignatoryApprovalHistoryByIdResponse {
  final String pk;
  final String taskObjectId;
  final int? sequence;
  final String? status;

  SignatoryApprovalHistoryByIdResponse({
    required this.pk,
    required this.taskObjectId,
    required this.sequence,
    required this.status,
  });

  factory SignatoryApprovalHistoryByIdResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return SignatoryApprovalHistoryByIdResponse(
      pk: json['pk']?.toString() ?? '',
      taskObjectId: json['task_object_id']?.toString() ?? '',
      sequence: json['sequence'] as int?,
      status: json['status']?.toString(),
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
