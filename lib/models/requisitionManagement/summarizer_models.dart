// Requisition Summarizer: the top sheet (one written summary per project for a
// day), the run that writes it, and the figures behind it.

String _text(dynamic value) => value?.toString() ?? '';

String? _optional(dynamic value) {
  final text = value?.toString();
  return (text == null || text.isEmpty) ? null : text;
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _count(dynamic value) => _number(value).round();

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((e) => parse(Map<String, dynamic>.from(e)))
      .toList(growable: false);
}

/// One project's row of the top sheet.
class TopSheetRow {
  final String id;
  final String projectCode;
  final String projectName;

  /// The written summary of what the project asked for that day.
  final String? particulars;
  final double amount;
  final double paid;
  final double due;
  final String? remarks;

  /// `SUCCESS`, `FALLBACK`, `FAILED`, `MANUAL` or `PENDING`.
  final String status;

  /// Lines changed after the particulars were written.
  final bool isStale;

  const TopSheetRow({
    required this.id,
    this.projectCode = '',
    this.projectName = '',
    this.particulars,
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
    this.remarks,
    this.status = '',
    this.isStale = false,
  });

  /// Someone rewrote the particulars, so a whole-day run leaves them alone.
  bool get isManual => status == 'MANUAL';

  /// What to say about how the particulars came to be; null when there is
  /// nothing to point out.
  String? get statusLabel => switch (status) {
    'FALLBACK' => 'Exact figures',
    'MANUAL' => 'Edited manually',
    'FAILED' => 'Not updated',
    _ => null,
  };

  factory TopSheetRow.fromJson(Map<String, dynamic> json) => TopSheetRow(
    id: _text(json['id']),
    projectCode: _text(json['project_code']),
    projectName: _text(json['project_name']),
    particulars: _optional(json['particulars']),
    amount: _number(json['total_requisition_amount']),
    // The server's own spelling.
    paid: _number(json['alread_paid_amount']),
    due: _number(json['total_requisition_due_amount']),
    remarks: _optional(json['remarks']),
    status: _text(json['summary_status']),
    isStale: json['is_stale'] == true,
  );
}

/// A day's top sheet. Projects nobody has summarized yet are not among the
/// [rows]; they are only counted.
class TopSheet {
  final List<TopSheetRow> rows;
  final double amount;
  final double paid;
  final double due;
  final int unsummarizedCount;
  final int staleCount;

  const TopSheet({
    this.rows = const [],
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
    this.unsummarizedCount = 0,
    this.staleCount = 0,
  });

  /// How many projects a run would write.
  int get needsWork => unsummarizedCount + staleCount;

  factory TopSheet.fromJson(Map<String, dynamic> json) => TopSheet(
    rows: _list(json['results'], TopSheetRow.fromJson),
    amount: _number(json['grand_total_requisition_amount']),
    paid: _number(json['grand_already_paid_amount']),
    due: _number(json['grand_total_requisition_due_amount']),
    unsummarizedCount: _count(json['unsummarized_count']),
    staleCount: _count(json['stale_count']),
  );
}

/// One project within a running summarization.
class SummarizeProject {
  final String id;
  final String name;

  /// `queued`, `thinking`, `done`, `reused`, `kept`, `fallback` or `failed`.
  final String state;

  const SummarizeProject({
    required this.id,
    this.name = '',
    this.state = 'queued',
  });

  String get stateLabel => switch (state) {
    'thinking' => 'Writing',
    'done' => 'Ready',
    'reused' => 'Unchanged, reused',
    'kept' => 'Manual edit kept',
    'fallback' => 'Exact figures kept',
    'failed' => 'Kept previous',
    _ => 'Queued',
  };

  factory SummarizeProject.fromJson(Map<String, dynamic> json) =>
      SummarizeProject(
        id: _text(json['id']),
        name: _text(json['name']),
        state: _text(json['state']),
      );
}

/// Where the day's summarization has got to.
class SummarizeJob {
  /// `QUEUED`, `RUNNING`, `SUCCESS`, `PARTIAL`, `FAILED` or `IDLE`.
  final String state;
  final bool isRunning;
  final int total;
  final int itemsDone;
  final int itemsPending;
  final int written;
  final int reused;
  final int kept;
  final int fallback;
  final int failed;

  /// Where the model is running: `gpu`, `cpu`, `hybrid`, `hosted`, ...
  final String mode;
  final double elapsedSeconds;
  final double estimatedSeconds;
  final String? message;
  final List<SummarizeProject> projects;
  final Set<String> completedIds;

  const SummarizeJob({
    this.state = 'IDLE',
    this.isRunning = false,
    this.total = 0,
    this.itemsDone = 0,
    this.itemsPending = 0,
    this.written = 0,
    this.reused = 0,
    this.kept = 0,
    this.fallback = 0,
    this.failed = 0,
    this.mode = '',
    this.elapsedSeconds = 0,
    this.estimatedSeconds = 0,
    this.message,
    this.projects = const [],
    this.completedIds = const {},
  });

  /// A run that has just been asked for.
  static const queued = SummarizeJob(state: 'QUEUED', isRunning: true);

  /// From 0 to 1, or null while there is nothing to measure yet.
  double? get progress =>
      itemsPending > 0 ? (itemsDone / itemsPending).clamp(0, 1) : null;

  String? get modeLabel => switch (mode) {
    'gpu' => 'GPU accelerated',
    'hybrid' => 'GPU + CPU',
    'cpu' => 'CPU mode',
    'hosted' => 'Hosted model',
    'offline' => 'Exact template mode',
    _ => null,
  };

