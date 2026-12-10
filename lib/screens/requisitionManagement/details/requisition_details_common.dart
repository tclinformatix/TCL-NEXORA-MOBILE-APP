import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import '../../../providers/requisitionManagementProviders/requisition_list_provider.dart';

/// Runs a write from the details page; the lists behind it are refreshed when
/// it changed something.
Future<bool> applyToRequisition(
  BuildContext context,
  Future<bool> Function() action, {
  bool afterDelete = false,
}) async {
  // Read before awaiting: the tab that asked may be gone by then.
  final list = context.read<RequisitionListProvider>();
  final approved = context.read<ApprovedRequisitionListProvider>();
  final done = await action();
  if (done) {
    list.refreshList(afterDelete: afterDelete);
    approved.refreshList(afterDelete: afterDelete);
  }
  return done;
}

Widget requisitionHistoryHeader(BuildContext context, String text) => Text(
  text,
  style: Theme.of(
    context,
  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
);

/// [message] in the middle of whatever space is left on screen.
Widget requisitionMessageSliver(RequisitionMessage message) =>
    SliverFillRemaining(hasScrollBody: false, child: Center(child: message));

/// [message] in the middle of a tab, which can still be pulled to refresh.
Widget requisitionMessageView(RequisitionMessage message) => CustomScrollView(
  physics: const AlwaysScrollableScrollPhysics(),
  slivers: [requisitionMessageSliver(message)],
);

/// What a tab shows instead of its content: empty, or failed with a retry.
class RequisitionMessage extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  /// What can be done about it, besides retrying.
  final Widget? action;

  const RequisitionMessage({
    super.key,
    required this.icon,
    required this.text,
    this.onRetry,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(icon, size: 40, color: theme.colorScheme.outline),
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          if (onRetry != null)
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ?action,
        ],
      ),
    );
  }
}
