import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../providers/loanProviders/loan_calculator_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'utils/loan_calculator_lookup_tabs.dart';
import 'utils/loan_calculator_tabs.dart';

/// Loan Calculator: four what-if tools that compute and save nothing — the
/// monthly installment of a loan, its full amortization schedule, whether an
/// employee qualifies for a loan type, and what settling a running loan today
/// would cost.
///
/// Installment and Schedule are pure arithmetic. Eligibility and Settlement pick
/// from a company's own employees, loan types and loans (Loan Management's
/// lookups, scoped by the company chosen in the tab), and an eligible result can
/// be carried straight into the loan application form.
class LoanCalculatorScreen extends StatefulWidget {
  const LoanCalculatorScreen({super.key});

  @override
  State<LoanCalculatorScreen> createState() => _LoanCalculatorScreenState();
}

class _LoanCalculatorScreenState extends State<LoanCalculatorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final provider = context.read<LoanCalculatorProvider>();
    provider.resetDataAndState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    // The first two tabs need nothing from this; the other two do, and a
    // failure here is shown there, not here.
    await provider.fetchUtils(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanCalculatorProvider>();
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission;

    return AppShell(
      currentRoute: AppRoutes.loanCalculator,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            title: 'Loan Calculator',
            appBarBottomWidget: ready
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                    child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: const [
                        TabHeader(
                          title: 'Installment',
                          icon: Icons.calculate_outlined,
                        ),
                        TabHeader(
                          title: 'Schedule',
                          icon: Icons.calendar_month_outlined,
                        ),
                        TabHeader(
                          title: 'Eligibility',
                          icon: Icons.fact_check_outlined,
                        ),
                        TabHeader(
                          title: 'Early Settlement',
                          icon: Icons.price_check_rounded,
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

  Widget _buildBody(LoanCalculatorProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 4, itemHeight: 120);
    }
    if (!provider.hasViewPermission) {
      return Center(
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            PermissionFeature.loanCalculator,
            PermissionAction.view,
          ),
        ),
      );
    }
    return TabBarView(
      controller: _tabController,
      children: const [
        LoanInstallmentTab(),
        LoanScheduleTab(),
        LoanEligibilityTab(),
        LoanSettlementTab(),
      ],
    );
  }
}
