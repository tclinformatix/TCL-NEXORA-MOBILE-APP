import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import 'payroll_disbursement_utils.dart';
import 'payroll_run_utils.dart';

/// A run's status as a pill.
class PayrollRunStatusChip extends StatelessWidget {
  final String status;
  final String? label;

  const PayrollRunStatusChip({super.key, required this.status, this.label});

  @override
  Widget build(BuildContext context) {
    final text = (label == null || label!.isEmpty)
        ? PayrollRunStatus.labelOf(status)
        : label!;
    return SolidColorChip(
      label: text,
      color: payrollRunStageColor(status),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// A tinted banner with an icon, a title and whatever explains it: the
/// warnings a run's page (and the list) carries above its content.
class PayrollRunAlert extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  const PayrollRunAlert({
    super.key,
    required this.icon,
    required this.title,
    this.color = Colors.orange,
    this.children = const [],
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: color.withAlpha(28),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withAlpha(90)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(icon, size: 20, color: color),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ?trailing,
                  ],
                ),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Warns that some employees have no cost centre, before a payroll run needs
/// one. Every payroll journal line carries a cost centre, so an unassigned
/// employee blocks the run from reaching the ledger.
///
/// With [employees] it is a run's own check: it names its people and says
/// finalizing waits on them. Renders nothing when there is nothing to fix.
class PayrollCostCenterAlert extends StatelessWidget {
  final bool loading;
  final int unassignedCount;
  final List<PayrollCoverageEmployee>? employees;
  final VoidCallback? onAssign;

  const PayrollCostCenterAlert({
    super.key,
    this.loading = false,
    required this.unassignedCount,
    this.employees,
    this.onAssign,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return Row(
        spacing: 10,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          Expanded(
            child: Text(
              'Checking payroll accounting setup…',
              style: theme.textTheme.labelLarge,
            ),
          ),
        ],
      );
    }
    if (unassignedCount <= 0) return const SizedBox.shrink();

    final one = unassignedCount == 1;
    final people = employees;
    return PayrollRunAlert(
      icon: Icons.error_outline_rounded,
      title: 'Payroll cannot be posted to the ledger yet',
      children: [
        if (people != null) ...[
          Text(
            '$unassignedCount employee${one ? '' : 's'} in this run cannot be '
            'charged to a cost centre (leavers included). Finalizing is '
            'blocked until ${one ? 'it is' : 'they are'} assigned.',
            style: theme.textTheme.labelLarge,
          ),
          for (final e in people.take(10))
            Text(
              '• ${e.employeeId}'
              '${e.employeeName.isEmpty ? '' : ' ${e.employeeName}'}'
              '${e.locationName.isEmpty ? '' : ' @ ${e.locationName}'}'
              ' (${e.reasonDisplay.isNotEmpty ? e.reasonDisplay : e.why})',
              style: theme.textTheme.labelLarge,
            ),
          if (people.length > 10)
            Text(
              '• and ${people.length - 10} more',
              style: theme.textTheme.labelLarge,
            ),
        ] else
          Text(
            '$unassignedCount employee${one ? ' has' : 's have'} no cost '
            'centre. Payroll journal lines need one, so these must be '
            'assigned before a run can be approved. You are only asked once '
            'per employee.',
            style: theme.textTheme.labelLarge,
          ),
        if (onAssign != null)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: onAssign,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: const Text('Assign cost centres'),
            ),
          ),
      ],
    );
  }
}

/// Where a payroll run is in its life: Draft → Calculated → Finalized →
/// Approved → Paid. Stages behind the current one are ticked and dated where
/// the run records when; a cancelled run says so instead of pretending to be
/// somewhere on the line. PROCESSING shows as Calculated in progress.
class PayrollRunLifecycleStepper extends StatelessWidget {
  final PayrollRunDetail run;

