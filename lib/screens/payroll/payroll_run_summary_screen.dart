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

  static const double _labelWidth = 150;
  static const double _cellWidth = 96;
  static const double _rowHeight = 34;

  Color? _band(BuildContext context, PayrollRunSummaryRow row, int index) {
    final scheme = Theme.of(context).colorScheme;
    if (row.isTotal) return scheme.primary.withValues(alpha: 0.12);
    if (index.isOdd) return scheme.onSurface.withValues(alpha: 0.04);
    return null;
  }

  Widget _cell(
    BuildContext context,
    String text, {
    required double width,
    bool header = false,
    bool bold = false,
    bool start = false,
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: _rowHeight,
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: start ? Alignment.centerLeft : Alignment.center,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: header || bold ? FontWeight.bold : null,
        ),
      ),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  _cell(
                    context,
                    'Particulars',
                    width: _labelWidth,
                    header: true,
                    start: true,
                    color: headerColor,
                  ),
                  for (final (i, row) in table.rows.indexed)
                    _cell(
                      context,
                      row.label,
                      width: _labelWidth,
                      bold: true,
                      start: true,
                      color: _band(context, row, i),
                    ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (final c in columns)
                            _cell(
                              context,
                              c.header,
                              width: _cellWidth,
                              header: true,
                              color: headerColor,
                            ),
                          _cell(
                            context,
                            'Total',
                            width: _cellWidth,
                            header: true,
                            color: headerColor,
                          ),
                        ],
                      ),
                      for (final (i, row) in table.rows.indexed)
                        Row(
                          children: [
                            for (final c in columns)
                              _cell(
                                context,
                                row.cell(c.key),
                                width: _cellWidth,
                                bold: row.isTotal,
                                color: _band(context, row, i),
                              ),
                            _cell(
                              context,
                              row.totalCell,
                              width: _cellWidth,
                              bold: true,
                              color: _band(context, row, i),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
