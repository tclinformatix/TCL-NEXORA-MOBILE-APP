import '../../utils/json_read.dart';

String _text(Object? value) => jsonString(value).trim();

String? _optionalText(Object? value) {
  final text = _text(value);
  return text.isEmpty ? null : text;
}

/// The job-based bulk upload (`employee/bulk/…`): the user downloads a template,
/// uploads it, the server checks every row in the background, the user reviews
/// the result and only then commits it. Nothing is written until that last step.

/// Where a job is in its life, as the upload dialog draws it. Derived from the
/// job's status, never kept separately, so the screen cannot drift from the
/// server.
enum BulkUploadStage { choose, working, review, done, failed }

/// A file format the bulk framework takes. Each has its own route segment
/// (`template/{segment}/`, `upload/{segment}/`) and its own permission action,
/// and the legacy umbrella `bulk_upload` action grants all three. Employees
/// take Excel only; benefits and deductions take all of them.
enum BulkUploadFormat {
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

  const BulkUploadFormat({
    required this.segment,
    required this.label,
    required this.hint,
    required this.templateExtension,
    required this.uploadExtensions,
    required this.permissionAction,
  });
}

/// What the server is doing with a job (`BulkJobStatus`).
class BulkUploadStatus {
  BulkUploadStatus._();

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
class BulkUploadSpec {
  final String key;
  final String label;
  final String description;
  final List<String> instructions;

  /// The template arrives pre-filled.
  final bool prepopulates;

  const BulkUploadSpec({
    required this.key,
    required this.label,
    this.description = '',
    this.instructions = const [],
    this.prepopulates = false,
  });

  factory BulkUploadSpec.fromJson(Map<String, dynamic> json) {
    final instructions = json['instructions'];
    return BulkUploadSpec(
      key: _text(json['key']),
      label: _text(json['label']),
      description: _text(json['description']),
      instructions: instructions is List
          ? instructions.map((e) => e.toString()).toList(growable: false)
          : const [],
      prepopulates: jsonBool(json['prepopulates']),
    );
  }
}

List<BulkUploadSpec> bulkUploadSpecs(dynamic raw) => raw is List
    ? raw
          .whereType<Map<String, dynamic>>()
          .map(BulkUploadSpec.fromJson)
          .toList(growable: false)
    : const [];

/// A bulk job: the polling payload (`status/`) and, from `history/`, the extra
/// facts about who uploaded what.
class BulkUploadJob {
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

  const BulkUploadJob({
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

  factory BulkUploadJob.fromJson(Map<String, dynamic> json) {
    final invalid = jsonInt(json['invalid_rows']);
    final failed = jsonInt(json['failed_rows']);
    return BulkUploadJob(
      id: _text(json['id']),
      status: _text(json['status']),
      statusDisplay: _text(json['status_display']),
      statusMessage: _text(json['status_message']),
      progressPercent: jsonInt(json['progress_percent']),
      totalRows: jsonInt(json['total_rows']),
      validRows: jsonInt(json['valid_rows']),
      invalidRows: invalid,
      committedRows: jsonInt(json['committed_rows']),
      skippedRows: jsonInt(json['skipped_rows']),
      failedRows: failed,
      strictMode: jsonBool(json['strict_mode']),
      isStale: jsonBool(json['is_stale']),
      createdAt: jsonDateOrNull(json['created_at']),
      finishedAt: jsonDateOrNull(json['finished_at']),
      originalFilename: _optionalText(json['original_filename']),
      createdByName: _optionalText(json['created_by_name']),
      hasErrorReport: json.containsKey('has_error_report')
          ? jsonBool(json['has_error_report'])
          : invalid > 0 || failed > 0,
    );
  }

  bool get isWorking => BulkUploadStatus.working.contains(status);
  bool get isTerminal => BulkUploadStatus.terminal.contains(status);
  bool get isAwaitingConfirmation => status == BulkUploadStatus.validated;

  /// The stage the upload dialog shows for this job.
  BulkUploadStage get stage {
    if (isWorking) return BulkUploadStage.working;
    if (isAwaitingConfirmation) return BulkUploadStage.review;
    if (status == BulkUploadStatus.completed ||
        status == BulkUploadStatus.partial) {
      return BulkUploadStage.done;
    }
    if (status == BulkUploadStatus.failed ||
        status == BulkUploadStatus.cancelled) {
      return BulkUploadStage.failed;
    }
    return BulkUploadStage.choose;
  }

  /// Rows the user has to look at: rejected by the check or failed on import.
  bool get hasRowProblems => invalidRows > 0 || failedRows > 0;
}

/// One row of a job's result (`rows/`).
class BulkUploadRow {
  final int id;
  final int rowNumber;

  /// The employee ID the row names, when it could be read.
  final String? documentKey;
  final bool isValid;
  final List<String> errors;
  final String commitState;
  final String? commitError;
  final String? createdObjectLabel;

  const BulkUploadRow({
    required this.id,
    required this.rowNumber,
    this.documentKey,
    this.isValid = false,
    this.errors = const [],
    this.commitState = '',
    this.commitError,
    this.createdObjectLabel,
  });

  factory BulkUploadRow.fromJson(Map<String, dynamic> json) {
    final errors = json['errors_list'];
    return BulkUploadRow(
      id: jsonInt(json['id']),
      rowNumber: jsonInt(json['row_number']),
      documentKey: _optionalText(json['document_key']),
      isValid: jsonBool(json['is_valid']),
      errors: errors is List
          ? errors.map((e) => e.toString()).toList(growable: false)
          : const [],
      commitState: _text(json['commit_state']),
      commitError: _optionalText(json['commit_error']),
      createdObjectLabel: _optionalText(json['created_object_label']),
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
class BulkUploadPage<T> {
  final List<T> items;
  final int currentPage;
  final int totalPages;
  final int totalCount;

  const BulkUploadPage({
    required this.items,
    this.currentPage = 1,
    this.totalPages = 1,
    this.totalCount = 0,
  });

  factory BulkUploadPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final data = json['data'];
    final pagination = jsonMap(json['pagination']);
    return BulkUploadPage(
      items: data is List
          ? data
                .whereType<Map<String, dynamic>>()
                .map(parse)
                .toList(growable: false)
          : const [],
      currentPage: jsonInt(pagination['current_page'], 1),
      totalPages: jsonInt(pagination['total_pages'], 1),
      totalCount: jsonInt(pagination['total_count']),
    );
  }

  bool get hasNext => currentPage < totalPages;
}
