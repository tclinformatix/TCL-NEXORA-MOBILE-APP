import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/dashboards/approval_center_models.dart';
import '../../../providers/dashboardProviders/approval_center_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../modals/workspace_modals.dart';
import 'workspace_deep_links.dart';
import 'workspace_format.dart';
import 'workspace_widgets.dart';
import '../../../theme/app_status_colors.dart';

/// The Approval Center: a sideways strip of the workflows with something
/// waiting, and the selected one's queue, decidable in place.
class ApprovalsList extends StatelessWidget {
  const ApprovalsList({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ApprovalCenterProvider>();
    final groups = provider.groups;
    final degraded = provider.degraded;

    return AnimatedSize(
      duration: kWorkspaceMotion,
      curve: kWorkspaceCurve,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (degraded.isNotEmpty)
            NoticeBanner(
              icon: Icons.warning_amber_rounded,
              color: context.statusColors.text(StatusTone.warning),
              message:
                  '${degraded.join(' and ')} approvals could not be loaded, so '
                  'this count is incomplete.',
            ),
          if (provider.isLoading)
            const SkeletonBlock(height: 90, margin: EdgeInsets.zero)
          else if (groups.isEmpty) ...[
            if (degraded.isEmpty)
              const EmptyNote(
                icon: Icons.task_alt_rounded,
                message: 'Nothing is waiting on you.',
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: provider.load,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Try again'),
                ),
              ),
          ] else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final group in groups)
                    _GroupChip(
                      group: group,
                      selected: group.id == provider.selected?.id,
                      onTap: () => provider.select(group.id),
                    ),
                ],
              ),
            ),
            ..._queue(context, provider),
          ],
        ],
      ),
    );
  }

  List<Widget> _queue(BuildContext context, ApprovalCenterProvider provider) {
    return [
      switch (provider.queueStatus) {
        DataUiStatus.initial || DataUiStatus.loading => const SkeletonBlock(
          height: 110,
          margin: EdgeInsets.zero,
        ),
        DataUiStatus.error => SectionError(
          message: provider.queueError ?? 'Failed to load the queue',
          onRetry: provider.loadQueue,
        ),
        DataUiStatus.empty => const EmptyNote(
          icon: Icons.inbox_rounded,
          message: 'No items in this queue.',
        ),
        DataUiStatus.loaded => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in provider.rows)
              _QueueRow(
                key: ValueKey(row.key),
                row: row,
                busy: provider.decidingKey == row.key,
              ),
          ],
        ),
      },
      if (provider.queueStatus == DataUiStatus.loaded && provider.hasMore)
        TextButton(
          onPressed: provider.isLoadingMore ? null : provider.loadMore,
          child: Text(
            provider.isLoadingMore
                ? 'Loading…'
                : 'Show more (${provider.queueTotal - provider.rows.length} '
                      'left)',
          ),
        ),
    ];
  }
}

class _GroupChip extends StatelessWidget {
  final ApprovalGroup group;
  final bool selected;
  final VoidCallback onTap;

  const _GroupChip({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(14);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: kWorkspaceMotion,
          curve: kWorkspaceCurve,
          constraints: const BoxConstraints(minWidth: 128, maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: ShapeDecoration(
            color: AppTheme.primaryColor.withAlpha(selected ? 40 : 0),
            shape: RoundedSuperellipseBorder(
              borderRadius: radius,
              side: BorderSide(
                color: selected ? AppTheme.primaryColor : theme.dividerColor,
              ),
            ),
          ),
          child: IntrinsicWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 10,
                  children: [
                    Text(
                      '${group.count}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (group.oldestDays > 0)
                      GenericChip(
                        label: '${group.oldestDays}d',
                        color: ageColor(group.oldestDays),
                      ),
                  ],
                ),
                Text(
                  group.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  final ApprovalRow row;
  final bool busy;

  const _QueueRow({super.key, required this.row, required this.busy});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actions = row.actions;
    final canOpen = workspaceLink(row.deepLink) != null;
    final details = [
      row.label,
      row.requestedBy,
      row.subtitle,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.dividerColor.withAlpha(90)),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            if (openWorkspaceLink(row.deepLink)) return;
            CustomToast.showToast(
              'This record can only be opened on the web.',
              type: ToastType.info,
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    GenericChip(
                      label: '${row.ageDays}d',
                      color: ageColor(row.ageDays),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (details.isNotEmpty)
                            Text(
                              details,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge,
                            ),
                        ],
                      ),
                    ),
                    if (canOpen)
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.disabledColor,
                      ),
                  ],
                ),
                if (actions != null && actions.canActInline)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: [
                      if (busy)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      if (actions.rejectPath != null)
                        _DecisionButton(
                          label: 'Reject',
                          icon: Icons.close_rounded,
                          color: AppTheme.dangerColor,
                          onPressed: busy
                              ? null
                              : () => showApprovalDecisionDialog(
                                  context,
                                  row: row,
                                  approve: false,
                                ),
                        ),
                      if (actions.approvePath != null)
                        _DecisionButton(
                          label: 'Approve',
                          icon: Icons.check_rounded,
                          color: context.statusColors.text(StatusTone.success),
                          onPressed: busy
                              ? null
                              : () => showApprovalDecisionDialog(
                                  context,
                                  row: row,
                                  approve: true,
                                ),
                        ),
                    ],
                  )
                else if (actions?.requiresForm ?? false)
                  Text(
                    'Needs details that are collected on its own page.',
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DecisionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  const _DecisionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: color,
        backgroundColor: color.withAlpha(30),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}
