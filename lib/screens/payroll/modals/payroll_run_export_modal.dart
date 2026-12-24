import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart'
    show PayrollGroupOption;
import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/payroll_run_details_provider.dart';
import '../../../repositories/payrollRepositories/payroll_run_repository.dart';
import '../../../repositories/payrollRepositories/tax_summary_repository.dart'
    show TaxExportFormat;
import '../../../widgets/dialogs/app_dialog.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/payroll_export_selection.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

/// Export Payroll Data: one of the run's five reports as PDF or Excel.
///
/// The payroll report needs locations and offers their employees. Who starts
/// ticked comes from two filters (web `b123f3ba7` / `aab00970b`): the
/// employees' **designations** (all ticked by default — the sheet tracks which
/// were *un*ticked, so a location ticked later brings its people in ticked)
/// and, when the company has any, **payroll groups** (none picked = everyone;
/// picked = only their members). Ticking an employee by hand wins over both,
/// until either filter changes (see `payroll_export_selection.dart`). A
/// **payment status** filter (Paid / Unpaid, both by default; part-paid counts
/// as unpaid) narrows the list too, and anyone it hides is left out of the file
/// (web `e4f8a1010` / `26e1398e6`). With several locations ticked, Export first
/// asks whether to print a table per location or everyone in one. The
/// location and tax reports take locations optionally; the comparison takes
/// the other runs.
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
  final Set<String> _excludedDesignations = {};
  final Set<String> _groupIds = {};

  /// `paid` and/or `unpaid`; both start ticked.
  final Set<String> _paymentStatuses = {'paid', 'unpaid'};

  /// The user's own ticks in the Employees list (`{employeeId: ticked}`),
  /// applied over the designation and group filters; cleared when they change.
  final Map<String, bool> _overrides = {};
  List<PayrollGroupOption> _groups = const [];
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
  late final PayrollLocalSearch _designationSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );
  late final PayrollLocalSearch _groupSearch = PayrollLocalSearch(
    onChanged: () => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _loadRoster();
    _loadGroups();
  }

  @override
  void dispose() {
    _compareSearch.dispose();
    _locationSearch.dispose();
    _employeeSearch.dispose();
    _designationSearch.dispose();
    _groupSearch.dispose();
    super.dispose();
  }

  /// The company's payroll groups; none (or a failure) just hides the filter.
  Future<void> _loadGroups() async {
    final companyId = _run.companyId;
    if (companyId == null) return;
    try {
      final groups = await _repository.fetchPayrollGroups(companyId);
      if (mounted) setState(() => _groups = groups);
    } catch (_) {
      // Optional: the export works without it.
    }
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

  /// Everyone in the ticked locations. The export narrows to the ticked
  /// employees against this list, so anyone the payment filter hides is left
  /// out of the file too.
  List<PayrollRunRosterEmployee> get _allLocationEmployees => [
    for (final e in _roster)
      if (_locationIds.contains('${e.locationId}')) e,
  ];

  /// Those of them the payment filter keeps: the ones listed and ticked.
  List<PayrollRunRosterEmployee> get _locationEmployees => [
    for (final e in _allLocationEmployees)
      if (_paymentStatuses.contains(e.isPaid ? 'paid' : 'unpaid')) e,
  ];

  List<String> get _selectedEmployeeIds => payrollExportSelectedEmployees(
    employees: _locationEmployees,
    excludedDesignations: _excludedDesignations,
    groups: _groups,
    selectedGroupIds: _groupIds,
    overrides: _overrides,
  );

  /// A filter change re-decides who is ticked, so earlier manual ticks go.
  void _changeFilter(Set<String> set, Set<String> next) => setState(() {
    set
      ..clear()
      ..addAll(next);
    _overrides.clear();
  });

  String? get _blocker {
    switch (_type) {
      case PayrollRunExportType.payroll:
        if (_locationIds.isEmpty) return 'Please select at least one location';
        if (_rosterLoading) return 'Employees are still loading';
        if (_allLocationEmployees.isNotEmpty && _selectedEmployeeIds.isEmpty) {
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
    // Several locations: one table each, or everyone in one? The question is
    // the web's; cancelling it leaves this sheet as it was.
    var singleTable = false;
    if (_type == PayrollRunExportType.payroll && _locationIds.length > 1) {
      final choice = await showAppDialog<bool>(
        context: context,
        builder: (_) => _LayoutChoiceDialog(
          excel: widget.format == TaxExportFormat.excel,
          companyName: _run.companyName,
        ),
      );
      if (choice == null || !mounted) return;
      singleTable = choice;
    }
    final everyone = _allLocationEmployees;
    final selected = _selectedEmployeeIds;
    final ticked = selected.toSet();
    final unselected = [
      for (final e in everyone)
        if (!ticked.contains(e.employeeId)) e.employeeId,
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
      singleTable: singleTable,
    );
    if (file != null && mounted) Navigator.pop(context);
  }

  void _togglePaymentStatus(String value) => setState(() {
    if (!_paymentStatuses.remove(value)) _paymentStatuses.add(value);
    _overrides.clear();
  });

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
        final designations = payrollExportDesignations(employees);
        final tickedDesignations = {
          for (final d in designations)
            if (!_excludedDesignations.contains(d.title)) d.title,
        };
        final noLocations = _locationIds.isEmpty;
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
              Text('Payment Status', style: theme.textTheme.labelLarge),
              Row(
                children: [
                  for (final (value, label) in const [
                    ('paid', 'Paid'),
                    ('unpaid', 'Unpaid'),
                  ])
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        value: _paymentStatuses.contains(value),
                        onChanged: busy
                            ? null
                            : (_) => _togglePaymentStatus(value),
                        title: Text(label, style: theme.textTheme.bodySmall),
                      ),
                    ),
                ],
              ),
              Text(
                _paymentStatuses.isEmpty
                    ? 'Tick Paid, Unpaid or both'
                    : 'Partly paid employees count as unpaid.',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 16),
              payrollMultiSelect(
                label: 'Designations',
                enabled: !busy && designations.isNotEmpty,
                loading: _rosterLoading,
                hint: 'Select designations…',
                searchHint: 'Search designations…',
                disabledHint: noLocations
                    ? 'Select locations first'
                    : 'No designations in the selected locations',
                localSearch: _designationSearch,
                items: [
                  for (final d in designations)
                    (
                      id: d.title,
                      name: d.title,
                      subtitle: '${d.count} employee(s)',
                    ),
                ],
                selectedIds: tickedDesignations,
                // Every designation starts ticked; remember the unticked.
                onChanged: (ids) => _changeFilter(_excludedDesignations, {
                  ..._excludedDesignations.where(
                    (t) => !designations.any((d) => d.title == t),
                  ),
                  for (final d in designations)
                    if (!ids.contains(d.title)) d.title,
                }),
              ),
              if (!noLocations && !_rosterLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${tickedDesignations.length} of ${designations.length} '
                    'designation(s) selected',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              if (_groups.isNotEmpty) ...[
                const SizedBox(height: 16),
                payrollMultiSelect(
                  label: 'Payroll Groups',
                  enabled: !busy && !noLocations,
                  hint: 'Select groups (optional)',
                  searchHint: 'Search groups…',
                  disabledHint: 'Select locations first',
                  localSearch: _groupSearch,
                  items: [
                    for (final g in _groups)
                      (
                        id: '${g.id}',
                        name: '${g.name} (${g.memberCount})',
                        subtitle: '',
                      ),
                  ],
                  selectedIds: _groupIds,
                  onChanged: (ids) => _changeFilter(_groupIds, ids),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _groupIds.isEmpty
                        ? 'All employees are selected. Pick groups to select '
                              'only their members.'
                        : 'Members of the selected groups are ticked; tick '
                              'others below to add them.',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ],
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
                    : _allLocationEmployees.isNotEmpty
                    ? 'No employees match the payment status'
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
                // The filters decide who starts ticked; a hand-made change
                // is kept as an override on top of them.
                onChanged: (ids) => setState(() {
                  final before = selected.toSet();
                  for (final e in employees) {
                    final now = ids.contains(e.employeeId);
                    if (now != before.contains(e.employeeId)) {
                      _overrides[e.employeeId] = now;
                    }
                  }
                }),
              ),
              if (!noLocations && !_rosterLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${selected.length} of ${employees.length} employee(s) '
                    'selected',
                    style: theme.textTheme.labelLarge,
                  ),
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

/// Asks how the payroll report lays out its employees when several locations
/// are ticked. Pops `false` for a table per location, `true` for one table.
class _LayoutChoiceDialog extends StatefulWidget {
  final bool excel;
  final String companyName;

  const _LayoutChoiceDialog({required this.excel, required this.companyName});

  @override
  State<_LayoutChoiceDialog> createState() => _LayoutChoiceDialogState();
}

class _LayoutChoiceDialogState extends State<_LayoutChoiceDialog> {
  bool _single = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Employee Table Layout'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            'The summary comes first either way. How should the selected '
            'employees be laid out after it?',
            style: theme.textTheme.bodySmall,
          ),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<bool>(
              groupValue: _single,
              onValueChanged: (v) => setState(() => _single = v ?? false),
              children: {
                false: payrollSegment(context, 'By location'),
                true: payrollSegment(context, 'One table'),
              },
            ),
          ),
          Text(
            _single
                ? 'Every selected employee in a single table titled '
                      '${widget.companyName.isEmpty ? 'with the company name' : widget.companyName}'
                      ', with a Location column.'
                : widget.excel
                ? 'One sheet per location, each with its own totals.'
                : 'One table per location, each on its own page with its own '
                      'totals.',
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _single),
          child: Text(widget.excel ? 'Export Excel' : 'Export PDF'),
        ),
      ],
    );
  }
}
