import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/employee/employee_bulk_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import 'employee_repository_base.dart';

/// HTTP client for the employee bulk upload (`/api/employee/employee/bulk/…`,
/// HRM backend) — the job-based framework: an upload creates a job that is
/// checked in the background, the user reviews it, then commits or cancels it.
/// Every route is guarded by `bulk-upload-excel`; employees take Excel only.
class EmployeeBulkRepository extends EmployeeDownloadingRepositoryBase {
  EmployeeBulkRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  /// `options/` — what can be uploaded (one spec for employees) and how it is
  /// filled in.
  Future<List<EmployeeBulkSpec>> fetchOptions({required int companyId}) async {
    final json = await getJson(
      ApiEndpoints.employeeBulkOptions,
      queryParams: {'company_id': companyId},
      failureMessage: 'Could not load the upload options',
    );
    return employeeBulkSpecs(json['data']);
  }

  /// `template/excel/` — saves the Excel template to the Downloads folder.
  Future<DownloadResult> downloadTemplate({
    required int companyId,
    String? specKey,
  }) => download(
    endpoint: ApiEndpoints.employeeBulkTemplate,
    queryParams: {
      'company_id': '$companyId',
      if (specKey != null && specKey.isNotEmpty) 'spec': specKey,
    },
    fileName: 'employee_bulk_upload_template.xlsx',
    mimeType: MimeType.microsoftExcel,
    failureMessage: 'Could not download the template',
  );

  /// `upload/excel/` — stores the file and starts checking it in the background;
  /// the answer is the new job (status `QUEUED`).
  Future<EmployeeBulkJob> upload({
    required int companyId,
    required PlatformFile file,
    String? specKey,
    bool strictMode = false,
  }) async {
    final json = await postMultipart(
      ApiEndpoints.employeeBulkUpload,
      fields: {
        'company_id': '$companyId',
        if (specKey != null && specKey.isNotEmpty) 'spec': specKey,
        if (strictMode) 'strict_mode': 'true',
      },
      files: {'file': file},
      failureMessage: 'Upload failed',
    );
    return EmployeeBulkJob.fromJson(employeeMap(json['data']));
  }

  /// `{job}/status/` — the cheap polling payload.
  Future<EmployeeBulkJob> fetchStatus(String jobId) async {
    final json = await getJson(
      ApiEndpoints.employeeBulkStatus(jobId),
      failureMessage: 'Lost contact with the server',
    );
    return EmployeeBulkJob.fromJson(employeeMap(json['data']));
  }

  /// `{job}/rows/` — a page of the job's rows. [state] narrows them:
  /// `invalid` (rejected by the check or failed on import — the default),
  /// `valid`, `committed`, `failed` or `all`.
  Future<EmployeeBulkPage<EmployeeBulkRow>> fetchRows(
    String jobId, {
    String state = 'invalid',
    int page = 1,
    int pageSize = 25,
    String? search,
  }) async {
    return EmployeeBulkPage.fromJson(
      await getJson(
        ApiEndpoints.employeeBulkRows(jobId),
        queryParams: {
          'state': state,
          'page': page,
          'page_size': pageSize,
          if (search != null && search.isNotEmpty) 'search': search,
        },
        failureMessage: 'Could not load the rows',
      ),
      EmployeeBulkRow.fromJson,
    );
  }

  /// `{job}/commit/` — imports the valid rows. With [skipInvalid] off, the
  /// import refuses to start while any row is invalid.
  Future<EmployeeBulkJob> commit(
    String jobId, {
    bool skipInvalid = true,
  }) async {
    final json = await postJson(
      ApiEndpoints.employeeBulkCommit(jobId),
      data: {'skip_invalid': skipInvalid},
      failureMessage: 'Import failed',
    );
    return EmployeeBulkJob.fromJson(employeeMap(json['data']));
  }

  /// `{job}/cancel/` — discards a job that has not been imported.
  Future<EmployeeBulkJob> cancel(String jobId) async {
    final json = await postJson(
      ApiEndpoints.employeeBulkCancel(jobId),
      failureMessage: 'Could not cancel',
    );
    return EmployeeBulkJob.fromJson(employeeMap(json['data']));
  }

  /// `{job}/error-report/` — the rejected rows with their reasons, as a
  /// workbook that can be fixed and uploaded again.
  Future<DownloadResult> downloadErrorReport(String jobId) => download(
    endpoint: ApiEndpoints.employeeBulkErrorReport(jobId),
    fileName: 'employee_bulk_upload_errors.xlsx',
    mimeType: MimeType.microsoftExcel,
    failureMessage: 'Could not download the error report',
  );

  /// `history/` — the company's past jobs, newest first. Results outlive the
  /// session, so an error report can still be downloaded days later.
  Future<EmployeeBulkPage<EmployeeBulkJob>> fetchHistory({
    required int companyId,
    int page = 1,
    int pageSize = 10,
  }) async {
    return EmployeeBulkPage.fromJson(
      await getJson(
        ApiEndpoints.employeeBulkHistory,
        queryParams: {
          'company_id': companyId,
          'page': page,
          'page_size': pageSize,
        },
        failureMessage: 'Could not load the upload history',
      ),
      EmployeeBulkJob.fromJson,
    );
  }
}
