import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../providers/salaryProviders/salary_structure_analysis_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/sections.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/salary_structure_utils.dart';
import '../utils/salary_type_utils.dart';

// ── Breakdown & simulation ────────────────────────────────────────────────────

/// A structure's monthly salary with its active allowances and deductions
/// priced the way payroll prices them (`{pk}/breakdown/`), plus a simulator:
/// type a different base salary *or* hourly rate (the backend takes one, never
/// both) to see what the same components come to on it.
class SalaryStructureBreakdownModal extends StatelessWidget {
  final int structureId;
  final String structureName;

  /// The structure's own pay type and figure, which seed the simulator (and
  /// what "Reset" returns to).
  final bool isHourly;
  final double? amount;

  const SalaryStructureBreakdownModal({
    super.key,
    required this.structureId,
    required this.structureName,
    required this.isHourly,
    this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructureAnalysisProvider(
        repository: context.read<SalaryStructureRepository>(),
      ),
      child: _BreakdownSheet(
        structureId: structureId,
        structureName: structureName,
        isHourly: isHourly,
        amount: amount,
      ),
    );
  }
}

class _BreakdownSheet extends StatefulWidget {
  final int structureId;
  final String structureName;
  final bool isHourly;
  final double? amount;

  const _BreakdownSheet({
    required this.structureId,
    required this.structureName,
    required this.isHourly,
    required this.amount,
  });

  @override
  State<_BreakdownSheet> createState() => _BreakdownSheetState();
}

class _BreakdownSheetState extends State<_BreakdownSheet> {
  final _amountController = TextEditingController();
  late bool _simulateHourly;

  @override
  void initState() {
    super.initState();
    _seedSimulator();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _seedSimulator() {
    _simulateHourly = widget.isHourly;
    final amount = widget.amount;
    _amountController.text = amount == null ? '' : salaryTypeAmountText(amount);
  }

  void _load() {
    if (!mounted) return;
    context.read<SalaryStructureAnalysisProvider>().fetchBreakdown(
      widget.structureId,
    );
  }

  void _simulate() {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      CustomToast.showToast(
        'Enter ${_simulateHourly ? 'an hourly rate' : 'a base salary'} '
        'greater than 0 to simulate',
        type: ToastType.warning,
      );
      return;
    }
    final text = salaryTypeAmountText(amount);
    context.read<SalaryStructureAnalysisProvider>().fetchBreakdown(
      widget.structureId,
      baseSalary: _simulateHourly ? null : text,
      hourlyRate: _simulateHourly ? text : null,
    );
  }

  void _reset() {
    setState(_seedSimulator);
    _load();
  }

  void _selectType(bool hourly) {
    if (hourly == _simulateHourly) return;
    // The two figures are not interchangeable (a month vs an hour).
    setState(() {
      _simulateHourly = hourly;
      _amountController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureAnalysisProvider>();
    final loading =
        provider.breakdownStatus == DataUiStatus.initial ||
        provider.breakdownStatus == DataUiStatus.loading;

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
                icon: Icons.calculate_outlined,
                title: 'Salary Breakdown · ${widget.structureName}',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    _simulator(loading),
                    const SizedBox(height: 16),
                    _result(provider, loading),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _simulator(bool loading) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Simulate a different salary',
      icon: Icons.tune_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Base Salary'),
                selected: !_simulateHourly,
                onSelected: (_) => _selectType(false),
              ),
              ChoiceChip(
                label: const Text('Hourly Rate'),
                selected: _simulateHourly,
                onSelected: (_) => _selectType(true),
              ),
            ],
          ),
          CustomTextFormField(
            controller: _amountController,
            label: _simulateHourly
                ? 'Hourly Rate (৳ / hour)'
                : 'Base Salary (৳ / month)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: loading ? null : _simulate,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Simulate'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: loading ? null : _reset,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reset'),
              ),
            ],
          ),
          Text(
            'The components are priced on the figure you enter. Nothing is '
            'saved.',
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  Widget _result(SalaryStructureAnalysisProvider provider, bool loading) {
    if (loading) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final response = provider.breakdown;
    if (provider.breakdownStatus == DataUiStatus.error || response == null) {
      return SalaryStructureSheetMessage(
        message: provider.breakdownError ?? 'Failed to calculate the breakdown',
        onRetry: _load,
      );
    }
    return SalaryBreakdownView(response: response);
  }
}

