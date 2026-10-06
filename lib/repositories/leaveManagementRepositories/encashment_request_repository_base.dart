import 'package:flutter/foundation.dart' show protected;

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../services/api_service.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';

/// The endpoint set of one leave-encashment API family. My Encashment Requests
/// (`leave-encashment-requests/`) and Employee Encashment Management
/// (`leave-encashment-management/`) expose the same operations under different
/// base URLs, so one repository base serves both.
class EncashmentEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) cancel;
  final String Function(String pk) submit;

  const EncashmentEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.cancel,
    required this.submit,
  });

  static const self = EncashmentEndpoints(
    utils: ApiEndpoints.myEncashmentUtils,
    fetch: ApiEndpoints.myEncashmentFetch,
    create: ApiEndpoints.myEncashmentCreate,
    detail: ApiEndpoints.myEncashmentDetail,
    update: ApiEndpoints.myEncashmentUpdate,
    cancel: ApiEndpoints.myEncashmentCancel,
    submit: ApiEndpoints.myEncashmentSubmit,
  );

  static const management = EncashmentEndpoints(
    utils: ApiEndpoints.employeeEncashmentUtils,
    fetch: ApiEndpoints.employeeEncashmentFetch,
    create: ApiEndpoints.employeeEncashmentCreate,
    detail: ApiEndpoints.employeeEncashmentDetail,
    update: ApiEndpoints.employeeEncashmentUpdate,
    cancel: ApiEndpoints.employeeEncashmentCancel,
    submit: ApiEndpoints.employeeEncashmentSubmit,
  );
}

/// The operations the two encashment repositories share: loading a request and
/// the three actions the details page offers (update, cancel, submit). Listing,
/// creating and the utils lookups differ per feature and live in the subclasses.
abstract class EncashmentRequestRepositoryBase {
  @protected
  final ApiService apiService;
  @protected
  final EncashmentEndpoints endpoints;
  final BackendSource backend;

  EncashmentRequestRepositoryBase({
    required this.apiService,
    required this.endpoints,
    required this.backend,
  });

  Future<MyEncashmentDetailModel> fetchDetail(int requestId) async {
    final response = await apiService.get(
      endpoints.detail(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to fetch encashment request details',
    );
  }

  Future<MyEncashmentDetailModel> updateRequest({
    required int requestId,
    required int numberOfDays,
    required String employeeComments,
  }) async {
    final response = await apiService.patch(
      endpoints.update(requestId.toString()),
      data: {
        'number_of_days_requested': numberOfDays,
        'employee_comments': employeeComments,
      },
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to update encashment request',
    );
  }

  /// The response is only `{"successful": "..."}`, so nothing is returned.
  Future<void> cancelRequest(int requestId) async {
    final response = await apiService.patch(
      endpoints.cancel(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    if (isSuccessful(response.statusCode)) return;
    throw error(
      response.statusCode,
      apiService.safeDecode(response.data),
      'Failed to cancel encashment request',
    );
  }

  /// Sent as a POST: the encashment backend rejects the PATCH its API doc
  /// lists for this action (see the My Encashment Requests case study).
  Future<MyEncashmentDetailModel> submitRequest(int requestId) async {
    final response = await apiService.post(
      endpoints.submit(requestId.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) {
      return MyEncashmentDetailModel.fromJson(asMap(decoded));
    }
    throw error(
      response.statusCode,
      decoded,
      'Failed to submit encashment request',
    );
  }

  /// `GET utils/` with [params]; the decoded body, for the subclass to parse.
  @protected
  Future<Map<String, dynamic>> fetchUtilsJson({
    required Map<String, dynamic> params,
    required String failureMessage,
  }) async {
    final response = await apiService.get(
      endpoints.utils,
      queryParams: params,
      requiresAuth: true,
      backend: backend,
    );
    final decoded = apiService.safeDecode(response.data);

    if (isSuccessful(response.statusCode)) return asMap(decoded);
    throw error(response.statusCode, decoded, failureMessage);
  }

  @protected
  ApiException error(int? statusCode, dynamic decoded, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: apiService.extractMessage(decoded) ?? fallback,
      details: decoded is Map<String, dynamic> ? decoded : null,
    );
  }

  @protected
  Map<String, dynamic> asMap(dynamic decoded) =>
      decoded is Map<String, dynamic> ? decoded : const {};

  @protected
  bool isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}
