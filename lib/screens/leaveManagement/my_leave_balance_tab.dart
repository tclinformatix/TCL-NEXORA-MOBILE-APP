import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/employee_leave_management_models.dart';
import '../../models/permission_models.dart';
import '../../providers/leaveManagementProviders/my_leave_balance_provider.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'utils/my_leave_balance_widgets.dart';

/// "Leave Balance" tab of My Leave Requests: the signed-in employee's leave
/// quota for a year as a dashboard (KPI tiles, one card per policy and a
/// matrix). Read-only, so there is no search and no pagination; the Company and
/// Year filters open as a bottom sheet from the header card, per the guide's
/// "List tab" pattern.
class MyLeaveBalanceTab extends StatefulWidget {
  const MyLeaveBalanceTab({super.key});

  @override
  State<MyLeaveBalanceTab> createState() => _MyLeaveBalanceTabState();
}

class _MyLeaveBalanceTabState extends State<MyLeaveBalanceTab> {
  final _companySearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyLeaveBalanceProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted || !provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _companySearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<MyLeaveBalanceProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _openFiltersSheet() {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<MyLeaveBalanceProvider>(
        builder: (context, provider, _) => FeatureFilterBottomSheet(
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          skeletonItemCount: 2,
          onReset: () {
            provider.resetFilters();
            _companySearchController.clear();
          },
          children: [
            CompanyFilterDropdown<EmployeeLeaveCompanyModel>(
              isDense: true,
              items: provider.companies,
              displayText: (company) => company.name,
              idOf: (company) => company.id,
              selectedId: provider.selectedCompanyId,
              searchController: _companySearchController,
              onChanged: (id) => provider.selectCompany(id as int?),
            ),
            EntityFilterDropdown<int>(
              isDense: true,
              label: 'Year',
              icon: Icons.calendar_month_outlined,
              defaultValue: 'Select Year',
              items: provider.years,
              displayText: (year) => year.toString(),
              idOf: (year) => year,
              selectedId: provider.selectedYear,
              onChanged: (value) => provider.selectYear(value as int?),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyLeaveBalanceProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          // Lets pull-to-refresh work even when the content is shorter than
          // the viewport (empty / error states).
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: _buildSlivers(provider),
        ),
      ),
    );
  }

  List<Widget> _buildSlivers(MyLeaveBalanceProvider provider) {
    final permissionPending =
        provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading;
    if (permissionPending) return [_skeleton()];

    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.myLeaveRequests,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }

    final header = SliverToBoxAdapter(child: _buildHeader(provider));
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.balanceStatus == DataUiStatus.loading) {
      return [header, _skeleton()];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        header,
        _messageSliver(provider.utilsError ?? 'Failed to load filters'),
      ];
    }
    if (provider.balanceStatus == DataUiStatus.error) {
      return [
        header,
        _messageSliver(
          provider.balanceError ?? 'Failed to load leave balances',
        ),
      ];
    }
    if (provider.balanceStatus == DataUiStatus.empty) {
      return [
        header,
        _messageSliver(
          'No leave balances found for ${provider.selectedYear}.\n'
          'Try another year or company.',
          icon: Icons.account_balance_wallet_outlined,
        ),
      ];
    }
    return [
      header,
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        sliver: SliverToBoxAdapter(child: _buildDashboard(provider)),
      ),
    ];
  }

  Widget _skeleton() => const SliverFillRemaining(
    child: GenericSkeletonLoader(itemCount: 4, itemHeight: 130),
  );

  Widget _messageSliver(String message, {IconData? icon}) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              if (icon != null) Icon(icon, size: 60),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(MyLeaveBalanceProvider provider) {
    final textTheme = Theme.of(context).textTheme;
    final company = provider.selectedCompany?.name;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Leave Balance & Quota Breakdown',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Calendar Year ${provider.selectedYear}'
                      '${company == null ? '' : ' · $company'}',
                      style: textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Leave Balance Filters',
                onPressed: _openFiltersSheet,
                icon: const Icon(Icons.filter_alt_rounded),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: provider.balanceStatus == DataUiStatus.loading
                    ? null
                    : _refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboard(MyLeaveBalanceProvider provider) {
    final balances = provider.balances;
    final year = provider.selectedYear;

    final tiles = [
      LeaveBalanceKpiTile(
        label: 'Usable Now',
        value: formatLeaveDaysLabel(provider.totalUsable),
        caption:
            '${formatLeaveDays(provider.totalBalance)} days balance, '
            '${formatLeaveDays(provider.totalPending)} held by pending requests',
        color: const Color(0xFF22C55E),
        icon: Icons.account_balance_wallet_outlined,
      ),
      LeaveBalanceKpiTile(
        label: 'Total Utilized',
        value: formatLeaveDaysLabel(provider.totalUtilized),
        caption:
            '${provider.utilizationPercent.toStringAsFixed(1)}% utilized of quota',
        color: const Color(0xFFF5B301),
        icon: Icons.event_available_outlined,
      ),
      LeaveBalanceKpiTile(
        label: 'Pending Approval',
        value: formatLeaveDaysLabel(provider.totalPending),
        caption: 'Reserved until approved',
        color: const Color(0xFF12B7D4),
        icon: Icons.hourglass_bottom_rounded,
      ),
      LeaveBalanceKpiTile(
        label: 'Leave Policies',
        value:
            '${balances.length} ${balances.length == 1 ? 'Policy' : 'Policies'}',
        caption: 'Active for Year $year',
        color: const Color(0xFF4A9BFF),
        icon: Icons.verified_user_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        // 4 across on wide layouts, otherwise 2x2.
        final tileColumns = constraints.maxWidth >= 900 ? 4 : 2;
        final tileWidth =
            (constraints.maxWidth - gap * (tileColumns - 1)) / tileColumns;
        final cardColumns = constraints.maxWidth >= 700 ? 2 : 1;
        final cardWidth =
            (constraints.maxWidth - gap * (cardColumns - 1)) / cardColumns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: [
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final tile in tiles)
                  SizedBox(width: tileWidth, child: tile),
              ],
            ),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (var i = 0; i < balances.length; i++)
                  SizedBox(
                    width: cardWidth,
                    child: LeavePolicyBalanceCard(
                      balance: balances[i],
                      index: i,
                    ),
                  ),
              ],
            ),
            LeaveBalanceMatrix(balances: balances, year: year),
          ],
        );
      },
    );
  }
}
