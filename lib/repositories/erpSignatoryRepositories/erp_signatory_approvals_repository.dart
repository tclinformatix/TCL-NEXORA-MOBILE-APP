import 'package:nexora/utils/api_exception.dart';

import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';

class ErpSignatoryApprovalsRepository {
  final ApiService _apiService;
  final BackendSource backend;

  ErpSignatoryApprovalsRepository({
    required ApiService apiService, required this.backend})
      : _apiService = apiService;


  Future<void> approve(String signatoryLayerId, String comments) async {
    final response = await _apiService.post(
      ApiEndpoints.erpSignatoryApprove(signatoryLayerId),
      <String, String>{
        'comments': comments,
      },
      requiresAuth: true,
      backend: BackendSource.erp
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
      backend: BackendSource.erp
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
      backend: BackendSource.erp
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
      backend: BackendSource.erp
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

  static final erpSignatoryApprovalTaskTypes = <String, String>{
    'journalentry': "36",
    'boqbudgetingheader': "61",
    'boqbudgetingversion': "63",
  };

}