/// The figures and the allowance / deduction lines of a breakdown.
class SalaryBreakdownView extends StatelessWidget {
  final SalaryStructureBreakdownResponse response;

  const SalaryBreakdownView({super.key, required this.response});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final breakdown = response.breakdown;
    final totals = breakdown.totals;
    final hourly = breakdown.isHourly;
    final chipSize = theme.textTheme.labelLarge?.fontSize;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GenericChip(
              label: response.isCustom ? 'Simulated salary' : 'Structure pay',
              color: response.isCustom ? Colors.orange : AppTheme.primaryColor,
              fontSize: chipSize,
            ),
            if (response.companyName.isNotEmpty)
              Text(response.companyName, style: theme.textTheme.labelLarge),
          ],
        ),
        KpiGrid(
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.payments_outlined,
              label: hourly ? 'Monthly Pay' : 'Monthly Base Salary',
              value: formatSalaryTypeAmount(breakdown.monthlySalary),
              color: AppTheme.primaryColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.add_circle_outline_rounded,
              label: 'Total Allowances',
              value: '+${formatSalaryTypeAmount(totals.totalAllowances)}',
              color: Colors.green,
            ),
            AnalyticsKpiTile(
              icon: Icons.remove_circle_outline_rounded,
              label: 'Total Deductions',
              value: '-${formatSalaryTypeAmount(totals.totalDeductions)}',
              color: AppTheme.dangerColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Estimated Net Salary',
              value: formatSalaryTypeAmount(totals.netSalary),
              color: Colors.teal,
            ),
          ],
        ),
        if (hourly)
          Text(
            'Monthly pay is the hourly rate '
            '(${formatSalaryStructureAmount(breakdown.hourlyRate, hourly: true)}) '
            '× the company'
            's working hours.',
            style: theme.textTheme.labelLarge,
          ),
        SectionCard(
          title: 'Earnings & Allowances (${breakdown.allowances.length})',
          icon: Icons.add_circle_outline_rounded,
          titleColor: Colors.green,
          child: _Lines(
            lines: breakdown.allowances,
            empty: 'No active allowances in this structure.',
            sign: '+',
            color: Colors.green,
            footerLabel: 'Gross earnings (salary + allowances)',
            footerValue: formatSalaryTypeAmount(totals.grossSalary),
          ),
        ),
        SectionCard(
          title: 'Deductions (${breakdown.deductions.length})',
          icon: Icons.remove_circle_outline_rounded,
          titleColor: AppTheme.dangerColor,
          child: _Lines(
            lines: breakdown.deductions,
            empty: 'No active deductions in this structure.',
            sign: '-',
            color: AppTheme.dangerColor,
            footerLabel: 'Net take-home (gross − deductions)',
            footerValue: formatSalaryTypeAmount(totals.netSalary),
          ),
        ),
      ],
    );
  }
}

class _Lines extends StatelessWidget {
  final List<SalaryBreakdownLine> lines;
  final String empty;
  final String sign;
  final Color color;
  final String footerLabel;
  final String footerValue;

