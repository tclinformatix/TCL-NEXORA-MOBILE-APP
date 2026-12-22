import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/payroll_run_form_providers.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/payroll_run_widgets.dart';

/// One-line count of who is in and out of a run, with the button that opens
/// the include / exclude picker. Shared by Create Run and Simulate.
class PayrollRunSelectionSummary extends StatelessWidget {
  final PayrollRunEmployeeSelection selection;

  const PayrollRunSelectionSummary({super.key, required this.selection});

  void _open(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollRunEmployeePickerSheet(selection: selection),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final Widget status;
        if (!selection.isReady) {
          status = Text(
            'Select location(s) and pay period to review employee list.',
            style: theme.textTheme.labelLarge,
          );
        } else if (selection.verifyLoading) {
          status = Row(
            spacing: 8,
            children: [
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Expanded(
                child: Text(
                  'Verifying and loading employees...',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ],
          );
        } else {
          status = Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              GenericChip(
                label: '${selection.allIncluded.length} Included',
                color: Colors.green,
                fontSize: chipSize,
              ),
              GenericChip(
                label: '${selection.visibleExcludedCount} Excluded',
                color: AppTheme.dangerColor,
                fontSize: chipSize,
              ),
              if (selection.manuallyIncludedCount > 0)
                GenericChip(
                  label: '${selection.manuallyIncludedCount} Manually Added',
                  color: AppTheme.primaryColor,
                  fontSize: chipSize,
                ),
            ],
          );
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(90),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: theme.dividerColor),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                spacing: 8,
                children: [
                  const Icon(Icons.groups_2_outlined, size: 20),
                  Expanded(
                    child: Text(
                      'Employee Selection & Exclusions',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              status,
              OutlinedButton.icon(
                style: payrollCompactOutlinedStyle,
                onPressed: selection.isReady && !selection.verifyLoading
                    ? () => _open(context)
                    : null,
                icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                label: const Text('Include / Exclude Employees'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The include / exclude picker: the employees the run would pay and those it
/// leaves out (each with the rule that excludes them), with a move button on
/// every row and "all shown" on each list. The web's two side-by-side tables
/// are one list at a time here, behind a segmented control.
class PayrollRunEmployeePickerSheet extends StatefulWidget {
  final PayrollRunEmployeeSelection selection;

  const PayrollRunEmployeePickerSheet({super.key, required this.selection});

  @override
  State<PayrollRunEmployeePickerSheet> createState() =>
      _PayrollRunEmployeePickerSheetState();
}

class _PayrollRunEmployeePickerSheetState
    extends State<PayrollRunEmployeePickerSheet> {
  final TextEditingController _includedSearch = TextEditingController();
  final TextEditingController _excludedSearch = TextEditingController();
  Timer? _debounce;
  bool _showExcluded = false;

  PayrollRunEmployeeSelection get _sel => widget.selection;

  @override
  void initState() {
    super.initState();
    _includedSearch.text = _sel.includedSearch;
    _excludedSearch.text = _sel.excludedSearch;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _includedSearch.dispose();
    _excludedSearch.dispose();
    super.dispose();
  }

  void _onExcludedSearch(String value) {
    _sel.setExcludedSearch(value);
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      _sel.commitExcludedSearch,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: _sel,
          builder: (context, _) {
            final included = _sel.filteredIncluded;
            final excluded = _sel.visibleExcluded;
            final filter = _showExcluded
                ? _sel.excludedLocationFilter
                : _sel.includedLocationFilter;

            return CustomScrollView(
              slivers: [
                ModalHeaderSliverAppBar(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Include / Exclude Employees',
                  onClose: () => Navigator.pop(context),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(top: 12),
                  sliver: SliverList.list(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<bool>(
                          groupValue: _showExcluded,
                          children: {
                            false: payrollSegment(
                              context,
                              'Included (${included.length})',
                            ),
                            true: payrollSegment(
                              context,
                              'Excluded (${_sel.visibleExcludedCount})',
                            ),
                          },
                          onValueChanged: (value) {
                            if (value != null) {
                              setState(() => _showExcluded = value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      CustomTextFormField(
                        controller: _showExcluded
                            ? _excludedSearch
                            : _includedSearch,
                        isDense: true,
                        hint: _showExcluded
                            ? 'Search Excluded...'
                            : 'Search Included...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        maxLines: 1,
                        onChanged: (v) => _showExcluded
                            ? _onExcludedSearch(v ?? '')
                            : _sel.setIncludedSearch(v ?? ''),
                      ),
                      if (_sel.locations.length > 1) ...[
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: 6,
                            children: [
                              for (final location in _sel.locations)
                                FilterChip(
                                  label: Text(location.name),
                                  selected: filter.contains(location.id),
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => _showExcluded
                                      ? _sel.toggleExcludedLocation(location.id)
                                      : _sel.toggleIncludedLocation(
                                          location.id,
                                        ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _showExcluded
                            ? OutlinedButton.icon(
                                style: payrollCompactOutlinedStyle,
                                onPressed: excluded.isEmpty
                                    ? null
                                    : _sel.includeAllShown,
                                icon: const Icon(
                                  Icons.add_circle_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Include All'),
                              )
                            : OutlinedButton.icon(
                                style: payrollCompactOutlinedStyle,
                                onPressed: included.isEmpty
                                    ? null
                                    : _sel.excludeAllShown,
                                icon: const Icon(
                                  Icons.highlight_off_rounded,
                                  size: 18,
                                ),
                                label: const Text('Exclude All'),
                              ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
                if (_showExcluded)
                  ..._excludedSlivers(theme, excluded)
                else
                  ..._includedSlivers(theme, included),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  sliver: SliverToBoxAdapter(
                    child: PayrollSubmitButton(
                      label: 'Done',
                      icon: Icons.check_rounded,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _message(ThemeData theme, String text, {bool busy = false}) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          spacing: 8,
          children: [
            if (busy)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.inbox_outlined, size: 36),
            Text(
              text,
              style: theme.textTheme.labelLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _includedSlivers(
    ThemeData theme,
    List<PayrollRunCandidate> rows,
  ) {
    if (_sel.verifyLoading && rows.isEmpty) {
      return [_message(theme, 'Verifying employees...', busy: true)];
    }
    if (rows.isEmpty) {
      final filtered =
          _sel.includedSearch.isNotEmpty ||
          _sel.includedLocationFilter.isNotEmpty;
      return [
        _message(
          theme,
          filtered ? 'No matching employees found.' : 'No included employees.',
        ),
      ];
    }
    return [
      SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) => _CandidateTile(
          employee: rows[index],
          actionIcon: Icons.highlight_off_rounded,
          actionColor: AppTheme.dangerColor,
          actionTooltip: 'Exclude Employee',
          onAction: () => _sel.exclude(rows[index]),
        ),
      ),
    ];
  }

  List<Widget> _excludedSlivers(
    ThemeData theme,
    List<PayrollRunCandidate> rows,
  ) {
    if (_sel.excludedLoading && rows.isEmpty) {
      return [_message(theme, 'Loading excluded employees...', busy: true)];
    }
    final loadMore = _sel.hasMore
        ? SliverToBoxAdapter(
            child: Center(
              child: TextButton(
                onPressed: _sel.loadMoreLoading ? null : _sel.loadMoreExcluded,
                child: Text(
                  _sel.loadMoreLoading ? 'Loading...' : 'Load More Employees',
                ),
              ),
            ),
          )
        : null;
    if (rows.isEmpty) {
      final filtered =
          _sel.excludedSearch.isNotEmpty ||
          _sel.excludedLocationFilter.isNotEmpty;
      return [
        _message(
          theme,
          _sel.hasMore
              ? 'All loaded excluded employees on this page have been '
                    'included.'
              : (filtered
                    ? 'No matching excluded employees.'
                    : 'No excluded employees.'),
        ),
        ?loadMore,
      ];
    }
    return [
      SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) => _CandidateTile(
          employee: rows[index],
          actionIcon: Icons.add_circle_outline_rounded,
          actionColor: Colors.green,
          actionTooltip: 'Include Employee',
          onAction: () => _sel.include(rows[index]),
        ),
      ),
      ?loadMore,
    ];
  }
}

class _CandidateTile extends StatelessWidget {
  final PayrollRunCandidate employee;
  final IconData actionIcon;
  final Color actionColor;
  final String actionTooltip;
  final VoidCallback onAction;

  const _CandidateTile({
    required this.employee,
    required this.actionIcon,
    required this.actionColor,
    required this.actionTooltip,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final role = [
      employee.designation,
      employee.department,
    ].where((s) => s.isNotEmpty).join(' · ');
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.fromLTRB(10, 6, 2, 6),
      decoration: ShapeDecoration(
        color: employee.manuallyIncluded
            ? AppTheme.primaryColor.withAlpha(18)
            : null,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Text(
                  employee.fullName.isEmpty ? '—' : employee.fullName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  [
                    employee.employeeId,
                    if (employee.location.isNotEmpty) employee.location,
                  ].join(' · '),
                  style: theme.textTheme.labelLarge,
                ),
                if (role.isNotEmpty)
                  Text(role, style: theme.textTheme.labelLarge),
                if (employee.excludedReason.isNotEmpty)
                  Text(
                    employee.excludedReason,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.orange.shade800,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: actionTooltip,
            onPressed: onAction,
            icon: Icon(actionIcon, color: actionColor),
          ),
        ],
      ),
    );
  }
}
