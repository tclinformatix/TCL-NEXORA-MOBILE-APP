import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/attendance_pay_rule_models.dart';
import '../../../providers/payrollProviders/attendance_pay_preview_provider.dart';
import '../../../repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/payroll_settings_utils.dart';
import 'attendance_pay_rule_modals.dart';

/// "Preview Deductions": a dry run of the rules against one real employee and
/// one real pay period. Nothing is saved — the rules in force for the **pay
/// period** (not today) are priced against the employee's actual attendance, so
/// it matches what a payroll run would produce.
///
/// Creates its own [AttendancePayPreviewProvider] from the app-wide repository,
/// so every opening starts clean.
class AttendancePayPreviewSheet extends StatelessWidget {
  final int companyId;
  final String companyName;

  const AttendancePayPreviewSheet({
    super.key,
    required this.companyId,
    required this.companyName,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AttendancePayPreviewProvider(
        repository: context.read<AttendancePayRuleRepository>(),
        companyId: companyId,
      )..loadOptions(),
      child: _PreviewBody(companyName: companyName),
    );
  }
}

class _PreviewBody extends StatefulWidget {
  final String companyName;

  const _PreviewBody({required this.companyName});

  @override
  State<_PreviewBody> createState() => _PreviewBodyState();
}

class _PreviewBodyState extends State<_PreviewBody> {
  final _employeeSearch = TextEditingController();
  final _periodSearch = TextEditingController();
  Timer? _employeeDebounce;
  Timer? _periodDebounce;

  @override
  void initState() {
    super.initState();
    _employeeSearch.addListener(_onEmployeeSearchChanged);
    _periodSearch.addListener(_onPeriodSearchChanged);
  }

