import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/payroll_run_form_providers.dart';
import '../../../providers/payrollProviders/payroll_run_provider.dart';
import '../../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../attendance/widgets/analytics_kpi_tile.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_utils.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_employee_picker.dart';

void _warn(String message) =>
    CustomToast.showToast(message, type: ToastType.warning);

/// The chrome every form sheet of the feature shares.
class PayrollRunSheet extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;
  final bool shrinkWrap;

  const PayrollRunSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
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

// ── Pipeline ────────────────────────────────────────────────────────────────

/// The run's life as tiles — how many runs sit at each stage and what they are
/// worth, under the list's other filters. Tapping a stage filters the list to
/// it (again to clear); "All Runs" clears the stage filter.
class PayrollRunPipelineSheet extends StatelessWidget {
  const PayrollRunPipelineSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunProvider>();
    final summary = provider.summary ?? const PayrollRunStatusSummary();
    final active = provider.selectedStatus;

    return PayrollRunSheet(
      icon: Icons.account_tree_outlined,
      title: 'Payroll Pipeline',
      shrinkWrap: true,
      children: [
        if (provider.selectedCompany != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              provider.selectedCompany!.name,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        KpiGrid(
          baseRatio: 1.2,
          tiles: [
            for (final stage in payrollRunPipeline)
              AnalyticsKpiTile(
                icon: stage.icon,
                label: stage.label,
                value: '${summary.stage(stage.status).count}',
                detail: payrollMoney(summary.stage(stage.status).net),
                color: stage.color,
                showBorder: true,
                isSelected: active == stage.status,
                onTap: () {
                  provider.toggleStatus(stage.status);
                  Navigator.pop(context);
                },
              ),
            AnalyticsKpiTile(
              icon: Icons.layers_outlined,
              label: 'All Runs',
              value: '${summary.totalCount}',
              detail: '${payrollMoney(summary.totalNet)} net',
              color: Colors.blueGrey,
              showBorder: true,
              onTap: active == null
                  ? null
                  : () {
                      provider.selectStatus(null);
                      Navigator.pop(context);
                    },
            ),
          ],
        ),
        const SizedBox(height: 10),
        PayrollNote(
          icon: Icons.info_outline_rounded,
          text: active == null
              ? 'Tap a stage to show only the runs sitting at it.'
              : 'Showing only ${PayrollRunStatus.labelOf(active)} runs. Tap '
                    'the stage again, or All Runs, to clear.',
        ),
      ],
    );
  }
}

// ── Create ──────────────────────────────────────────────────────────────────

/// Create Payroll Run: the company (fixed to the list's), the locations, the
/// pay period, a name and notes — and who the run would cover, reviewed in the
/// include / exclude picker. Pops the create payload; the caller sends it.
class PayrollRunFormModal extends StatefulWidget {
  final int companyId;
  final String companyName;

  /// The pay period the form opens on (a run created from a period's page).
  final PayrollDisbursementPayPeriod? initialPayPeriod;

  const PayrollRunFormModal({
    super.key,
    required this.companyId,
    required this.companyName,
    this.initialPayPeriod,
  });

  @override
  State<PayrollRunFormModal> createState() => _PayrollRunFormModalState();
}

class _PayrollRunFormModalState extends State<PayrollRunFormModal> {
  late final PayrollRunScopeForm _form;
  late final TextEditingController _companyController;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _periodSearchController = TextEditingController();
  Timer? _locationDebounce;
  Timer? _periodDebounce;

  @override
  void initState() {
    super.initState();
    _companyController = TextEditingController(text: widget.companyName);
    _form = PayrollRunScopeForm(
      repository: context.read<PayrollRunRepository>(),
      companyId: widget.companyId,
    )..loadOptions();
    final preset = widget.initialPayPeriod;
    if (preset != null) _form.presetPayPeriod(preset);
    _periodSearchController.addListener(_onPeriodSearch);
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _periodDebounce?.cancel();
    _form.dispose();
    _companyController.dispose();
    _nameController.dispose();
    _notesController.dispose();
    _periodSearchController.dispose();
    super.dispose();
  }

