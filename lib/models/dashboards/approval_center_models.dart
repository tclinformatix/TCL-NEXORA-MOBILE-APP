/// The Approval Center: what is waiting on the signed-in user, from HRM's and
/// ERP's approval engines. Both services answer in the same envelope
/// (`{total, groups}` and `{total, rows}`); only the shape of a row's `actions`
/// differs slightly.
library;

import '../../services/api_service.dart';

int _int(dynamic value) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;

String _string(dynamic value) => value?.toString() ?? '';

String? _text(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

/// The server names its paths from the host root (`/api/...`); the app's base
/// URLs already end in `/api`.
String approvalPath(String path) =>
    path.startsWith('/api/') ? path.substring(4) : path;

/// One workflow with something waiting: a chip of the panel.
class ApprovalGroup {
  final BackendSource service;
  final String key;
  final String label;
  final String module;
  final int count;
  final int oldestDays;

  /// Where its rows are read from, relative to the service's base URL. Carries
  /// the workflow's own query parameters.
  final String queuePath;

  const ApprovalGroup({
    required this.service,
    required this.key,
    required this.label,
    this.module = '',
    this.count = 0,
    this.oldestDays = 0,
    required this.queuePath,
  });

  String get id => '${service.name}:$key';

  ApprovalGroup withCount(int value) => ApprovalGroup(
    service: service,
    key: key,
    label: label,
    module: module,
    count: value,
    oldestDays: oldestDays,
    queuePath: queuePath,
  );

  factory ApprovalGroup.fromJson(
    Map<String, dynamic> json,
    BackendSource service,
  ) => ApprovalGroup(
    service: service,
    key: _string(json['key']),
    label: _string(json['label']),
    module: _string(json['module']),
    count: _int(json['count']),
    oldestDays: _int(json['oldest_days']),
    queuePath: approvalPath(_string(json['queue_url'])),
  );
}

/// Where a row's decision is posted: the owning module's own endpoint, which
/// re-checks the layer and the caller's turn. Nothing is decided here.
class ApprovalActions {
  final BackendSource service;
  final String method;
  final String? approvePath;
  final String? rejectPath;
  final bool commentRequiredOnReject;

  /// The approval takes more than a comment (salary increment), so it can only
  /// be decided on the record's own page.
  final bool requiresForm;

  const ApprovalActions({
    required this.service,
    this.method = 'POST',
    this.approvePath,
    this.rejectPath,
    this.commentRequiredOnReject = true,
    this.requiresForm = false,
  });

  bool get canActInline =>
      !requiresForm && (approvePath != null || rejectPath != null);

  static ApprovalActions? tryParse(dynamic value, BackendSource source) {
    if (value is! Map || value.isEmpty) return null;
    final service = switch (value['service']) {
      'erp' => BackendSource.erp,
      'hrm' => BackendSource.hrm,
      _ => source,
    };
    String? path(String key) {
      final text = _text(value[key]);
      return text == null ? null : approvalPath(text);
    }

    return ApprovalActions(
      service: service,
      method: _text(value['method'])?.toUpperCase() ?? 'POST',
      approvePath: path('approve'),
      rejectPath: path('reject'),
      commentRequiredOnReject: value['comment_required_on_reject'] != false,
      requiresForm: value['requires_form'] == true,
    );
  }
}

class ApprovalRow {
  final BackendSource service;
  final int approvalId;
  final String workflow;
  final String label;
  final String title;
  final String subtitle;
  final String requestedBy;
  final DateTime? requestedAt;
  final int ageDays;
  final String? deepLink;
  final ApprovalActions? actions;

  const ApprovalRow({
    required this.service,
    required this.approvalId,
    this.workflow = '',
    this.label = '',
    required this.title,
    this.subtitle = '',
    this.requestedBy = '',
    this.requestedAt,
    this.ageDays = 0,
    this.deepLink,
    this.actions,
  });

  String get key => '${service.name}-$approvalId';

  factory ApprovalRow.fromJson(
    Map<String, dynamic> json,
    BackendSource service,
  ) => ApprovalRow(
    service: service,
    approvalId: _int(json['approval_id']),
    workflow: _string(json['workflow']),
    label: _string(json['label']),
    title: _string(json['title']),
    subtitle: _string(json['subtitle']),
    requestedBy: _string(json['requested_by']),
    requestedAt: DateTime.tryParse(_string(json['requested_at'])),
    ageDays: _int(json['age_days']),
    deepLink: _text(json['deep_link']),
    actions: ApprovalActions.tryParse(json['actions'], service),
  );
}

class ApprovalQueuePage {
  final int total;
  final List<ApprovalRow> rows;

  const ApprovalQueuePage({this.total = 0, this.rows = const []});

  factory ApprovalQueuePage.fromJson(
    Map<String, dynamic> json,
    BackendSource service,
  ) => ApprovalQueuePage(
    total: _int(json['total']),
    rows: json['rows'] is List
        ? (json['rows'] as List)
              .whereType<Map>()
              .map(
                (row) =>
                    ApprovalRow.fromJson(row.cast<String, dynamic>(), service),
              )
              .toList()
        : const [],
  );
}
