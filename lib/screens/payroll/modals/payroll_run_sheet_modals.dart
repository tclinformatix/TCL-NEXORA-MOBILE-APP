import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_run_records_models.dart';
import '../../../providers/payrollProviders/payroll_run_records_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_widgets.dart';
import 'payroll_run_modals.dart';

// ── Columns ─────────────────────────────────────────────────────────────────

/// Which columns the sheet shows, and, on a wide screen, which it freezes.
/// Mirrors the web's Columns menu: the columns are grouped as the header row
/// groups them, each with a tick, and a pin when pinning is on.
class PayrollRunColumnsModal extends StatelessWidget {
  final PayrollRunSheetProvider provider;

  /// Pinning (freezing a data column) is offered on wide screens only.
  final bool canPin;

  const PayrollRunColumnsModal({
    super.key,
    required this.provider,
    required this.canPin,
  });

  List<({String label, List<PayrollSheetColumn> columns})> _groups() {
    final groups = <({String label, List<PayrollSheetColumn> columns})>[];
    for (final column in provider.allColumns) {
      final label = column.tall
          ? column.header
          : (payrollSheetCategoryLabels[column.category] ?? column.category);
      if (groups.isNotEmpty && groups.last.label == label) {
        groups.last.columns.add(column);
      } else {
        groups.add((label: label, columns: [column]));
      }
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) => PayrollRunSheet(
        icon: Icons.view_column_outlined,
        title: 'Columns',
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  provider.hiddenCount == 0
                      ? 'Every column is shown'
                      : '${provider.hiddenCount} hidden',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              OutlinedButton(
                style: payrollCompactOutlinedStyle,
                onPressed: provider.hiddenCount == 0
                    ? null
                    : provider.showAllColumns,
                child: const Text('Show all'),
              ),
              if (canPin)
                OutlinedButton(
                  style: payrollCompactOutlinedStyle,
                  onPressed: provider.pinnedKeys.isEmpty
                      ? null
                      : provider.unpinAll,
                  child: const Text('Unpin all'),
                ),
            ],
          ),
          if (!canPin)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'The row number stays frozen. Columns can be frozen too on a '
                'wider screen.',
                style: theme.textTheme.labelLarge,
              ),
            ),
          for (final group in _groups()) ...[
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 2),
              child: Text(
                group.label.toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            for (final column in group.columns)
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        column.header,
                        style: theme.textTheme.bodySmall,
                      ),
                      value: !provider.hiddenKeys.contains(column.key),
                      onChanged: (_) => provider.toggleHidden(column.key),
                    ),
                  ),
                  if (canPin)
                    IconButton(
                      tooltip: provider.pinnedKeys.contains(column.key)
                          ? 'Unfreeze column'
                          : 'Freeze column',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => provider.togglePinned(column.key),
                      icon: Icon(
                        provider.pinnedKeys.contains(column.key)
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 18,
                        color: provider.pinnedKeys.contains(column.key)
                            ? AppTheme.primaryColor
                            : null,
                      ),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

// ── Location and group filter ───────────────────────────────────────────────

/// Narrows the sheet (and its search, totals and breakdown) to one salary
/// location and to the employees of any picked payroll group ("Operators",
/// "Drivers"). A group only narrows what is on screen: calculations, exports
/// and reports never see it. Each choice applies as it is made.
class PayrollRunLocationFilterModal extends StatelessWidget {
  final PayrollRunSheetProvider provider;

  const PayrollRunLocationFilterModal({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        final counts = provider.locationCounts;
        final current = provider.locationFilter;
        Widget tile(String? name, String label, int count) => ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(label, style: theme.textTheme.bodySmall),
          subtitle: Text(
            '$count employee${count == 1 ? '' : 's'}',
            style: theme.textTheme.labelLarge,
          ),
          trailing: name == current
              ? const Icon(
                  Icons.check_circle_rounded,
                  color: AppTheme.primaryColor,
                  size: 20,
                )
              : null,
          onTap: () {
            provider.setLocation(name);
            Navigator.pop(context);
          },
        );
        final groups = provider.payrollGroups;
        final pickedGroups = provider.groupFilter;
        return PayrollRunSheet(
          icon: Icons.filter_alt_outlined,
          title: 'Filter',
          shrinkWrap: true,
          children: [
            if (counts.length > 1) ...[
              Text(
                'Location — the one each employee is paid against.',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              tile(null, 'All Locations', provider.rows.length),
              for (final e in counts.entries) tile(e.key, e.key, e.value),
            ],
            if (groups.isNotEmpty) ...[
              if (counts.length > 1) const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Payroll group — narrows this screen only.',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (pickedGroups.isNotEmpty)
                    TextButton(
                      onPressed: provider.clearGroups,
                      child: const Text('All Groups'),
                    ),
                ],
              ),
              for (final group in groups)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: pickedGroups.contains(group.id),
                  onChanged: (_) => provider.toggleGroup(group.id),
                  title: Text(group.name, style: theme.textTheme.bodySmall),
                  subtitle: Text(
                    '${group.memberCount} employee'
                    '${group.memberCount == 1 ? '' : 's'}',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

// ── Salary location ─────────────────────────────────────────────────────────

/// Picks the location an employee is paid against, from the run's own.
class PayrollRunLocationPicker extends StatelessWidget {
  final String employeeName;
  final int? currentId;
  final List<PayrollDisbursementLocation> locations;

  const PayrollRunLocationPicker({
    super.key,
    required this.employeeName,
    required this.currentId,
    required this.locations,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PayrollRunSheet(
      icon: Icons.place_outlined,
      title: 'Salary Location',
      shrinkWrap: true,
      children: [
        Text(
          '$employeeName is paid against the location you pick. It moves '
          'their salary location too.',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        for (final location in locations)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(location.name, style: theme.textTheme.bodySmall),
            trailing: location.id == currentId
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.primaryColor,
                    size: 20,
                  )
                : null,
            onTap: () => Navigator.pop(context, location),
          ),
      ],
    );
  }
}

// ── Add employees ───────────────────────────────────────────────────────────

/// Adds employees to a run that has already been calculated. Only the people
/// added are calculated; everyone else's record, manual edits included, is
/// left as it is. The candidates are the backend's: employed in the period,
/// with a salary structure covering it, not already in another run of it.
class PayrollRunAddEmployeesModal extends StatefulWidget {
  final PayrollRunSheetProvider provider;
  final List<PayrollDisbursementLocation> locations;

  const PayrollRunAddEmployeesModal({
    super.key,
    required this.provider,
    required this.locations,
  });

  @override
  State<PayrollRunAddEmployeesModal> createState() =>
      _PayrollRunAddEmployeesModalState();
}

class _PayrollRunAddEmployeesModalState
    extends State<PayrollRunAddEmployeesModal> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;
  int? _locationId;
  List<PayrollAddableEmployee> _candidates = const [];
  final Set<String> _selected = {};
  bool _loading = true;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.provider.fetchAddable(
        locationId: _locationId,
        search: _search.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _candidates = result;
        _selected.removeWhere((id) => !result.any((c) => c.employeeId == id));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load the eligible employees';
        _loading = false;
      });
    }
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _load);
  }

  bool get _allSelected =>
      _candidates.isNotEmpty && _selected.length == _candidates.length;

  Future<void> _submit() async {
    if (_selected.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final result = await widget.provider.addEmployees(_selected.toList());
    if (!mounted) return;
    if (result != null) {
      Navigator.pop(context, true);
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PayrollRunSheet(
      icon: Icons.person_add_alt_1_outlined,
      title: 'Add Employees to Payroll Run',
      children: [
        Text(
          'Only the employees you add are calculated. Existing records, '
          'including any manual edits on the sheet, are left exactly as they '
          'are.',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: _search,
          hint: 'Search employee, ID...',
          prefixIcon: const Icon(Icons.search_rounded),
          maxLines: 1,
          enabled: !_submitting,
          onChanged: (v) => _onSearch(v ?? ''),
        ),
        if (widget.locations.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('All run locations'),
                selected: _locationId == null,
                onSelected: _submitting
                    ? null
                    : (_) {
                        setState(() => _locationId = null);
                        _load();
                      },
              ),
              for (final location in widget.locations)
                ChoiceChip(
                  label: Text(location.name),
                  selected: _locationId == location.id,
                  onSelected: _submitting
                      ? null
                      : (_) {
                          setState(() => _locationId = location.id);
                          _load();
                        },
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: payrollCompactOutlinedStyle,
            onPressed: _loading || _submitting || _candidates.isEmpty
                ? null
                : () => setState(() {
                    if (_allSelected) {
                      _selected.clear();
                    } else {
                      _selected
                        ..clear()
                        ..addAll(_candidates.map((c) => c.employeeId));
                    }
                  }),
            child: Text(_allSelected ? 'Deselect All' : 'Select All'),
          ),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          PayrollNote(icon: Icons.error_outline_rounded, text: _error!)
        else if (_candidates.isEmpty)
          const PayrollNote(
            icon: Icons.groups_outlined,
            text:
                'No eligible employee found. They may already be in this pay '
                'period, have no salary structure covering it, or not be '
                'employed during it.',
          )
        else
          for (final candidate in _candidates)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _selected.contains(candidate.employeeId),
              onChanged: _submitting
                  ? null
                  : (_) => setState(() {
                      if (!_selected.add(candidate.employeeId)) {
                        _selected.remove(candidate.employeeId);
                      }
                    }),
              title: Text(
                '${candidate.name} (${candidate.employeeId})',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                [
                  candidate.designation,
                  candidate.department,
                  candidate.location,
                ].where((e) => e.isNotEmpty).join(' · '),
                style: theme.textTheme.labelLarge,
              ),
            ),
        const SizedBox(height: 12),
        PayrollSubmitButton(
          label: _selected.isEmpty
              ? 'Add & Calculate'
              : 'Add & Calculate (${_selected.length})',
          icon: Icons.person_add_alt_1_rounded,
          busy: _submitting,
          onPressed: _selected.isEmpty ? null : _submit,
        ),
      ],
    );
  }
}