  void _onPeriodSearch() {
    _periodDebounce?.cancel();
    _periodDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _form.searchPayPeriods(_periodSearchController.text);
    });
  }

  void _onLocationSearch(String value) {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _form.searchLocations(value);
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (_form.selectedLocationIds.isEmpty) {
      _warn('Please select at least one location');
      return;
    }
    if (_form.payPeriodId == null) {
      _warn('Please select a pay period');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a run name');
      return;
    }
    if (_form.selection.verifyLoading) {
      _warn('Employees are still being verified');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'company': widget.companyId,
      'location': _form.selectedLocationIds,
      'pay_period': _form.payPeriodId,
      'run_name': name,
      'notes': _notesController.text.trim(),
      'employees': _form.selection.includedEmployeeIds,
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _form,
      builder: (context, _) {
        final loading =
            _form.optionsStatus == DataUiStatus.initial ||
            _form.optionsStatus == DataUiStatus.loading;
        return PayrollRunSheet(
          icon: Icons.add_circle_outline_rounded,
          title: 'Create Payroll Run',
          children: [
            CustomTextFormField(
              controller: _companyController,
              label: 'Company',
              enabled: false,
            ),
            const SizedBox(height: 16),
            if (_form.optionsStatus == DataUiStatus.error) ...[
              PayrollNote(
                icon: Icons.error_outline_rounded,
                color: Colors.red,
                text: _form.optionsError ?? 'Failed to load the options',
              ),
              const SizedBox(height: 16),
            ],
            PayrollRunScopeFields(
              form: _form,
              loading: loading,
              periodSearchController: _periodSearchController,
              onLocationSearch: _onLocationSearch,
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              isRequired: true,
              controller: _nameController,
              label: 'Run Name',
              hint: 'e.g. Regular Payroll - July 2026',
              inputFormatters: [LengthLimitingTextInputFormatter(200)],
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _notesController,
              label: 'Notes',
              hint: 'Monthly payroll.',
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            PayrollRunSelectionSummary(selection: _form.selection),
            const SizedBox(height: 20),
            PayrollSubmitButton(
              label: 'Create Run',
              icon: Icons.check_rounded,
              onPressed: _form.selection.verifyLoading ? null : _submit,
            ),
          ],
        );
      },
    );
  }
}

/// The locations checklist and the pay period dropdown of a
/// [PayrollRunScopeForm], shared by Create Run and Simulate.
class PayrollRunScopeFields extends StatelessWidget {
  final PayrollRunScopeForm form;
  final bool loading;
  final TextEditingController periodSearchController;
  final ValueChanged<String> onLocationSearch;
  final bool enabled;

  const PayrollRunScopeFields({
    super.key,
    required this.form,
    required this.loading,
    required this.periodSearchController,
    required this.onLocationSearch,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    // A picked period stays in the list when a search replaces the options.
    final periods = List<PayrollDisbursementPayPeriod>.from(
      form.payPeriodOptions,
    );
    final picked = form.payPeriod;
    if (picked != null && !periods.any((p) => p.id == picked.id)) {
      periods.insert(0, picked);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        payrollMultiSelect(
          label: 'Locations',
          isRequired: true,
          enabled: enabled,
          loading: loading,
          hint: 'Select locations…',
          searchHint: 'Search locations…',
          items: [
            for (final l in form.locationOptions)
              (id: '${l.id}', name: l.name, subtitle: ''),
          ],
          selectedItems: [
            for (final l in form.selectedLocations)
              (id: '${l.id}', name: l.name, subtitle: ''),
          ],
          selectedIds: {for (final id in form.selectedLocationIds) '$id'},
          onChanged: (ids) => form.setSelectedLocationIds({
            for (final id in ids) int.parse(id),
          }),
          onSearch: onLocationSearch,
          hasMore: form.locationsHasMore,
          isLoadingMore: form.locationsLoadingMore,
          onLoadMore: form.loadMoreLocations,
        ),
        const SizedBox(height: 16),
        EntityFilterDropdown<PayrollDisbursementPayPeriod>(
          isRequired: true,
          enabled: enabled && !loading,
          isLoading: loading,
          label: 'Pay Period',
          icon: Icons.event_note_outlined,
          defaultValue: 'Select Pay Period',
          items: periods,
          displayText: payrollPeriodLabel,
          idOf: (p) => p.id,
          selectedId: form.payPeriodId,
          searchController: periodSearchController,
          hasMore: form.payPeriodsHasMore,
          isLoadingMore: form.payPeriodsLoadingMore,
          onLoadMore: form.loadMorePayPeriods,
          onChanged: (id) {
            form.selectPayPeriod(id as int?);
            periodSearchController.clear();
          },
        ),
      ],
    );
  }
}

