import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../providers/payrollProviders/payroll_holds_provider.dart';
import '../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'payroll_disbursement_handoff.dart';
import 'payroll_disbursement_ledger_tabs.dart';
import 'payroll_disbursement_overview_tab.dart';
import 'payroll_disbursement_records_tab.dart';
import 'payroll_holds_panel.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// One payroll run, from the disburser's side. Seven tabs: **Overview** (the
/// run's position), **To Pay** (the working list, with its selection mode),
/// **On Hold** (and the release selection), **Paid**, **Payments** (the
/// ledger), **Bank Advices** and **Vouchers** (evidence).
///
/// Paying opens the pay form, where each person can be paid all or part of
/// what they are owed; holding stops a salary until HR releases it. The run's
/// own page (Payroll Run) is not in the app yet, so the app bar's link to it is
/// a placeholder.
class PayrollDisbursementDetailsScreen extends StatefulWidget {
  final int runId;

  const PayrollDisbursementDetailsScreen({super.key, required this.runId});

  @override
  State<PayrollDisbursementDetailsScreen> createState() =>
      _PayrollDisbursementDetailsScreenState();
}

class _PayrollDisbursementDetailsScreenState
    extends State<PayrollDisbursementDetailsScreen>
    with SingleTickerProviderStateMixin {
  static const _toPay = 1;
  static const _onHold = 2;
  static const _tabCount = 7;

  late final TabController _tabController;
  late final PayrollDisbursementDetailsProvider _provider;

  /// The On Hold tab's list and release selection. Owned here, not registered
  /// app-wide, so that holding from the To Pay tab (which the details provider
  /// does) can reload it.
  late final PayrollHoldsProvider _holds;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabCount, vsync: this);
    _provider = context.read<PayrollDisbursementDetailsProvider>();
    _holds = PayrollHoldsProvider(
      repository: context.read<PayrollDisbursementRepository>(),
      runId: widget.runId,
      // A release moves the run's held amount and who is payable.
      onChanged: _provider.refreshAfterChange,
    );
    _provider.onHoldsChanged = () => _holds.fetch(silent: true);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _provider.resetDataAndState();
      _provider.startRun(widget.runId);
      await _provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !_provider.hasViewPermission) return;
      _holds.setCanRelease(_provider.hasReleaseHoldPermission);
      await Future.wait([
        _provider.fetchRun(widget.runId),
        _provider.fetchAdvices(),
        // The first page of who is owed also brings the whole run's size per
        // state: the Overview's "Ready to Pay" tile and the tab titles.
        _provider.fetchToPay(),
      ]);
      // People ticked on the run's record sheet, once.
      final ticked = PayrollDisbursementHandoff.take(widget.runId);
      if (ticked.isNotEmpty && mounted) await _provider.preselect(ticked);
    });
  }

  @override
  void dispose() {
    _provider.onHoldsChanged = null;
    _holds.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  Widget _plainScaffold(Widget body) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: _back,
        ),
      ),
      body: body,
    );
  }

  String _tabTitle(String title, int? count) =>
      count == null ? title : '$title ($count)';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementDetailsProvider>();

    // The provider is shared by every run page; until this page has pointed it
    // at its own run, what it holds belongs to the one before.
    if (provider.runId != widget.runId ||
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _plainScaffold(const Center(child: CircularProgressIndicator()));
    }

    if (!provider.hasViewPermission) {
      return _plainScaffold(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.payrollDisbursement,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final run = provider.run;
    if (provider.runStatus == DataUiStatus.error || run == null) {
      final failed = provider.runStatus == DataUiStatus.error;
      return _plainScaffold(
        failed
            ? CustomScrollView(
                slivers: [
                  PayrollListMessage(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load the payroll run',
                    message: provider.runError ?? 'Failed to load the run',
                    action: OutlinedButton.icon(
                      onPressed: () => provider.fetchRun(widget.runId),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ),
                ],
              )
            : const GenericSkeletonLoader(itemCount: 5, itemHeight: 130),
      );
    }

    final counts = provider.counts;
    return ChangeNotifierProvider<PayrollHoldsProvider>.value(
      value: _holds,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: _back,
              ),
              title: 'Payroll Disbursement',
              subtitle: run.runName,
              actions: buildDetailsAppBarActions(
                actions: [
                  DetailsBarAction(
                    label: 'Payroll Run',
                    icon: Icons.description_outlined,
                    onPressed: () =>
                        AppRoutes.navigatorKey.currentState?.pushNamed(
                          AppRoutes.payrollRunDetails,
                          arguments: run.id,
                        ),
                  ),
                ],
              ),
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(
                      title: 'Overview',
                      icon: Icons.dashboard_outlined,
                    ),
                    TabHeader(
                      title: _tabTitle(
                        'To Pay',
                        counts[PayrollRecordState.payable],
                      ),
                      icon: Icons.payments_outlined,
                    ),
                    TabHeader(
                      title: _tabTitle('On Hold', run.heldCount),
                      icon: Icons.front_hand_outlined,
                    ),
                    TabHeader(
                      title: _tabTitle(
                        'Paid',
                        counts[PayrollRecordState.paid] ?? run.paidCount,
                      ),
                      icon: Icons.check_circle_outline_rounded,
                    ),
                    const TabHeader(
                      title: 'Payments',
                      icon: Icons.receipt_long_outlined,
                    ),
                    TabHeader(
                      title: _tabTitle(
                        'Bank Advices',
                        provider.advicesStatus == DataUiStatus.loaded
                            ? provider.advices.length
                            : null,
                      ),
                      icon: Icons.mail_outline_rounded,
                    ),
                    const TabHeader(
                      title: 'Vouchers',
                      icon: Icons.description_outlined,
                    ),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [
              PayrollDisbursementOverviewTab(
                toPayTabIndex: _toPay,
                holdTabIndex: _onHold,
                onOpenTab: _tabController.animateTo,
              ),
              const PayrollToPayTab(),
              const PayrollHoldsPanel(
                emptyMessage: 'No salary in this run has been held.',
              ),
              const PayrollPaidTab(),
              const PayrollPaymentsTab(),
              const PayrollAdvicesTab(),
              const PayrollVouchersTab(),
            ],
          ),
        ),
      ),
    );
  }
}
