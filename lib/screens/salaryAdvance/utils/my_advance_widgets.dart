import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/my_advance_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import 'salary_advance_utils.dart';

// Pieces shared by the My Advances list and the My Advance details page.

/// Route arguments for the employee's own advance page. [companyId] is the
/// employee's company, known from the portfolio the list already loaded; it
/// scopes the edit form's pay-period lookup, and the page falls back to its own
/// portfolio fetch when opened without one.
class MyAdvanceDetailsArgs {
  final int advanceId;
  final int? companyId;

  const MyAdvanceDetailsArgs({required this.advanceId, this.companyId});
}

// ── Confirmations ─────────────────────────────────────────────────────────────

/// Submitting hands the request to the approvers and takes it out of the
/// applicant's control, so it asks first. True if confirmed.
Future<bool> confirmSubmitMyAdvance(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: Icons.send_rounded,
      primaryColor: Colors.teal,
      title: 'Submit Advance Request',
      subtitle:
          'Send this ${formatAmount(amount)} advance request to your approvers? Once submitted you can no longer edit or withdraw it yourself.',
      isIrreversible: true,
      confirmLabel: 'Submit',
      confirmIcon: Icons.send_rounded,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

Future<bool> confirmDeleteMyAdvance(
  BuildContext context, {
  required String amount,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: 'Delete Advance Request',
      subtitle: 'Delete this advance request? This cannot be undone.',
      content: Text(
        formatAmount(amount),
        style: Theme.of(
          dialogContext,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      isIrreversible: true,
      onDelete: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}

// ── Summary ───────────────────────────────────────────────────────────────────

/// The four figures above the tabs: what is still owed, what comes out of the
/// next payslip, and the lifetime totals.
class MyAdvanceSummary extends StatelessWidget {
  final MyAdvancePortfolio portfolio;

  const MyAdvanceSummary({super.key, required this.portfolio});

  @override
  Widget build(BuildContext context) {
    final summary = portfolio.summary;
    final outstanding = double.tryParse(summary.totalOutstanding) ?? 0;
    final openCount = portfolio.active.length;
    final next = portfolio.nextDeduction;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        spacing: 8,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: _SummaryCard(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Total Outstanding',
                  value: formatAmount(summary.totalOutstanding),
                  sub: openCount > 0
                      ? '$openCount open advance${openCount == 1 ? '' : 's'}'
                      : 'nothing outstanding',
                  color: outstanding > 0 ? AppTheme.dangerColor : Colors.green,
                ),
              ),
              Expanded(
                child: _SummaryCard(
                  icon: Icons.event_repeat_rounded,
                  label: 'Next Recovery',
                  value: formatAmount(next.totalDue),
                  sub: next.payPeriodName ?? 'no pay period scheduled',
                  color: Colors.blue,
                ),
              ),
            ],
          ),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: _SummaryCard(
                  icon: Icons.upload_outlined,
                  label: 'Total Advanced',
                  value: formatAmount(summary.totalTaken),
                  sub:
                      '${summary.advanceCount} advance${summary.advanceCount == 1 ? '' : 's'} to date',
                  color: AppTheme.primaryColor,
                ),
              ),
              Expanded(
                child: _SummaryCard(
                  icon: Icons.download_done_rounded,
                  label: 'Total Recovered',
                  value: formatAmount(summary.totalRecovered),
                  sub: portfolio.pending.isEmpty
                      ? 'nothing pending'
                      : '${portfolio.pending.length} awaiting approval',
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              spacing: 6,
              children: [
                Icon(icon, size: 16, color: color),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            // The amounts are formatted with a currency symbol and grouping;
            // on a narrow phone a large one would overflow its half-width tile.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Active advance selector ───────────────────────────────────────────────────

/// Which of the employee's active advances the schedule below is for. Shown
/// only when there is more than one.
///
/// Small tiles that wrap (two to a row on a phone, like the web's strip), each
/// named by the date the advance was taken — an advance has no type — with what
/// is still outstanding and how far through recovery it is. The selected tile
/// swaps its wallet icon for a check mark.
class MyAdvanceSelector extends StatelessWidget {
  final List<MyAdvanceEntry> items;
  final int selectedId;
  final ValueChanged<int> onSelect;

  const MyAdvanceSelector({
    super.key,
    required this.items,
    required this.selectedId,
    required this.onSelect,
  });

  static const double _spacing = 8;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        final width =
            (constraints.maxWidth - _spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _SelectorTile(
                  key: ValueKey('advance-tile-${item.id}'),
                  entry: item,
                  selected: item.id == selectedId,
                  onTap: () => onSelect(item.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SelectorTile extends StatelessWidget {
  final MyAdvanceEntry entry;
  final bool selected;
  final VoidCallback onTap;

  const _SelectorTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final summary = entry.summary;
    final color = selected ? AppTheme.primaryColor : theme.hintColor;
    final label = summary.advanceDate == null
        ? 'Advance'
        : formatDate(summary.advanceDate);

    return Material(
      color: selected
          ? AppTheme.primaryColor.withAlpha(30)
          : theme.colorScheme.surfaceContainerHighest,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppTheme.primaryColor : Colors.transparent,
        ),
      ),
      child: InkWell(
        customBorder: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.account_balance_wallet_outlined,
                    size: 16,
                    color: color,
                  ),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (summary.isSettled)
                    const Icon(Icons.verified_rounded, size: 14, color: Colors.green),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Outstanding', style: textTheme.labelMedium),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatAmount(summary.remainingBalance),
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(4),
                value: (summary.recoveredPercentage / 100).clamp(0.0, 1.0),
                minHeight: 4,
                color: summary.isSettled ? Colors.green : Colors.blue,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Draft actions ─────────────────────────────────────────────────────────────

/// Edit / Submit / Delete for a Draft advance, each shown only when the
/// employee holds that permission *and* the advance says it can be done.
class MyAdvanceDraftActions extends StatelessWidget {
  final MyAdvanceEntry entry;
  final bool canUpdate;
  final bool canSubmit;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onSubmit;
  final VoidCallback onDelete;

  const MyAdvanceDraftActions({
    super.key,
    required this.entry,
    required this.canUpdate,
    required this.canSubmit,
    required this.canDelete,
    required this.onEdit,
    required this.onSubmit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final showEdit = canUpdate && entry.canEdit;
    final showSubmit = canSubmit && entry.canSubmit;
    final showDelete = canDelete && entry.canDelete;
    if (!showEdit && !showSubmit && !showDelete) return const SizedBox.shrink();

    return Wrap(
      spacing: 4,
      runSpacing: 0,
      alignment: WrapAlignment.end,
      children: [
        if (showDelete)
          TextButton.icon(
            onPressed: onDelete,
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.dangerColor,
              visualDensity: VisualDensity.compact,
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
          ),
        if (showEdit)
          TextButton.icon(
            onPressed: onEdit,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit'),
          ),
        if (showSubmit)
          FilledButton.icon(
            onPressed: onSubmit,
            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Submit'),
          ),
      ],
    );
  }
}
