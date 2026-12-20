import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show protected;

import '../../models/audit_history_models.dart';
import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../services/api_service.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import '../../utils/pagination_utils.dart';
import 'salary_increment_repository.dart';

/// The endpoint set of one salary appraisal API family. Employee Salary
/// Appraisal Management (`hr-salary-appraisal/`) and Automated Salary
/// Appraisals (`company-salary-appraisal/`) list, load, delete and audit their
/// records the same way under different base URLs.
class SalaryAppraisalRecordEndpoints {
  final String utils;
  final String fetch;
  final String Function(String pk) detail;
  final String Function(String pk) delete;
  final String Function(String pk) historyById;

  /// The query parameter the status filter travels in: `status` for HR's
  /// appraisals, `approval_status` for the automated ones.
  final String statusParam;

  const SalaryAppraisalRecordEndpoints({
    required this.utils,
    required this.fetch,
    required this.detail,
    required this.delete,
    required this.historyById,
    required this.statusParam,
  });

  static const hr = SalaryAppraisalRecordEndpoints(
    utils: ApiEndpoints.hrSalaryAppraisalUtils,
    fetch: ApiEndpoints.hrSalaryAppraisalFetch,
    detail: ApiEndpoints.hrSalaryAppraisalDetails,
    delete: ApiEndpoints.hrSalaryAppraisalDelete,
    historyById: ApiEndpoints.hrSalaryAppraisalHistoryById,
    statusParam: 'status',
  );

  static const automated = SalaryAppraisalRecordEndpoints(
    utils: ApiEndpoints.autoSalaryAppraisalUtils,
    fetch: ApiEndpoints.autoSalaryAppraisalFetch,
    detail: ApiEndpoints.autoSalaryAppraisalDetails,
    delete: ApiEndpoints.autoSalaryAppraisalDelete,
    historyById: ApiEndpoints.autoSalaryAppraisalHistoryById,
    statusParam: 'approval_status',
  );
}

