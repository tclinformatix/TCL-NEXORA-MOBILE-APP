import 'employee_common_models.dart';

/// The job-based bulk upload (`employee/bulk/…`): the user downloads a template,
/// uploads it, the server checks every row in the background, the user reviews
/// the result and only then commits it. Nothing is written until that last step.

/// Where a job is in its life, as the upload dialog draws it. Derived from the
/// job's status, never kept separately, so the screen cannot drift from the
/// server.
enum EmployeeBulkStage { choose, working, review, done, failed }

/// A file format the bulk framework takes. Each has its own route segment
/// (`template/{segment}/`, `upload/{segment}/`) and its own permission action,
/// and the legacy umbrella `bulk_upload` action grants all three. Employees
/// take Excel only; benefits and deductions take all of them.
enum EmployeeBulkFormat {
  xlsx(
    segment: 'excel',
    label: 'Excel',
    hint: 'Excel (.xlsx)',
    templateExtension: 'xlsx',
    uploadExtensions: ['xlsx', 'xlsm'],
    permissionAction: 'bulk-upload-excel',
  ),

  /// The CSV template is a zip of one CSV per sheet; a single `.csv` uploads
  /// too.
  csv(
    segment: 'csv',
    label: 'CSV',
    hint: 'CSV (.csv or .zip)',
    templateExtension: 'zip',
    uploadExtensions: ['csv', 'zip'],
    permissionAction: 'bulk-upload-csv',
  ),
  json(
    segment: 'json',
    label: 'JSON',
    hint: 'JSON (.json)',
    templateExtension: 'json',
    uploadExtensions: ['json'],
    permissionAction: 'bulk-upload-json',
  );

  final String segment;
  final String label;

  /// What the format is called next to its allowed extensions, in the hint
  /// under the file picker.
  final String hint;
  final String templateExtension;
  final List<String> uploadExtensions;
  final String permissionAction;

  const EmployeeBulkFormat({
    required this.segment,
    required this.label,
    required this.hint,
    required this.templateExtension,
    required this.uploadExtensions,
    required this.permissionAction,
  });
}

/// What the server is doing with a job (`BulkJobStatus`).
class EmployeeBulkStatus {
  EmployeeBulkStatus._();

  static const queued = 'QUEUED';
  static const parsing = 'PARSING';
  static const validating = 'VALIDATING';
  static const validated = 'VALIDATED';
  static const committing = 'COMMITTING';
  static const completed = 'COMPLETED';
  static const partial = 'PARTIAL';
  static const failed = 'FAILED';
  static const cancelled = 'CANCELLED';

  /// Work is happening: the dialog polls while a job is in one of these.
  static const working = {queued, parsing, validating, committing};
  static const terminal = {completed, partial, failed, cancelled};
}

/// One upload type the feature offers (`options/`). Employees have one.
class EmployeeBulkSpec {
  final String key;
  final String label;
  final String description;
  final List<String> instructions;

  /// The template arrives pre-filled.
  final bool prepopulates;

  const EmployeeBulkSpec({
    required this.key,
    required this.label,
    this.description = '',
    this.instructions = const [],
    this.prepopulates = false,
  });

  factory EmployeeBulkSpec.fromJson(Map<String, dynamic> json) {
    final instructions = json['instructions'];
    return EmployeeBulkSpec(
      key: employeeString(json['key']),
      label: employeeString(json['label']),
      description: employeeString(json['description']),
      instructions: instructions is List
          ? instructions.map((e) => e.toString()).toList(growable: false)
          : const [],
      prepopulates: employeeBool(json['prepopulates']),
    );
  }
}

List<EmployeeBulkSpec> employeeBulkSpecs(dynamic raw) => raw is List
    ? raw
          .whereType<Map<String, dynamic>>()
          .map(EmployeeBulkSpec.fromJson)
          .toList(growable: false)
    : const [];

/// A bulk job: the polling payload (`status/`) and, from `history/`, the extra
/// facts about who uploaded what.
class EmployeeBulkJob {
  final String id;
  final String status;
  final String statusDisplay;
  final String statusMessage;
  final int progressPercent;
  final int totalRows;
  final int validRows;
  final int invalidRows;
  final int committedRows;
  final int skippedRows;
  final int failedRows;
  final bool strictMode;

  /// A job that has not reported progress for a while was abandoned mid-flight.
  final bool isStale;
  final DateTime? createdAt;
  final DateTime? finishedAt;

  // History only.
  final String? originalFilename;
  final String? createdByName;
  final bool hasErrorReport;

