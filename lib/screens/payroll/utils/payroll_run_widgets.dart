import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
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

/// An outlined button a little denser than the theme's, for the buttons inside
/// the Payroll Run sheets.
final ButtonStyle payrollCompactOutlinedStyle = OutlinedButton.styleFrom(
  visualDensity: VisualDensity.compact,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  minimumSize: Size.zero,
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
);

/// Opens one [Expansible] at a time among those whose controllers it hands
/// out: expanding a tile collapses the one that was open.
class PayrollAccordion {
  final Map<String, ExpansibleController> _controllers = {};

  ExpansibleController controllerOf(String key) =>
      _controllers.putIfAbsent(key, ExpansibleController.new);

  void toggle(String key) {
    final target = controllerOf(key);
    if (target.isExpanded) {
      target.collapse();
      return;
    }
    for (final entry in _controllers.entries) {
      if (entry.key != key) entry.value.collapse();
    }
    target.expand();
  }

  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
  }
}

/// A bordered tile whose [body] opens and closes smoothly under its header
/// ([Expansible]). The header is tappable as a whole; [headerBuilder] gets the
/// expansion animation, to turn a chevron with.
class PayrollExpansibleCard extends StatelessWidget {
  final ExpansibleController controller;
  final VoidCallback onToggle;
  final Widget Function(BuildContext context, Animation<double> animation)
  headerBuilder;
  final Widget body;

  const PayrollExpansibleCard({
    super.key,
    required this.controller,
    required this.onToggle,
    required this.headerBuilder,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: theme.dividerColor),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Expansible(
        controller: controller,
        animationStyle: const AnimationStyle(
          duration: Duration(milliseconds: 320),
          curve: Curves.easeInOutCubic,
        ),
        // A closed tile builds nothing of its body.
        maintainState: false,
        headerBuilder: (context, animation) =>
            InkWell(onTap: onToggle, child: headerBuilder(context, animation)),
        bodyBuilder: (context, animation) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Divider(height: 1, color: theme.dividerColor),
            Padding(padding: const EdgeInsets.all(10), child: body),
          ],
        ),
        expansibleBuilder: (context, header, body, animation) =>
            Column(children: [header, body]),
      ),
    );
  }
}

/// One option of [payrollMultiSelect].
typedef PayrollCheckItem = ({String id, String name, String subtitle});

/// Client-side search for a [payrollMultiSelect] whose options are all loaded
/// already; the host owns it (and disposes it) and passes [onChanged] to
/// rebuild. A server-searched list passes `onSearch` instead.
class PayrollLocalSearch {
  final TextEditingController controller = TextEditingController();
  final VoidCallback onChanged;

  PayrollLocalSearch({required this.onChanged});

  List<PayrollCheckItem> apply(List<PayrollCheckItem> items) {
    final term = controller.text.trim().toLowerCase();
    if (term.isEmpty) return items;
    return [
      for (final item in items)
        if ('${item.name} ${item.subtitle} ${item.id}'.toLowerCase().contains(
          term,
        ))
          item,
    ];
  }

  void dispose() => controller.dispose();
}

/// The app's [MultiSelectSearchableDropdown] over [PayrollCheckItem]s — the
/// locations of a run, the employees a rebate applies to, the runs to compare.
///
/// [items] are every option the host has; [selectedIds] picks from them. A
/// list that is server-searched and paged passes [onSearch] /
/// [searchController] / [hasMore] / [onLoadMore] and the objects it keeps for
/// the chips as [selectedItems]; a list that is all loaded passes
/// [localSearch]. [onChanged] gets the next full set of ids.
Widget payrollMultiSelect({
  required String label,
  required List<PayrollCheckItem> items,
  required Set<String> selectedIds,
  required ValueChanged<Set<String>> onChanged,
  List<PayrollCheckItem>? selectedItems,
  bool isRequired = false,
  bool enabled = true,
  bool loading = false,
  String hint = 'Select…',
  String searchHint = 'Search…',
  String? disabledHint,
  PayrollLocalSearch? localSearch,
  ValueChanged<String>? onSearch,
  TextEditingController? searchController,
  bool hasMore = false,
  bool isLoadingMore = false,
  VoidCallback? onLoadMore,
}) {
  final chips =
      selectedItems ??
      [
        for (final id in selectedIds)
          items.firstWhere(
            (item) => item.id == id,
            orElse: () => (id: id, name: id, subtitle: ''),
          ),
      ];
  return MultiSelectSearchableDropdown<PayrollCheckItem>(
    label: label,
    isRequired: isRequired,
    enabled: enabled,
    isLoading: loading,
    hint: hint,
    searchHint: searchHint,
    disabledHint: disabledHint,
    options: localSearch?.apply(items) ?? items,
    selectedItems: chips,
    idOf: (item) => item.id,
    chipLabel: (item) => item.name,
    searchController: localSearch?.controller ?? searchController,
    onSearchChanged: localSearch != null
        ? (_) => localSearch.onChanged()
        : onSearch,
    hasMore: hasMore,
    isLoadingMore: isLoadingMore,
    onLoadMore: onLoadMore,
    optionBuilder: (context, item, _) {
      final theme = Theme.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.name, style: theme.textTheme.bodySmall),
          if (item.subtitle.isNotEmpty)
            Text(item.subtitle, style: theme.textTheme.labelLarge),
        ],
      );
    },
    onChanged: (next) => onChanged({for (final item in next) item.id}),
  );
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
        Switch.adaptive(value: value, onChanged: onChanged),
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
