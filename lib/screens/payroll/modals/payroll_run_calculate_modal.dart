import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_utils.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

/// Configure Payroll Calculation: what the run includes and taxes, who gets a
/// rebate, and — in place of bare "include loans / advances" switches — the
/// recovery preview: every loan and advance the run will deduct, with a
/// per-employee loan skip. Opens on what the run was last calculated with and
/// pops the chosen [PayrollRunCalculationOptions].
class PayrollRunCalculateModal extends StatefulWidget {
  final PayrollRunDetail run;
  final bool isRecalculate;

  const PayrollRunCalculateModal({
    super.key,
    required this.run,
    this.isRecalculate = false,
  });

  @override
  State<PayrollRunCalculateModal> createState() =>
      _PayrollRunCalculateModalState();
}

class _PayrollRunCalculateModalState extends State<PayrollRunCalculateModal> {
  late final PayrollRunCalculationOptions _options =
      PayrollRunCalculationOptions.fromRun(widget.run);
  late final PayrollRunRepository _repository = context
      .read<PayrollRunRepository>();

  PayrollRecoveryPreview? _preview;
  bool _previewLoading = true;
  String? _previewError;

  List<PayrollRunRosterEmployee> _roster = const [];
  bool _rosterLoading = false;
  bool _rosterLoaded = false;
  late final PayrollLocalSearch _rebateSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );

  @override
  void dispose() {
    _rebateSearch.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPreview();
    if (_options.overrideRebateRequirement) _loadRoster();
  }

  /// Loaded once per opening: toggling a switch or a skip only changes what
  /// is counted, not what is due.
  Future<void> _loadPreview() async {
    setState(() {
      _previewLoading = true;
      _previewError = null;
    });
    try {
      final preview = await _repository.fetchRecoveryPreview(widget.run.id);
      if (!mounted) return;
      setState(() => _preview = preview);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _previewError = e.message ?? 'Unknown error');
    } catch (_) {
      if (!mounted) return;
      setState(() => _previewError = 'Network error');
    }
    if (mounted) setState(() => _previewLoading = false);
  }

  Future<void> _loadRoster() async {
    if (_rosterLoaded || _rosterLoading) return;
    setState(() => _rosterLoading = true);
    try {
      final roster = await _repository.fetchRosterEmployees(widget.run.id);
      if (!mounted) return;
      _roster = roster;
      _rosterLoaded = true;
    } catch (_) {
      // The list is gated on `mark-as-pay`; without it the rebate picker
      // offers only the employees the run already names.
    }
    if (mounted) setState(() => _rosterLoading = false);
  }

  void _toggleSkip(String employeeId) {
    setState(() {
      if (!_options.skipLoanEmployeeIds.remove(employeeId)) {
        _options.skipLoanEmployeeIds.add(employeeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget toggle(String label, bool value, void Function(bool) set) {
      return PayrollSwitchRow(
        label: label,
        value: value,
        onChanged: (v) => setState(() => set(v)),
      );
    }

    // People the run already names stay offered when the roster is withheld.
    final rebateItems = <PayrollCheckItem>[
      for (final e in _roster)
        (
          id: e.employeeId,
          name: e.fullName,
          subtitle: [
            e.employeeId,
            e.designation,
            if (e.department.isNotEmpty) '(${e.department})',
          ].where((s) => s.isNotEmpty).join(' '),
        ),
      if (_roster.isEmpty)
        for (final e in widget.run.rebateEmployees)
          (id: e.employeeId, name: e.name, subtitle: e.employeeId),
    ];

    return PayrollRunSheet(
      icon: Icons.calculate_outlined,
      title: 'Configure Payroll Calculation',
      children: [
        if (widget.isRecalculate) ...[
          const PayrollNote(
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            text:
                'Recalculating deletes and rebuilds every record of this run. '
                'Manual edits made on its records are lost.',
          ),
          const SizedBox(height: 8),
        ],
        toggle(
          'Include Overtime',
          _options.includeOvertime,
          (v) => _options.includeOvertime = v,
        ),
        toggle(
          'Include Bonuses',
          _options.includeBonuses,
          (v) => _options.includeBonuses = v,
        ),
        toggle(
          'Allowance Taxable',
          _options.allowanceTaxable,
          (v) => _options.allowanceTaxable = v,
        ),
        toggle(
          'Overtime Taxable',
          _options.overtimeTaxable,
          (v) => _options.overtimeTaxable = v,
        ),
        toggle(
          'Bonus Taxable',
          _options.bonusTaxable,
          (v) => _options.bonusTaxable = v,
        ),
        toggle('Override Rebate', _options.overrideRebateRequirement, (v) {
          _options.overrideRebateRequirement = v;
          if (v) {
            _loadRoster();
          } else {
            _options.rebateEmployeeIds.clear();
          }
        }),
        if (_options.overrideRebateRequirement) ...[
          const SizedBox(height: 8),
          payrollMultiSelect(
            label: 'Select Employees to Apply Rebate',
            loading: _rosterLoading,
            hint: 'Select employees…',
            searchHint: 'Search employees…',
            disabledHint: 'No employees found for verification.',
            enabled: _rosterLoading || rebateItems.isNotEmpty,
            items: rebateItems,
            selectedIds: _options.rebateEmployeeIds,
            localSearch: _rebateSearch,
            onChanged: (ids) => setState(() {
              _options.rebateEmployeeIds
                ..clear()
                ..addAll(ids);
            }),
          ),
        ],
        const SizedBox(height: 16),
        PayrollRecoveryPreviewPanel(
          preview: _preview,
          loading: _previewLoading,
          error: _previewError,
          onRetry: _loadPreview,
          includeLoans: _options.includeLoans,
          includeAdvances: _options.includeAdvances,
          onToggleLoans: (v) => setState(() => _options.includeLoans = v),
          onToggleAdvances: (v) => setState(() => _options.includeAdvances = v),
          skippedIds: _options.skipLoanEmployeeIds,
          onToggleSkip: _toggleSkip,
        ),
        const SizedBox(height: 20),
        PayrollSubmitButton(
          label: 'Run Calculation',
          icon: Icons.play_arrow_rounded,
          onPressed: () => Navigator.pop(context, _options),
        ),
      ],
    );
  }
}

enum _RecoveryTab { loans, advances, excluded }

/// What this payroll run is going to recover, before it runs. Each stream
/// (loans, salary advances) is a lane with its switch and the money behind
/// it; the list below names every agreement, grouped by employee, and a loan
/// can be skipped per employee right there.
class PayrollRecoveryPreviewPanel extends StatefulWidget {
  final PayrollRecoveryPreview? preview;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final bool includeLoans;
  final bool includeAdvances;
  final ValueChanged<bool> onToggleLoans;
  final ValueChanged<bool> onToggleAdvances;
  final Set<String> skippedIds;
  final ValueChanged<String> onToggleSkip;

  const PayrollRecoveryPreviewPanel({
    super.key,
    required this.preview,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.includeLoans,
    required this.includeAdvances,
    required this.onToggleLoans,
    required this.onToggleAdvances,
    required this.skippedIds,
    required this.onToggleSkip,
  });

  @override
  State<PayrollRecoveryPreviewPanel> createState() =>
      _PayrollRecoveryPreviewPanelState();
}

class _PayrollRecoveryPreviewPanelState
    extends State<PayrollRecoveryPreviewPanel> {
  final TextEditingController _search = TextEditingController();
  _RecoveryTab _tab = _RecoveryTab.loans;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.loading) {
      return const PayrollRunSection(
        icon: Icons.volunteer_activism_outlined,
        title: 'Recovery preview',
        child: Row(
          spacing: 10,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            Expanded(child: Text('Working out what this run will recover…')),
          ],
        ),
      );
    }

    final preview = widget.preview ?? const PayrollRecoveryPreview();
    final loanTotals = preview.loanTotals(widget.skippedIds);
    final advanceTotals = preview.advanceTotals;
    final excluded = preview.excludedByReason(
      includeLoans: widget.includeLoans,
      includeAdvances: widget.includeAdvances,
    );
    final excludedCount = excluded.values.fold<int>(0, (s, r) => s + r.length);
    final grandTotal =
        (widget.includeLoans
            ? loanTotals.installment + loanTotals.arrears
            : 0.0) +
        (widget.includeAdvances
            ? advanceTotals.installment + advanceTotals.arrears
            : 0.0);

    final tabs = <_RecoveryTab, String>{
      if (widget.includeLoans)
        _RecoveryTab.loans: 'Loans (${preview.loans.length})',
      if (widget.includeAdvances)
        _RecoveryTab.advances: 'Advances (${preview.advances.length})',
      if (excludedCount > 0)
        _RecoveryTab.excluded: 'Not included ($excludedCount)',
    };
    final active = tabs.containsKey(_tab)
        ? _tab
        : (tabs.isEmpty ? null : tabs.keys.first);

    final loanGroups = preview.loanGroups
        .where((g) => g.matches(_search.text))
        .toList();
    final advanceGroups = preview.advanceGroups
        .where((g) => g.matches(_search.text))
        .toList();

    return PayrollRunSection(
      icon: Icons.volunteer_activism_outlined,
      title: 'Recovery preview',
      trailing: widget.error == null
          ? Text(
              payrollMoney(grandTotal),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          if (widget.error != null)
            PayrollRunAlert(
              icon: Icons.warning_amber_rounded,
              color: AppTheme.dangerColor,
              title: "Couldn't load the recovery preview: ${widget.error}",
              trailing: TextButton(
                onPressed: widget.onRetry,
                child: const Text('Retry'),
              ),
            )
          else
            Text(
              '${preview.payPeriodName.isEmpty ? '' : '${preview.payPeriodName} · '}'
              '${preview.employeeCount} employees in this run',
              style: theme.textTheme.labelLarge,
            ),
          _RecoveryLane(
            title: 'Loans',
            icon: Icons.account_balance_wallet_outlined,
            color: AppTheme.primaryColor,
            enabled: widget.includeLoans,
            onToggle: widget.onToggleLoans,
            installment: loanTotals.installment,
            arrears: loanTotals.arrears,
            count: preview.loans.length,
            people: preview.loanGroups.length,
            skippedCount: loanTotals.skippedCount,
            skippedAmount: loanTotals.skippedAmount,
          ),
          _RecoveryLane(
            title: 'Salary Advances',
            icon: Icons.payments_outlined,
            color: Colors.cyan.shade700,
            enabled: widget.includeAdvances,
            onToggle: widget.onToggleAdvances,
            installment: advanceTotals.installment,
            arrears: advanceTotals.arrears,
            count: preview.advances.length,
            people: preview.advanceGroups.length,
          ),
          if (active != null) ...[
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<_RecoveryTab>(
                groupValue: active,
                children: {
                  for (final entry in tabs.entries)
                    entry.key: payrollSegment(context, entry.value),
                },
                onValueChanged: (value) {
                  if (value != null) setState(() => _tab = value);
                },
              ),
            ),
            if (active != _RecoveryTab.excluded)
              CustomTextFormField(
                controller: _search,
                isDense: true,
                hint: 'Search name, ID or department',
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                maxLines: 1,
                onChanged: (_) => setState(() {}),
              ),
            if (active == _RecoveryTab.loans)
              for (final group in loanGroups)
                _RecoveryEmployeeRow(
                  group: group,
                  color: AppTheme.primaryColor,
                  skipped: widget.skippedIds.contains(group.employeeId),
                  onToggleSkip: () => widget.onToggleSkip(group.employeeId),
                ),
            if (active == _RecoveryTab.advances)
              for (final group in advanceGroups)
                _RecoveryEmployeeRow(group: group, color: Colors.cyan.shade700),
            if ((active == _RecoveryTab.loans && loanGroups.isEmpty) ||
                (active == _RecoveryTab.advances && advanceGroups.isEmpty))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    _search.text.trim().isEmpty
                        ? 'Nothing due for this run.'
                        : 'No employee matches that search.',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ),
            if (active == _RecoveryTab.excluded)
              for (final entry in excluded.entries) ...[
                Text(
                  '${entry.key} (${entry.value.length})',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final row in entry.value)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.employeeName,
                              style: theme.textTheme.bodySmall,
                            ),
                            Text(
                              '${row.employeeId} · ${row.label} '
                              '#${row.recordId}',
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        payrollMoney(row.amount),
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
              ],
          ],
          const PayrollNote(
            icon: Icons.info_outline_rounded,
            text:
                "These are the amounts payroll will try to take. If an "
                "employee's net pay cannot cover every deduction, the "
                'shortfall carries into arrears for the next run. Advances '
                'and loans that are approved but not disbursed are never '
                'recovered.',
          ),
        ],
      ),
    );
  }
}

