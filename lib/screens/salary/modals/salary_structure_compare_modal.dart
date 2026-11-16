import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../providers/salaryProviders/salary_structure_analysis_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/salary_structure_utils.dart';
import '../utils/salary_type_utils.dart';

/// Compares two to four of a company's salary structures side by side
/// (`compare/`, which needs the `analysis` permission): each one's allowances,
/// deductions, gross and net pay, optionally all priced on one base salary.
///
/// The structures to choose from are the company's `summary/` (every structure,
/// unpaged), so the picker searches them locally. [initialIds] are preselected
/// (the structure the sheet was opened from); with fewer than two the first two
/// are used, and a comparison runs as soon as the list is in.
class SalaryStructureCompareModal extends StatelessWidget {
  final int companyId;
  final List<int> initialIds;

  const SalaryStructureCompareModal({
    super.key,
    required this.companyId,
    this.initialIds = const [],
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructureAnalysisProvider(
        repository: context.read<SalaryStructureRepository>(),
      ),
      child: _CompareSheet(companyId: companyId, initialIds: initialIds),
    );
  }
}

class _CompareSheet extends StatefulWidget {
  final int companyId;
  final List<int> initialIds;

  const _CompareSheet({required this.companyId, required this.initialIds});

  @override
  State<_CompareSheet> createState() => _CompareSheetState();
}

class _CompareSheetState extends State<_CompareSheet> {
  final _searchController = TextEditingController();
  final _baseSalaryController = TextEditingController();

  List<SalaryStructureSummaryRow> _selected = [];
  String _query = '';
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final text = _searchController.text.trim().toLowerCase();
      if (text != _query) setState(() => _query = text);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _baseSalaryController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<SalaryStructureAnalysisProvider>();
    await provider.fetchSummary(widget.companyId);
    if (!mounted || _seeded) return;
    final rows = provider.summary?.structures ?? const [];
    if (rows.isEmpty) return;

    final chosen = <SalaryStructureSummaryRow>[
      for (final id in widget.initialIds)
        ...rows.where((r) => r.id == id).take(1),
    ];
    for (final row in rows) {
      if (chosen.length >= 2) break;
      if (!chosen.any((c) => c.id == row.id)) chosen.add(row);
    }
    _seeded = true;
    setState(() => _selected = chosen.take(_maxCompared).toList());
    if (_selected.length >= 2) _compare();
  }

  static const int _maxCompared = SalaryStructureAnalysisProvider.maxCompared;

  void _onSelectionChanged(List<SalaryStructureSummaryRow> next) {
    if (next.length > _maxCompared) {
      CustomToast.showToast(
        'You can compare up to $_maxCompared structures at once',
        type: ToastType.warning,
      );
      next = next.take(_maxCompared).toList();
    }
    setState(() => _selected = next);
  }

  void _compare() {
    if (_selected.length < 2) {
      CustomToast.showToast(
        'Select at least 2 structures to compare',
        type: ToastType.warning,
      );
      return;
    }
    final baseText = _baseSalaryController.text.trim();
    final base = baseText.isEmpty ? null : double.tryParse(baseText);
    if (baseText.isNotEmpty && (base == null || base <= 0)) {
      CustomToast.showToast(
        'The base salary must be greater than 0',
        type: ToastType.warning,
      );
      return;
    }
    context.read<SalaryStructureAnalysisProvider>().compare(
      _selected.map((s) => s.id).toList(),
      baseSalary: base == null ? null : salaryTypeAmountText(base),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureAnalysisProvider>();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.94,
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(context).viewInsets.bottom + 8,
          ),
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: Icons.compare_arrows_rounded,
                title: 'Compare Salary Structures',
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
    final rows = provider.summary?.structures;
    if (status == DataUiStatus.error || rows == null) {
      return SalaryStructureSheetMessage(
        message: provider.summaryError ?? 'Failed to load the structures',
        onRetry: _load,
      );
    }
    if (rows.length < 2) {
      return const SalaryStructureSheetMessage(
        message: 'A company needs at least two salary structures to compare.',
      );
    }

    final options = _query.isEmpty
        ? rows
        : rows
              .where(
                (r) =>
                    r.structureName.toLowerCase().contains(_query) ||
                    (r.salaryGradeName ?? '').toLowerCase().contains(_query),
              )
              .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        MultiSelectSearchableDropdown<SalaryStructureSummaryRow>(
          label: 'Structures (2 to $_maxCompared)',
          icon: Icons.layers_outlined,
          hint: 'Select structures to compare',
          searchHint: 'Search by name or grade…',
          options: options,
          selectedItems: _selected,
          idOf: (r) => r.id,
          chipLabel: (r) => r.structureName,
          searchController: _searchController,
          onChanged: _onSelectionChanged,
          optionBuilder: (context, row, isSelected) =>
              _StructureOption(row: row),
        ),
        CustomTextFormField(
          controller: _baseSalaryController,
          label: 'Price all on one base salary (৳ / month, optional)',
          hint: 'Leave blank to use each structure\'s own pay',
          textInputType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [InputFormatting.toDecimalPlaces()],
        ),
        ElevatedButton.icon(
          onPressed: provider.compareStatus == DataUiStatus.loading
              ? null
              : _compare,
          icon: const Icon(Icons.compare_arrows_rounded),
          label: Text(
            _selected.length < 2
                ? 'Compare'
                : 'Compare ${_selected.length} Structures',
          ),
        ),
        _result(provider),
      ],
    );
  }

  Widget _result(SalaryStructureAnalysisProvider provider) {
    switch (provider.compareStatus) {
      case DataUiStatus.initial:
        return Text(
          'Pick at least two structures and compare them to see their '
          'allowances, deductions and net pay side by side.',
          style: Theme.of(context).textTheme.bodySmall,
        );
      case DataUiStatus.loading:
        return const SizedBox(
          height: 200,
          child: Center(child: CircularProgressIndicator()),
        );
      case DataUiStatus.error:
        return Text(
          provider.compareError ?? 'Failed to compare the structures',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        );
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        final comparison = provider.comparison;
        if (comparison == null) return const SizedBox.shrink();
        return _ComparisonView(comparison: comparison);
    }
  }
}

