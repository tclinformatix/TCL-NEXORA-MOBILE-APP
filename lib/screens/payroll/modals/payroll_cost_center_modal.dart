import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/payroll/payroll_cost_center_models.dart';
import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/payroll_cost_center_provider.dart';
import '../../../repositories/payrollRepositories/payroll_cost_center_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

/// Opens the Employee Cost Centres sheet for [companyId]. [onChanged] hears
/// about every write, so the caller can re-read its own warning.
Future<void> showPayrollCostCenterSheet(
  BuildContext context, {
  required int companyId,
  List<PayrollCoverageEmployee> extraEmployees = const [],
  VoidCallback? onChanged,
}) {
  return showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => PayrollCostCenterModal(
      companyId: companyId,
      extraEmployees: extraEmployees,
      onChanged: onChanged,
    ),
  );
}

/// Decide which cost centre each employee's payroll is charged to: assign the
/// ones that have none (which blocks a run from the ledger), and change or
/// remove the assignments already made.
class PayrollCostCenterModal extends StatefulWidget {
  final int companyId;
  final List<PayrollCoverageEmployee> extraEmployees;
  final VoidCallback? onChanged;

  const PayrollCostCenterModal({
    super.key,
    required this.companyId,
    this.extraEmployees = const [],
    this.onChanged,
  });

  @override
  State<PayrollCostCenterModal> createState() => _PayrollCostCenterModalState();
}

class _PayrollCostCenterModalState extends State<PayrollCostCenterModal> {
  late final PayrollCostCenterProvider _provider;
  final TextEditingController _search = TextEditingController();
  bool _showAssigned = false;
  String? _bulk;

  @override
  void initState() {
    super.initState();
    _provider = PayrollCostCenterProvider(
      repository: context.read<PayrollCostCenterRepository>(),
      companyId: widget.companyId,
      extraEmployees: widget.extraEmployees,
    )..loadUnassigned();
  }

