import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/summarizer_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import 'daily_site_widgets.dart';
import 'requisition_widgets.dart';

/// "12s", "1m 35s".
String summarizeDuration(double seconds) {
  final total = seconds.round();
  final minutes = total ~/ 60;
  return minutes == 0
      ? '${total}s'
      : '${minutes}m ${(total % 60).toString().padLeft(2, '0')}s';
}

Color _statusColor(String status) => switch (status) {
  'FALLBACK' => Colors.blue,
  'FAILED' => Colors.red,
  _ => Colors.blueGrey,
};

RoundedSuperellipseBorder get _cardShape =>
    RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16));

const _cardMargin = EdgeInsets.symmetric(horizontal: 16, vertical: 4);

/// The day's totals, and how much of the sheet is still to be written.
class TopSheetTotalsCard extends StatelessWidget {
  final TopSheet sheet;

  const TopSheetTotalsCard({super.key, required this.sheet});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final projects = sheet.rows.length;
    final waiting = [
      if (sheet.unsummarizedCount > 0) '${sheet.unsummarizedCount} new',
      if (sheet.staleCount > 0) '${sheet.staleCount} changed',
    ];

    return Card(
      margin: _cardMargin,
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              'Grand Total · $projects project${projects == 1 ? '' : 's'}',
              style: theme.cardValue,
            ),
            DailySiteFigures(
              amount: sheet.amount,
              paid: sheet.paid,
              due: sheet.due,
            ),
            if (waiting.isNotEmpty)
              Row(
                spacing: 6,
                children: [
                  const Icon(
                    Icons.update_rounded,
                    size: 16,
                    color: Colors.orange,
                  ),
                  Expanded(
                    child: Text(
                      '${waiting.join(' · ')} to summarize',
                      style: theme.cardDetail,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// One project's summary.
class TopSheetCard extends StatelessWidget {
  final TopSheetRow row;

  /// The card's menu; null when the user can do nothing from here.
  final Widget? menu;

  const TopSheetCard({super.key, required this.row, this.menu});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = row.statusLabel;
    final particulars = row.particulars;
    final remarks = row.remarks;

    return Card(
      margin: _cardMargin,
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              children: [
                Expanded(child: Text(row.projectName, style: theme.cardTitle)),
                // Held to the title's line, so it leaves no gap under it.
                if (menu case final menu?)
                  SizedBox(height: 28, width: 32, child: menu),
              ],
            ),
            if (status != null || row.isStale)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (status != null)
                    OutlinedChip(
                      label: status,
                      color: _statusColor(row.status),
                    ),
                  if (row.isStale)
                    const OutlinedChip(
                      label: 'Lines changed',
                      color: Colors.orange,
                    ),
                ],
              ),
            Text(
              particulars ?? 'No summary written',
              style: particulars == null ? theme.cardDetail : theme.cardValue,
            ),
            DailySiteFigures(amount: row.amount, paid: row.paid, due: row.due),
            if (remarks != null)
              RequisitionCardRow(icon: Icons.notes_rounded, text: remarks),
          ],
        ),
      ),
    );
  }
}

/// A run as it goes: how far along it is and where each project has got to.
class SummarizeProgressCard extends StatelessWidget {
  final SummarizeJob job;

  const SummarizeProgressCard({super.key, required this.job});

  static (IconData, Color) _look(String state) => switch (state) {
    'thinking' => (Icons.edit_note_rounded, AppTheme.primaryColor),
    'done' => (Icons.check_circle_rounded, Colors.green),
    'reused' => (Icons.bolt_rounded, Colors.teal),
    'kept' => (Icons.draw_rounded, Colors.blueGrey),
    'fallback' => (Icons.verified_user_rounded, Colors.blue),
    'failed' => (Icons.error_rounded, Colors.red),
    _ => (Icons.schedule_rounded, Colors.grey),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = job.progress;
    final remaining = job.remainingSeconds;
    final details = [
      if (job.itemsPending > 0)
        '${job.itemsDone}/${job.itemsPending} lines written',
      ?job.modeLabel,
      if (job.elapsedSeconds >= 1) summarizeDuration(job.elapsedSeconds),
      if (remaining != null)
        remaining >= 1
            ? 'about ${summarizeDuration(remaining)} left'
            : 'finishing up',
    ];

    return Card(
      margin: _cardMargin,
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                Expanded(
                  child: Text(
                    job.state == 'QUEUED'
                        ? 'Warming up the summarizer...'
                        : 'Writing the top sheet...',
                    style: theme.cardTitle,
                  ),
                ),
                if (progress != null)
                  Text('${(progress * 100).round()}%', style: theme.cardTitle),
              ],
            ),
            LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            if (details.isNotEmpty)
              Text(details.join(' · '), style: theme.cardDetail),
            if (job.message case final message?)
              Text(message, style: theme.cardDetail),
            for (final project in job.projects)
              Row(
                spacing: 8,
                children: [
                  Icon(
                    _look(project.state).$1,
                    size: 16,
                    color: _look(project.state).$2,
                  ),
                  Expanded(
                    child: Text(
                      project.name,
                      style: theme.cardValue,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(project.stateLabel, style: theme.cardDetail),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
