import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_details_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../services/download_manager.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/api_exception.dart';
import 'employee_repository_base.dart';

/// Whether a refused read only means the employee has no such record (an
/// optional section nobody filled in). The backend answers a missing row with
/// the framework's "No … matches the given query".
bool employeeRecordIsMissing(ApiException error) {
  if (error.statusCode == 404) return true;
  final message = (error.message ?? '').toLowerCase();
  return message.contains('matches the given query') ||
      message.contains('does not exist');
}

/// HTTP client for one employee's records (`/api/employee/employee/…`, HRM
/// backend): what the Employee Details page reads, what the Edit form writes,
/// the audit trail of each record, the status changes and the payroll
/// statement. Every record lives behind the same five routes, so one method
/// serves them all and the [EmployeeSubsection] names the route.
class EmployeeDetailsRepository extends EmployeeDownloadingRepositoryBase {
  EmployeeDetailsRepository({
    required super.apiService,
    required super.downloadManager,
    super.backend,
  });

  // ── Reads ─────────────────────────────────────────────────────────────────

  /// `{id}/detail/` — the employee's own record.
  Future<EmployeeDetail> fetchEmployee(String employeeId) async {
    return EmployeeDetail.fromJson(
      await getJson(
        ApiEndpoints.employeeDetail(employeeId),
        failureMessage: 'Failed to fetch employee details',
      ),
    );
  }

  /// `{slug}/{employee id}/detail/` — one record of the employee, or null when
  /// they have none (an optional section nobody filled in). A refusal for any
  /// other reason is rethrown.
  ///
  /// Not for the emergency contacts ([fetchEmergencyContacts]).
  Future<Map<String, dynamic>?> fetchRecord(
    EmployeeSubsection subsection,
    String employeeId,
  ) async {
    final slug = subsection.slug;
    if (slug == null) return null;
    try {
      return await getJson(
        ApiEndpoints.employeeSectionDetail(slug, employeeId),
        failureMessage: 'Failed to fetch ${subsection.label.toLowerCase()}',
      );
    } on ApiException catch (e) {
      if (employeeRecordIsMissing(e)) return null;
      rethrow;
    }
  }

  /// `emergency-contact-information/{employee id}/list/`.
  Future<List<EmployeeEmergencyContact>> fetchEmergencyContacts(
    String employeeId,
  ) async {
    final raw = await getList(
      ApiEndpoints.employeeEmergencyContactList(employeeId),
      failureMessage: 'Failed to fetch emergency contacts',
    );
    return raw
        .whereType<Map<String, dynamic>>()
        .map(EmployeeEmergencyContact.fromJson)
        .toList(growable: false);
  }

  /// `{id}/status-change-history/` — one page of the employment status changes,
  /// newest first.
  Future<EmployeePage<EmployeeStatusChange>> fetchStatusChanges(
    String employeeId, {
    int? page,
    int pageSize = 10,
  }) async {
    return EmployeePage.fromJson(
      await getJson(
        ApiEndpoints.employeeStatusChangeHistory(employeeId),
        queryParams: {if (page != null) 'page': page, 'page_size': pageSize},
        failureMessage: 'Failed to fetch the status changes',
      ),
      EmployeeStatusChange.fromJson,
    );
  }

  /// `…/{id}/history/` — the audit trail of one record of the employee.
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistory(
    EmployeeSubsection subsection,
    String recordId,
  ) => getHistory(
    subsection.historyEndpoint(recordId),
    failureMessage: 'Failed to fetch ${subsection.label.toLowerCase()} history',
  );

  // ── Writes ────────────────────────────────────────────────────────────────

  /// `{id}/delete/` — removes the employee and everything filed under them.
  Future<void> deleteEmployee(String employeeId) => deleteRecord(
    ApiEndpoints.employeeDelete(employeeId),
    failureMessage: 'Failed to delete employee',
  );

  /// `{id}/update/` — the employee's own record (names, placement, status,
  /// dates, photo).
  Future<void> updateEmployee(
    String employeeId,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) => _update(
    ApiEndpoints.employeeUpdate(employeeId),
    fields,
    files,
    'Failed to update the employee',
  );

  /// `{slug}/{id}/update/` — [id] is the employee's, except for the work
  /// schedule and an emergency contact, which are keyed by their own.
  Future<void> updateRecord(
    EmployeeSubsection subsection,
    String id,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) => _update(
    ApiEndpoints.employeeSectionUpdate(subsection.slug!, id),
    fields,
    files,
    'Failed to update ${subsection.label.toLowerCase()}',
  );

  /// `{slug}/create/` — files a record the employee did not have. [fields]
  /// carries the employee under the key the record names it by.
  Future<void> createRecord(
    EmployeeSubsection subsection,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) async {
    final endpoint = ApiEndpoints.employeeSectionCreate(subsection.slug!);
    final failure = 'Failed to add ${subsection.label.toLowerCase()}';
    if (files.isEmpty) {
      await postJson(endpoint, data: _json(fields), failureMessage: failure);
    } else {
      await postMultipart(
        endpoint,
        fields: _form(fields),
        files: files,
        failureMessage: failure,
      );
    }
  }

  /// `{slug}/{id}/delete/` — removes a record (and the documents it owns).
  Future<void> deleteSection(EmployeeSubsection subsection, String id) =>
      deleteRecord(
        ApiEndpoints.employeeSectionDelete(subsection.slug!, id),
        failureMessage: 'Failed to remove ${subsection.label.toLowerCase()}',
      );

  Future<void> _update(
    String endpoint,
    Map<String, Object?> fields,
    Map<String, PlatformFile> files,
    String failure,
  ) async {
    if (files.isEmpty) {
      await patchJson(endpoint, data: _json(fields), failureMessage: failure);
    } else {
      await patchMultipart(
        endpoint,
        fields: _form(fields),
        files: files,
        failureMessage: failure,
      );
    }
  }

  Map<String, dynamic> _json(Map<String, Object?> fields) => {...fields};

  /// A cleared value (null) travels as an empty field, which the serializers
  /// read as "none" for anything that may be null or blank.
  Map<String, String> _form(Map<String, Object?> fields) => {
    for (final entry in fields.entries)
      entry.key: entry.value == null ? '' : '${entry.value}',
  };

  // ── Downloads ─────────────────────────────────────────────────────────────

  /// `export-payroll-doc/` — one month's payroll statement of the employee,
  /// saved to the Downloads folder.
  Future<DownloadResult> exportPayroll({
    required String employeeId,
    required int companyId,
    required EmployeePayrollExportRequest request,
  }) => download(
    endpoint: ApiEndpoints.employeeExportPayroll,
    queryParams: request.toQuery(companyId: companyId, employeeId: employeeId),
    fileName: request.fileName(employeeId),
    mimeType: request.format == EmployeePayrollFormat.excel
        ? MimeType.microsoftExcel
        : MimeType.pdf,
    failureMessage: 'Failed to export the payroll statement',
  );
}
