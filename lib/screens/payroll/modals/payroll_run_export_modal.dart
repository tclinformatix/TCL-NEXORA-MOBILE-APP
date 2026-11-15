import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

/// Export Payroll Data: one of the run's five reports as PDF or Excel.
///
/// The payroll report needs locations and offers their employees (everyone
/// ticked by default — the sheet tracks who was *un*ticked, so a location
/// ticked later brings its people in ticked); the location and tax reports
/// take locations optionally; the comparison takes the other runs.
///
/// [provider] is passed in: the run page's provider is route-scoped and a
/// sheet is built above the page.
class PayrollRunExportModal extends StatefulWidget {
  final PayrollRunDetailsProvider provider;
  final TaxExportFormat format;

  const PayrollRunExportModal({
    super.key,
    required this.provider,
    required this.format,
  });

  @override
  State<PayrollRunExportModal> createState() => _PayrollRunExportModalState();
}

class _PayrollRunExportModalState extends State<PayrollRunExportModal> {
  late final PayrollRunRepository _repository = context
      .read<PayrollRunRepository>();
  late final PayrollRunDetail _run = widget.provider.details!;

  PayrollRunExportType _type = PayrollRunExportType.payroll;
  bool _systemGenerated = false;
  bool _includeZeroTax = false;
  final Set<String> _locationIds = {};
  final Set<String> _excludedEmployees = {};
  final Set<String> _compareRunIds = {};