/// What the two salary appraisal repositories share: the utils lookups, the
/// company-scoped list, loading and deleting a record and its audit history.
/// What changes a record differs per feature (HR creates and edits, the policy
/// creates and HR approves or rejects) and lives in the subclasses.
abstract class SalaryAppraisalRecordRepositoryBase
    implements SalaryIncrementOptionsSource {
  @protected
  final ApiService apiService;
  @protected
  final SalaryAppraisalRecordEndpoints endpoints;
  final BackendSource backend;

  SalaryAppraisalRecordRepositoryBase({
    required this.apiService,
    required this.endpoints,
    required this.backend,
  });

  /// `GET utils/?static=true` — the companies the user may use, the appraisal
  /// types and the approval statuses.
  Future<SalaryAppraisalStaticUtils> fetchStaticUtils() async {
    return SalaryAppraisalStaticUtils.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {'static': true},
        failureMessage: 'Failed to fetch salary appraisal filters',
      ),
    );
  }

  /// `GET utils/?company_id=…` with any of the paged lists switched on, so a
  /// first load can batch them into one call. [pageParams] is the previous
  /// page's `nextPageQueryParams`, passed through unchanged for "Load More".
  @override
  Future<SalaryIncrementUtilsResponse> fetchOptions({
    required int companyId,
    bool designations = false,
    bool salaryStructures = false,
    bool locations = false,
    bool departments = false,
    bool employees = false,
    String? designationSearch,
    String? salaryStructureSearch,
    String? locationSearch,
    String? departmentSearch,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    bool has(String? s) => s != null && s.isNotEmpty;
    return SalaryIncrementUtilsResponse.fromJson(
      await getJson(
        endpoints.utils,
        queryParams: {
          'company_id': companyId,
          if (designations) 'designation': true,
          if (salaryStructures) 'salary_structure': true,
          if (locations) 'location': true,
          if (departments) 'department': true,
          if (employees) 'employee': true,
          if (has(designationSearch)) 'designation_search': designationSearch,
          if (has(salaryStructureSearch))
            'salary_structure_search': salaryStructureSearch,
          if (has(locationSearch)) 'location_search': locationSearch,
          if (has(departmentSearch)) 'department_search': departmentSearch,
          if (has(employeeSearch)) 'employee_search': employeeSearch,
          ...?pageParams,
        },
        failureMessage: 'Failed to fetch the options',
      ),
    );
  }

  /// `GET fetch/`. `company_id` is mandatory server-side; [search] matches the
  /// employee's name or code, [status] is the feature's own status filter.
  Future<SalaryAppraisalListResponse> fetchRecords({
    required int companyId,
    String? employeeId,
    String? appraisalType,
    String? actionType,
    String? status,
    String? search,
    int? page,
    int pageSize = PaginationUtils.defaultPageSize,
    CancelToken? cancelToken,
  }) async {
    return SalaryAppraisalListResponse.fromJson(
      await getJson(
        endpoints.fetch,
        queryParams: {
          'company_id': companyId,
          if (employeeId != null && employeeId.isNotEmpty)
            'employee_id': employeeId,
          if (appraisalType != null && appraisalType.isNotEmpty)
            'appraisal_type': appraisalType,
          if (actionType != null && actionType.isNotEmpty)
            'action_type': actionType,
          if (status != null && status.isNotEmpty)
            endpoints.statusParam: status,
          if (search != null && search.isNotEmpty) 'search': search,
          'page': ?page,
          'page_size': pageSize,
        },
        failureMessage: 'Failed to fetch salary appraisals',
        cancelToken: cancelToken,
      ),
    );
  }

  Future<SalaryAppraisalDetail> fetchDetail(int id) async {
    return SalaryAppraisalDetail.fromJson(
      await getJson(
        endpoints.detail(id.toString()),
        failureMessage: 'Failed to fetch salary appraisal details',
      ),
    );
  }

  /// `DELETE {pk}/delete/`. Refused once the appraisal has been applied, and for
  /// one HR raised also once it has been submitted.
  Future<void> deleteRecord(int id) async {
    final response = await apiService.delete(
      endpoints.delete(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decoded(response.statusCode, response.data, 'delete the salary appraisal');
  }

  Future<AuditHistoryByIdResponse<SalaryTypeHistoryByIdData>> fetchHistoryById(
    int id,
  ) async {
    final response = await apiService.get(
      endpoints.historyById(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    final body = apiService.safeDecode(response.data);
    if (!isSuccessful(response.statusCode)) {
      throw error(
        response.statusCode,
        body,
        'Failed to fetch salary appraisal history',
      );
    }
    if (body is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid salary appraisal history response',
      );
    }
    return AuditHistoryByIdResponse.fromJson(
      json: body,
      moduleDataParser: SalaryTypeHistoryByIdData.fromJson,
    );
  }

  /// A successful response's body, or an [ApiException] carrying the server's
  /// message. [verb] finishes "Failed to …" when the server gave none.
  @protected
  Map<String, dynamic> decoded(int? statusCode, dynamic data, String verb) {
    final body = apiService.safeDecode(data);
    if (isSuccessful(statusCode)) return asMap(body);
    throw error(statusCode, body, 'Failed to $verb');
  }

  @protected
  Future<Map<String, dynamic>> getJson(
    String endpoint, {
    Map<String, dynamic>? queryParams,
    required String failureMessage,
    CancelToken? cancelToken,
  }) async {
    final response = await apiService.get(
      endpoint,
      queryParams: queryParams,
      requiresAuth: true,
      backend: backend,
      cancelToken: cancelToken,
    );
    final body = apiService.safeDecode(response.data);
    if (isSuccessful(response.statusCode)) return asMap(body);
    throw error(response.statusCode, body, failureMessage);
  }

  @protected
  ApiException error(int? statusCode, dynamic body, String fallback) {
    return ApiException(
      statusCode: statusCode,
      message: apiService.extractMessage(body) ?? fallback,
      details: body is Map<String, dynamic> ? body : null,
    );
  }

  @protected
  Map<String, dynamic> asMap(dynamic body) =>
      body is Map<String, dynamic> ? body : const {};

  @protected
  bool isSuccessful(int? statusCode) =>
      statusCode != null && statusCode >= 200 && statusCode < 300;
}

/// Employee Promotion and Appraisals (`hr-salary-appraisal`): the
/// appraisals HR raises directly. Each starts as a draft, goes through the
/// signatory chain once submitted and is applied on its effective date after the
/// chain approves it.
class HrSalaryAppraisalRepository extends SalaryAppraisalRecordRepositoryBase
    implements SalaryIncrementCurrentSalarySource {
  final DownloadManager _downloadManager;

  HrSalaryAppraisalRepository({
    required super.apiService,
    required DownloadManager downloadManager,
    super.backend = BackendSource.hrm,
  }) : _downloadManager = downloadManager,
       super(endpoints: SalaryAppraisalRecordEndpoints.hr);

  /// `GET current-salary/` — the salary assignment of [employeeId] in force
  /// today, which a new appraisal starts from.
  @override
  Future<SalaryIncrementCurrentSalary> fetchCurrentSalary({
    String? employeeId,
  }) async {
    return SalaryIncrementCurrentSalary.fromJson(
      await getJson(
        ApiEndpoints.hrSalaryAppraisalCurrentSalary,
        queryParams: {'employee_id': ?employeeId},
        failureMessage: 'Failed to fetch the current salary',
      ),
    );
  }

  /// `POST create/`. The appraisal is saved as a draft.
  Future<SalaryAppraisalDetail> createRecord(Map<String, dynamic> data) async {
    final response = await apiService.post(
      ApiEndpoints.hrSalaryAppraisalCreate,
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAppraisalDetail.fromJson(
      decoded(
        response.statusCode,
        response.data,
        'create the salary appraisal',
      ),
    );
  }

  /// `PATCH {pk}/update/`. Partial; drafts only.
  Future<SalaryAppraisalDetail> updateRecord(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.patch(
      ApiEndpoints.hrSalaryAppraisalUpdate(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAppraisalDetail.fromJson(
      decoded(
        response.statusCode,
        response.data,
        'update the salary appraisal',
      ),
    );
  }

  /// `POST {pk}/submit/` — sends a draft to the signatory chain.
  Future<void> submitRecord(int id) async {
    final response = await apiService.post(
      ApiEndpoints.hrSalaryAppraisalSubmit(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    decoded(response.statusCode, response.data, 'submit the salary appraisal');
  }

  /// The salary change history report (`generate-report/export-pdf|excel/`).
  /// The server reads `company_id` and, of the list's filters, only
  /// `employee_id`; it refuses a company with no history.
  Future<DownloadResult> downloadReport({
    required int companyId,
    required bool excel,
    String? employeeId,
  }) async {
    final endpoint = Uri(
      path: excel
          ? ApiEndpoints.salaryAppraisalReportExcel
          : ApiEndpoints.salaryAppraisalReportPdf,
      queryParameters: {
        'company_id': companyId.toString(),
        if (employeeId != null && employeeId.isNotEmpty)
          'employee_id': employeeId,
      },
    ).toString();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    try {
      return await _downloadManager.downloadToDownloads(
        url: apiService.absoluteUrl(backend: backend, endpoint: endpoint),
        fileName:
            'employee_salary_appraisal_report_$timestamp.${excel ? 'xlsx' : 'pdf'}',
        mimeType: excel ? MimeType.microsoftExcel : MimeType.pdf,
      );
    } on DioException catch (e) {
      final body = apiService.safeDecode(e.response?.data);
      throw ApiException(
        statusCode: e.response?.statusCode,
        message:
            apiService.extractMessage(body) ??
            'Failed to download the salary appraisal report',
        details: body is Map<String, dynamic> ? body : null,
      );
    }
  }
}

/// Automated Salary Appraisals (`auto-created-appraisals`): the appraisals the
/// yearly policy creates. They wait for HR, who approves one (applying it now,
/// optionally adjusting it first) or rejects it.
class AutoSalaryAppraisalRepository
    extends SalaryAppraisalRecordRepositoryBase {
  AutoSalaryAppraisalRepository({
    required super.apiService,
    super.backend = BackendSource.hrm,
  }) : super(endpoints: SalaryAppraisalRecordEndpoints.automated);

  /// `PATCH {pk}/approve/`. Every field is optional: what is sent replaces the
  /// proposed value, the rest stays as the policy set it.
  Future<SalaryAppraisalDetail> approveRecord(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await apiService.patch(
      ApiEndpoints.autoSalaryAppraisalApprove(id.toString()),
      data: data,
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAppraisalDetail.fromJson(
      decoded(
        response.statusCode,
        response.data,
        'approve the salary appraisal',
      ),
    );
  }

  /// `PATCH {pk}/reject/`.
  Future<SalaryAppraisalDetail> rejectRecord(int id) async {
    final response = await apiService.patch(
      ApiEndpoints.autoSalaryAppraisalReject(id.toString()),
      requiresAuth: true,
      backend: backend,
    );
    return SalaryAppraisalDetail.fromJson(
      decoded(
        response.statusCode,
        response.data,
        'reject the salary appraisal',
      ),
    );
  }
}