  /// Seconds still to go by the server's estimate; null without one.
  double? get remainingSeconds => estimatedSeconds <= 0
      ? null
      : (estimatedSeconds - elapsedSeconds).clamp(0, double.infinity);

  /// What a finished run did, e.g. "2 written, 1 unchanged".
  String get outcome {
    final parts = [
      if (written > 0) '$written written',
      if (reused > 0) '$reused unchanged',
      if (kept > 0) '$kept manual edit${kept == 1 ? '' : 's'} kept',
      if (fallback > 0) '$fallback kept exact figures',
      if (failed > 0) '$failed failed',
    ];
    return parts.isEmpty ? 'nothing to do' : parts.join(', ');
  }

  /// Changes whenever the run moves on.
  String get signature =>
      '$state|$itemsDone|${completedIds.length}|'
      '${[for (final p in projects)
        if (p.state == 'thinking') p.id].join(',')}';

  factory SummarizeJob.fromJson(Map<String, dynamic> json) {
    // `status` only ever says PENDING or SUCCESS; `state` is the real one.
    final running = json['is_running'] ?? (json['status'] == 'PENDING');
    return SummarizeJob(
      state: _optional(json['state']) ?? (running == true ? 'RUNNING' : 'IDLE'),
      isRunning: running == true,
      total: _count(json['total']),
      itemsDone: _count(json['items_done']),
      itemsPending: _count(json['items_pending']),
      written: _count(json['done']),
      reused: _count(json['skipped']),
      kept: _count(json['kept']),
      fallback: _count(json['fallback']),
      failed: _count(json['failed']),
      mode: _text(json['mode']),
      elapsedSeconds: _number(json['elapsed']),
      estimatedSeconds: _number(json['estimated_seconds']),
      message: _optional(json['message']),
      projects: _list(json['projects'], SummarizeProject.fromJson),
      completedIds: {
        for (final id in json['completed_ids'] as List? ?? const []) '$id',
      },
    );
  }
}

/// A labelled amount: a category or a project in the day's figures.
class SummarizerShare {
  final String key;
  final String label;
  final double amount;

  const SummarizerShare({
    required this.key,
    required this.label,
    this.amount = 0,
  });
}

class SummarizerTrendDay {
  final DateTime? date;
  final double amount;
  final double paid;
  final double due;

  const SummarizerTrendDay({
    this.date,
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
  });

  factory SummarizerTrendDay.fromJson(Map<String, dynamic> json) =>
      SummarizerTrendDay(
        date: DateTime.tryParse(_text(json['date'])),
        amount: _number(json['amount']),
        paid: _number(json['paid']),
        due: _number(json['due']),
      );
}

/// The day's money, how much of it is summarized, what staging held back, and
/// the thirty days up to it.
class SummarizerAnalytics {
  final double amount;
  final double paid;
  final double due;
  final double settledPercent;
  final int projectCount;
  final int lineCount;

  /// The average of the days that had anything, over the last thirty.
  final double averageDailyAmount;

  final int coverageTotal;
  final int summarized;
  final int fallback;
  final int failed;
  final int stale;

  final int partialLines;
  final double stagedValue;
  final double heldBackValue;

  final List<SummarizerShare> categories;
  final List<SummarizerShare> topProjects;
  final List<SummarizerTrendDay> trend;

  const SummarizerAnalytics({
    this.amount = 0,
    this.paid = 0,
    this.due = 0,
    this.settledPercent = 0,
    this.projectCount = 0,
    this.lineCount = 0,
    this.averageDailyAmount = 0,
    this.coverageTotal = 0,
    this.summarized = 0,
    this.fallback = 0,
    this.failed = 0,
    this.stale = 0,
    this.partialLines = 0,
    this.stagedValue = 0,
    this.heldBackValue = 0,
    this.categories = const [],
    this.topProjects = const [],
    this.trend = const [],
  });

  /// Projects with a summary to show, template-written ones included.
  int get ready => summarized + fallback;

  /// How far the day is above (or below, negative) the thirty-day average, in
  /// percent; null when there is nothing to compare.
  double? get versusAverage => averageDailyAmount > 0 && amount > 0
      ? (amount - averageDailyAmount) / averageDailyAmount * 100
      : null;

  factory SummarizerAnalytics.fromJson(Map<String, dynamic> json) {
    final kpi = _map(json['kpi']);
    final coverage = _map(json['coverage']);
    final staging = _map(json['staging']);
    return SummarizerAnalytics(
      amount: _number(kpi['amount']),
      paid: _number(kpi['paid']),
      due: _number(kpi['due']),
      settledPercent: _number(kpi['settled_pct']),
      projectCount: _count(kpi['projects']),
      lineCount: _count(kpi['lines']),
      averageDailyAmount: _number(kpi['avg_daily_amount_30d']),
      coverageTotal: _count(coverage['total']),
      summarized: _count(coverage['summarized']),
      fallback: _count(coverage['fallback']),
      failed: _count(coverage['failed']),
      stale: _count(coverage['stale']),
      partialLines: _count(staging['partial_lines']),
      stagedValue: _number(staging['staged_value']),
      heldBackValue: _number(staging['held_back_value']),
      categories: _list(
        json['categories'],
        (c) => SummarizerShare(
          key: _text(c['key']),
          label: _text(c['label']),
          amount: _number(c['amount']),
        ),
      ),
      topProjects: _list(
        json['top_projects'],
        (p) => SummarizerShare(
          key: _text(p['project_code']),
          label: _text(p['label']),
          amount: _number(p['amount']),
        ),
      ),
      trend: _list(json['trend'], SummarizerTrendDay.fromJson),
    );
  }
}