  const EmployeeBulkJob({
    required this.id,
    required this.status,
    this.statusDisplay = '',
    this.statusMessage = '',
    this.progressPercent = 0,
    this.totalRows = 0,
    this.validRows = 0,
    this.invalidRows = 0,
    this.committedRows = 0,
    this.skippedRows = 0,
    this.failedRows = 0,
    this.strictMode = false,
    this.isStale = false,
    this.createdAt,
    this.finishedAt,
    this.originalFilename,
    this.createdByName,
    this.hasErrorReport = false,
  });

  factory EmployeeBulkJob.fromJson(Map<String, dynamic> json) {
    final invalid = employeeInt(json['invalid_rows']);
    final failed = employeeInt(json['failed_rows']);
    return EmployeeBulkJob(
      id: employeeString(json['id']),
      status: employeeString(json['status']),
      statusDisplay: employeeString(json['status_display']),
      statusMessage: employeeString(json['status_message']),
      progressPercent: employeeInt(json['progress_percent']),
      totalRows: employeeInt(json['total_rows']),
      validRows: employeeInt(json['valid_rows']),
      invalidRows: invalid,
      committedRows: employeeInt(json['committed_rows']),
      skippedRows: employeeInt(json['skipped_rows']),
      failedRows: failed,
      strictMode: employeeBool(json['strict_mode']),
      isStale: employeeBool(json['is_stale']),
      createdAt: employeeDate(json['created_at']),
      finishedAt: employeeDate(json['finished_at']),
      originalFilename: employeeNullableString(json['original_filename']),
      createdByName: employeeNullableString(json['created_by_name']),
      hasErrorReport: json.containsKey('has_error_report')
          ? employeeBool(json['has_error_report'])
          : invalid > 0 || failed > 0,
    );
  }

  bool get isWorking => EmployeeBulkStatus.working.contains(status);
  bool get isTerminal => EmployeeBulkStatus.terminal.contains(status);
  bool get isAwaitingConfirmation => status == EmployeeBulkStatus.validated;

  /// The stage the upload dialog shows for this job.
  EmployeeBulkStage get stage {
    if (isWorking) return EmployeeBulkStage.working;
    if (isAwaitingConfirmation) return EmployeeBulkStage.review;
    if (status == EmployeeBulkStatus.completed ||
        status == EmployeeBulkStatus.partial) {
      return EmployeeBulkStage.done;
    }
    if (status == EmployeeBulkStatus.failed ||
        status == EmployeeBulkStatus.cancelled) {
      return EmployeeBulkStage.failed;
    }
    return EmployeeBulkStage.choose;
  }

  /// Rows the user has to look at: rejected by the check or failed on import.
  bool get hasRowProblems => invalidRows > 0 || failedRows > 0;
}

/// One row of a job's result (`rows/`).
class EmployeeBulkRow {
  final int id;
  final int rowNumber;

  /// The employee ID the row names, when it could be read.
  final String? documentKey;
  final bool isValid;
  final List<String> errors;
  final String commitState;
  final String? commitError;
  final String? createdObjectLabel;

  const EmployeeBulkRow({
    required this.id,
    required this.rowNumber,
    this.documentKey,
    this.isValid = false,
    this.errors = const [],
    this.commitState = '',
    this.commitError,
    this.createdObjectLabel,
  });

  factory EmployeeBulkRow.fromJson(Map<String, dynamic> json) {
    final errors = json['errors_list'];
    return EmployeeBulkRow(
      id: employeeInt(json['id']),
      rowNumber: employeeInt(json['row_number']),
      documentKey: employeeNullableString(json['document_key']),
      isValid: employeeBool(json['is_valid']),
      errors: errors is List
          ? errors.map((e) => e.toString()).toList(growable: false)
          : const [],
      commitState: employeeString(json['commit_state']),
      commitError: employeeNullableString(json['commit_error']),
      createdObjectLabel: employeeNullableString(json['created_object_label']),
    );
  }

  /// Why the row was refused: the check's errors, or what failed on import.
  List<String> get problems {
    final failure = commitError;
    if (errors.isNotEmpty) return errors;
    return failure == null ? const [] : [failure];
  }
}

/// A page of a bulk answer: `{data: […], pagination: {…}}`.
class EmployeeBulkPage<T> {
  final List<T> items;
  final int currentPage;
  final int totalPages;
  final int totalCount;

  const EmployeeBulkPage({
    required this.items,
    this.currentPage = 1,
    this.totalPages = 1,
    this.totalCount = 0,
  });

  factory EmployeeBulkPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final data = json['data'];
    final pagination = employeeMap(json['pagination']);
    return EmployeeBulkPage(
      items: data is List
          ? data
                .whereType<Map<String, dynamic>>()
                .map(parse)
                .toList(growable: false)
          : const [],
      currentPage: employeeInt(pagination['current_page'], 1),
      totalPages: employeeInt(pagination['total_pages'], 1),
      totalCount: employeeInt(pagination['total_count']),
    );
  }

  bool get hasNext => currentPage < totalPages;
}
