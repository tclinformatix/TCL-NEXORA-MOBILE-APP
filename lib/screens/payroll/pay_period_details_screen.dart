import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/permission_models.dart';
import '../../providers/payrollProviders/pay_period_details_provider.dart';
import '../../repositories/payrollRepositories/pay_period_repository.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'pay_period_dashboard_tabs.dart';
import 'pay_period_overview_tab.dart';
import '../../models/payroll/pay_period_models.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../providers/payrollProviders/payroll_run_provider.dart';
import 'modals/payroll_run_modals.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// One pay period, from payroll's side: the **Overview** (the period, its KPI
/// tiles, charts and lists), the **Runs** it holds and its **Disbursements**
/// per location. Everything comes from one `dashboard/` call.
///
/// Payroll Run is not in the app yet, so "Create Payroll Run" (shown to whoever
/// may create pay periods, as the web does) and opening a run are placeholders.
///
/// The screen creates its own [PayPeriodDetailsProvider], so each pushed page
/// has its own state.
class PayPeriodDetailsScreen extends StatelessWidget {
  final int periodId;

  const PayPeriodDetailsScreen({super.key, required this.periodId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PayPeriodDetailsProvider(
        repository: context.read<PayPeriodRepository>(),
        periodId: periodId,
      ),
      child: const _PayPeriodDetailsView(),
    );
  }
}

class _PayPeriodDetailsView extends StatefulWidget {
  const _PayPeriodDetailsView();

  @override
  State<_PayPeriodDetailsView> createState() => _PayPeriodDetailsViewState();
}

class _PayPeriodDetailsViewState extends State<_PayPeriodDetailsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<PayPeriodDetailsProvider>();
      await provider.checkPermissions(context: context, forceRefresh: true);
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchDashboard();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  /// Reloads the dashboard in place. A failed refresh keeps the page that is
  /// already on screen and says so.
  Future<void> _refresh() async {
    final provider = context.read<PayPeriodDetailsProvider>();
    await provider.fetchDashboard(silent: true);
    if (!mounted) return;
    final error = provider.dashboardError;
    if (error != null) {
      CustomToast.showToast(error, type: ToastType.error);
    }
  }

  /// Opens Create Payroll Run on this period, then the new run's page.
  Future<void> _createPayrollRun(PayPeriodDashboardPeriod period) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollRunFormModal(
        companyId: period.companyId,
        companyName: period.companyName,
        initialPayPeriod: PayrollDisbursementPayPeriod(
          id: period.id,
          periodName: period.name,
          startDate: period.startDate,
          endDate: period.endDate,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final id = await context.read<PayrollRunProvider>().createRun(result);
    if (id == null || !mounted) return;
    if (id > 0) {
      await AppRoutes.navigatorKey.currentState?.pushNamed(
        AppRoutes.payrollRunDetails,
        arguments: id,
      );
    }
    if (mounted) await _refresh();
  }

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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayPeriodDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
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
                PermissionFeature.payPeriod,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final dashboard = provider.dashboard;
    if (dashboard == null) {
      if (provider.dashboardStatus == DataUiStatus.error) {
        return _plainScaffold(
          CustomScrollView(
            slivers: [
              PayrollListMessage(
                icon: Icons.error_outline_rounded,
                title: 'Could not load the pay period',
                message:
                    provider.dashboardError ??
                    'Failed to load the pay period dashboard',
                action: OutlinedButton.icon(
                  onPressed: provider.fetchDashboard,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
        );
      }
      return _plainScaffold(
        const GenericSkeletonLoader(itemCount: 5, itemHeight: 130),
      );
    }

    return Scaffold(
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
            title: 'Pay Period',
            subtitle: dashboard.period.name,
            actions: buildDetailsAppBarActions(
              actions: [
                if (provider.hasCreatePermission)
                  DetailsBarAction(
                    label: 'Create Payroll Run',
                    icon: Icons.add_circle_outline_rounded,
                    onPressed: () => _createPayrollRun(dashboard.period),
                  ),
              ],
            ),
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight - 14),
              child: TabBar(
                controller: _tabController,
                // "Disbursements" does not fit a third of a narrow phone (or of
                // a larger text size), so the bar scrolls rather than clips.
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  TabHeader(title: 'Overview', icon: Icons.dashboard_outlined),
                  TabHeader(title: 'Runs', icon: Icons.description_outlined),
                  TabHeader(
                    title: 'Disbursements',
                    icon: Icons.payments_outlined,
                  ),
                ],
              ),
            ),
          ),
        ],
        body: SafeArea(
          top: false,
          child: TabBarView(
            controller: _tabController,
            children: [
              PayPeriodOverviewTab(onRefresh: _refresh),
              PayPeriodRunsTab(onRefresh: _refresh),
              PayPeriodDisbursementsTab(onRefresh: _refresh),
            ],
          ),
        ),
      ),
    );
  }
}
