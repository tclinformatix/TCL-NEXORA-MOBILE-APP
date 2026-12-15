import 'package:dio/dio.dart' show CancelToken;
import 'package:file_picker/file_picker.dart';

import '../../models/audit_history_models.dart';
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/termination_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'offboarding_repository_base.dart';

/// HTTP client for the Employee Termination Management endpoints
/// (`/api/employee/employee/employee-termination-management/`, HRM backend) —
/// HR filing, editing and submitting terminations and mutual agreements.
class EmployeeTerminationRepository extends OffboardingRepositoryBase
    implements OffboardingNoticePolicySource, OffboardingEmployeeSource {
  EmployeeTerminationRepository({required super.apiService, super.backend});

  /// `utils/?static=true` — the companies, types, reasons, initiators and
  /// statuses.
  Future<TerminationUtilsResponse> fetchStaticUtils() async {
    return TerminationUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeTerminationUtils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch termination filters',
      ),
    );
  }

  /// `utils/?company_id=…&termination_policy=true` — one page of [companyId]'s
  /// notice-period policies. [pageParams] is the previous page's
  /// `nextPageQueryParams` ("Load More").
  @override
  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>> fetchPolicies({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = TerminationUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeTerminationUtils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          'termination_policy': true,
          if (search != null && search.isNotEmpty)
            'termination_policy_search': search,
        },
        failureMessage: 'Failed to fetch notice period policies',
      ),
    );
    return result.policies ?? UtilsPaginatedList.initial();
  }

  /// `utils/?company_id=…&employee=true` — one page of [companyId]'s employees
  /// (active ones and those already marked terminated).
  @override
  Future<UtilsPaginatedList<OffboardingEmployeeOption>> fetchEmployees({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = TerminationUtilsResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeTerminationUtils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          'employee': true,
          if (search != null && search.isNotEmpty) 'employee_search': search,
        },
        failureMessage: 'Failed to fetch employees',
      ),
    );
    return result.employees ?? UtilsPaginatedList.initial();
  }

  Future<TerminationListResponse> fetchTerminations({
    required int companyId,
    String? employeeId,
    String? type,
    String? reason,
    String? initiatedBy,
    int? noticePeriodType,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return TerminationListResponse.fromJson(
      await getJson(
        ApiEndpoints.employeeTerminationFetch,
        queryParams: {
          'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (type != null && type.isNotEmpty) 'termination_type': type,
          if (reason != null && reason.isNotEmpty) 'termination_reason': reason,
          if (initiatedBy != null && initiatedBy.isNotEmpty)
            'initiated_by': initiatedBy,
          if (noticePeriodType != null) 'notice_period_type': noticePeriodType,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch terminations',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<TerminationDetailModel> fetchDetail(int id) async {
    return TerminationDetailModel.fromJson(
      await getJson(
        ApiEndpoints.employeeTerminationDetail(id.toString()),
        failureMessage: 'Failed to fetch termination details',
      ),
    );
  }

  /// Creates a Draft termination for `data.employeeId`.
  Future<TerminationDetailModel> createTermination(
    TerminationFormData data,
  ) async {
    return TerminationDetailModel.fromJson(
      await sendMultipart(
        ApiEndpoints.employeeTerminationCreate,
        method: 'POST',
        fields: data.toFields(isUpdate: false),
        files: _files(data),
        failureMessage: 'Failed to create termination',
      ),
    );
  }

  Future<TerminationDetailModel> updateTermination(
    int id,
    TerminationFormData data,
  ) async {
    return TerminationDetailModel.fromJson(
      await sendMultipart(
        ApiEndpoints.employeeTerminationUpdate(id.toString()),
        method: 'PATCH',
        fields: data.toFields(isUpdate: true),
        files: _files(data),
        failureMessage: 'Failed to update termination',
      ),
    );
  }

  /// `PATCH {id}/cancel/` — no body (a draft or a pending one). The answer is only
  /// a success message, so the caller re-reads the record.
  Future<void> cancelTermination(int id) async {
    await patchEmpty(
      ApiEndpoints.employeeTerminationCancel(id.toString()),
      failureMessage: 'Failed to cancel termination',
    );
  }

  /// `POST {id}/submit/` — no body.
  Future<TerminationDetailModel> submitTermination(int id) async {
    return TerminationDetailModel.fromJson(
      await postEmpty(
        ApiEndpoints.employeeTerminationSubmit(id.toString()),
        failureMessage: 'Failed to submit termination',
      ),
    );
  }

  Future<AuditHistoryByIdResponse<OffboardingHistoryByIdData>> fetchHistoryById(
    int id,
  ) {
    return getHistory(
      ApiEndpoints.employeeTerminationHistoryById(id.toString()),
      failureMessage: 'Failed to fetch termination history',
    );
  }

  /// The documents picked in this session, by the field each one is sent as.
  static Map<String, PlatformFile> _files(TerminationFormData data) => {
    if (data.letter != null) 'termination_letter': data.letter!,
    if (data.supportingDocument != null)
      'supporting_documents': data.supportingDocument!,
  };
}
