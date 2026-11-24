import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/leaveManagement/leave_policy_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/leaveManagementProviders/leave_policy_provider.dart';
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
import 'modals/leave_policy_form_modal.dart';
import '../../routes/app_navigation.dart';

class LeavePolicyScreen extends StatefulWidget {
  const LeavePolicyScreen({super.key});

  @override
  State<LeavePolicyScreen> createState() => _LeavePolicyScreenState();
}

class _LeavePolicyScreenState extends State<LeavePolicyScreen> {
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _jumpController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<LeavePolicyProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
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
    _searchController.dispose();
    _companySearchController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) context.read<LeavePolicyProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<LeavePolicyProvider>().clearSearch();
  }

  Future<void> _refresh() async {
    final provider = context.read<LeavePolicyProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _openCreate(LeavePolicyProvider provider) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LeavePolicyFormModal.create(
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    await provider.createPolicy(result);
  }

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.leavePolicyDetails,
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
        baseEndpoint: ApiEndpoints.leavePolicyModelHistory,
        fallbackModelName: 'Leave Policy',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistory(LeavePolicyListItemModel policy) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<LeavePolicyProvider>(
        builder: (context, provider, __) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(policy.id, force: true),
          title: 'Leave Policy History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.leaveType ?? policy.leaveType,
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

  Future<void> _confirmDelete(
    LeavePolicyProvider provider,
    LeavePolicyListItemModel policy,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Leave Policy',
        subtitle: 'Delete “${policy.leaveType}”?',
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          await provider.deletePolicy(policy.id);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeavePolicyProvider>();
    return AppShell(
      currentRoute: AppRoutes.leavePolicy,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.policies.isEmpty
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
                title: 'Leave Policies',
                subtitle: provider.selectedCompany?.name,
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search leave policies...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                      suffixIcon: IconButton(
                        tooltip: 'Leave Policy Filters',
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
              ),
              ..._body(provider),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(LeavePolicyProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 128),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.leavePolicy,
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
      return [_message('Select a company to load leave policies.')];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [_message(provider.listError ?? 'Failed to load leave policies')];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [_empty(provider)];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 80),
        sliver: SliverList.builder(
          itemCount: provider.policies.length,
          itemBuilder: (context, index) {
            final policy = provider.policies[index];
            return InkWell(
              onTap: () => _openDetails(policy.id),
              child: LeavePolicyListCard(
                policy: policy,
                onHistory: provider.hasAuditViewPermission
                    ? () => _openHistory(policy)
                    : null,
                onDelete: provider.hasDeletePermission
                    ? () => _confirmDelete(provider, policy)
                    : null,
              ),
            );
          },
        ),
      ),
    ];
  }

  Widget? _buildFab(LeavePolicyProvider provider) {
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
          tooltip: 'Leave Policy Audit History',
        ),
      if (provider.hasCreatePermission)
        ActionButton(
          onPressed: () => _openCreate(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Leave Policy',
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
        return Consumer<LeavePolicyProvider>(
          builder: (context, provider, _) => FeatureFilterDrawer(
            width: width,
            maxHeight: constraints.maxHeight,
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 2,
            onReset: () {
              _companySearchController.clear();
              _searchController.clear();
              setState(() {});
              provider.resetFilters();
            },
            children: [
              CompanyFilterDropdown<LeavePolicyCompanyModel>(
                isDense: true,
                width: width,
                items: provider.companies,
                displayText: (company) => company.name,
                idOf: (company) => company.id,
                selectedId: provider.selectedCompanyId,
                searchController: _companySearchController,
                onChanged: (value) => provider.selectCompany(value as int?),
              ),
              EntityFilterDropdown<LeavePolicyStatusOption>(
                isDense: true,
                width: width,
                label: 'Status',
                icon: Icons.toggle_on_outlined,
                defaultValue: 'All Statuses',
                items: provider.statusOptions,
                displayText: (status) => status.label,
                idOf: (status) => status.value,
                selectedId: provider.selectedStatus,
                onChanged: (value) => provider.selectStatus(value as bool?),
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

  Widget _empty(LeavePolicyProvider provider) {
    final filtered =
        _searchController.text.isNotEmpty || provider.selectedStatus != null;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                filtered ? Icons.search_off_rounded : Icons.policy_outlined,
                size: 62,
              ),
              const SizedBox(height: 12),
              Text(filtered ? 'No Results Found' : 'No Leave Policies Found'),
              const SizedBox(height: 8),
              Text(
                filtered
                    ? 'Try adjusting your search or status filter.'
                    : 'Create a leave policy for the selected company.',
                textAlign: TextAlign.center,
              ),
              if (!filtered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreate(provider),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Create Leave Policy'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class LeavePolicyListCard extends StatelessWidget {
  final LeavePolicyListItemModel policy;
  final VoidCallback? onHistory;
  final VoidCallback? onDelete;

  const LeavePolicyListCard({
    super.key,
    required this.policy,
    this.onHistory,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // CircleAvatar(
                //   backgroundColor: AppTheme.primaryColor.withAlpha(35),
                //   foregroundColor: AppTheme.primaryColor,
                //   child: const Icon(Icons.event_note_rounded),
                // ),
                // const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                policy.leaveType,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            SolidColorChip(
                              label: policy.isActive ? 'Active' : 'Inactive',
                              color: policy.isActive
                                  ? Colors.green
                                  : Colors.grey,
                              fontSize: Theme.of(
                                context,
                              ).textTheme.labelLarge?.fontSize,
                            ),
                          ],
                        ),

                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            OutlinedChip(
                              label: '${policy.leaveDaysPerYear} days / year',
                              color: Colors.blue,
                            ),
                            OutlinedChip(
                              label: policy.isPaid ? 'Paid' : 'Unpaid',
                              color: policy.isPaid ? Colors.green : Colors.grey,
                            ),
                            if (policy.includeEarnedLeave) ...[
                              const GenericChip(
                                label: 'Earned Leave',
                                color: Colors.cyan,
                              ),
                            ],
                            if (policy.isSpecialLeave) ...[
                              const GenericChip(
                                label: 'Special Leave',
                                color: Colors.orange,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (onHistory != null || onDelete != null)
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'history') onHistory?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (_) => [
                      if (onHistory != null)
                        const PopupMenuItem(
                          value: 'history',
                          child: Text('View History'),
                        ),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                    ],
                  ),
              ],
            ),

            if (policy.createdAt != null) ...[
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text(
                  'Created ${DateFormat('dd MMM yyyy').format(policy.createdAt!.toLocal())}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