  const PayrollRunLifecycleStepper({super.key, required this.run});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = run.statusUpper;
    final cancelled = status == PayrollRunStatus.cancelled;
    final processing = run.isCalculating;

    final stages = <({String key, String label, IconData icon, DateTime? at})>[
      (
        key: PayrollRunStatus.draft,
        label: 'Draft',
        icon: Icons.note_add_outlined,
        at: run.createdAt,
      ),
      (
        key: PayrollRunStatus.calculated,
        label: 'Calculated',
        icon: Icons.calculate_outlined,
        at: run.calculationCompletedAt,
      ),
      (
        key: PayrollRunStatus.finalized,
        label: 'Finalized',
        icon: Icons.done_all_rounded,
        at: run.finalizedAt,
      ),
      (
        key: PayrollRunStatus.approved,
        label: 'Approved',
        icon: Icons.verified_user_outlined,
        at: run.approvedAt,
      ),
      (
        key: PayrollRunStatus.paid,
        label: 'Paid',
        icon: Icons.account_balance_wallet_outlined,
        at: null,
      ),
    ];
    final found = stages.indexWhere((s) => s.key == status);
    final currentIndex = processing ? 1 : (found < 0 ? 0 : found);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(90),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, stage) in stages.indexed)
            _StageRow(
              label:
                  '${stage.label}'
                  '${!cancelled && index == currentIndex && processing ? ' …' : ''}',
              icon: stage.icon,
              done: !cancelled && index < currentIndex,
              current: !cancelled && index == currentIndex,
              processing: processing,
              when: stage.at,
              isLast: index == stages.length - 1,
            ),
          if (cancelled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SolidColorChip(
                label: 'Cancelled',
                color: AppTheme.dangerColor,
                fontSize: theme.textTheme.labelLarge?.fontSize,
              ),
            ),
        ],
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool done;
  final bool current;
  final bool processing;
  final DateTime? when;
  final bool isLast;

  const _StageRow({
    required this.label,
    required this.icon,
    required this.done,
    required this.current,
    required this.processing,
    required this.when,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = current
        ? AppTheme.primaryColor
        : done
        ? Colors.green
        : Colors.grey;
    final caption = when != null && (done || current)
        ? payrollDate(when)
        : (current ? 'Current' : '');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: current ? tone : Colors.transparent,
                  border: Border.all(color: tone, width: 2),
                ),
                child: Icon(
                  done
                      ? Icons.check_rounded
                      : (current && processing ? Icons.sync_rounded : icon),
                  size: 16,
                  color: current ? Colors.white : tone,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    constraints: const BoxConstraints(minHeight: 10),
                    color: done ? Colors.green : theme.dividerColor,
                  ),
                ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: isLast ? 0 : 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: current
                            ? AppTheme.primaryColor
                            : (done ? null : theme.hintColor),
                      ),
                    ),
                  ),
                  if (caption.isNotEmpty)
                    Text(caption, style: theme.textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A bordered block with an icon + title header: the cards of a run's page.
class PayrollRunSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const PayrollRunSection({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              spacing: 8,
              children: [
                Icon(icon, size: 18, color: AppTheme.primaryColor),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// One row of a [PayrollCheckList].
typedef PayrollCheckItem = ({String id, String name, String subtitle});

/// A bordered, height-capped list of checkboxes with a search box and a
/// "select all" row: locations of a run, employees for a rebate, runs to
/// compare. The web's `SearchableCheckboxList`.
///
/// It searches [items] locally unless [onSearch] is given, in which case the
/// host owns the search (a server-searched, paginated list) and [onLoadMore]
/// adds the next page.
class PayrollCheckList extends StatefulWidget {
  final String label;
  final bool isRequired;
  final List<PayrollCheckItem> items;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;

  /// Ticks (`true`) or clears (`false`) the given ids — the rows on screen.
  final void Function(List<String> ids, bool select) onSelectAll;
  final String searchHint;
  final String emptyText;
  final double maxHeight;
  final bool enabled;
  final bool loading;
  final ValueChanged<String>? onSearch;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  const PayrollCheckList({
    super.key,
    required this.label,
    required this.items,
    required this.selectedIds,
    required this.onToggle,
    required this.onSelectAll,
    this.isRequired = false,
    this.searchHint = 'Search...',
    this.emptyText = 'Nothing to choose from',
    this.maxHeight = 220,
    this.enabled = true,
    this.loading = false,
    this.onSearch,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
  });

  @override
  State<PayrollCheckList> createState() => _PayrollCheckListState();
}

class _PayrollCheckListState extends State<PayrollCheckList> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<PayrollCheckItem> get _shown {
    if (widget.onSearch != null) return widget.items;
    final term = _controller.text.trim().toLowerCase();
    if (term.isEmpty) return widget.items;
    return [
      for (final item in widget.items)
        if ('${item.name} ${item.subtitle} ${item.id}'.toLowerCase().contains(
          term,
        ))
          item,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = _shown;
    final shownIds = [for (final item in shown) item.id];
    final tickedShown = shownIds.where(widget.selectedIds.contains).length;
    final allTicked = shown.isNotEmpty && tickedShown == shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text.rich(
          TextSpan(
            text: widget.label,
            children: [
              if (widget.isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppTheme.dangerColor),
                ),
              TextSpan(
                text: '   ${widget.selectedIds.length} selected',
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Container(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.dividerColor),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: CustomTextFormField(
                  controller: _controller,
                  isDense: true,
                  enabled: widget.enabled,
                  hint: widget.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  maxLines: 1,
                  onChanged: (value) {
                    widget.onSearch?.call(value ?? '');
                    setState(() {});
                  },
                ),
              ),
              if (widget.loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _controller.text.trim().isEmpty
                        ? widget.emptyText
                        : 'No match.',
                    style: theme.textTheme.labelLarge,
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                CheckboxListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  controlAffinity: ListTileControlAffinity.leading,
                  enabled: widget.enabled,
                  tristate: true,
                  value: allTicked ? true : (tickedShown == 0 ? false : null),
                  onChanged: (_) => widget.onSelectAll(shownIds, !allTicked),
                  title: Text(
                    allTicked ? 'Deselect all' : 'Select all',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Divider(height: 1, color: theme.dividerColor),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: widget.maxHeight),
                  child: ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final item in shown)
                        CheckboxListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          controlAffinity: ListTileControlAffinity.leading,
                          enabled: widget.enabled,
                          value: widget.selectedIds.contains(item.id),
                          onChanged: (_) => widget.onToggle(item.id),
                          title: Text(
                            item.name,
                            style: theme.textTheme.bodySmall,
                          ),
                          subtitle: item.subtitle.isEmpty
                              ? null
                              : Text(
                                  item.subtitle,
                                  style: theme.textTheme.labelLarge,
                                ),
                        ),
                      if (widget.hasMore)
                        TextButton(
                          onPressed: widget.isLoadingMore
                              ? null
                              : widget.onLoadMore,
                          child: Text(
                            widget.isLoadingMore ? 'Loading…' : 'Load More',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A label on the left, a switch on the right — the calculation options.
class PayrollSwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const PayrollSwitchRow({
    super.key,
    required this.label,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

/// The submit button every form sheet ends with, with a spinner while it
/// works.
class PayrollSubmitButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool busy;
  final VoidCallback? onPressed;

  const PayrollSubmitButton({
    super.key,
    required this.label,
    required this.icon,
    this.busy = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: busy ? null : onPressed,
        icon: busy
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
}

/// One segment of a `CupertinoSlidingSegmentedControl` (the control's own
/// text colour vanishes into the thumb in dark mode).
Widget payrollSegment(BuildContext context, String label) {
  final theme = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.brightness == Brightness.dark ? Colors.white : null,
        ),
      ),
    ),
  );
}
