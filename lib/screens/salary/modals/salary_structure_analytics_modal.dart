import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../providers/salaryProviders/salary_structure_analysis_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/sections.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/salary_structure_utils.dart';
import '../utils/salary_type_utils.dart';

/// The company-wide summary of its salary structures (`summary/`, which needs
/// the `analysis` permission): how many there are, how many people they cover,
/// the average gross and net pay, and every structure priced.
///
/// The summary includes inactive structures, as the web's does; the averages
/// are over the active ones only.
class SalaryStructureAnalyticsModal extends StatelessWidget {
  final int companyId;
  final String? companyName;

  const SalaryStructureAnalyticsModal({
    super.key,
    required this.companyId,
    this.companyName,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructureAnalysisProvider(
        repository: context.read<SalaryStructureRepository>(),
      ),
      child: _AnalyticsSheet(companyId: companyId, companyName: companyName),
    );
  }
}

class _AnalyticsSheet extends StatefulWidget {
  final int companyId;
  final String? companyName;

  const _AnalyticsSheet({required this.companyId, this.companyName});

  @override
  State<_AnalyticsSheet> createState() => _AnalyticsSheetState();
}

class _AnalyticsSheetState extends State<_AnalyticsSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    if (!mounted) return;
    context.read<SalaryStructureAnalysisProvider>().fetchSummary(
      widget.companyId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureAnalysisProvider>();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.94,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.analytics_outlined,
                title: widget.companyName == null
                    ? 'Salary Structure Analytics'
                    : 'Salary Structure Analytics · ${widget.companyName}',
                titleWidget: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Salary Structure Analytics'
                    ),
                    if (widget.companyName != null)...[
                      OutlinedChip(
                        label: widget.companyName!,
                        color: Colors.grey,
                        // fontSize: Theme.of(context).textTheme.labelMedium?.fontSize,
                      )
                    ],
                  ],
                ),
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverToBoxAdapter(child: _body(provider)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(SalaryStructureAnalysisProvider provider) {
    final status = provider.summaryStatus;
    if (status == DataUiStatus.initial || status == DataUiStatus.loading) {
      return const SizedBox(
        height: 320,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final summary = provider.summary;
    if (status == DataUiStatus.error || summary == null) {
      return SalaryStructureSheetMessage(
        message: provider.summaryError ?? 'Failed to load the summary',
        onRetry: _load,
      );
    }
    if (summary.structures.isEmpty) {
      return const SalaryStructureSheetMessage(
        message: 'This company has no salary structures yet.',
      );
    }
    return _SummaryBody(summary: summary);
  }
}

class _SummaryBody extends StatelessWidget {
  final SalaryStructureSummary summary;

  const _SummaryBody({required this.summary});

  @override
  Widget build(BuildContext context) {
    final rows = [...summary.structures]
      ..sort((a, b) => b.netSalary.compareTo(a.netSalary));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KpiGrid(
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.layers_outlined,
              label: 'Total Structures',
              value: '${summary.totalStructures}',
              color: AppTheme.primaryColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.check_circle_outline_rounded,
              label: 'Active',
              value: '${summary.activeStructures}',
              color: Colors.green,
            ),
            AnalyticsKpiTile(
              icon: Icons.pause_circle_outline_rounded,
              label: 'Inactive',
              value: '${summary.inactiveStructures}',
              color: AppTheme.dangerColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.groups_2_outlined,
              label: 'Employees Covered',
              value: '${summary.totalEmployees}',
              color: Colors.indigo,
            ),
            AnalyticsKpiTile(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Avg Gross Salary',
              value: formatSalaryTypeAmount(summary.averageGrossSalary),
              color: Colors.teal,
            ),
            AnalyticsKpiTile(
              icon: Icons.payments_outlined,
              label: 'Avg Net Salary',
              value: formatSalaryTypeAmount(summary.averageNetSalary),
              color: Colors.cyan.shade700,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'The averages are over the active structures.',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'Net salary by structure',
          icon: Icons.bar_chart_rounded,
          child: AppBarChart(
            data: [
              for (final row in summary.structures)
                ChartDataPoint(name: row.structureName, value: row.netSalary),
            ],
            fallbackColor: Colors.cyan.shade700,
            dataOrder: ChartDataOrder.highestFirst,
            itemLimit: 8,
            swapAxes: true,
            barWidth: 20,
            categoryAxisReservedSize: 80,
            valueAxisReservedSize: 20,
            tooltipData: {
              for (final row in summary.structures)
                row.structureName: {
                  'Gross': formatSalaryTypeAmount(row.grossSalary),
                  'Net': formatSalaryTypeAmount(row.netSalary),
                  'Employees': row.employeesCount,
                },
            },
          ),
        ),
        const SizedBox(height: 16),

        SectionCard(
          title: 'All structures (${rows.length})',
          icon: Icons.list_alt_rounded,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                _SummaryRowTile(row: rows[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryRowTile extends StatelessWidget {
  final SalaryStructureSummaryRow row;

  const _SummaryRowTile({required this.row});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    final subtitle = [
      if (row.salaryGradeName != null && row.salaryGradeName!.isNotEmpty)
        row.salaryGradeName!,
      salaryStructureTypeLabel(row.salaryType),
    ].join(' • ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                row.structureName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SolidColorChip(
              label: salaryTypeStatusLabel(row.isActive),
              color: salaryTypeStatusColor(row.isActive),
              fontSize: chipSize,
            ),
          ],
        ),
        Text(subtitle, style: theme.textTheme.labelLarge),
        Wrap(
          spacing: 16,
          runSpacing: 2,
          children: [
            _Figure(
              label: 'Gross',
              value: formatSalaryTypeAmount(row.grossSalary),
            ),
            _Figure(
              label: 'Net',
              value: formatSalaryTypeAmount(row.netSalary),
              emphasised: true,
            ),
            _Figure(label: 'Employees', value: '${row.employeesCount}'),
          ],
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasised;

  const _Figure({
    required this.label,
    required this.value,
    this.emphasised = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        text: '$label: ',
        style: theme.textTheme.labelLarge,
        children: [
          TextSpan(
            text: value,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: emphasised ? AppTheme.primaryColor : null,
            ),
          ),
        ],
      ),
    );
  }
}