  @override
  void dispose() {
    _employeeDebounce?.cancel();
    _periodDebounce?.cancel();
    _employeeSearch.dispose();
    _periodSearch.dispose();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    _employeeDebounce?.cancel();
    _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayPreviewProvider>().searchEmployees(
        _employeeSearch.text,
      );
    });
  }

  void _onPeriodSearchChanged() {
    _periodDebounce?.cancel();
    _periodDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayPreviewProvider>().searchPayPeriods(
        _periodSearch.text,
      );
    });
  }

  /// `half_day` → `Half Day`.
  String _statusLabel(String key) => key
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase() + part.substring(1))
      .join(' ');

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendancePayPreviewProvider>();
    final theme = Theme.of(context);

    return SafeArea(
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
              title: 'Preview Attendance Deductions',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  AttendancePayRuleNote(
                    icon: Icons.info_outline_rounded,
                    color: Colors.blueGrey,
                    child: Text(
                      'Nothing is saved. This resolves the rules in force for '
                      'the selected pay period — not the rules in force today — '
                      'and prices them against that employee\'s real attendance '
                      'in ${widget.companyName}.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<AttendancePayPreviewEmployeeOption>(
                    label: 'Employee',
                    icon: Icons.person_search_rounded,
                    isRequired: true,
                    defaultValue: 'Search employee',
                    isLoading: provider.optionsStatus == DataUiStatus.loading,
                    items: provider.employees.items,
                    displayText: (e) => e.label,
                    idOf: (e) => e.employeeId,
                    selectedId: provider.employeeId,
                    searchController: _employeeSearch,
                    hasMore: provider.employees.hasMore,
                    isLoadingMore: provider.employees.isLoadingMore,
                    onLoadMore: provider.loadMoreEmployees,
                    onChanged: (id) {
                      provider.selectEmployee(id as String?);
                      _employeeSearch.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<AttendancePayPreviewPeriodOption>(
                    label: 'Pay Period',
                    icon: Icons.date_range_rounded,
                    isRequired: true,
                    defaultValue: 'Search pay period',
                    isLoading: provider.optionsStatus == DataUiStatus.loading,
                    items: provider.payPeriods.items,
                    displayText: (p) => p.name,
                    idOf: (p) => p.id,
                    selectedId: provider.payPeriodId,
                    searchController: _periodSearch,
                    hasMore: provider.payPeriods.hasMore,
                    isLoadingMore: provider.payPeriods.isLoadingMore,
                    onLoadMore: provider.loadMorePayPeriods,
                    onChanged: (id) {
                      provider.selectPayPeriod(id as int?);
                      _periodSearch.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: provider.canRun ? provider.run : null,
                      icon: provider.resultStatus == DataUiStatus.loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_circle_outline_rounded),
                      label: const Text('Run Preview'),
                    ),
                  ),

                  const SizedBox(height: 16),
                  _result(context, provider),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _result(BuildContext context, AttendancePayPreviewProvider provider) {
    final theme = Theme.of(context);

    switch (provider.resultStatus) {
      case DataUiStatus.initial:
        return const SizedBox.shrink();
      case DataUiStatus.loading:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            children: [
              const CircularProgressIndicator.adaptive(),
              const SizedBox(height: 8),
              Text(
                'Resolving rules and pricing attendance…',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        );
      case DataUiStatus.error:
        return AttendancePayRuleNote(
          icon: Icons.error_outline_rounded,
          color: AppTheme.dangerColor,
          child: Text(
            provider.resultError ?? 'Failed to preview the deductions',
            style: theme.textTheme.bodySmall,
          ),
        );
      case DataUiStatus.empty:
      case DataUiStatus.loaded:
        final result = provider.result;
        if (result == null) return const SizedBox.shrink();
        return _resultBody(context, result);
    }
  }

  Widget _resultBody(BuildContext context, AttendancePayPreviewResult result) {
    final theme = Theme.of(context);
    final scope = [
      result.scopeLocation ?? 'All locations',
      if (result.scopeDepartment != null) result.scopeDepartment!,
    ].join(' / ');

    Widget tile(String label, String value, {Color? valueColor}) {
      return SizedBox(
        width: double.infinity,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: Colors.blueGrey.withAlpha(30),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(label, style: theme.textTheme.labelLarge),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${result.employeeId} · ${result.payPeriod}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final daily = tile(
              'Daily Wage',
              formatPayrollAmount(result.dailyWage),
            );
            final against = tile('Rules Resolved Against', scope);
            final total = tile(
              'Total Deduction',
              formatPayrollAmount(result.total),
              valueColor: result.total > 0
                  ? AppTheme.dangerColor
                  : Colors.green,
            );
            if (constraints.maxWidth > 600) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(child: daily),
                  Expanded(child: against),
                  Expanded(child: total),
                ],
              );
            }
            // The two numbers side by side, the (longer) scope under them: three
            // stacked tiles took a third of the sheet.
            return Column(
              spacing: 8,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Expanded(child: daily),
                    Expanded(child: total),
                  ],
                ),
                against,
              ],
            );
          },
        ),

        if (result.dayCounts.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Day Counts Used', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in result.dayCounts.entries)
                GenericChip(
                  label: '${_statusLabel(entry.key)}: ${entry.value}',
                  color: attendancePayRuleStatusColor(entry.key),
                ),
            ],
          ),
        ],

        const SizedBox(height: 16),
        Text('Deductions That Would Apply', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        if (result.lineItems.isEmpty)
          AttendancePayRuleNote(
            icon: Icons.check_circle_outline_rounded,
            color: Colors.green,
            child: Text(
              'No attendance deduction for this employee in this pay period.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          for (final item in result.lineItems)
            Card(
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
                          child: Text(
                            item.description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          formatPayrollAmount(item.amount),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.dangerColor,
                          ),
                        ),
                      ],
                    ),
                    if (item.explanation.isNotEmpty)
                      Text(item.explanation, style: theme.textTheme.bodySmall),
                    if (item.formula.isNotEmpty)
                      Text(
                        item.formula,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
