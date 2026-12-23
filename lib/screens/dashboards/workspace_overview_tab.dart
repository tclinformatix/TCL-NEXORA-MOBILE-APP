import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/dashboards/workspace_models.dart';
import '../../providers/dashboardProviders/approval_center_provider.dart';
import '../../providers/dashboardProviders/workspace_provider.dart';
import '../../routes/app_navigation.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import 'modals/workspace_modals.dart';
import 'utils/approvals_panel.dart';
import 'utils/calendar_card.dart';
import 'utils/today_card.dart';
import 'utils/workspace_actions.dart';
import 'utils/workspace_deep_links.dart';
import 'utils/workspace_format.dart';
import 'utils/workspace_tabs.dart';
import 'utils/workspace_widgets.dart';
import '../../theme/app_status_colors.dart';

/// The landing view: today, what is waiting on you, where you stand, your month
/// and what you are waiting for.
class WorkspaceOverviewTab extends StatefulWidget {
  final ValueChanged<WorkspaceTab> onOpenTab;

  const WorkspaceOverviewTab({super.key, required this.onOpenTab});

  @override
  State<WorkspaceOverviewTab> createState() => _WorkspaceOverviewTabState();
}

class _WorkspaceOverviewTabState extends State<WorkspaceOverviewTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.read<WorkspaceProvider>();

    return WorkspaceTabView(
      storageKey: 'workspace_overview',
      onRefresh: () => Future.wait([
        provider.loadOverview(),
        context.read<ApprovalCenterProvider>().load(),
      ]),
      slivers: [
        SliverList.list(
          children: [
            EnterFade(
              child: SliceView<WorkspaceSummary>(
                slice: provider.summary,
                onRetry: provider.loadSummary,
                skeletonHeight: 210,
                builder: (context, summary) => ListenableBuilder(
                  listenable: provider.calendar,
                  builder: (context, _) => TodayCard(
                    today: summary.today,
                    shift: summary.employee.shift,
                    isOff: _isOffToday(provider, summary),
                    clock: provider.now,
                  ),
                ),
              ),
            ),
            EnterFade(order: 1, child: _QuickActions()),
            WorkspaceCardRow(
              children: [
                const EnterFade(order: 2, child: _ApprovalsCard()),
                EnterFade(
                  order: 3,
                  child: SliceView<WorkspaceSummary>(
                    slice: provider.summary,
                    onRetry: provider.loadSummary,
                    skeletonHeight: 180,
                    builder: (context, summary) =>
                        _Glance(summary: summary, onOpenTab: widget.onOpenTab),
                  ),
                ),
              ],
            ),
            WorkspaceCardRow(
              children: [
                EnterFade(order: 4, child: CalendarCard(provider: provider)),
                EnterFade(
                  order: 5,
                  child: SliceView<List<WorkspaceRequest>>(
                    slice: provider.requests,
                    onRetry: provider.loadRequests,
                    builder: (context, requests) =>
                        _RequestsCard(rows: requests),
                  ),
                ),
              ],
            ),
            EnterFade(
              order: 6,
              child: SliceView<WorkspaceSummary>(
                slice: provider.summary,
                onRetry: provider.loadSummary,
                builder: (context, summary) =>
                    _AboutCard(employee: summary.employee),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// The summary's day says nothing about holidays; the calendar does.
  bool _isOffToday(WorkspaceProvider provider, WorkspaceSummary summary) {
    if (summary.today?.status != null) return false;
    final events = provider.calendar.data?.events[dayKey(provider.now())];
    return events?.any((event) => event.type == 'holiday') ?? false;
  }
}

/// The four things people come here to do, a thumb's reach from the top.
class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkspaceProvider>();
    final actions = <(String, IconData, Color, VoidCallback)>[
      if (provider.canApplyLeave)
        (
          'Apply leave',
          Icons.event_available_rounded,
          context.statusColors.readable(AppStatusColors.hue(AccentHue.teal)),
          () => openLeaveRequestForm(context),
        ),
      if (provider.canRegularize)
        (
          'Regularize',
          Icons.edit_calendar_rounded,
          context.statusColors.text(StatusTone.warning),
          () => openRegularizationForm(context),
        ),
      (
        'Payslips',
        Icons.receipt_long_rounded,
        context.statusColors.text(StatusTone.success),
        () => showPayslipsSheet(context),
      ),
      (
        'My profile',
        Icons.manage_accounts_rounded,
        AppTheme.primaryColor,
        () => AppNavigation.switchTo(AppRoutes.myProfile),
      ),
    ];

    return WorkspaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, icon, color, onTap) in actions)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 2,
                  ),
                  child: Column(
                    spacing: 6,
                    children: [
                      IconBadge(icon: icon, color: color, size: 44),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ApprovalsCard extends StatelessWidget {
  const _ApprovalsCard();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ApprovalCenterProvider>();
    return WorkspaceCard(
      icon: Icons.fact_check_rounded,
      title: 'Awaiting your approval',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (provider.total > 0)
            SolidColorChip(
              label: '${provider.total}',
              color: AppTheme.primaryColor,
            ),
          IconButton(
            tooltip: 'Refresh approvals',
            onPressed: provider.isRefreshing ? null : provider.load,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      child: const ApprovalsList(),
    );
  }
}

/// Where you stand, four figures each leading to its detail.
class _Glance extends StatelessWidget {
  final WorkspaceSummary summary;
  final ValueChanged<WorkspaceTab> onOpenTab;

  const _Glance({required this.summary, required this.onOpenTab});

  @override
  Widget build(BuildContext context) {
    final attendance = summary.attendance;
    final pay = summary.lastPay;
    final owed = summary.loans.outstanding + summary.advances.outstanding;
    final owedCount = [
      if (summary.loans.count > 0) plural(summary.loans.count, 'loan'),
      if (summary.advances.count > 0) plural(summary.advances.count, 'advance'),
    ].join(' · ');

    return WorkspaceCard(
      padding: const EdgeInsets.all(10),
      child: StatTileGrid(
        tiles: [
          StatTile(
            icon: Icons.donut_large_rounded,
            color: context.statusColors.text(StatusTone.success),
            label: 'Attendance',
            value: attendance.rateDisplay ?? '—',
            detail: attendance.workingDays > 0
                ? '${formatCount(attendance.creditedDays)} of '
                      '${attendance.workingDays} days this month'
                : 'Nothing owed yet this month',
            onTap: () => onOpenTab(WorkspaceTab.attendance),
          ),
          StatTile(
            icon: Icons.luggage_rounded,
            color: context.statusColors.readable(
              AppStatusColors.hue(AccentHue.teal),
            ),
            label: 'Leave left',
            value: plural(summary.leaveAvailable, 'day'),
            detail: summary.leaveBasis == 'entitlement'
                ? 'Annual entitlement'
                : 'Across your policies',
            onTap: () => onOpenTab(WorkspaceTab.leave),
          ),
          StatTile(
            icon: Icons.account_balance_wallet_rounded,
            color: AppTheme.primaryColor,
            label: 'Last pay',
            value: pay.hasRecord ? formatMoney(pay.netSalary) : '—',
            detail: pay.hasRecord
                ? [?pay.payPeriod, formatShortDay(pay.paymentDate)].join(' · ')
                : 'Nothing paid yet',
            onTap: () => onOpenTab(WorkspaceTab.pay),
          ),
          StatTile(
            icon: Icons.account_balance_rounded,
            color: context.statusColors.text(StatusTone.warning),
            label: 'You still owe',
            value: formatMoney(owed),
            detail: owedCount.isEmpty ? 'No loans or advances' : owedCount,
            onTap: () => onOpenTab(WorkspaceTab.pay),
          ),
        ],
      ),
    );
  }
}

/// What the caller has submitted that somebody else still has to act on.
class _RequestsCard extends StatefulWidget {
  final List<WorkspaceRequest> rows;

  const _RequestsCard({required this.rows});

  @override
  State<_RequestsCard> createState() => _RequestsCardState();
}

class _RequestsCardState extends State<_RequestsCard> {
  static const _preview = 4;

  String? _kind;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = widget.rows;
    final kinds = <String, ({String label, int count})>{};
    for (final row in rows) {
      kinds[row.kind] = (
        label: row.label,
        count: (kinds[row.kind]?.count ?? 0) + 1,
      );
    }
    // A decision can empty the picked kind.
    final kind = kinds.containsKey(_kind) ? _kind : null;
    final filtered = kind == null
        ? rows
        : rows.where((row) => row.kind == kind).toList();
    final visible = _showAll ? filtered : filtered.take(_preview).toList();

    return WorkspaceCard(
      icon: Icons.hourglass_top_rounded,
      iconColor: context.statusColors.text(StatusTone.warning),
      title: 'Waiting on someone else',
      trailing: rows.isEmpty
          ? null
          : SolidColorChip(
              label: '${rows.length}',
              color: AppTheme.primaryColor,
            ),
      child: AnimatedSize(
        duration: kWorkspaceMotion,
        curve: kWorkspaceCurve,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (rows.isEmpty)
              const EmptyNote(
                icon: Icons.task_alt_rounded,
                message:
                    'Nothing outstanding. Requests you submit stay here until '
                    'they are decided.',
              ),
            if (kinds.length > 1) ...[
              ChoiceStrip<String?>(
                padding: EdgeInsets.zero,
                values: [null, ...kinds.keys],
                selected: kind,
                label: (value) => value == null
                    ? 'All'
                    : '${kinds[value]!.label} ${kinds[value]!.count}',
                onSelected: (value) => setState(() => _kind = value),
              ),
              const SizedBox(height: 6),
            ],
            for (final row in visible)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => openWorkspaceLink(row.deepLink),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    spacing: 10,
                    children: [
                      IconBadge(
                        icon: requestKindStyle(row.kind).icon,
                        color: requestKindStyle(row.kind).color,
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
                            Text(
                              [
                                row.label,
                                row.subtitle,
                              ].where((p) => p.isNotEmpty).join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                      GenericChip(
                        label: row.state,
                        color: requestStateColor(row.state),
                      ),
                    ],
                  ),
                ),
              ),
            if (filtered.length > _preview)
              TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(
                  _showAll ? 'Show less' : 'Show all ${filtered.length}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  final WorkspaceEmployee employee;

  const _AboutCard({required this.employee});

  @override
  Widget build(BuildContext context) {
    final facts = <(IconData, String, String?)>[
      (Icons.workspace_premium_rounded, 'Role', employee.designation),
      (Icons.groups_rounded, 'Department', employee.department),
      (Icons.location_on_rounded, 'Location', employee.location),
      (
        Icons.supervisor_account_rounded,
        'Reports to',
        employee.lineManagerName,
      ),
      (Icons.timelapse_rounded, 'Tenure', tenureLabel(employee.tenureMonths)),
    ];

    return WorkspaceCard(
      icon: Icons.badge_rounded,
      title: 'About me',
      trailing: TextButton(
        onPressed: () => openIdentity(context, employee),
        child: const Text('More'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (icon, label, value) in facts)
            if (value != null && value.isNotEmpty)
              InfoRow(icon: icon, label: label, value: value),
        ],
      ),
    );
  }
}
