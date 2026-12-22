import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/payroll/tax_summary_models.dart';
import '../../../providers/payrollProviders/tax_summary_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../utils/tax_utils.dart';

// ── Opening the sheets ────────────────────────────────────────────────────────

void showTaxRunSummarySheet(BuildContext context, TaxPayrollRunModel run) {
  showAppSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (context) => TaxRunSummarySheet(run: run),
  );
}

void showTaxEmployeesSheet(
  BuildContext context, {
  required int runId,
  required String runName,
}) {
  showAppSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (context) =>
        TaxEmployeesWithTaxSheet(runId: runId, runName: runName),
  );
}

void showTaxEmployeeDetailsSheet(
  BuildContext context, {
  required int runId,
  required String employeeId,
}) {
  showAppSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (context) =>
        TaxEmployeeDetailsSheet(runId: runId, employeeId: employeeId),
  );
}

void showTaxFiscalSummarySheet(BuildContext context) {
  showAppSheet(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (context) => const TaxFiscalSummarySheet(),
  );
}

// ── Shared pieces ─────────────────────────────────────────────────────────────

/// The chrome of every report sheet: padding, the pinned header and a body.
class _SheetFrame extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final bool shrinkWrap;

  const _SheetFrame({
    required this.icon,
    required this.title,
    required this.children,
    this.shrinkWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
        child: CustomScrollView(
          shrinkWrap: shrinkWrap,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: icon,
              title: title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: children),
            ),
          ],
        ),
      ),
    );
  }
}

/// Skeleton while a slice loads, an error with Retry when it failed.
List<Widget> _loadingOrError({
  required DataUiStatus status,
  required String? error,
  required VoidCallback onRetry,
}) {
  if (status == DataUiStatus.error) {
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            const Icon(Icons.error_outline_rounded, size: 48),
            const SizedBox(height: 8),
            Text(error ?? 'Something went wrong', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    ];
  }
  return [
    const SizedBox(
      height: 220,
      child: GenericSkeletonLoader(itemCount: 3, itemHeight: 56),
    ),
  ];
}

Widget _exportRow(
  BuildContext context, {
  required Widget caption,
  required Widget button,
}) {
  return Row(
    children: [
      Expanded(child: caption),
      button,
    ],
  );
}

// ── Payroll run summary ───────────────────────────────────────────────────────

/// The tax a payroll run took: totals and the run's details, with a way on to
/// the employees it taxed and a download.
class TaxRunSummarySheet extends StatefulWidget {
  final TaxPayrollRunModel run;

  const TaxRunSummarySheet({super.key, required this.run});

  @override
  State<TaxRunSummarySheet> createState() => _TaxRunSummarySheetState();
}

