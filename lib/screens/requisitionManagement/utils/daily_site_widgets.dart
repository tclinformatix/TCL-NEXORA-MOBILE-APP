import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/daily_site_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/selection_mode_widgets.dart';
import 'requisition_widgets.dart';

/// Amount, paid, due and, where there is one, approved, side by side.
class DailySiteFigures extends StatelessWidget {
  final double amount;
  final double paid;
  final double due;
  final double? approved;

  const DailySiteFigures({
    super.key,
    required this.amount,
    required this.paid,
    required this.due,
    this.approved,
  });

  DailySiteFigures.totals(DailySiteTotals totals, {super.key})
    : amount = totals.amount,
      paid = totals.paid,
      due = totals.due,
      approved = totals.approved;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget figure(String label, double value, [Color? color]) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.cardDetail),
          // A large sum shrinks rather than wrapping mid-number.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              requisitionMoney(value),
              style: theme.cardTitle?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );

    return Row(
      spacing: 8,
      children: [
        figure('Amount', amount),
        figure('Paid', paid, paid > 0 ? Colors.green : null),
        figure('Due', due, due > 0 ? AppTheme.dangerColor : null),
        if (approved case final approved?) figure('Approved', approved),
      ],
    );
  }
}

/// The whole sheet's totals.
class DailySiteSummaryCard extends StatelessWidget {
  final int projectCount;
  final int lineCount;
  final DailySiteTotals totals;

  const DailySiteSummaryCard({
    super.key,
    required this.projectCount,
    required this.lineCount,
    required this.totals,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              'Grand Total · '
              '$projectCount project${projectCount == 1 ? '' : 's'} · '
              '$lineCount line${lineCount == 1 ? '' : 's'}',
              style: theme.cardValue,
            ),
            DailySiteFigures.totals(totals),
          ],
        ),
      ),
    );
  }
}

/// One project of the sheet: a header with its totals that opens and shuts
/// over its sections.
class DailySiteProjectBlock extends StatefulWidget {
  final DailySiteProject project;
  final bool initiallyExpanded;
  final ValueChanged<bool> onExpansionChanged;

  /// Set while selecting: whether the project's lines are ticked (null for
  /// some of them), and what ticking the header does.
  final bool isSelectionMode;
  final bool? selected;
  final VoidCallback onToggleSelected;

  final Widget Function(DailySiteLine line) lineBuilder;

  const DailySiteProjectBlock({
    super.key,
    required this.project,
    required this.initiallyExpanded,
    required this.onExpansionChanged,
    required this.isSelectionMode,
    required this.selected,
    required this.onToggleSelected,
    required this.lineBuilder,
  });

  @override
  State<DailySiteProjectBlock> createState() => _DailySiteProjectBlockState();
}

class _DailySiteProjectBlockState extends State<DailySiteProjectBlock> {
  final _controller = ExpansibleController();

  @override
  void initState() {
    super.initState();
    if (widget.initiallyExpanded) _controller.expand();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    final expand = !_controller.isExpanded;
    expand ? _controller.expand() : _controller.collapse();
    widget.onExpansionChanged(expand);
  }

  @override
  Widget build(BuildContext context) => Expansible(
    controller: _controller,
    headerBuilder: (context, animation) => _header(context, animation),
    bodyBuilder: (context, animation) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in widget.project.sections) ...[
          _SectionLabel(section: section),
          for (final line in section.lines) widget.lineBuilder(line),
        ],
      ],
    ),
  );

  Widget _header(BuildContext context, Animation<double> animation) {
    final theme = Theme.of(context);
    final project = widget.project;
    final count = project.lines.length;
    final partial = project.partialCount;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      color: theme.colorScheme.primary.withValues(alpha: 0.08),
      elevation: 0,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: _toggle,
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
          child: Column(
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  if (widget.isSelectionMode)
                    Checkbox(
                      value: widget.selected,
                      tristate: true,
                      onChanged: (_) => widget.onToggleSelected(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(project.name, style: theme.cardTitle),
                        Text(
                          '$count line${count == 1 ? '' : 's'}'
                          '${partial > 0 ? ' · $partial partially staged' : ''}',
                          style: theme.cardDetail,
                        ),
                      ],
                    ),
                  ),
                  RotationTransition(
                    turns: Tween<double>(begin: 0, end: 0.5).animate(animation),
                    child: const Icon(Icons.expand_more_rounded),
                  ),
                ],
              ),
              DailySiteFigures.totals(project.totals),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final DailySiteSection section;

  const _SectionLabel({required this.section});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 2),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              '${section.label} · ${section.lines.length}',
              style: theme.cardTitle?.copyWith(color: AppTheme.primaryColor),
            ),
          ),
          Text(requisitionMoney(section.totals.amount), style: theme.cardValue),
        ],
      ),
    );
  }
}

/// One requisition line on the sheet.
class DailySiteLineCard extends StatelessWidget {
  final DailySiteLine line;

  /// Opens the requisition; null while selecting.
  final VoidCallback? onTap;

  /// The card's menu; null while selecting or when there is nothing to do.
  final Widget? menu;

  const DailySiteLineCard({
    super.key,
    required this.line,
    this.onTap,
    this.menu,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unit = line.unit == null ? '' : ' ${line.unit}';
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: shape,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(line.title, style: theme.cardTitle),
                          if (line.itemName != null)
                            Text(line.requisitionNo, style: theme.cardDetail),
                        ],
                      ),
                    ),
                  ),
                  ?menu,
                  if (menu == null) const SizedBox(width: 8, height: 40),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    if (line.description != null)
                      Text(
                        line.description!,
                        style: theme.cardDetail,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Staged ${requisitionQuantity(line.stagedQuantity)}'
                          '$unit'
                          '${line.unitPrice > 0 ? ' @ ${requisitionMoney(line.unitPrice)}' : ''}',
                          style: theme.cardValue,
                        ),
                        if (line.isPartial)
                          GenericChip(
                            label:
                                'Partial of '
                                '${requisitionQuantity(line.requestedQuantity)}'
                                '$unit',
                            color: Colors.orange,
                          ),
                      ],
                    ),
                    DailySiteFigures(
                      amount: line.amount,
                      paid: line.paid,
                      due: line.due,
                      approved: line.approved,
                    ),
                    if (line.remarks != null)
                      RequisitionCardRow(
                        icon: Icons.sticky_note_2_outlined,
                        text: line.remarks!,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line card that takes part in selection mode.
class DailySiteLineRow extends StatelessWidget {
  final DailySiteLine line;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback onToggleSelected;
  final VoidCallback onRangeSelect;
  final VoidCallback? onLongPress;
  final VoidCallback? onOpen;
  final Widget? menu;

  const DailySiteLineRow({
    super.key,
    required this.line,
    required this.isSelectionMode,
    required this.isSelected,
    required this.onToggleSelected,
    required this.onRangeSelect,
    this.onLongPress,
    this.onOpen,
    this.menu,
  });

  @override
  Widget build(BuildContext context) => SelectableListItem(
    isSelectionMode: isSelectionMode,
    isSelected: isSelected,
    onLongPress: onLongPress,
    onToggleSelected: onToggleSelected,
    onRangeSelect: onRangeSelect,
    child: DailySiteLineCard(
      line: line,
      // While selecting, the row takes the tap: it knows the modifier keys.
      onTap: isSelectionMode ? null : onOpen,
      menu: isSelectionMode ? null : menu,
    ),
  );
}