/// One recovery stream, its switch, and the money behind it.
class _RecoveryLane extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final double installment;
  final double arrears;
  final int count;
  final int people;
  final int skippedCount;
  final double skippedAmount;

  const _RecoveryLane({
    required this.title,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onToggle,
    required this.installment,
    required this.arrears,
    required this.count,
    required this.people,
    this.skippedCount = 0,
    this.skippedAmount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = installment + arrears;
    final tone = enabled ? color : Colors.grey;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 10),
      decoration: ShapeDecoration(
        color: tone.withAlpha(enabled ? 22 : 12),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: tone.withAlpha(110)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(icon, size: 20, color: tone),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '$count ${count == 1 ? 'agreement' : 'agreements'} · '
                      '$people ${people == 1 ? 'person' : 'people'}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              Semantics(
                label: 'Include $title',
                child: Switch.adaptive(value: enabled, onChanged: onToggle),
              ),
            ],
          ),
          Text(
            payrollMoney(total),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: tone,
              decoration: enabled ? null : TextDecoration.lineThrough,
            ),
          ),
          Text(
            enabled
                ? 'will be deducted in this run'
                : 'Off — nothing will be deducted',
            style: theme.textTheme.labelLarge,
          ),
          if (enabled && total > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (installment / total).clamp(0, 1).toDouble(),
                minHeight: 6,
                color: color,
                backgroundColor: Colors.orange,
              ),
            ),
            Text(
              'This period ${payrollMoney(installment)}'
              '${arrears > 0 ? '  ·  Arrears ${payrollMoney(arrears)}' : ''}',
              style: theme.textTheme.labelLarge,
            ),
          ],
          if (enabled && skippedCount > 0)
            GenericChip(
              label: '$skippedCount skipped · −${payrollMoney(skippedAmount)}',
              color: AppTheme.dangerColor,
              fontSize: theme.textTheme.labelLarge?.fontSize,
            ),
        ],
      ),
    );
  }
}

