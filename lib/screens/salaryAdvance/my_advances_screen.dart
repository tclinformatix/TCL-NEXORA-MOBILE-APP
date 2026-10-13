import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/salaryAdvance/my_advance_models.dart';
import '../../providers/salaryAdvanceProviders/my_advances_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/my_advance_form_modal.dart';
import 'utils/my_advance_widgets.dart';
import 'utils/salary_advance_details_tabs.dart';

/// My Advances: the signed-in employee's own salary advances — what they still
/// owe, what comes out of their next payslip, and each advance by where it
/// stands (being recovered, awaiting approval, closed).
///
/// Everything comes from one call (the portfolio). Applying only produces a
/// Draft, so a successful create opens the new advance's page, where it is
/// submitted; a Draft listed here can also be edited, submitted or deleted in
/// place. The recovery schedule of an active advance is the same one the
/// management details page shows, and tapping any advance opens its page.
class MyAdvancesScreen extends StatefulWidget {
  const MyAdvancesScreen({super.key});

  @override
  State<MyAdvancesScreen> createState() => _MyAdvancesScreenState();
}

class _MyAdvancesScreenState extends State<MyAdvancesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<MyAdvancesProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchPortfolio();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openDetails(int id) async {
    final provider = context.read<MyAdvancesProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.myAdvanceDetails,
      arguments: MyAdvanceDetailsArgs(
        advanceId: id,
        companyId: provider.companyId,
      ),
    );
    // It may have been edited, submitted or deleted over there.
    if (mounted) await provider.fetchPortfolio(silent: true);
  }

  Future<void> _openCreate() async {
    final provider = context.read<MyAdvancesProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out your company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyAdvanceFormModal(companyId: companyId),
    );
    if (payload == null || !mounted) return;
    final id = await provider.createAdvance(payload);
    if (id == null || !mounted) return;
    await _openDetails(id);
  }

  Future<void> _edit(MyAdvanceEntry entry) async {
    final provider = context.read<MyAdvancesProvider>();
    final companyId = provider.companyId;
    if (companyId == null) return;
    // The portfolio row is a summary, so the full record is fetched first.
    final details = await provider.fetchForEdit(entry.id);
    if (details == null || !mounted) return;
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          MyAdvanceFormModal(companyId: companyId, initialDetails: details),
    );
    if (payload == null || !mounted) return;
    await provider.updateAdvance(entry.id, payload);
  }

  Future<void> _submit(MyAdvanceEntry entry) async {
    final provider = context.read<MyAdvancesProvider>();
    final confirmed = await confirmSubmitMyAdvance(
      context,
      amount: entry.summary.advanceAmount,
    );
    if (!confirmed || !mounted) return;
    await provider.submitAdvance(entry.id);
  }

  Future<void> _delete(MyAdvanceEntry entry) async {
    final provider = context.read<MyAdvancesProvider>();
    final confirmed = await confirmDeleteMyAdvance(
      context,
      amount: entry.summary.advanceAmount,
    );
    if (!confirmed || !mounted) return;
    await provider.deleteAdvance(entry.id);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyAdvancesProvider>();
    // Only once the permission check is in and allows it: until then the
    // portfolio (possibly left from an earlier visit) mustn't show.
    final portfolio =
        provider.permissionStatus == DataUiStatus.loaded &&
            provider.hasViewPermission
        ? provider.portfolio
        : null;

    return AppShell(
      currentRoute: AppRoutes.myAdvances,
      floatingActionButton: portfolio != null && provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: _openCreate,
              tooltip: 'Apply for an Advance',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'My Advances',
            subtitle: portfolio == null || portfolio.employee.fullName.isEmpty
                ? null
                : '${portfolio.employee.fullName} (${portfolio.employee.employeeId})',
            appBarBottomWidget: portfolio != null
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        TabHeader(
                          title: 'Active (${portfolio.active.length})',
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                        TabHeader(
                          title:
                              'Awaiting Approval (${portfolio.pending.length})',
                          icon: Icons.hourglass_empty_rounded,
                        ),
                        TabHeader(
                          title: 'History (${portfolio.history.length})',
                          icon: Icons.history_rounded,
                        ),
                      ],
                    ),
                  )
                : null,
          ),
          if (portfolio != null)
            SliverToBoxAdapter(child: MyAdvanceSummary(portfolio: portfolio)),
        ],
        body: _buildBody(provider),
      ),
    );
  }

  Widget _buildBody(MyAdvancesProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    }
    if (!provider.hasViewPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.myAdvances,
            PermissionAction.view,
          ),
        ),
      );
    }
    final portfolio = provider.portfolio;
    if (portfolio == null) {
      if (provider.portfolioStatus == DataUiStatus.error) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                Text(
                  provider.portfolioError ??
                      'Failed to load your salary advances',
                  textAlign: TextAlign.center,
                ),
                ElevatedButton(
                  onPressed: provider.fetchPortfolio,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _buildActiveTab(provider, portfolio),
        _buildPendingTab(provider, portfolio),
        _buildHistoryTab(provider, portfolio),
      ],
    );
  }

  // ── Tabs ──────────────────────────────────────────────────────────────────

  Widget _buildActiveTab(MyAdvancesProvider provider, MyAdvancePortfolio p) {
    final selected = provider.selectedActive;
    if (selected == null) {
      return _EmptyTab(
        icon: Icons.check_circle_outline_rounded,
        color: Colors.green,
        message:
            'You have no active advances. Nothing is being recovered from your salary.',
        onRefresh: provider.fetchPortfolio,
      );
    }
    return SalaryAdvanceScheduleTab(
      // Keyed so switching advances starts a fresh scroll position.
      key: ValueKey(selected.id),
      status: DataUiStatus.loaded,
      error: null,
      advance: selected.toScheduleStats(),
      onRefresh: provider.fetchPortfolio,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text('Advances'),
          if (p.active.length > 1)
            MyAdvanceSelector(
              items: p.active,
              selectedId: selected.id,
              onSelect: provider.selectActive,
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              onPressed: () => _openDetails(selected.id),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('View Advance Details'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingTab(MyAdvancesProvider provider, MyAdvancePortfolio p) {
    if (p.pending.isEmpty) {
      return _EmptyTab(
        icon: Icons.inbox_outlined,
        message: 'No requests awaiting approval.',
        onRefresh: provider.fetchPortfolio,
      );
    }
    return _CardList(
      onRefresh: provider.fetchPortfolio,
      children: [
        for (final entry in p.pending)
          SalaryAdvanceHistoryCard(
            advance: entry.summary,
            showProgress: false,
            onTap: () => _openDetails(entry.id),
            footer: MyAdvanceDraftActions(
              entry: entry,
              canUpdate: provider.hasUpdatePermission,
              canSubmit: provider.hasSubmitPermission,
              canDelete: provider.hasDeletePermission,
              onEdit: () => _edit(entry),
              onSubmit: () => _submit(entry),
              onDelete: () => _delete(entry),
            ),
          ),
      ],
    );
  }

  Widget _buildHistoryTab(MyAdvancesProvider provider, MyAdvancePortfolio p) {
    if (p.history.isEmpty) {
      return _EmptyTab(
        icon: Icons.history_toggle_off_rounded,
        message: 'No closed advances yet.',
        onRefresh: provider.fetchPortfolio,
      );
    }
    return _CardList(
      onRefresh: provider.fetchPortfolio,
      // An approved advance waits here too until it is paid out: only a
      // disbursed one is being recovered, which is what Active means.
      caption: 'Approved and awaiting payout, recovered, rejected or cancelled',
      children: [
        for (final entry in p.history)
          SalaryAdvanceHistoryCard(
            advance: entry.summary,
            onTap: () => _openDetails(entry.id),
          ),
      ],
    );
  }
}

/// A pull-to-refresh list of cards.
class _CardList extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final String? caption;
  final List<Widget> children;

  const _CardList({
    required this.onRefresh,
    this.caption,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
            sliver: SliverList.list(
              children: [
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      caption!,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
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

class _EmptyTab extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final String message;
  final Future<void> Function() onRefresh;

  const _EmptyTab({
    required this.icon,
    required this.message,
    required this.onRefresh,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Icon(icon, size: 40, color: color),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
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