class _TaxRunSummarySheetState extends State<TaxRunSummarySheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TaxSummaryProvider>().fetchRunSummary(widget.run.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TaxSummaryProvider>(
      builder: (context, provider, _) {
        final summary = provider.runSummary;
        final theme = Theme.of(context);
        final exporting = provider.exportingKey?.startsWith('run-') ?? false;

        return _SheetFrame(
          icon: Icons.pie_chart_outline_rounded,
          title: 'Payroll Run Tax Summary',
          children: [
            if (summary == null)
              ..._loadingOrError(
                status: provider.runSummaryStatus,
                error: provider.runSummaryError,
                onRetry: () => provider.fetchRunSummary(widget.run.id),
              )
            else ...[
              _exportRow(
                context,
                caption: Text(
                  summary.run.runName,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                button: TaxExportButton(
                  tooltip: 'Download this summary',
                  canPdf: provider.hasExportPermission,
                  canExcel: provider.hasExcelExportPermission,
                  offersEmployeeList: true,
                  isBusy: exporting,
                  isDisabled: provider.isExporting,
                  onExport: (format, withEmployees) =>
                      provider.exportRunSummary(
                        runId: widget.run.id,
                        format: format,
                        withEmployees: withEmployees,
                      ),
                ),
              ),
              const SizedBox(height: 12),

              TaxTotalTile(
                icon: Icons.account_balance_wallet_outlined,
                color: AppTheme.primaryColor,
                label: 'Total Net Salary Paid',
                value: formatTaxAmount(summary.totalNetSalary),
              ),
              const SizedBox(height: 8),
              TaxTotalTile(
                icon: Icons.calculate_outlined,
                color: Colors.orange,
                label: 'Total Tax Deducted',
                value: formatTaxAmount(summary.totalTaxDeducted),
              ),
              const SizedBox(height: 12),

              InfoCardDetailed(
                icon: Icons.info_outline_rounded,
                color: AppTheme.secondaryColor,
                title: 'Payroll Run',
                rows: [
                  InfoRow(
                    icon: Icons.apartment_rounded,
                    label: 'Company',
                    value: summary.run.company ?? '—',
                  ),
                  InfoRow(
                    icon: Icons.date_range_rounded,
                    label: 'Pay Period',
                    value: summary.run.payPeriod ?? '—',
                  ),
                  InfoRow(
                    icon: Icons.event_note_rounded,
                    label: 'Fiscal Year',
                    value: formatTaxFiscalRange(
                      summary.run.fiscalStartYear,
                      summary.run.fiscalEndYear,
                    ),
                  ),
                  InfoRow(
                    icon: Icons.groups_2_outlined,
                    label: 'Employees',
                    value: '${summary.employeesCount}',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed: () => showTaxEmployeesSheet(
                  context,
                  runId: widget.run.id,
                  runName: summary.run.runName,
                ),
                icon: const Icon(Icons.groups_2_outlined),
                label: const Text('View Employees with Tax'),
              ),
            ],
          ],
        );
      },
    );
  }
}

// ── Employees a run taxed ─────────────────────────────────────────────────────

/// The employees whose tax in a run was above zero; a tap opens one's
/// calculation on top of this list.
class TaxEmployeesWithTaxSheet extends StatefulWidget {
  final int runId;
  final String runName;

  const TaxEmployeesWithTaxSheet({
    super.key,
    required this.runId,
    required this.runName,
  });

  @override
  State<TaxEmployeesWithTaxSheet> createState() =>
      _TaxEmployeesWithTaxSheetState();
}

class _TaxEmployeesWithTaxSheetState extends State<TaxEmployeesWithTaxSheet> {
  final TextEditingController _filterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TaxSummaryProvider>().fetchEmployeesWithTax(widget.runId);
    });
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TaxSummaryProvider>(
      builder: (context, provider, _) {
        final data = provider.employeesWithTax;
        final theme = Theme.of(context);
        final query = _filterController.text.trim().toLowerCase();
        final employees = (data?.employees ?? const <TaxEmployeeWithTax>[])
            .where(
              (e) =>
                  query.isEmpty ||
                  e.employeeName.toLowerCase().contains(query) ||
                  e.employeeId.toLowerCase().contains(query),
            )
            .toList(growable: false);

        return _SheetFrame(
          icon: Icons.groups_2_outlined,
          title: 'Employees with Tax',
          shrinkWrap: false,
          children: [
            Text(
              widget.runName,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            if (data == null)
              ..._loadingOrError(
                status: provider.employeesStatus,
                error: provider.employeesError,
                onRetry: () => provider.fetchEmployeesWithTax(widget.runId),
              )
            else ...[
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: TaxTotalTile(
                      icon: Icons.groups_2_outlined,
                      color: AppTheme.primaryColor,
                      label: 'Employees Taxed',
                      value: '${data.totalEmployees}',
                    ),
                  ),
                  Expanded(
                    child: TaxTotalTile(
                      icon: Icons.calculate_outlined,
                      color: Colors.orange,
                      label: 'Total Tax',
                      value: formatTaxAmount(data.totalTaxDeducted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (data.employees.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No employee had tax deducted in this run.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else ...[
                CustomTextFormField(
                  controller: _filterController,
                  hint: 'Filter by name or ID...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  maxLines: 1,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                if (employees.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No employee matches.')),
                  ),
                for (final employee in employees)
                  _EmployeeTaxTile(
                    employee: employee,
                    onTap: () => showTaxEmployeeDetailsSheet(
                      context,
                      runId: widget.runId,
                      employeeId: employee.employeeId,
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _EmployeeTaxTile extends StatelessWidget {
  final TaxEmployeeWithTax employee;
  final VoidCallback onTap;

  const _EmployeeTaxTile({required this.employee, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          employee.employeeName.isEmpty
                              ? employee.employeeId
                              : employee.employeeName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        GenericChip(
                          label: employee.employeeId,
                          color: AppTheme.primaryColor,
                          fontSize: theme.textTheme.labelLarge?.fontSize,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  runSpacing: 2,
                  children: [
                    _Labelled(
                      'Net Salary:',
                      formatTaxAmount(employee.netSalary),
                    ),
                    _Labelled(
                      'Tax Deducted:',
                      formatTaxAmount(employee.totalTaxDeducted),
                      bold: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `Label: value` on one line, the value optionally bold.
class _Labelled extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _Labelled(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: '$label '),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── One employee's calculation ────────────────────────────────────────────────

/// How one employee's tax in a run was worked out: the totals, the tax types,
/// every step of the calculation and, for the progressive step, the bracket
/// table behind it.
class TaxEmployeeDetailsSheet extends StatefulWidget {
  final int runId;
  final String employeeId;

  const TaxEmployeeDetailsSheet({
    super.key,
    required this.runId,
    required this.employeeId,
  });

  @override
  State<TaxEmployeeDetailsSheet> createState() =>
      _TaxEmployeeDetailsSheetState();
}

class _TaxEmployeeDetailsSheetState extends State<TaxEmployeeDetailsSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
    });
  }

  void _load() {
    context.read<TaxSummaryProvider>().fetchEmployeeDetails(
      runId: widget.runId,
      employeeId: widget.employeeId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TaxSummaryProvider>(
      builder: (context, provider, _) {
        final details = provider.employeeDetails;
        final theme = Theme.of(context);
        final exporting =
            provider.exportingKey?.startsWith('employee-') ?? false;

        return _SheetFrame(
          icon: Icons.receipt_long_outlined,
          title: 'Employee Tax Details',
          shrinkWrap: false,
          children: [
            if (details == null)
              ..._loadingOrError(
                status: provider.employeeDetailsStatus,
                error: provider.employeeDetailsError,
                onRetry: _load,
              )
            else ...[
              _exportRow(
                context,
                caption: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      details.employeeName.isEmpty
                          ? details.employeeId
                          : details.employeeName,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${details.employeeId} · ${details.run.runName}'
                      '${details.run.payPeriod == null ? '' : ' · ${details.run.payPeriod}'}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
                button: TaxExportButton(
                  tooltip: 'Download these details',
                  canPdf: provider.hasExportPermission,
                  canExcel: provider.hasExcelExportPermission,
                  isBusy: exporting,
                  isDisabled: provider.isExporting,
                  onExport: (format, _) => provider.exportEmployeeDetails(
                    runId: widget.runId,
                    employeeId: widget.employeeId,
                    format: format,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TaxTotalTile(
                icon: Icons.account_balance_wallet_outlined,
                color: AppTheme.primaryColor,
                label: 'Net Salary',
                value: formatTaxAmount(details.netSalary),
              ),
              const SizedBox(height: 8),
              TaxTotalTile(
                icon: Icons.calculate_outlined,
                color: Colors.orange,
                label: 'Total Tax Deducted',
                value: formatTaxAmount(details.totalTaxDeducted),
              ),

              if (details.breakdown.isNotEmpty) ...[
                const SizedBox(height: 12),
                InfoCardDetailed(
                  icon: Icons.account_tree_outlined,
                  color: AppTheme.secondaryColor,
                  title: 'Tax Breakdown',
                  rows: [
                    for (final entry in details.breakdown.entries)
                      InfoRow(
                        icon: Icons.payments_outlined,
                        label: entry.key,
                        value: formatTaxAmount(entry.value),
                      ),
                  ],
                ),
              ],

              if (details.lines.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Calculation Steps',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                for (final line in details.lines) _TaxLineCard(line: line),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// One step of the calculation; the progressive-tax step also draws the
/// bracket table the backend stored with it.
class _TaxLineCard extends StatelessWidget {
  final TaxLineItem line;

  const _TaxLineCard({required this.line});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brackets = line.isProgressiveTax
        ? parseTaxBracketBreakdown(line.description)
        : null;
    final description = line.isProgressiveTax
        ? 'Progressive tax calculation'
        : line.description;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: GenericChip(
                      label: line.type.isEmpty ? 'STEP' : line.type,
                      color: line.isProgressiveTax
                          ? Colors.green
                          : AppTheme.secondaryColor,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                  ),
                ),
                Text(
                  formatTaxAmount(line.amount),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (description.isNotEmpty)
              Text(description, style: theme.textTheme.bodySmall),
            if (line.formula != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(30),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: Text(
                  line.formula!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            if (line.explanation != null)
              Text(line.explanation!, style: theme.textTheme.labelLarge),
            if (brackets != null) _BracketBreakdown(rows: brackets),
          ],
        ),
      ),
    );
  }
}

class _BracketBreakdown extends StatelessWidget {
  final List<TaxBracketBreakdownRow> rows;

  const _BracketBreakdown({required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = rows.fold<double>(0, (sum, row) => sum + row.taxAmount);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(8),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(30),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            'Progressive Tax Bracket Breakdown',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final row in rows)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.bracketName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SolidColorChip(
                      label: formatTaxPercent(row.taxRate),
                      color: row.taxRate == 0 ? Colors.grey : Colors.orange,
                      fontSize: theme.textTheme.labelLarge?.fontSize,
                    ),
                  ],
                ),
                Text(
                  row.maxAmount == null
                      ? '${formatTaxAmount(row.minAmount)} and above'
                      : '${formatTaxAmount(row.minAmount)} – ${formatTaxAmount(row.maxAmount!)}',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Taxable ${formatTaxAmount(row.taxableAmount)} → '
                  'tax ${formatTaxAmount(row.taxAmount)}',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          const Divider(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Progressive Tax',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                formatTaxAmount(total),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Fiscal year summary ───────────────────────────────────────────────────────

/// The tax across every payroll run of the fiscal range chosen in the filters.
class TaxFiscalSummarySheet extends StatefulWidget {
  const TaxFiscalSummarySheet({super.key});

  @override
  State<TaxFiscalSummarySheet> createState() => _TaxFiscalSummarySheetState();
}

class _TaxFiscalSummarySheetState extends State<TaxFiscalSummarySheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<TaxSummaryProvider>().fetchFiscalSummary();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TaxSummaryProvider>(
      builder: (context, provider, _) {
        final summary = provider.fiscalSummary;
        final theme = Theme.of(context);
        final exporting = provider.exportingKey?.startsWith('fiscal-') ?? false;

        return _SheetFrame(
          icon: Icons.insights_rounded,
          title: 'Fiscal Year Tax Summary',
          children: [
            if (summary == null)
              ..._loadingOrError(
                status: provider.fiscalStatus,
                error: provider.fiscalError,
                onRetry: provider.fetchFiscalSummary,
              )
            else ...[
              _exportRow(
                context,
                caption: Text(
                  formatTaxFiscalRange(
                    summary.startDate ?? provider.fiscalStart,
                    summary.endDate ?? provider.fiscalEnd,
                  ),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                button: TaxExportButton(
                  tooltip: 'Download this summary',
                  canPdf: provider.hasExportPermission,
                  canExcel: provider.hasExcelExportPermission,
                  isBusy: exporting,
                  isDisabled: provider.isExporting,
                  onExport: (format, _) => provider.exportFiscalSummary(format),
                ),
              ),
              const SizedBox(height: 12),

              TaxTotalTile(
                icon: Icons.account_balance_wallet_outlined,
                color: AppTheme.primaryColor,
                label: 'Total Net Salary',
                value: formatTaxAmount(summary.totalNetSalary),
              ),
              const SizedBox(height: 8),
              TaxTotalTile(
                icon: Icons.calculate_outlined,
                color: Colors.orange,
                label: 'Total Tax Deducted',
                value: formatTaxAmount(summary.totalTaxDeducted),
              ),
              const SizedBox(height: 8),
              TaxTotalTile(
                icon: Icons.fact_check_outlined,
                color: Colors.teal,
                label: 'Payroll Runs',
                value: '${summary.runsCount}',
              ),

              if (summary.runs.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  summary.runs.length < summary.runsCount
                      ? 'Payroll Runs (showing ${summary.runs.length} of ${summary.runsCount})'
                      : 'Payroll Runs',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                for (final run in summary.runs)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            run.runName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (run.payPeriod != null)
                            Text(
                              run.payPeriod!,
                              style: theme.textTheme.labelLarge,
                            ),
                          Wrap(
                            spacing: 30,
                            runSpacing: 2,
                            children: [
                              _Labelled('Employees:', '${run.employeesCount}'),
                              _Labelled(
                                'Net Salary:',
                                formatTaxAmount(run.totalNetSalary),
                              ),
                              _Labelled(
                                'Tax:',
                                formatTaxAmount(run.totalTaxDeducted),
                                bold: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ],
        );
      },
    );
  }
}