class _RecoveryEmployeeRow extends StatelessWidget {
  final PayrollRecoveryGroup group;
  final Color color;
  final bool skipped;
  final VoidCallback? onToggleSkip;

  const _RecoveryEmployeeRow({
    required this.group,
    required this.color,
    this.skipped = false,
    this.onToggleSkip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strike = skipped ? TextDecoration.lineThrough : null;
    return Opacity(
      opacity: skipped ? 0.6 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: color.withAlpha(30),
            child: Text(
              payrollInitials(group.employeeName),
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  group.employeeName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    decoration: strike,
                  ),
                ),
                Text(
                  '${group.employeeId}'
                  '${group.department.isEmpty ? '' : ' · ${group.department}'}',
                  style: theme.textTheme.labelLarge,
                ),
                for (final item in group.items)
                  Text(
                    '${item.label}  ${payrollMoney(item.installment)}'
                    '${item.arrears > 0 ? '  +${payrollMoney(item.arrears)} arrears' : ''}',
                    style: theme.textTheme.labelLarge,
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                payrollMoney(group.total),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  decoration: strike,
                ),
              ),
              if (onToggleSkip != null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: skipped ? AppTheme.dangerColor : null,
                  ),
                  onPressed: onToggleSkip,
                  icon: Icon(
                    skipped ? Icons.undo_rounded : Icons.skip_next_rounded,
                    size: 16,
                  ),
                  label: Text(skipped ? 'Skipped' : 'Skip'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
