import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/common/bulk_upload_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/json_read.dart';
import 'http_repository_base.dart';

/// The routes of one feature's job-based bulk upload. Every feature that uses
/// the framework mounts the same set under its own `…/bulk/` prefix.
class BulkUploadEndpoints {
  final String baseUrl;

  /// What the downloaded template and error report are named after.
  final String filePrefix;

  const BulkUploadEndpoints(
    this.baseUrl, {
    this.filePrefix = 'employee_bulk_upload',
  });

  /// The employee bulk upload (`/api/employee/employee/bulk/…`), Excel only.
  static const employees = BulkUploadEndpoints(
    ApiEndpoints.employeeBulkBaseUrl,
  );

  /// Employee Benefits (`employee-allowances/bulk/…`).
  static const benefits = BulkUploadEndpoints(
    ApiEndpoints.employeeBenefitBulkBaseUrl,
  );

  /// Employee Deductions (`employee-deductions/bulk/…`).
  static const deductions = BulkUploadEndpoints(
    ApiEndpoints.employeeDeductionBulkBaseUrl,
  );

  /// Mess Fooding collection records (`mess-fooding-debited/bulk/…`). An upload
  /// belongs to one header, which travels as `mess_fooding_header_id`.
  static const messFoodingCollections = BulkUploadEndpoints(
    ApiEndpoints.messFoodingCollectionBulkBaseUrl,
  );

  /// Company Departments (`company-department/…`): the routes sit directly
  /// under the feature's base URL, with no `bulk/` segment.
  static const companyDepartments = BulkUploadEndpoints(
    ApiEndpoints.companyDepartmentBaseUrl,
  );

  /// Company Designations (`company-designation/…`): like the departments, the
  /// routes sit directly under the feature's base URL.
  static const companyDesignations = BulkUploadEndpoints(
    ApiEndpoints.companyDesignationBaseUrl,
  );

  /// The run record sheet's bulk update (`payroll-records/bulk/…`). An upload
  /// belongs to one run, which travels as `payroll_run_id`.
  static const payrollRecords = BulkUploadEndpoints(
    ApiEndpoints.payrollRecordsBulkBaseUrl,
  );

  String get options => '$baseUrl/options/';
  String template(BulkUploadFormat format) =>
      '$baseUrl/template/${format.segment}/';
  String upload(BulkUploadFormat format) =>
      '$baseUrl/upload/${format.segment}/';
  String get history => '$baseUrl/history/';
  String status(String jobId) => '$baseUrl/$jobId/status/';
  String rows(String jobId) => '$baseUrl/$jobId/rows/';
  String commit(String jobId) => '$baseUrl/$jobId/commit/';
  String cancel(String jobId) => '$baseUrl/$jobId/cancel/';
  String errorReport(String jobId) => '$baseUrl/$jobId/error-report/';
}

/// HTTP client for a job-based bulk upload (employees: `/api/employee/employee/
/// bulk/…`, HRM backend) — the framework: an upload creates a job that is
/// checked in the background, the user reviews it, then commits or cancels it.
/// Every route is guarded by the feature's `bulk-upload-<format>` actions;
/// employees take Excel only, benefits and deductions all three formats.
class BulkUploadRepository extends HttpRepositoryBase with RepositoryDownloads {
  final BulkUploadEndpoints endpoints;

  @override
  final DownloadManager downloadManager;

  BulkUploadRepository({
    required super.apiService,
    required this.downloadManager,
    super.backend,
    this.endpoints = BulkUploadEndpoints.employees,
  });

  /// `options/` — what can be uploaded (one spec for employees) and how it is
  /// filled in.
  Future<List<BulkUploadSpec>> fetchOptions({required Object companyId}) async {
    final json = await getJson(
      endpoints.options,
      queryParams: {'company_id': companyId},
      failureMessage: 'Could not load the upload options',
    );
    return bulkUploadSpecs(json['data']);
  }

  /// `template/{format}/` — saves the template to the Downloads folder. A
  /// feature whose upload is scoped to a record (a mess fooding header) names it
  /// in [params]; the server reads every query key but `spec`, `format` and
  /// `company_id` as one.
  Future<DownloadResult> downloadTemplate({
    required Object companyId,
    String? specKey,
    BulkUploadFormat format = BulkUploadFormat.xlsx,
    Map<String, String> params = const {},
  }) => download(
    endpoint: endpoints.template(format),
    queryParams: {
      ...params,
      'company_id': '$companyId',
      if (specKey != null && specKey.isNotEmpty) 'spec': specKey,
    },
    fileName: '${endpoints.filePrefix}_template.${format.templateExtension}',
    mimeType: switch (format) {
      BulkUploadFormat.xlsx => MimeType.microsoftExcel,
      BulkUploadFormat.csv => MimeType.zip,
      BulkUploadFormat.json => MimeType.json,
    },
    failureMessage: 'Could not download the template',
  );

