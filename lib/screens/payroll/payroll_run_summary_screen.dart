import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_run_records_models.dart';
import '../../providers/payrollProviders/payroll_run_records_provider.dart';
import '../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// A run's **Summary of Salary**: page one of the run export, read only. Each
/// table is a column of labels that stays put beside the locations, which
/// scroll sideways.
class PayrollRunSummaryScreen extends StatelessWidget {
  final int runId;

  const PayrollRunSummaryScreen({super.key, required this.runId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayrollRunSummaryProvider(
        repository: context.read<PayrollRunRepository>(),
        runId: runId,
      )..load(),
      child: const _PayrollRunSummaryView(),
    );
  }
}

class _PayrollRunSummaryView extends StatelessWidget {
  const _PayrollRunSummaryView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunSummaryProvider>();
    final summary = provider.summary;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.load(silent: true),
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: summary?.title ?? 'Summary of Salary',
              subtitle: summary == null
                  ? null
                  : [
                      if (summary.companyName.isNotEmpty) summary.companyName,
                      if (summary.subtitle.isNotEmpty) summary.subtitle,
                    ].join(' | '),
            ),
            if (summary == null && provider.status != DataUiStatus.error) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 160),
              ),
            ] else if (summary == null) ...[
              PayrollListMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load the summary',
                message: provider.error ?? 'Failed to load the payroll summary',
                action: OutlinedButton.icon(
                  onPressed: provider.load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ] else if (summary.isEmpty) ...[
              const PayrollListMessage(
                icon: Icons.summarize_outlined,
                title: 'Nothing to summarise',
                message: 'No payroll records in this run yet.',
              ),
            ] else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                sliver: SliverList.separated(
                  itemCount: summary.tables.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => _SummaryTable(
                    table: summary.tables[index],
                    columns: summary.columns,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTable extends StatelessWidget {
  final PayrollRunSummaryTable table;
  final List<PayrollRunSummaryColumn> columns;

  const _SummaryTable({required this.table, required this.columns});

  /// A column is as wide as its widest cell, up to this; longer text wraps.
  static const double _maxLabelWidth = 180;
  static const double _maxCellWidth = 120;
  static const int _maxLines = 3;

  Color? _band(BuildContext context, PayrollRunSummaryRow row, int index) {
    final scheme = Theme.of(context).colorScheme;
    if (row.isTotal) return scheme.primary.withValues(alpha: 0.12);
    if (index.isOdd) return scheme.onSurface.withValues(alpha: 0.04);
    return null;
  }

  Widget _cell(
    BuildContext context,
    String text, {
    required double maxWidth,
    bool header = false,
    bool bold = false,
    bool start = false,
  }) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Align(
          alignment: start ? Alignment.centerLeft : Alignment.center,
          child: Text(
            text,
            maxLines: _maxLines,
            overflow: TextOverflow.ellipsis,
            textAlign: start ? TextAlign.start : TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: header || bold ? FontWeight.bold : null,
            ),
          ),
        ),
      ),
    );
  }

  TableRow _row(
    BuildContext context,
    List<String> texts, {
    bool header = false,
    bool bold = false,
    Color? color,
  }) {
    return TableRow(
      decoration: BoxDecoration(color: color),
      children: [
        for (final (i, t) in texts.indexed)
          _cell(
            context,
            t,
            maxWidth: i == 0 ? _maxLabelWidth : _maxCellWidth,
            header: header,
            bold: bold || i == 0,
            start: i == 0,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headerColor = theme.colorScheme.primary.withValues(alpha: 0.10);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Text(
              table.title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          // One plain table: it scrolls sideways as a whole, columns size to
          // their content up to a limit, and long text wraps (to 3 lines).
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: box.maxWidth),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    _row(
                      context,
                      [
                        'Particulars',
                        for (final c in columns) c.header,
                        'Total',
                      ],
                      header: true,
                      color: headerColor,
                    ),
                    for (final (i, row) in table.rows.indexed)
                      _row(
                        context,
                        [
                          row.label,
                          for (final c in columns) row.cell(c.key),
                          row.totalCell,
                        ],
                        bold: row.isTotal,
                        color: _band(context, row, i),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