  const _Lines({
    required this.lines,
    required this.empty,
    required this.sign,
    required this.color,
    required this.footerLabel,
    required this.footerValue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (lines.isEmpty)
          Text(empty, style: theme.textTheme.bodySmall)
        else
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const Divider(height: 16),
            _Line(line: lines[i], sign: sign, color: color),
          ],
        const Divider(height: 24),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                footerLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              footerValue,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  final SalaryBreakdownLine line;
  final String sign;
  final Color color;

  const _Line({required this.line, required this.sign, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rate = line.isPercentage
        ? formatSalaryTypePercentage(line.rate)
        : formatSalaryTypeAmount(line.rate);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    line.name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (line.code.isNotEmpty)
                    GenericChip(
                      label: line.code,
                      color: color,
                      fontSize: theme.textTheme.labelMedium?.fontSize,
                    ),
                ],
              ),
              Text(
                [
                  line.isPercentage ? 'Percentage' : 'Fixed',
                  if (line.category != null && line.category!.isNotEmpty)
                    line.category!,
                  rate,
                ].join(' • '),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ),
        Text(
          '$sign${formatSalaryTypeAmount(line.amount)}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

// ── Validation ────────────────────────────────────────────────────────────────

/// Whether a structure is ready to use (`{pk}/validate/`, which needs the
/// `analysis` permission): errors block it, warnings are worth a look.
class SalaryStructureValidateModal extends StatelessWidget {
  final int structureId;
  final String structureName;

  const SalaryStructureValidateModal({
    super.key,
    required this.structureId,
    required this.structureName,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructureAnalysisProvider(
        repository: context.read<SalaryStructureRepository>(),
      ),
      child: _ValidateSheet(
        structureId: structureId,
        structureName: structureName,
      ),
    );
  }
}

class _ValidateSheet extends StatefulWidget {
  final int structureId;
  final String structureName;

  const _ValidateSheet({
    required this.structureId,
    required this.structureName,
  });

  @override
  State<_ValidateSheet> createState() => _ValidateSheetState();
}

class _ValidateSheetState extends State<_ValidateSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    if (!mounted) return;
    context.read<SalaryStructureAnalysisProvider>().validate(
      widget.structureId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureAnalysisProvider>();
    final loading =
        provider.validationStatus == DataUiStatus.initial ||
        provider.validationStatus == DataUiStatus.loading;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.verified_user_outlined,
              title: 'Validation · ${widget.structureName}',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverToBoxAdapter(child: _body(provider, loading)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(SalaryStructureAnalysisProvider provider, bool loading) {
    if (loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final result = provider.validation;
    if (provider.validationStatus == DataUiStatus.error || result == null) {
      return SalaryStructureSheetMessage(
        message: provider.validationError ?? 'Failed to validate the structure',
        onRetry: _load,
      );
    }
    return _ValidationResult(result: result, onRevalidate: _load);
  }
}

class _ValidationResult extends StatelessWidget {
  final SalaryStructureValidation result;
  final VoidCallback onRevalidate;

  const _ValidationResult({required this.result, required this.onRevalidate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = result.isValid ? Colors.green : AppTheme.dangerColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: color.withAlpha(24),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: color.withAlpha(90)),
            ),
          ),
          child: Row(
            spacing: 12,
            children: [
              Icon(
                result.isValid
                    ? Icons.check_circle_rounded
                    : Icons.error_rounded,
                color: color,
                size: 32,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.isValid
                          ? 'Salary structure is valid'
                          : 'Salary structure has errors',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      result.isValid
                          ? 'It satisfies the baseline calculation rules.'
                          : 'Resolve the errors below before using it.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (result.errors.isNotEmpty)
          _MessageList(
            title: 'Errors (${result.errors.length})',
            icon: Icons.cancel_outlined,
            color: AppTheme.dangerColor,
            messages: result.errors,
          ),
        if (result.warnings.isNotEmpty)
          _MessageList(
            title: 'Warnings (${result.warnings.length})',
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            messages: result.warnings,
          ),
        if (result.isValid && result.warnings.isEmpty)
          Text(
            'No errors or warnings. This structure is ready for assignment.',
            style: theme.textTheme.bodySmall,
          ),
        OutlinedButton.icon(
          onPressed: onRevalidate,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Re-validate'),
        ),
      ],
    );
  }
}

class _MessageList extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> messages;

  const _MessageList({
    required this.title,
    required this.icon,
    required this.color,
    required this.messages,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          title,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        for (final message in messages)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: ShapeDecoration(
              color: color.withAlpha(20),
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Icon(icon, size: 18, color: color),
                Expanded(
                  child: Text(message, style: theme.textTheme.bodySmall),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