  /// `upload/{format}/` — stores the file and starts checking it in the
  /// background; the answer is the new job (status `QUEUED`). [params] is the
  /// record the upload is scoped to, sent as the JSON `params` field the job
  /// keeps (the template was built from the same values).
  Future<BulkUploadJob> upload({
    required Object companyId,
    required PlatformFile file,
    String? specKey,
    bool strictMode = false,
    BulkUploadFormat format = BulkUploadFormat.xlsx,
    Map<String, String> params = const {},
  }) async {
    final json = await postMultipart(
      endpoints.upload(format),
      fields: {
        'company_id': '$companyId',
        if (specKey != null && specKey.isNotEmpty) 'spec': specKey,
        if (strictMode) 'strict_mode': 'true',
        if (params.isNotEmpty) 'params': jsonEncode(params),
      },
      files: {'file': file},
      failureMessage: 'Upload failed',
    );
    return BulkUploadJob.fromJson(jsonMap(json['data']));
  }

  /// `{job}/status/` — the cheap polling payload.
  Future<BulkUploadJob> fetchStatus(String jobId) async {
    final json = await getJson(
      endpoints.status(jobId),
      failureMessage: 'Lost contact with the server',
    );
    return BulkUploadJob.fromJson(jsonMap(json['data']));
  }

  /// `{job}/rows/` — a page of the job's rows. [state] narrows them:
  /// `invalid` (rejected by the check or failed on import — the default),
  /// `valid`, `committed`, `failed` or `all`.
  Future<BulkUploadPage<BulkUploadRow>> fetchRows(
    String jobId, {
    String state = 'invalid',
    int page = 1,
    int pageSize = 25,
    String? search,
  }) async {
    return BulkUploadPage.fromJson(
      await getJson(
        endpoints.rows(jobId),
        queryParams: {
          'state': state,
          'page': page,
          'page_size': pageSize,
          if (search != null && search.isNotEmpty) 'search': search,
        },
        failureMessage: 'Could not load the rows',
      ),
      BulkUploadRow.fromJson,
    );
  }

  /// `{job}/commit/` — imports the valid rows. With [skipInvalid] off, the
  /// import refuses to start while any row is invalid.
  Future<BulkUploadJob> commit(String jobId, {bool skipInvalid = true}) async {
    final json = await postJson(
      endpoints.commit(jobId),
      data: {'skip_invalid': skipInvalid},
      failureMessage: 'Import failed',
    );
    return BulkUploadJob.fromJson(jsonMap(json['data']));
  }

  /// `{job}/cancel/` — discards a job that has not been imported.
  Future<BulkUploadJob> cancel(String jobId) async {
    final json = await postJson(
      endpoints.cancel(jobId),
      failureMessage: 'Could not cancel',
    );
    return BulkUploadJob.fromJson(jsonMap(json['data']));
  }

  /// `{job}/error-report/` — the rejected rows with their reasons, as a
  /// workbook that can be fixed and uploaded again.
  Future<DownloadResult> downloadErrorReport(String jobId) => download(
    endpoint: endpoints.errorReport(jobId),
    // Asked for as a workbook whatever the file came in as, so the name below
    // is the file's real type.
    queryParams: const {'format': 'xlsx'},
    fileName: '${endpoints.filePrefix}_errors.xlsx',
    mimeType: MimeType.microsoftExcel,
    failureMessage: 'Could not download the error report',
  );

  /// `history/` — the company's past jobs, newest first. Results outlive the
  /// session, so an error report can still be downloaded days later.
  Future<BulkUploadPage<BulkUploadJob>> fetchHistory({
    required Object companyId,
    int page = 1,
    int pageSize = 10,
  }) async {
    return BulkUploadPage.fromJson(
      await getJson(
        endpoints.history,
        queryParams: {
          'company_id': companyId,
          'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Could not load the upload history',
      ),
      BulkUploadJob.fromJson,
    );
  }
}

/// Employee Benefits' bulk upload. Its own type so it can be registered next to
/// the employee one.
class EmployeeBenefitBulkRepository extends BulkUploadRepository {
  EmployeeBenefitBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.benefits);
}

/// Employee Deductions' bulk upload.
class EmployeeDeductionBulkRepository extends BulkUploadRepository {
  EmployeeDeductionBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.deductions);
}

/// Company Departments' bulk upload (Excel, CSV and JSON, each under its own
/// `bulk-upload-<format>` action).
class CompanyDepartmentBulkRepository extends BulkUploadRepository {
  CompanyDepartmentBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.companyDepartments);
}

/// Company Designations' bulk upload (Excel, CSV and JSON, each under its own
/// `bulk-upload-<format>` action).
class CompanyDesignationBulkRepository extends BulkUploadRepository {
  CompanyDesignationBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.companyDesignations);
}

/// The Payroll Run record sheet's bulk update: the same framework, scoped to
/// one run (`payroll_run_id`, passed as `params` with the template and upload).
class PayrollRecordBulkRepository extends BulkUploadRepository {
  PayrollRecordBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.payrollRecords);
}

/// Mess Fooding collection records' bulk upload. It replaced the one-off
/// `bulk-upload/` + `bulk-download-template/` pair, so it is the same framework
/// as the employee features'; only the header it is opened from differs
/// (`mess_fooding_header_id`, passed as `params`).
class MessFoodingCollectionBulkRepository extends BulkUploadRepository {
  MessFoodingCollectionBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  }) : super(endpoints: BulkUploadEndpoints.messFoodingCollections);
}