class _StructureOption extends StatelessWidget {
  final SalaryStructureSummaryRow row;

  const _StructureOption({required this.row});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = [
      if (row.salaryGradeName != null && row.salaryGradeName!.isNotEmpty)
        row.salaryGradeName!,
      salaryStructureTypeLabel(row.salaryType),
      if (!row.isActive) 'Inactive',
    ].join(' • ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          row.structureName,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(subtitle, style: theme.textTheme.labelLarge),
      ],
    );
  }
}

// ── Result ────────────────────────────────────────────────────────────────────

class _ComparisonView extends StatelessWidget {
  final SalaryStructureComparison comparison;

  const _ComparisonView({required this.comparison});

  String _nameOf(int? id) {
    for (final s in comparison.structures) {
      if (s.structureId == id) return s.structureName;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        KpiGrid(
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.account_balance_outlined,
              label: 'Priced On',
              value: comparison.usesStructureSalary
                  ? 'Own pay'
                  : formatSalaryTypeAmount(
                      double.tryParse(comparison.baseSalaryUsed) ?? 0,
                    ),
              color: AppTheme.primaryColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.trending_up_rounded,
              label: 'Highest Net',
              value: formatSalaryTypeAmount(comparison.highestNetSalary),
              color: Colors.green,
            ),
            AnalyticsKpiTile(
              icon: Icons.trending_down_rounded,
              label: 'Lowest Net',
              value: formatSalaryTypeAmount(comparison.lowestNetSalary),
              color: Colors.orange,
            ),
            AnalyticsKpiTile(
              icon: Icons.swap_vert_rounded,
              label: 'Spread',
              value: formatSalaryTypeAmount(comparison.difference),
              color: Colors.indigo,
            ),
          ],
        ),
        Text(
          [
            comparison.usesStructureSalary
                ? 'Each structure is priced on its own salary.'
                : 'All priced on one base salary.',
            'Highest net: ${_nameOf(comparison.highestStructureId)}.',
            'Lowest net: ${_nameOf(comparison.lowestStructureId)}.',
            'Average net: ${formatSalaryTypeAmount(comparison.averageNetSalary)}.',
          ].join(' '),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        _ComparisonTable(comparison: comparison),
      ],
    );
  }
}

/// The matrix: a row per component (the union across the compared structures),
/// a column per structure. It scrolls sideways on a narrow screen.
class _ComparisonTable extends StatelessWidget {
  final SalaryStructureComparison comparison;

  const _ComparisonTable({required this.comparison});

  static const double _labelWidth = 150;
  static const double _valueWidth = 124;

