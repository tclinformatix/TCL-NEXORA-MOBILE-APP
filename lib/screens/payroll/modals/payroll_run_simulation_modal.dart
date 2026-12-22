import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_run_simulation_models.dart';
import '../../../providers/payrollProviders/payroll_run_form_providers.dart';
import '../../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_employee_picker.dart';
import 'payroll_run_modals.dart';
import 'payroll_run_simulation_result.dart';

/// Simulate a payroll run: pick a pay period, locations and employees the way
/// Create Run does, and see what each employee would be paid — without
/// creating a run or a record. A result worth keeping can be saved under a
/// name and reopened from the History view.
class PayrollRunSimulationModal extends StatefulWidget {
  final int companyId;
  final String companyName;

  const PayrollRunSimulationModal({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  State<PayrollRunSimulationModal> createState() =>
      _PayrollRunSimulationModalState();
}

class _PayrollRunSimulationModalState extends State<PayrollRunSimulationModal> {
  late final PayrollRunSimulationProvider _provider;
  late final TextEditingController _company;
  final TextEditingController _periodSearch = TextEditingController();
  final TextEditingController _historyPeriodSearch = TextEditingController();
  final TextEditingController _historySearch = TextEditingController();
  final TextEditingController _saveName = TextEditingController();
  final TextEditingController _saveNotes = TextEditingController();
  late final PayrollLocalSearch _rebateSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );
  Timer? _locationDebounce;
  Timer? _periodDebounce;
  Timer? _historyDebounce;
  bool _showHistory = false;

  /// On the result's heading, to bring the result into view once it is ready.
  final GlobalKey _resultKey = GlobalKey();
  bool _wasSimulating = false;

  @override
  void initState() {
    super.initState();
    _company = TextEditingController(text: widget.companyName);
    _provider = PayrollRunSimulationProvider(
      repository: context.read<PayrollRunRepository>(),
      companyId: widget.companyId,
    )..open();
    _provider.addListener(_onProviderChanged);
    _periodSearch.addListener(_onPeriodSearch);
  }

  /// When a simulation finishes with a result, scrolls the sheet to it — the
  /// result sits below the whole form, out of sight of the Run button.
  void _onProviderChanged() {
    final finished = _wasSimulating && !_provider.isSimulating;
    _wasSimulating = _provider.isSimulating;
    if (!finished ||
        _provider.result == null ||
        _provider.simulateError != null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _resultKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _periodDebounce?.cancel();
    _historyDebounce?.cancel();
    _provider.removeListener(_onProviderChanged);
    _provider.dispose();
    _rebateSearch.dispose();
    for (final c in [
      _company,
      _periodSearch,
      _historyPeriodSearch,
      _historySearch,
      _saveName,
      _saveNotes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onPeriodSearch() {
    _periodDebounce?.cancel();
    _periodDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _provider.form.searchPayPeriods(_periodSearch.text);
    });
  }

  void _onLocationSearch(String value) {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _provider.form.searchLocations(value);
    });
  }

  void _onHistorySearch(String value) {
    _historyDebounce?.cancel();
    _historyDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _provider.searchHistory(value);
    });
  }

  Future<void> _save() async {
    final ok = await _provider.save(
      name: _saveName.text,
      notes: _saveNotes.text,
    );
    if (ok && mounted) {
      _saveName.clear();
      _saveNotes.clear();
    }
  }

  void _confirmDelete({required int id, required String name}) {
    var busy = false;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Simulation',
        subtitle:
            'Delete the saved simulation "$name"? This only removes the saved '
            'preview; no payroll is affected.',
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await _provider.deleteSaved(id);
          if (dialogContext.mounted) Navigator.pop(dialogContext);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        return PayrollRunSheet(
          icon: Icons.science_outlined,
          title: 'Simulate Payroll',
          children: [
            SizedBox(
              width: double.infinity,
              child: CupertinoSlidingSegmentedControl<bool>(
                groupValue: _showHistory,
                children: {
                  false: payrollSegment(context, 'Simulate'),
                  true: payrollSegment(context, 'History'),
                },
                onValueChanged: (value) {
                  if (value == null) return;
                  setState(() => _showHistory = value);
                  if (value) _provider.ensureHistory();
                },
              ),
            ),
            const SizedBox(height: 12),
            if (_showHistory) ..._history(context) else ..._simulate(context),
          ],
        );
      },
    );
  }

  // ── Simulate ──────────────────────────────────────────────────────────────

  List<Widget> _simulate(BuildContext context) {
    final theme = Theme.of(context);
    final form = _provider.form;
    final options = _provider.options;
    final busy = _provider.isSimulating;
    final loading =
        form.optionsStatus == DataUiStatus.initial ||
        form.optionsStatus == DataUiStatus.loading;
    final result = _provider.result;
    final included = form.selection.allIncluded;

    Widget toggle(String label, bool value, void Function(bool) set) {
      return PayrollSwitchRow(
        label: label,
        value: value,
        onChanged: busy ? null : (v) => _provider.setOption((_) => set(v)),
      );
    }

    return [
      const PayrollNote(
        icon: Icons.verified_user_outlined,
        color: Colors.blue,
        text:
            'A simulation runs the real payroll calculation but creates no '
            'payroll run and no payroll record. Only saving it keeps a copy, '
            'here, for viewing later.',
      ),
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _company,
        label: 'Company',
        enabled: false,
      ),
      const SizedBox(height: 16),
      PayrollRunScopeFields(
        form: form,
        loading: loading,
        enabled: !busy,
        periodSearchController: _periodSearch,
        onLocationSearch: _onLocationSearch,
      ),
      const SizedBox(height: 16),
      Text(
        'Calculation Options',
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      toggle(
        'Include Overtime',
        options.includeOvertime,
        (v) => options.includeOvertime = v,
      ),
      toggle(
        'Include Bonuses',
        options.includeBonuses,
        (v) => options.includeBonuses = v,
      ),
      toggle(
        'Include Loans',
        options.includeLoans,
        (v) => options.includeLoans = v,
      ),
      toggle(
        'Include Advances',
        options.includeAdvances,
        (v) => options.includeAdvances = v,
      ),
      toggle(
        'Allowance Taxable',
        options.allowanceTaxable,
        (v) => options.allowanceTaxable = v,
      ),
      toggle(
        'Overtime Taxable',
        options.overtimeTaxable,
        (v) => options.overtimeTaxable = v,
      ),
      toggle(
        'Bonus Taxable',
        options.bonusTaxable,
        (v) => options.bonusTaxable = v,
      ),
      toggle(
        'Override Rebate',
        options.overrideRebateRequirement,
        (v) => options.overrideRebateRequirement = v,
      ),
      if (options.overrideRebateRequirement) ...[
        const SizedBox(height: 8),
        payrollMultiSelect(
          label: 'Apply Rebate For',
          enabled: !busy && included.isNotEmpty,
          hint: 'Select employees…',
          searchHint: 'Search included employees…',
          disabledHint: 'Select locations and a pay period first.',
          localSearch: _rebateSearch,
          items: [
            for (final e in included)
              (
                id: e.employeeId,
                name: e.fullName,
                subtitle: [
                  e.employeeId,
                  e.designation,
                  e.department,
                ].where((s) => s.isNotEmpty).join(' · '),
              ),
          ],
          selectedIds: options.rebateEmployeeIds,
          onChanged: _provider.setRebateEmployees,
        ),
      ],
      const SizedBox(height: 16),
      PayrollRunSelectionSummary(selection: form.selection),
      if (_provider.simulateError != null) ...[
        const SizedBox(height: 12),
        PayrollNote(
          icon: Icons.error_outline_rounded,
          color: AppTheme.dangerColor,
          text: _provider.simulateError!,
        ),
      ],
      const SizedBox(height: 16),
      PayrollSubmitButton(
        label: busy
            ? 'Calculating ${_provider.employeeCount} employee(s)...'
            : (result != null && !_provider.isStale
                  ? 'Run Again'
                  : 'Run Simulation'),
        icon: Icons.play_circle_outline_rounded,
        busy: busy,
        onPressed: _provider.canSimulate ? _provider.simulate : null,
      ),
      if (!busy && result != null) ...[
        const SizedBox(height: 20),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(
          'Simulation Result',
          key: _resultKey,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (result.scope.isNotEmpty)
          Text(result.scope, style: theme.textTheme.labelLarge),
        const SizedBox(height: 10),
        if (_provider.savedName.isNotEmpty)
          GenericChip(
            label: 'Saved as “${_provider.savedName}”',
            color: Colors.green,
            fontSize: theme.textTheme.labelLarge?.fontSize,
          )
        else ...[
          CustomTextFormField(
            controller: _saveName,
            isDense: true,
            enabled: !_provider.isStale,
            hint: 'Name, e.g. Jan — before increments',
            inputFormatters: [LengthLimitingTextInputFormatter(100)],
            maxLines: 1,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          CustomTextFormField(
            controller: _saveNotes,
            isDense: true,
            enabled: !_provider.isStale,
            hint: 'Notes (optional)',
            maxLines: 1,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed:
                  _provider.isStale ||
                      _provider.isSaving ||
                      _saveName.text.trim().isEmpty
                  ? null
                  : _save,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(_provider.isSaving ? 'Saving...' : 'Save Simulation'),
            ),
          ),
        ],
        if (_provider.isStale) ...[
          const SizedBox(height: 8),
          const PayrollNote(
            icon: Icons.warning_amber_rounded,
            color: Colors.orange,
            text:
                'The selection or options changed after this simulation. Run '
                'it again to see and save figures for the current selection.',
          ),
        ],
        const SizedBox(height: 12),
        PayrollSimulationResultView(result: result),
      ],
    ];
  }

  // ── History ───────────────────────────────────────────────────────────────

  List<Widget> _history(BuildContext context) {
    final theme = Theme.of(context);
    if (_provider.viewingLoading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final viewing = _provider.viewing;
    if (viewing != null) {
      return [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _provider.closeSaved,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Back to saved simulations'),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    viewing.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    [
                      viewing.scope,
                      'saved ${payrollDate(viewing.createdAt)}'
                          '${viewing.createdBy.isEmpty ? '' : ' by ${viewing.createdBy}'}',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: theme.textTheme.labelLarge,
                  ),
                  if (viewing.notes.isNotEmpty)
                    Text(viewing.notes, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (viewing.id != null)
              IconButton(
                tooltip: 'Delete',
                onPressed: () =>
                    _confirmDelete(id: viewing.id!, name: viewing.name),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.dangerColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const PayrollNote(
          icon: Icons.history_rounded,
          text:
              'Figures as calculated when this simulation was saved. Later '
              'changes to salaries, attendance or loans are not reflected.',
        ),
        const SizedBox(height: 12),
        PayrollSimulationResultView(result: viewing),
      ];
    }

    final rows = _provider.history;
    return [
      CustomTextFormField(
        controller: _historySearch,
        isDense: true,
        hint: 'Search by name or notes...',
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        maxLines: 1,
        onChanged: (v) => _onHistorySearch(v ?? ''),
      ),
      const SizedBox(height: 10),
      EntityFilterDropdown<PayrollDisbursementPayPeriod>(
        isDense: true,
        label: 'Pay Period',
        icon: Icons.event_note_outlined,
        defaultValue: 'All Pay Periods',
        items: _provider.form.payPeriodOptions,
        displayText: payrollPeriodLabel,
        idOf: (p) => p.id,
        selectedId: _provider.historyPayPeriodId,
        searchController: _historyPeriodSearch,
        filterLocally: true,
        onChanged: (id) => _provider.filterHistoryByPayPeriod(id as int?),
      ),
      const SizedBox(height: 8),
      if (_provider.historyLoading && rows.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            'No saved simulations'
            '${_provider.historyFiltered ? ' match these filters' : ' yet'}.',
            style: theme.textTheme.labelLarge,
            textAlign: TextAlign.center,
          ),
        ),
      for (final row in rows) _historyTile(theme, row),
      if (_provider.historyPages > 1)
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton(
              tooltip: 'Previous page',
              onPressed: _provider.historyPage <= 1
                  ? null
                  : () => _provider.goToHistoryPage(_provider.historyPage - 1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Text(
              'Page ${_provider.historyPage} of ${_provider.historyPages}',
              style: theme.textTheme.labelLarge,
            ),
            IconButton(
              tooltip: 'Next page',
              onPressed: _provider.historyPage >= _provider.historyPages
                  ? null
                  : () => _provider.goToHistoryPage(_provider.historyPage + 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
    ];
  }

  Widget _historyTile(ThemeData theme, PayrollSimulationRow row) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: () => _provider.openSaved(row.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 2, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      row.name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (row.notes.isNotEmpty)
                      Text(row.notes, style: theme.textTheme.labelLarge),
                    Text(
                      [
                        row.payPeriodName,
                        row.locationNames,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      style: theme.textTheme.labelLarge,
                    ),
                    Text(
                      '${row.totalEmployees} employees · '
                      'Net ${payrollMoney(row.totalNetPay)}'
                      '${row.errorCount > 0 ? ' · ${row.errorCount} failed' : ''}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${payrollDate(row.createdAt)}'
                      '${row.createdBy.isEmpty ? '' : ' · ${row.createdBy}'}',
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => _confirmDelete(id: row.id, name: row.name),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.dangerColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