  List<PayrollRunRosterEmployee> _roster = const [];
  bool _rosterLoading = false;
  bool _rosterLoaded = false;
  List<PayrollRunOption> _compareRuns = const [];
  bool _compareLoading = false;
  bool _compareLoaded = false;
  late final PayrollLocalSearch _compareSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );
  late final PayrollLocalSearch _locationSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );
  late final PayrollLocalSearch _employeeSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _loadRoster();
  }

  @override
  void dispose() {
    _compareSearch.dispose();
    _locationSearch.dispose();
    _employeeSearch.dispose();
    super.dispose();
  }

  Future<void> _loadRoster() async {
    if (_rosterLoaded || _rosterLoading) return;
    setState(() => _rosterLoading = true);
    try {
      _roster = await _repository.fetchRosterEmployees(_run.id);
      _rosterLoaded = true;
    } catch (_) {
      // Withheld without `mark-as-pay`: the export then covers everyone at the
      // ticked locations.
      _roster = const [];
    }
    if (mounted) setState(() => _rosterLoading = false);
  }

  Future<void> _loadCompareRuns() async {
    final companyId = _run.companyId;
    if (_compareLoaded || _compareLoading || companyId == null) return;
    setState(() => _compareLoading = true);
    try {
      final runs = <PayrollRunOption>[];
      Map<String, dynamic>? next;
      // The list is paged; a comparison wants to choose among all of them.
      for (var page = 0; page < 10; page++) {
        final scoped = await _repository.fetchScopedUtils(
          companyId: companyId,
          payrollRun: true,
          pageParams: next,
        );
        final list = scoped.runs;
        if (list == null) break;
        runs.addAll(list.results);
        next = list.nextPageQueryParams;
        if (!list.hasMore || next == null) break;
      }
      _compareRuns = [
        for (final r in runs)
          if (r.id != _run.id) r,
      ];
      _compareLoaded = true;
    } catch (_) {
      CustomToast.showToast(
        'Failed to load payroll runs for comparison',
        type: ToastType.error,
      );
    }
    if (mounted) setState(() => _compareLoading = false);
  }

  /// Employees of the ticked locations only.
  List<PayrollRunRosterEmployee> get _locationEmployees => [
    for (final e in _roster)
      if (_locationIds.contains('${e.locationId}')) e,
  ];

  List<String> get _selectedEmployeeIds => [
    for (final e in _locationEmployees)
      if (!_excludedEmployees.contains(e.employeeId)) e.employeeId,
  ];

  String? get _blocker {
    switch (_type) {
      case PayrollRunExportType.payroll:
        if (_locationIds.isEmpty) return 'Please select at least one location';
        if (_rosterLoading) return 'Employees are still loading';
        if (_locationEmployees.isNotEmpty && _selectedEmployeeIds.isEmpty) {
          return 'Please select at least one employee';
        }
      case PayrollRunExportType.compare:
        if (_compareRunIds.isEmpty) {
          return 'Please select payroll runs to compare';
        }
      default:
    }
    return null;
  }

  Future<void> _export() async {
    final blocker = _blocker;
    if (blocker != null) {
      CustomToast.showToast(blocker, type: ToastType.warning);
      return;
    }
    final everyone = _locationEmployees;
    final selected = _selectedEmployeeIds;
    final unselected = [
      for (final e in everyone)
        if (_excludedEmployees.contains(e.employeeId)) e.employeeId,
    ];
    // Only when some are unticked; the shorter list keeps the URL short.
    final narrow = selected.length < everyone.length;
    final sendSelected = narrow && selected.length <= unselected.length;

    final file = await widget.provider.exportRun(
      type: _type,
      format: widget.format,
      systemGenerated: _systemGenerated,
      locationIds: [for (final id in _locationIds) int.parse(id)],
      employeeIds: sendSelected ? selected : const [],
      excludeEmployeeIds: narrow && !sendSelected ? unselected : const [],
      includeZeroTax: _includeZeroTax,
      compareRunIds: [for (final id in _compareRunIds) int.parse(id)],
    );
    if (file != null && mounted) Navigator.pop(context);
  }

  void _replace(Set<String> set, Set<String> next) => setState(() {
    set
      ..clear()
      ..addAll(next);
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final excel = widget.format == TaxExportFormat.excel;
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final busy = widget.provider.isExporting;
        final employees = _locationEmployees;
        final selected = _selectedEmployeeIds;
        return PayrollRunSheet(
          icon: Icons.download_outlined,
          title: 'Export Payroll Data',
          children: [
            Text(
              'Payroll Run: ${_run.runName}',
              style: theme.textTheme.labelLarge,
            ),
            Text(
              'Company: ${_run.companyName}',
              style: theme.textTheme.labelLarge,
            ),
            if (widget.provider.permissions.exportSystemGenerated)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _systemGenerated,
                onChanged: busy
                    ? null
                    : (v) => setState(() => _systemGenerated = v ?? false),
                title: Text(
                  'Use System Generated Records',
                  style: theme.textTheme.bodySmall,
                ),
                subtitle: Text(
                  'Export system-generated payroll records instead of regular '
                  'records',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            const SizedBox(height: 12),
            EntityFilterDropdown<PayrollRunExportType>(
              isRequired: true,
              enabled: !busy,
              label: 'Export Type',
              icon: Icons.description_outlined,
              defaultValue: 'Select Export Type',
              items: PayrollRunExportType.values,
              displayText: (t) => t.label,
              idOf: (t) => t,
              selectedId: _type,
              onChanged: (value) {
                setState(
                  () => _type =
                      value as PayrollRunExportType? ??
                      PayrollRunExportType.payroll,
                );
                if (_type == PayrollRunExportType.compare) _loadCompareRuns();
              },
            ),
            const SizedBox(height: 4),
            Text(_type.description, style: theme.textTheme.labelLarge),
            const SizedBox(height: 16),
            if (_type == PayrollRunExportType.compare) ...[
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _run.runName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${_run.payPeriodName} • ${_run.companyName}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                  GenericChip(
                    label: 'Base Run',
                    color: theme.colorScheme.primary,
                    fontSize: theme.textTheme.labelLarge?.fontSize,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              payrollMultiSelect(
                label: 'Select Payroll Runs to Compare',
                isRequired: true,
                enabled: !busy && (_compareLoading || _compareRuns.isNotEmpty),
                loading: _compareLoading,
                hint: 'Select payroll runs…',
                searchHint: 'Search payroll runs…',
                disabledHint: 'No other payroll run to compare with',
                localSearch: _compareSearch,
                items: [
                  for (final r in _compareRuns)
                    (
                      id: '${r.id}',
                      name: r.runName,
                      subtitle: r.payPeriodName.isEmpty
                          ? 'N/A'
                          : r.payPeriodName,
                    ),
                ],
                selectedIds: _compareRunIds,
                onChanged: (ids) => _replace(_compareRunIds, ids),
              ),
            ],
            if (_type == PayrollRunExportType.tax)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _includeZeroTax,
                onChanged: busy
                    ? null
                    : (v) => setState(() => _includeZeroTax = v ?? false),
                title: Text(
                  'Include Zero Tax Employees',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (_type.takesLocations) ...[
              payrollMultiSelect(
                label: _type == PayrollRunExportType.payroll
                    ? 'Locations'
                    : 'Locations (Optional)',
                isRequired: _type == PayrollRunExportType.payroll,
                enabled: !busy && _run.locations.isNotEmpty,
                hint: 'Select locations…',
                searchHint: 'Search locations…',
                disabledHint: 'This run has no locations',
                localSearch: _locationSearch,
                items: [
                  for (final l in _run.locations)
                    (id: '${l.id}', name: l.name, subtitle: ''),
                ],
                selectedIds: _locationIds,
                onChanged: (ids) => _replace(_locationIds, ids),
              ),
              if (_type != PayrollRunExportType.payroll && _locationIds.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Leave empty to include all locations',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
            ],
            if (_type == PayrollRunExportType.payroll &&
                (_rosterLoading || _roster.isNotEmpty)) ...[
              const SizedBox(height: 16),
              payrollMultiSelect(
                label: 'Employees',
                isRequired: true,
                enabled: !busy && employees.isNotEmpty,
                loading: _rosterLoading,
                hint: 'Select employees…',
                searchHint: 'Search employees…',
                disabledHint: _locationIds.isEmpty
                    ? 'Select locations first'
                    : 'No employees in the selected locations',
                localSearch: _employeeSearch,
                items: [
                  for (final e in employees)
                    (
                      id: e.employeeId,
                      name: e.fullName.isEmpty ? e.employeeId : e.fullName,
                      subtitle: [
                        e.employeeId,
                        e.designation,
                        e.locationName,
                      ].where((s) => s.isNotEmpty).join(' • '),
                    ),
                ],
                selectedIds: selected.toSet(),
                // Everyone starts selected; the sheet remembers who is not.
                onChanged: (ids) => setState(() {
                  _excludedEmployees
                    ..removeWhere(
                      (id) => employees.any((e) => e.employeeId == id),
                    )
                    ..addAll([
                      for (final e in employees)
                        if (!ids.contains(e.employeeId)) e.employeeId,
                    ]);
                }),
              ),
            ],
            const SizedBox(height: 20),
            PayrollSubmitButton(
              label: excel ? 'Export Excel' : 'Export PDF',
              icon: excel
                  ? Icons.table_view_outlined
                  : Icons.picture_as_pdf_outlined,
              busy: busy,
              onPressed: _export,
            ),
          ],
        );
      },
    );
  }
}