  @override
  void dispose() {
    _provider.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final remaining = await _provider.submit();
    if (remaining == null || !mounted) return;
    widget.onChanged?.call();
    setState(() => _bulk = null);
    if (remaining == 0) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        final theme = Theme.of(context);
        return PayrollRunSheet(
          icon: Icons.account_tree_outlined,
          title: 'Employee Cost Centres',
          children: [
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: _showAssigned,
                children: {
                  false: payrollSegment(
                    context,
                    _provider.employees.isEmpty
                        ? 'Needs assignment'
                        : 'Needs assignment (${_provider.employees.length})',
                  ),
                  true: payrollSegment(context, 'Assigned'),
                },
                onValueChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _showAssigned = value;
                    _search.clear();
                  });
                  if (value) _provider.ensureAssignments();
                },
              ),
            ),
            const SizedBox(height: 12),
            if (_showAssigned) ..._assigned(theme) else ..._unassigned(theme),
          ],
        );
      },
    );
  }

  Widget _busy(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      spacing: 10,
      children: [
        const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        Text(text, style: theme.textTheme.labelLarge),
      ],
    ),
  );

  Widget _searchField(String hint) => CustomTextFormField(
    controller: _search,
    isDense: true,
    hint: hint,
    prefixIcon: const Icon(Icons.search_rounded, size: 18),
    maxLines: 1,
    onChanged: (_) => setState(() {}),
  );

  List<Widget> _unassigned(ThemeData theme) {
    if (_provider.isLoading) return [_busy(theme, 'Checking employees…')];
    if (_provider.loadError != null) {
      return [
        PayrollNote(
          icon: Icons.error_outline_rounded,
          color: AppTheme.dangerColor,
          text: _provider.loadError!,
        ),
      ];
    }
    if (_provider.employees.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            spacing: 8,
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                size: 48,
                color: Colors.green,
              ),
              Text(
                'Every employee has a cost centre. Nothing to assign.',
                style: theme.textTheme.labelLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ];
    }

    final shown = _provider.filteredEmployees(_search.text);
    final chosen = _provider.chosenCount;
    final noCentres = _provider.costCenters.isEmpty;
    return [
      Text(
        "Payroll is charged to the cost centre of each employee's payroll "
        'location (salary location, else working location). These employees '
        'have no cost centre there, so their payroll cannot be posted to the '
        'ledger. Pick one for each — it is used only while that location has '
        'none, and you can change it on the Assigned tab later.',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      _searchField('Search employee, id or location…'),
      const SizedBox(height: 10),
      EntityFilterDropdown<PayrollCostCenter>(
        isDense: true,
        enabled: !noCentres,
        label: 'Apply one cost centre to all shown',
        icon: Icons.done_all_rounded,
        defaultValue: 'Choose a cost centre…',
        items: _provider.costCenters,
        displayText: (c) => c.label,
        idOf: (c) => c.id,
        selectedId: _bulk,
        onChanged: (id) {
          setState(() => _bulk = id as String?);
          if (id != null) _provider.applyToAll(id as String, shown);
        },
      ),
      const SizedBox(height: 6),
      Align(
        alignment: Alignment.centerRight,
        child: Text(
          '$chosen of ${_provider.employees.length} chosen',
          style: theme.textTheme.labelLarge,
        ),
      ),
      if (noCentres) ...[
        const SizedBox(height: 8),
        const PayrollNote(
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
          text:
              'This company has no active cost centres. Create one under '
              'Accounting > Cost Centers before assigning.',
        ),
      ],
      const SizedBox(height: 8),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            'No employees match that search.',
            style: theme.textTheme.labelLarge,
            textAlign: TextAlign.center,
          ),
        ),
      for (final employee in shown)
        _Row(
          title: employee.employeeId,
          name: employee.employeeName,
          detail: [
            employee.department,
            employee.locationName,
          ].where((s) => s.isNotEmpty).join(' · '),
          badge: employee.why,
          child: EntityFilterDropdown<PayrollCostCenter>(
            isDense: true,
            isRequired: true,
            enabled: !noCentres,
            label: 'Cost Centre',
            defaultValue: 'Select a cost centre…',
            items: _provider.costCenters,
            displayText: (c) => c.label,
            idOf: (c) => c.id,
            selectedId: _provider.selectionOf(employee.employeeId),
            onChanged: (id) =>
                _provider.select(employee.employeeId, id as String?),
          ),
        ),
      const SizedBox(height: 16),
      PayrollSubmitButton(
        label: chosen > 0 ? 'Assign $chosen Employee(s)' : 'Assign',
        icon: Icons.link_rounded,
        busy: _provider.isSubmitting,
        onPressed: chosen > 0 ? _submit : null,
      ),
    ];
  }

  List<Widget> _assigned(ThemeData theme) {
    final rows = _provider.filteredAssignments(_search.text);
    return [
      Text(
        'Employees with a cost centre assigned directly. Payroll is always '
        "charged to the cost centre of the employee's payroll location; an "
        'assignment here is used only when that location has no active cost '
        'centre.',
        style: theme.textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      _searchField('Search employee or cost centre…'),
      const SizedBox(height: 8),
      if (_provider.assignmentsLoading && _provider.assignments.isEmpty)
        _busy(theme, 'Loading assignments…')
      else if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Text(
            'No assignments yet. Employees resolve from their payroll '
            'location.',
            style: theme.textTheme.labelLarge,
            textAlign: TextAlign.center,
          ),
        ),
      for (final row in rows)
        _Row(
          title: row.employeeId,
          name: row.employeeName,
          detail: row.reasonDisplay,
          trailing: _provider.savingId == row.id
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: 'Remove this assignment',
                  onPressed: _provider.savingId != null
                      ? null
                      : () async {
                          final remaining = await _provider.removeAssignment(
                            row,
                          );
                          if (remaining != null) widget.onChanged?.call();
                        },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppTheme.dangerColor,
                  ),
                ),
          child: EntityFilterDropdown<PayrollCostCenter>(
            isDense: true,
            enabled:
                _provider.savingId == null && _provider.costCenters.isNotEmpty,
            label: 'Cost Centre',
            defaultValue: row.costCenterName.isEmpty
                ? 'Select a cost centre…'
                : row.costCenterName,
            items: _provider.costCenters,
            displayText: (c) => c.label,
            idOf: (c) => c.id,
            selectedId: row.costCenterId,
            onChanged: (id) async {
              final ok = await _provider.changeAssignment(row, id as String?);
              if (ok) widget.onChanged?.call();
            },
          ),
        ),
      const SizedBox(height: 16),
      PayrollSubmitButton(
        label: 'Done',
        icon: Icons.check_rounded,
        onPressed: () => Navigator.pop(context),
      ),
    ];
  }
}

/// One employee with a cost-centre dropdown under them.
class _Row extends StatelessWidget {
  final String title;
  final String name;
  final String detail;
  final String? badge;
  final Widget? trailing;
  final Widget child;

  const _Row({
    required this.title,
    required this.name,
    required this.detail,
    required this.child,
    this.badge,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      name.isEmpty ? title : '$title · $name',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Text(detail, style: theme.textTheme.labelLarge),
                    if (badge != null && badge!.isNotEmpty)
                      GenericChip(
                        label: badge!,
                        color: Colors.orange.shade800,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          child,
        ],
      ),
    );
  }
}
