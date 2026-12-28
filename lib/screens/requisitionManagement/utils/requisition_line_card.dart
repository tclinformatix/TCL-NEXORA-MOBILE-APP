import 'package:material_ui/material_ui.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../widgets/general/chips.dart';
import 'requisition_widgets.dart';

/// One line item; tapping it opens the budget and fulfilment figures.
class RequisitionLineCard extends StatefulWidget {
  final RequisitionLine line;

  /// Each is null when the user may not do it.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onHistory;
  final VoidCallback? onItemHistory;

  /// Replaces expanding on tap, for while lines are being ticked.
  final VoidCallback? onTap;

  /// Marks a line that is already on today's summary.
  final bool inSummary;
  final EdgeInsetsGeometry margin;

  const RequisitionLineCard({
    super.key,
    required this.line,
    this.onEdit,
    this.onDelete,
    this.onHistory,
    this.onItemHistory,
    this.onTap,
    this.inSummary = false,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  });

  @override
  State<RequisitionLineCard> createState() => _RequisitionLineCardState();
}

class _RequisitionLineCardState extends State<RequisitionLineCard> {
  final _expansion = ExpansibleController();

  @override
  void dispose() {
    _expansion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = widget.line;
    final adjusted =
        line.requestedQuantity != null &&
        line.requestedQuantity != line.quantity;
    String amount(double v) => '${requisitionQuantity(v)} ${line.unitSymbol}';

    final menu = <(IconData, String, VoidCallback)>[
      if (widget.onEdit != null) (Icons.edit_rounded, 'Edit', widget.onEdit!),
      if (widget.onItemHistory != null)
        (Icons.manage_search_rounded, 'Item History', widget.onItemHistory!),
      if (widget.onHistory != null)
        (Icons.history_rounded, 'View History', widget.onHistory!),
      if (widget.onDelete != null)
        (Icons.delete_outline_rounded, 'Remove', widget.onDelete!),
    ];

    return Card(
      margin: widget.margin,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Expansible(
        controller: _expansion,
        headerBuilder: (context, animation) => InkWell(
          onTap:
              widget.onTap ??
              () => _expansion.isExpanded
                  ? _expansion.collapse()
                  : _expansion.expand(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        '${line.lineNo}. ${line.itemName}',
                        style: theme.cardTitle,
                      ),
                      Text(
                        '${amount(line.quantity)} × '
                        '${requisitionMoney(line.unitPrice)} = '
                        '${requisitionMoney(line.lineTotal)}',
                        style: theme.cardDetail,
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          OutlinedChip(
                            label: line.isBudgeted ? 'Budgeted' : 'General',
                            color: Colors.blueGrey,
                          ),
                          if (line.isOverBudget)
                            GenericChip(
                              label: 'Over Budget',
                              color: theme.colorScheme.error,
                            ),
                          if (widget.inSummary)
                            const GenericChip(
                              label: 'Added to Summary',
                              color: Colors.green,
                            ),
                          if (adjusted)
                            GenericChip(
                              label:
                                  'Adjusted from ${amount(line.requestedQuantity!)}',
                              color: Colors.orange,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (menu.isNotEmpty)
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Line item actions',
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      for (final (icon, label, action) in menu)
                        PopupMenuItem(
                          value: action,
                          child: Row(
                            spacing: 12,
                            children: [Icon(icon, size: 20), Text(label)],
                          ),
                        ),
                    ],
                  )
                // No chevron while ticking: a tap doesn't expand then.
                else if (widget.onTap == null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: RotationTransition(
                      turns: Tween(begin: 0.0, end: 0.5).animate(animation),
                      child: const Icon(Icons.expand_more_rounded),
                    ),
                  ),
              ],
            ),
          ),
        ),
        bodyBuilder: (context, animation) {
          final rows = <(String, String)>[
            if (line.itemSku.isNotEmpty) ('SKU', line.itemSku),
            if (line.category != null)
              ('Category', [line.category!, ?line.subCategory].join(' › ')),
            if (line.projectWorkName != null)
              ('Project Work', line.projectWorkName!),
            if (line.boqItemName != null) ('BOQ Item', line.boqItemName!),
            if (line.boqPlannedQuantity != null)
              ('Budgeted', amount(line.boqPlannedQuantity!)),
            if (line.committedOnRequisitionDate != null)
              ('Committed Then', amount(line.committedOnRequisitionDate!)),
            if (line.remainingOnRequisitionDate != null)
              ('Remaining Then', amount(line.remainingOnRequisitionDate!)),
            if (line.overBudgetBy != null && line.overBudgetBy! > 0)
              ('Over Budget By', amount(line.overBudgetBy!)),
            if (line.orderedQuantity > 0)
              (
                'Ordered',
                [
                  amount(line.orderedQuantity),
                  ?line.orderStatusDisplay,
                ].join(' · '),
              ),
            if (line.receivedQuantity > 0)
              (
                'Received',
                [
                  amount(line.receivedQuantity),
                  ?line.receiveStatusDisplay,
                ].join(' · '),
              ),
            if (line.issuedQuantity > 0)
              (
                'Issued',
                [
                  amount(line.issuedQuantity),
                  ?line.issueStatusDisplay,
                ].join(' · '),
              ),
            if (line.transferredQuantity > 0)
              (
                'Transferred',
                [
                  amount(line.transferredQuantity),
                  ?line.transferStatusDisplay,
                ].join(' · '),
              ),
            if (line.specification != null)
              ('Specification', line.specification!),
            if (line.remarks != null) ('Remarks', line.remarks!),
          ];
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Column(
              spacing: 2,
              children: [
                const Divider(height: 8),
                for (final (label, value) in rows)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(label, style: theme.cardDetail),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: theme.cardValue,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