// ── Edit ────────────────────────────────────────────────────────────────────

/// Edit Payroll Run: only the name and the notes change; the company, pay
/// period and locations are shown for reference. Pops `(runName, notes)`.
class PayrollRunEditModal extends StatefulWidget {
  final PayrollRunDetail run;

  const PayrollRunEditModal({super.key, required this.run});

  @override
  State<PayrollRunEditModal> createState() => _PayrollRunEditModalState();
}

class _PayrollRunEditModalState extends State<PayrollRunEditModal> {
  late final TextEditingController _company;
  late final TextEditingController _period;
  late final TextEditingController _locations;
  late final TextEditingController _name;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    final run = widget.run;
    _company = TextEditingController(text: run.companyName);
    _period = TextEditingController(text: run.payPeriodName);
    _locations = TextEditingController(text: run.locationNames.join(', '));
    _name = TextEditingController(text: run.runName);
    _notes = TextEditingController(text: run.notes);
  }

  @override
  void dispose() {
    for (final c in [_company, _period, _locations, _name, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _warn('Please enter a run name');
      return;
    }
    Navigator.pop(context, (runName: name, notes: _notes.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return PayrollRunSheet(
      icon: Icons.edit_note_rounded,
      title: 'Edit Payroll Run',
      children: [
        CustomTextFormField(
          controller: _company,
          label: 'Company',
          enabled: false,
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: _period,
          label: 'Pay Period',
          enabled: false,
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: _locations,
          label: 'Locations',
          enabled: false,
          maxLines: 3,
          minLines: 1,
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          isRequired: true,
          controller: _name,
          label: 'Run Name',
          hint: 'Enter payroll run name',
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
        ),
        const SizedBox(height: 16),
        CustomTextFormField(
          controller: _notes,
          label: 'Notes',
          hint: 'Enter any notes (optional)',
          minLines: 3,
          maxLines: 5,
        ),
        const SizedBox(height: 20),
        PayrollSubmitButton(
          label: 'Save Changes',
          icon: Icons.check_rounded,
          onPressed: _submit,
        ),
      ],
    );
  }
}

// ── Locations ───────────────────────────────────────────────────────────────

/// "Locations Covered": every location of a run, searchable past five.
class PayrollRunLocationsSheet extends StatefulWidget {
  final List<String> locations;

  const PayrollRunLocationsSheet({super.key, required this.locations});

  @override
  State<PayrollRunLocationsSheet> createState() =>
      _PayrollRunLocationsSheetState();
}

class _PayrollRunLocationsSheetState extends State<PayrollRunLocationsSheet> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final term = _search.text.trim().toLowerCase();
    final shown = [
      for (final name in widget.locations)
        if (term.isEmpty || name.toLowerCase().contains(term)) name,
    ];
    return PayrollRunSheet(
      icon: Icons.place_outlined,
      title: 'Locations Covered',
      shrinkWrap: true,
      children: [
        if (widget.locations.length > 5) ...[
          CustomTextFormField(
            controller: _search,
            isDense: true,
            hint: 'Search locations...',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            maxLines: 1,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No locations match your search.',
              style: theme.textTheme.labelLarge,
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final name in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                spacing: 10,
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: Colors.blue.withAlpha(30),
                    child: const Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: Colors.blue,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      name,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

// ── Export by pay period ────────────────────────────────────────────────────

/// Export Pay Period Summary: one report across the company's runs of a pay
/// period, as PDF (`export`) or Excel (`excel_export`).
class PayrollRunPayPeriodExportModal extends StatefulWidget {
  const PayrollRunPayPeriodExportModal({super.key});

  @override
  State<PayrollRunPayPeriodExportModal> createState() =>
      _PayrollRunPayPeriodExportModalState();
}

class _PayrollRunPayPeriodExportModalState
    extends State<PayrollRunPayPeriodExportModal> {
  final TextEditingController _periodSearch = TextEditingController();
  Timer? _debounce;
  int? _payPeriodId;
  bool _systemGenerated = false;

  @override
  void initState() {
    super.initState();
    _payPeriodId = context.read<PayrollRunProvider>().selectedPayPeriodId;
    _periodSearch.addListener(_onSearch);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodSearch.dispose();
    super.dispose();
  }

  void _onSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<PayrollRunProvider>().searchPayPeriods(_periodSearch.text);
    });
  }

  Future<void> _export(TaxExportFormat format) async {
    final id = _payPeriodId;
    if (id == null) {
      _warn('Please select a pay period');
      return;
    }
    final ok = await context.read<PayrollRunProvider>().exportPayPeriodSummary(
      payPeriodId: id,
      systemGenerated: _systemGenerated,
      format: format,
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollRunProvider>();
    final busy = provider.exportingFormat;
    final can = provider.permissions;

    Widget button(TaxExportFormat format, String label, IconData icon) {
      return Expanded(
        child: ElevatedButton.icon(
          onPressed: busy != null || _payPeriodId == null
              ? null
              : () => _export(format),
          icon: busy == format
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(icon),
          label: Text(label),
        ),
      );
    }

    return PayrollRunSheet(
      icon: Icons.event_available_outlined,
      title: 'Export Pay Period Summary',
      shrinkWrap: true,
      children: [
        const PayrollNote(
          icon: Icons.info_outline_rounded,
          color: Colors.blue,
          text:
              'Generate and download a summary report filtered by a specific '
              'pay period.',
        ),
        const SizedBox(height: 16),
        EntityFilterDropdown<PayrollDisbursementPayPeriod>(
          isRequired: true,
          enabled: busy == null,
          label: 'Pay Period',
          icon: Icons.event_note_outlined,
          defaultValue: 'Select Pay Period',
          items: provider.filterPayPeriods,
          displayText: payrollPeriodLabel,
          idOf: (p) => p.id,
          selectedId: _payPeriodId,
          searchController: _periodSearch,
          hasMore: provider.filterPayPeriodsHasMore,
          isLoadingMore: provider.filterPayPeriodsLoadingMore,
          onLoadMore: provider.loadMorePayPeriods,
          onChanged: (id) {
            setState(() => _payPeriodId = id as int?);
            _periodSearch.clear();
          },
        ),
        if (_payPeriodId == null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Please select a pay period to enable exporting.',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: Colors.orange.shade800),
            ),
          ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _systemGenerated,
          onChanged: busy != null
              ? null
              : (v) => setState(() => _systemGenerated = v ?? false),
          title: Text(
            'System Generated',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 12,
          children: [
            if (can.export)
              button(
                TaxExportFormat.pdf,
                'Export PDF',
                Icons.picture_as_pdf_outlined,
              ),
            if (can.excelExport)
              button(
                TaxExportFormat.excel,
                'Export Excel',
                Icons.table_view_outlined,
              ),
          ],
        ),
      ],
    );
  }
}