  SalaryBreakdownLine? _match(
    List<SalaryBreakdownLine> lines,
    SalaryBreakdownLine row,
  ) {
    for (final line in lines) {
      if (line.matchKey == row.matchKey) return line;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final structures = comparison.structures;
    final bold = theme.textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.bold,
    );

    Widget cell(Widget child, {Alignment alignment = Alignment.centerRight}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Align(alignment: alignment, child: child),
        );

    Widget label(String text, {TextStyle? style}) => cell(
      Text(text, style: style ?? theme.textTheme.bodySmall),
      alignment: Alignment.centerLeft,
    );

    Widget money(double? amount, {String sign = '', Color? color}) => cell(
      amount == null
          ? Text('—', style: theme.textTheme.labelLarge)
          : Text(
              '$sign${formatSalaryTypeAmount(amount)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
    );

    TableRow sectionRow(String title, IconData icon, Color color) => TableRow(
      decoration: BoxDecoration(color: color.withAlpha(24)),
      children: [
        cell(
          Row(
            spacing: 4,
            children: [
              Icon(icon, size: 16, color: color),
              Expanded(
                child: Text(title, style: bold?.copyWith(color: color)),
              ),
            ],
          ),
          alignment: Alignment.centerLeft,
        ),
        for (final _ in structures) const SizedBox.shrink(),
      ],
    );

    TableRow totalRow(
      String title,
      double Function(SalaryBreakdownTotals) pick, {
      String sign = '',
      Color? color,
      Color? background,
    }) => TableRow(
      decoration: background == null ? null : BoxDecoration(color: background),
      children: [
        label(title, style: bold?.copyWith(color: color)),
        for (final s in structures)
          cell(
            Text(
              '$sign${formatSalaryTypeAmount(pick(s.breakdown.totals))}',
              style: bold?.copyWith(color: color),
            ),
          ),
      ],
    );

    List<TableRow> lineRows(
      List<SalaryBreakdownLine> rows,
      List<SalaryBreakdownLine> Function(SalaryBreakdown) linesOf,
      String sign,
      Color color,
    ) {
      if (rows.isEmpty) {
        return [
          TableRow(
            children: [
              label('None configured'),
              for (final _ in structures) const SizedBox.shrink(),
            ],
          ),
        ];
      }
      return [
        for (final row in rows)
          TableRow(
            children: [
              label(row.code.isEmpty ? row.name : '${row.name} (${row.code})'),
              for (final s in structures)
                money(
                  _match(linesOf(s.breakdown), row)?.amount,
                  sign: sign,
                  color: color,
                ),
            ],
          ),
      ];
    }

    final table = Table(
      columnWidths: {
        0: const FixedColumnWidth(_labelWidth),
        for (var i = 0; i < structures.length; i++)
          i + 1: const FixedColumnWidth(_valueWidth),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: theme.dividerColor),
      ),
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
          ),
          children: [
            label('Component', style: bold),
            for (final s in structures)
              cell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.structureName,
                      style: bold,
                      textAlign: TextAlign.end,
                    ),
                    if (s.structureId == comparison.highestStructureId &&
                        comparison.difference > 0)
                      Text(
                        'Highest net',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.green,
                        ),
                      ),
                    if (!s.isActive)
                      Text('Inactive', style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
          ],
        ),
        TableRow(
          children: [
            label('Monthly salary'),
            for (final s in structures) money(s.breakdown.monthlySalary),
          ],
        ),
        sectionRow(
          'Earnings & Allowances',
          Icons.add_circle_outline_rounded,
          Colors.green,
        ),
        ...lineRows(
          comparison.allowanceRows,
          (b) => b.allowances,
          '+',
          Colors.green,
        ),
        totalRow(
          'Total allowances',
          (t) => t.totalAllowances,
          sign: '+',
          color: Colors.green,
        ),
        sectionRow(
          'Deductions',
          Icons.remove_circle_outline_rounded,
          AppTheme.dangerColor,
        ),
        ...lineRows(
          comparison.deductionRows,
          (b) => b.deductions,
          '-',
          AppTheme.dangerColor,
        ),
        totalRow(
          'Total deductions',
          (t) => t.totalDeductions,
          sign: '-',
          color: AppTheme.dangerColor,
        ),
        totalRow('Gross earnings', (t) => t.grossSalary),
        totalRow(
          'Estimated net salary',
          (t) => t.netSalary,
          color: AppTheme.primaryColor,
          background: AppTheme.primaryColor.withAlpha(24),
        ),
      ],
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Scrollbar(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: table,
          ),
        ),
      ),
    );
  }
}
