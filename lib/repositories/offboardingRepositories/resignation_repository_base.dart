import 'package:dio/dio.dart' show CancelToken;
import '../../models/offboarding/offboarding_common_models.dart';
import '../../models/offboarding/resignation_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/pagination_utils.dart';
import 'offboarding_repository_base.dart';

/// The endpoint set of one resignation API family. My Resignation Requests
/// (`employee-resignation-requests/`) and Employee Resignation Management
/// (`employee-resignation-management/`) expose the same operations under different
/// base URLs, so one repository base serves both.
class ResignationEndpoints {
  final String utils;
  final String fetch;
  final String create;
  final String Function(String pk) detail;
  final String Function(String pk) update;
  final String Function(String pk) cancel;
  final String Function(String pk) submit;

  const ResignationEndpoints({
    required this.utils,
    required this.fetch,
    required this.create,
    required this.detail,
    required this.update,
    required this.cancel,
    required this.submit,
  });

  static const self = ResignationEndpoints(
    utils: ApiEndpoints.myResignationUtils,
    fetch: ApiEndpoints.myResignationFetch,
    create: ApiEndpoints.myResignationCreate,
    detail: ApiEndpoints.myResignationDetail,
    update: ApiEndpoints.myResignationUpdate,
    cancel: ApiEndpoints.myResignationCancel,
    submit: ApiEndpoints.myResignationSubmit,
  );

  static const management = ResignationEndpoints(
    utils: ApiEndpoints.employeeResignationUtils,
    fetch: ApiEndpoints.employeeResignationFetch,
    create: ApiEndpoints.employeeResignationCreate,
    detail: ApiEndpoints.employeeResignationDetail,
    update: ApiEndpoints.employeeResignationUpdate,
    cancel: ApiEndpoints.employeeResignationCancel,
    submit: ApiEndpoints.employeeResignationSubmit,
  );
}

/// The operations the two resignation repositories share: the static utils and
/// notice-policy lookups, the list, loading a resignation, and create / update
/// (multipart, since a resignation can carry a letter) / cancel / submit. A
/// subclass only picks its [ResignationEndpoints] and adds what is specific to it.
abstract class ResignationRepositoryBase extends OffboardingRepositoryBase
    implements OffboardingNoticePolicySource {
  final ResignationEndpoints endpoints;

  ResignationRepositoryBase({
    required super.apiService,
    required this.endpoints,
    super.backend,
  });

  /// `utils/?static=true` — the companies, reasons and statuses.
  Future<ResignationUtilsResponse> fetchStaticUtils() async {
    return ResignationUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: const {'static': true},
        failureMessage: 'Failed to fetch resignation filters',
      ),
    );
  }

  /// `utils/?company_id=…&resignation_policy=true` — one page of [companyId]'s
  /// notice-period policies. [pageParams] is the previous page's
  /// `nextPageQueryParams` ("Load More"); the `next` URL names its own page
  /// parameter, so it is passed through untouched.
  @override
  Future<UtilsPaginatedList<OffboardingNoticePolicyOption>> fetchPolicies({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final result = ResignationUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          ...?pageParams,
          'company_id': companyId,
          'resignation_policy': true,
          if (search != null && search.isNotEmpty)
            'resignation_policy_search': search,
        },
        failureMessage: 'Failed to fetch notice period policies',
      ),
    );
    return result.policies ?? UtilsPaginatedList.initial();
  }

  /// [companyId], [employeeId], [reason] and [noticePeriodType] only mean
  /// something to the HR list; the self-service list is always the signed-in
  /// employee's own and takes just [status].
  Future<ResignationListResponse> fetchResignations({
    int? companyId,
    String? employeeId,
    String? reason,
    int? noticePeriodType,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return ResignationListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          if (companyId != null) 'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (reason != null && reason.isNotEmpty) 'resignation_reason': reason,
          if (noticePeriodType != null) 'notice_period_type': noticePeriodType,
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          if (page != null) 'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch resignation requests',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<ResignationDetailModel> fetchDetail(int id) async {
    return ResignationDetailModel.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch resignation request details',
      ),
    );
  }

  /// Creates a Draft resignation. [ResignationFormData.employeeId] is sent only
  /// when set — the self-service payload has no `employee`.
  Future<ResignationDetailModel> createResignation(
    ResignationFormData data,
  ) async {
    return ResignationDetailModel.fromJson(
      await sendMultipart(
        endpoints.create,
        method: 'POST',
        fields: data.toFields(isUpdate: false),
        files: {if (data.letter != null) 'resignation_letter': data.letter!},
        failureMessage: 'Failed to create resignation request',
      ),
    );
  }

  Future<ResignationDetailModel> updateResignation(
    int id,
    ResignationFormData data,
  ) async {
    return ResignationDetailModel.fromJson(
      await sendMultipart(
        endpoints.update(id.toString()),
        method: 'PATCH',
        fields: data.toFields(isUpdate: true),
        files: {if (data.letter != null) 'resignation_letter': data.letter!},
        failureMessage: 'Failed to update resignation request',
      ),
    );
  }

  /// `PATCH {id}/cancel/` — no body. The answer is only a success message, so the
  /// caller re-reads the record.
  Future<void> cancelResignation(int id) async {
    await patchEmpty(
      endpoints.cancel(id.toString()),
      failureMessage: 'Failed to cancel resignation request',
    );
  }

  /// `POST {id}/submit/` — no body.
  Future<ResignationDetailModel> submitResignation(int id) async {
    return ResignationDetailModel.fromJson(
      await postEmpty(
        endpoints.submit(id.toString()),
        failureMessage: 'Failed to submit resignation request',
      ),
    );
  }
}
