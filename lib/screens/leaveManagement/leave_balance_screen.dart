import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/leave_balance_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/leaveManagementProviders/leave_balance_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/leave_balance_modals.dart';
import '../../routes/app_navigation.dart';

String _formatBalance(double value) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

class LeaveBalanceScreen extends StatefulWidget {
  const LeaveBalanceScreen({super.key});

  @override
  State<LeaveBalanceScreen> createState() => _LeaveBalanceScreenState();
}

class _LeaveBalanceScreenState extends State<LeaveBalanceScreen> {
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _policySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _policySearchDebounce;

  @override
  void initState() {
    super.initState();
    _policySearchController.addListener(_onPolicyFilterSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<LeaveBalanceProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'policy': _policySearchController,
            'employee': _employeeSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'policy': _policySearchController,
          'employee': _employeeSearchController,
        });
        setState(() {});
      }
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
    _searchDebounce?.cancel();
    _policySearchDebounce?.cancel();
    _searchController.dispose();
    _companySearchController.dispose();
    _policySearchController.dispose();
    _employeeSearchController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) context.read<LeaveBalanceProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _onPolicyFilterSearchChanged() {
    _policySearchDebounce?.cancel();
    _policySearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<LeaveBalanceProvider>().searchFilterPolicies(
        _policySearchController.text,
      );
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<LeaveBalanceProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<LeaveBalanceProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _openCreate(LeaveBalanceProvider provider) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LeaveBalanceCreateModal(
        defaultCompanyId: provider.selectedCompanyId,
        years: provider.years,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createBalance(result);
  }

  Future<void> _openBulkCarryForward(LeaveBalanceProvider provider) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => BulkCarryForwardDialog(
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
        defaultSourceYear: provider.selectedYear,
        sourceYears: provider.years,
        onSubmit: (companyId, sourceYear) => provider.bulkCarryForward(
          companyId: companyId,
          sourceYear: sourceYear,
        ),
      ),
    );
  }

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.leaveBalanceDetails,
      arguments: id,
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.leaveBalanceModelHistory,
        fallbackModelName: 'Leave Balance',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistory(LeaveBalanceListItemModel balance) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<LeaveBalanceProvider>(
        builder: (context, provider, __) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(balance.id, force: true),
          title: 'Leave Balance History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ??
                balance.employee.fullName,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.historyById,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeaveBalanceProvider>();
    return AppShell(
      currentRoute: AppRoutes.leaveBalance,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.balances.isEmpty
          ? null
          : PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              onPageSizeChanged: provider.changePageSize,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            ),
      floatingActionButton: _buildFab(provider),
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Leave Balances',
                subtitle: provider.selectedCompany?.name,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search leave balances...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                      suffixIcon: IconButton(
                        tooltip: 'Leave Balance Filters',
                        onPressed: () => Scaffold.of(context).openEndDrawer(),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                      onChanged: (value) =>
                          _onSearchChanged(value?.trim() ?? ''),
                    ),
                  ),
                ),
                actions: [
                  PopupMenuButton(
                    tooltip: 'More',
                    itemBuilder: (context) => [
                      if (provider.hasUpdatePermission &&
                          provider.companies.isNotEmpty) ...[
                        PopupMenuItem(
                          onTap: () => _openBulkCarryForward(provider),
                          child: const Text('Bulk Carry Forward'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(LeaveBalanceProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 150),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.leaveBalance,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [_message(provider.utilsError ?? 'Failed to load filters')];
    }
    if (provider.selectedCompanyId == null) {
      return [_message('Select a company to load leave balances.')];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [_message(provider.listError ?? 'Failed to load leave balances')];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [_empty(provider)];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 88),
        sliver: SliverList.builder(
          itemCount: provider.balances.length,
          itemBuilder: (context, index) {
            final balance = provider.balances[index];
            return InkWell(
              onTap: () => _openDetails(balance.id),
              child: LeaveBalanceListCard(
                balance: balance,
                onCarryForward: provider.hasUpdatePermission
                    ? () async {
                        await showDialog<void>(
                          context: context,
                          builder: (dialogContext) => ActionConfirmationDialog(
                            icon: Icons.forward_rounded,
                            primaryColor: Colors.deepOrange,
                            title: 'Carry Forward Leave Balance',
                            subtitle:
                                'Carry ${balance.employee.fullName}’s unused '
                                '${balance.leavePolicy.leaveType} balance from ${balance.year} '
                                'to ${balance.year}?',
                            isIrreversible: false,
                            confirmLabel: 'Carry Forward',
                            confirmIcon: Icons.forward_rounded,
                            onConfirm: () async {
                              Navigator.pop(dialogContext);
                              final success = await provider.carryForward(
                                balance.id,
                              );
                              if (!context.mounted || !success) return;
                              await provider.fetchLeaveBalances(force: true);
                            },
                          ),
                        );
                      }
                    : null,
                onHistory: provider.hasAuditViewPermission
                    ? () => _openHistory(balance)
                    : null,
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget? _buildFab(LeaveBalanceProvider provider) {
    if (!provider.hasViewPermission ||
        provider.permissionStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Leave Balance Audit History',
        ),
      if (provider.hasCreatePermission)
        ActionButton(
          onPressed: () => _openCreate(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Leave Balance',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(distance: 112, children: actions);
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 320.0 : constraints.maxWidth;
        return Consumer<LeaveBalanceProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 4,
            onReset: () {
              _policySearchDebounce?.cancel();
              _companySearchController.clear();
              _policySearchController.clear();
              _employeeSearchController.clear();
              _searchController.clear();
              setState(() {});
              provider.resetFilters();
            },
            children: [
              CompanyFilterDropdown<LeaveBalanceCompanyModel>(
                isDense: true,
                width: width,
                items: provider.companies,
                displayText: (company) => company.name,
                idOf: (company) => company.id,
                selectedId: provider.selectedCompanyId,
                searchController: _companySearchController,
                onChanged: (value) {
                  _policySearchDebounce?.cancel();
                  _policySearchController.clear();
                  _employeeSearchController.clear();
                  provider.selectCompany(value as int?);
                },
              ),
              EntityFilterDropdown<int>(
                isDense: true,
                width: width,
                label: 'Year',
                icon: Icons.calendar_today_outlined,
                defaultValue: 'All Years',
                items: provider.years,
                displayText: (year) => year.toString(),
                idOf: (year) => year,
                selectedId: provider.selectedYear,
                onChanged: (value) => provider.selectYear(value as int?),
              ),
              EntityFilterDropdown<LeaveBalancePolicyOptionModel>(
                isDense: true,
                width: width,
                label: 'Leave Policy',
                icon: Icons.event_note_outlined,
                defaultValue: 'All Leave Policies',
                items: provider.filterPolicies,
                displayText: (policy) => policy.leaveType,
                idOf: (policy) => policy.id,
                selectedId: provider.selectedLeavePolicyId,
                searchController: _policySearchController,
                hasMore: provider.filterPoliciesHasMore,
                isLoadingMore: provider.filterPoliciesLoadingMore,
                onLoadMore: provider.loadMoreFilterPolicies,
                onChanged: (value) => provider.selectLeavePolicy(value as int?),
              ),
              EntityFilterDropdown<LeaveBalanceEmployeeOptionModel>(
                isDense: true,
                width: width,
                label: 'Employee',
                icon: Icons.badge_outlined,
                defaultValue: 'All Employees',
                items: provider.filterEmployees,
                displayText: (employee) => employee.displayName,
                idOf: (employee) => employee.employeeId,
                selectedId: provider.selectedEmployeeId,
                searchController: _employeeSearchController,
                hasMore: provider.filterEmployeesHasMore,
                isLoadingMore: provider.filterEmployeesLoadingMore,
                onLoadMore: provider.loadMoreFilterEmployees,
                onChanged: (value) => provider.selectEmployee(value as String?),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _message(String message) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _empty(LeaveBalanceProvider provider) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.account_balance_wallet_outlined, size: 62),
              const SizedBox(height: 12),
              const Text('No Leave Balances Found'),
              const SizedBox(height: 8),
              const Text(
                'Try adjusting your search or filters, or create a leave balance.',
                textAlign: TextAlign.center,
              ),
              if (provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreate(provider),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create Leave Balance'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LeaveBalanceListCard extends StatelessWidget {
  final LeaveBalanceListItemModel balance;
  final VoidCallback? onCarryForward;
  final VoidCallback? onHistory;

  const LeaveBalanceListCard({
    super.key,
    required this.balance,
    this.onCarryForward,
    this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 2,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              OutlinedChip(
                                label: balance.employee.employeeId,
                                color: AppTheme.secondaryColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                              ),

                              GenericChip(
                                label: balance.leavePolicy.leaveType,
                                color: Colors.teal,
                              ),
                            ],
                          ),
                        ),

                        Text(
                          balance.employee.fullName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).textTheme.bodyMedium?.color,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),

                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'carry_forward') onCarryForward?.call();
                    if (value == 'history') onHistory?.call();
                  },
                  itemBuilder: (_) => [
                    if (onCarryForward != null) ...[
                      const PopupMenuItem(
                        value: 'carry_forward',
                        child: Text('Carry Forward'),
                      ),
                    ],

                    if (onHistory != null) ...[
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('View History'),
                      ),
                    ],
                  ],
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  IconLeadingRow(
                    icon: Icons.badge_outlined,
                    iconSize: Theme.of(context).textTheme.bodySmall?.fontSize,
                    iconAlignment: CrossAxisAlignment.start,
                    textChild: [
                      balance.employee.designation,
                      balance.employee.department,
                    ].where((value) => value.isNotEmpty).join(' · '),
                    textStyle: Theme.of(context).textTheme.labelLarge,
                  ),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      color: Colors.blueGrey.withAlpha(40),
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Year:',
                          value: balance.year.toString(),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Balance:',
                          value: '${_formatBalance(balance.leaveBalance)} days',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Available:',
                          value:
                              '${_formatBalance(balance.availableBalance)} days',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Used:',
                          value:
                              '${_formatBalance(balance.totalUsedDays)} days',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Carry Forward:',
                          value:
                              '${_formatBalance(balance.carryForwardBalance)} days',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
