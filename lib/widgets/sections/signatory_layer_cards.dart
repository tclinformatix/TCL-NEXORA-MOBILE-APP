import 'package:material_ui/material_ui.dart';

import '../../models/signatory_details_model.dart';
import '../../theme/app_status_colors.dart';
import '../general/chips.dart';
import '../general/text_item_display_widgets.dart';

/// A decision a signatory can take on their entry.
enum SignatoryAction {
  approve(label: 'Approve', verb: 'approve', approving: true),
  reject(label: 'Reject', verb: 'reject', approving: false),
  overrideApprove(
    label: 'Override Approve',
    verb: 'override approve',
    approving: true,
  ),
  overrideReject(
    label: 'Override Reject',
    verb: 'override reject',
    approving: false,
  );

  const SignatoryAction({
    required this.label,
    required this.verb,
    required this.approving,
  });

  final String label;
  final String verb;
  final bool approving;

  /// A rejection says why. ERP, HRM's bridge and leave all refuse one without.
  bool get commentRequired => !approving;
}

StatusTone signatoryStatusTone(String? status) {
  return switch (status?.toLowerCase()) {
    'approved' => StatusTone.success,
    'rejected' => StatusTone.danger,
    'pending' => StatusTone.warning,
    // Passed over because the request was decided without this approver.
    _ => StatusTone.neutral,
  };
}

IconData signatoryStatusIcon(String? status) {
  switch (status?.toLowerCase()) {
    case 'approved':
      return Icons.check_rounded;
    case 'rejected':
      return Icons.close_rounded;
    case 'bypassed':
      return Icons.redo_rounded;
    default:
      return Icons.hourglass_top_rounded;
  }
}

/// A status as a chip, in the colours every signatory view uses.
class SignatoryStatusChip extends StatelessWidget {
  final String status;

  const SignatoryStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: status,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
      color: context.statusColors.solid(signatoryStatusTone(status)),
    );
  }
}

/// The layers of a chain, one card each, with every approver's status and
/// comment. Draws both the live chain and a past round of it.
///
/// With [onAction] null the cards are read-only; otherwise each entry offers
/// the decisions the server flagged for the signed-in employee. Not scrollable
/// itself - put it in the page's list.
class SignatoryLayerCards extends StatelessWidget {
  final Map<int, List<SignatoryDetailModel>> layers;
  final void Function(SignatoryDetailModel entry, SignatoryAction action)?
  onAction;

  /// A decision is in flight; the buttons wait for it.
  final bool busy;

  const SignatoryLayerCards({
    super.key,
    required this.layers,
    this.onAction,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final layerNumbers = layers.keys.toList()..sort();
    if (layerNumbers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Signatories Found',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final layerNo in layerNumbers)
          _layerCard(context, layerNo, layers[layerNo] ?? const []),
      ],
    );
  }

  Widget _layerCard(
    BuildContext context,
    int layerNo,
    List<SignatoryDetailModel> entries,
  ) {
    final layerStatus = entries.isEmpty ? '' : entries.first.layerFinalStatus;
    final layerName = entries.firstOrNull?.layerName ?? 'Layer $layerNo';
    final approverCount =
        '${entries.length} approver${entries.length == 1 ? '' : 's'}';

    return Card(
      color: Theme.of(context).brightness == Brightness.dark ? Color.alphaBlend(
        context.statusColors.fill(StatusTone.neutral),
        Theme.of(context).bottomSheetTheme.modalBackgroundColor!
      ) : null,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: ShapeDecoration(
              shape: const RoundedSuperellipseBorder(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              color: context.statusColors.fill(signatoryStatusTone(layerStatus)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$layerName  ·  $approverCount',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (layerStatus.isNotEmpty) SignatoryStatusChip(layerStatus),
              ],
            ),
          ),

          ...entries.map((entry) => _entryTile(context, entry)),
          if (entries.isNotEmpty) ...[
            const Divider(height: 1, thickness: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                entries.first.actionAt,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _entryTile(BuildContext context, SignatoryDetailModel entry) {
    final approver = entry.sequenceApproverInformation;
    final entryStatus = approver.layerStatus;
    final color = context.statusColors.text(signatoryStatusTone(entryStatus));
    final decide = onAction;
    final actions = <SignatoryAction>[
      if (decide != null) ...[
        if (entry.canApprove) SignatoryAction.approve,
        if (entry.canReject) SignatoryAction.reject,
        if (entry.canOverrideApprove) SignatoryAction.overrideApprove,
        if (entry.canOverrideReject) SignatoryAction.overrideReject,
      ],
    ];

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      titleAlignment: ListTileTitleAlignment.titleHeight,
      shape: Border(
        top: BorderSide(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withAlpha(127),
        ),
      ),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: BoxBorder.all(color: color, width: 2),
        ),
        child: Icon(signatoryStatusIcon(entryStatus), color: color, size: 20),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(approver.fullName, style: Theme.of(context).textTheme.bodySmall),
          Text(
            'ID: ${approver.id}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (approver.comments.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.statusColors.fill(StatusTone.neutral),
                borderRadius: BorderRadius.circular(8),
              ),
              child: IconLeadingRow(
                icon: entryStatus == 'Rejected'
                    ? Icons.info_outline_rounded
                    : Icons.comment,
                child: Text(
                  approver.comments,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ),

          if (actions.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                for (final action in actions)
                  _actionButton(context, action, () => decide!(entry, action)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context,
    SignatoryAction action,
    VoidCallback onPressed,
  ) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: context.statusColors.solid(
            action.approving ? StatusTone.success : StatusTone.danger,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          action.label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
