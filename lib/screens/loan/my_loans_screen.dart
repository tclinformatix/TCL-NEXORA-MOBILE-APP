import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/loan/my_loan_models.dart';
import '../../models/permission_models.dart';
import '../../providers/loanProviders/my_loans_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/my_loan_form_modal.dart';
import 'utils/loan_utils.dart';
import 'utils/my_loan_widgets.dart';

/// My Loans: the signed-in employee's own loans — what they still owe, what
/// comes out of their next payslip, and each loan by where it stands (being
/// repaid, awaiting approval, closed).
///
/// Everything comes from one call (the portfolio). Applying only produces a
/// Draft, so a successful create opens the new loan's page, where it is
/// submitted; a Draft listed here can also be edited, submitted or deleted in
/// place. The repayment schedule of an active loan is the same one the
/// management details page shows, and tapping any loan opens its page.
class MyLoansScreen extends StatefulWidget {
  const MyLoansScreen({super.key});

  @override
  State<MyLoansScreen> createState() => _MyLoansScreenState();
}

class _MyLoansScreenState extends State<MyLoansScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Start from nothing, so the last visit's (or the last user's) data
      // is never shown while this one loads.
      context.read<MyLoansProvider>().resetState();
      _refresh();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<MyLoansProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchPortfolio();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openDetails(int id) async {
    final provider = context.read<MyLoansProvider>();
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.myLoanDetails,
      arguments: MyLoanDetailsArgs(loanId: id, companyId: provider.companyId),
    );
    // It may have been edited, submitted or deleted over there.
    if (mounted) await provider.fetchPortfolio(silent: true);
  }

  Future<void> _openCreate() async {
    final provider = context.read<MyLoansProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out your company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyLoanFormModal(companyId: companyId),
    );
    if (payload == null || !mounted) return;
    final id = await provider.createLoan(payload);
    if (id == null || !mounted) return;
    await _openDetails(id);
  }

  Future<void> _edit(MyLoanEntry entry) async {
    final provider = context.read<MyLoansProvider>();
    final companyId = provider.companyId;
    if (companyId == null) return;
    // The portfolio row is a summary, so the full record is fetched first.
    final details = await provider.fetchForEdit(entry.id);
    if (details == null || !mounted) return;
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          MyLoanFormModal(companyId: companyId, initialDetails: details),
    );
    if (payload == null || !mounted) return;
    await provider.updateLoan(entry.id, payload);
  }

  Future<void> _submit(MyLoanEntry entry) async {
    final provider = context.read<MyLoansProvider>();
    final confirmed = await confirmSubmitMyLoan(
      context,
      amount: entry.summary.loanAmount,
    );
    if (!confirmed || !mounted) return;
    await provider.submitLoan(entry.id);
  }

  Future<void> _delete(MyLoanEntry entry) async {
    final provider = context.read<MyLoansProvider>();
    final confirmed = await confirmDeleteMyLoan(
      context,
      amount: entry.summary.loanAmount,
    );
    if (!confirmed || !mounted) return;
    await provider.deleteLoan(entry.id);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyLoansProvider>();
    // Only once the permission check is in and allows it: until then the
    // portfolio (possibly left from an earlier visit) mustn't show.
    final portfolio =
        provider.permissionStatus == DataUiStatus.loaded &&
            provider.hasViewPermission
        ? provider.portfolio
        : null;

    return AppShell(
      currentRoute: AppRoutes.myLoans,
      floatingActionButton: portfolio != null && provider.hasCreatePermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: _openCreate,
              tooltip: 'Apply for a Loan',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'My Loans',
            subtitle: portfolio == null || portfolio.employee.fullName.isEmpty
                ? null
                : '${portfolio.employee.fullName} (${portfolio.employee.employeeId})',
            actions: [
              if (portfolio != null)
                IconButton(
                  tooltip: 'Summary',
                  icon: const Icon(Icons.dashboard_rounded),
                  onPressed: () {
                    showAppSheet(
                      context: context,
                      showDragHandle: true,
                      isScrollControlled: true,
                      builder: (context) => MyLoanSummary(portfolio: portfolio),
                    );
                  },
                ),
            ],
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
        ],
        body: _buildBody(provider),
      ),
    );
  }

  Widget _buildBody(MyLoansProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    }
    if (!provider.hasViewPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.myLoans,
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
                  provider.portfolioError ?? 'Failed to load your loans',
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

  Widget _buildActiveTab(MyLoansProvider provider, MyLoanPortfolio p) {
    if (p.active.isEmpty) {
      return _EmptyTab(
        icon: Icons.check_circle_outline_rounded,
        color: Colors.green,
        message:
            'You have no active loans. Nothing is being deducted from your salary.',
        onRefresh: provider.fetchPortfolio,
      );
    }
    return _CardList(
      onRefresh: provider.fetchPortfolio,
      children: [
        for (final entry in p.active)
          MyLoanCard(entry: entry, onTap: () => _openDetails(entry.id)),
      ],
    );
  }

  Widget _buildPendingTab(MyLoansProvider provider, MyLoanPortfolio p) {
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
          MyLoanCard(
            entry: entry,
            onTap: () => _openDetails(entry.id),
            // Each action needs the permission *and* the loan's own flag.
            onEdit: provider.hasUpdatePermission && entry.canEdit
                ? () => _edit(entry)
                : null,
            onSubmit: provider.hasSubmitPermission && entry.canSubmit
                ? () => _submit(entry)
                : null,
            onDelete: provider.hasDeletePermission && entry.canDelete
                ? () => _delete(entry)
                : null,
          ),
      ],
    );
  }

  Widget _buildHistoryTab(MyLoansProvider provider, MyLoanPortfolio p) {
    if (p.history.isEmpty) {
      return _EmptyTab(
        icon: Icons.history_toggle_off_rounded,
        message: 'No closed loans yet.',
        onRefresh: provider.fetchPortfolio,
      );
    }
    return _CardList(
      onRefresh: provider.fetchPortfolio,
      // An approved loan waits here too until it is paid out: only a disbursed
      // one is being repaid, which is what Active means.
      caption: 'Approved and awaiting payout, settled, rejected or cancelled',
      children: [
        for (final entry in p.history)
          MyLoanCard(entry: entry, onTap: () => _openDetails(entry.id)),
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
