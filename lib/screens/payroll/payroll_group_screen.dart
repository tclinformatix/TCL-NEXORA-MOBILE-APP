import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/payroll/payroll_group_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_group_provider.dart';
import '../../routes/app_navigation.dart';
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
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../businessAndCompany/utils/company_group_utils.dart';
import 'modals/payroll_group_modals.dart';

/// Payroll Groups (`payroll-group`): the named sets of employees ("Operators",
/// "Drivers") the payroll records sheet and the disbursement To Pay / Paid lists
/// can be filtered by, for one company. A working aid only — nothing in
/// calculation, accounting or reports reads a group.
///
/// Tapping a card opens its members; edit / delete / history are the card's own
/// menu. Create and edit are the form sheet's ([PayrollGroupFormModal]); the list
/// reloads when one saves.
class PayrollGroupScreen extends StatefulWidget {
  const PayrollGroupScreen({super.key});

  @override
  State<PayrollGroupScreen> createState() => _PayrollGroupScreenState();
}

class _PayrollGroupScreenState extends State<PayrollGroupScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<PayrollGroupProvider>();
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
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await _loadData(provider);
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// The list is scoped to a company, so the utils (which choose the first one)
  /// load first and the first page follows.
  Future<void> _loadData(
    PayrollGroupProvider provider, {
    bool force = false,
  }) async {
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    await provider.fetchGroups();
  }

  Future<void> _refresh() async {
    final provider = context.read<PayrollGroupProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<PayrollGroupProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<PayrollGroupProvider>().clearSearch();
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetailsModal(
    BuildContext context,
    PayrollGroupProvider provider,
    PayrollGroupModel group,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollGroupDetailsModal(
        group: group,
        load: () => provider.fetchGroupDetails(group.id),
      ),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.payrollGroupModelHistory,
        fallbackModelName: 'Payroll Group',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, PayrollGroupModel group) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<PayrollGroupProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: group.id, force: true),
            title: 'Payroll Group History',
            moduleHeaderWidget: Text(
              group.name,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  /// Opens the form sheet; it saves by itself and pops the saved group, after
  /// which the list reloads.
  Future<void> _openFormModal(
    BuildContext context,
    PayrollGroupProvider provider, {
    PayrollGroupModel? group,
  }) async {
    final saved = await showModalBottomSheet<PayrollGroupModel>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollGroupFormModal(
        repository: provider.repository,
        companies: provider.companies,
        preselectedCompanyId: provider.selectedCompanyId,
        initial: group,
      ),
    );
    if (saved == null) return;
    CustomToast.showToast(
      'Group "${saved.name}" saved',
      type: ToastType.success,
    );
    await provider.reloadAfterSave(created: group == null);
  }

  void _confirmDelete(
    BuildContext context,
    PayrollGroupProvider provider,
    PayrollGroupModel group,
  ) {
    var busy = false;
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Payroll Group',
        subtitle:
            'Are you sure you want to delete this payroll group? Its '
            'employees are released; payroll itself is not affected.',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              group.name,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              '${group.memberCount} member${group.memberCount == 1 ? '' : 's'}',
              style: Theme.of(dialogContext).textTheme.labelLarge,
            ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteGroup(group.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollGroupProvider>();

    return AppShell(
      currentRoute: AppRoutes.payrollGroup,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.groups.isNotEmpty
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              pageSize: provider.pageSize,
              onPageSizeChanged: provider.changePageSize,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.listStatus == DataUiStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      floatingActionButton: _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              key: const PageStorageKey('payroll_group_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Payroll Groups',
                  subtitle: provider.selectedCompany?.name,
                  appBarBottomWidget: PreferredSize(
                    preferredSize: const Size.fromHeight(kToolbarHeight + 6),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 16,
                        right: 16,
                        bottom: 8,
                        top: 6,
                      ),
                      child: CustomTextFormField(
                        controller: _searchController,
                        hint: 'Search by group name or employee ID...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Payroll Group Filters',
                          onPressed: () => Scaffold.of(context).openEndDrawer(),
                          icon: Badge(
                            isLabelVisible: provider.filterCount > 0,
                            label: Text('${provider.filterCount}'),
                            child: const Icon(Icons.filter_alt_rounded),
                          ),
                        ),
                        onChanged: (v) => _onSearchChanged(v ?? ''),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),

                if (provider.permissionStatus == DataUiStatus.initial ||
                    provider.permissionStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.payrollGroup,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.initial ||
                    provider.utilsStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.utilsError ??
                        'Failed to load payroll group filters',
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _messageView('No companies are available to you.'),
                ] else if (provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load payroll groups',
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  _noItemsView(provider),
                ] else if (provider.listStatus == DataUiStatus.initial) ...[
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
                ] else ...[
                  _buildListView(provider),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget? _buildFab(BuildContext context, PayrollGroupProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Payroll Group History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      // A new group needs a company to start in.
      if (provider.hasCreatePermission && provider.selectedCompanyId != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Payroll Group',
          onPressed: () => _openFormModal(context, provider),
        ),
    ];

    if (actions.isEmpty) return null;

    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }

    return ExpandableFab(
      distance: 112,
      children: [
        for (final action in actions)
          ActionButton(
            onPressed: action.onPressed,
            icon: action.icon,
            color: action.color,
            tooltip: action.tooltip,
          ),
      ],
    );
  }

  Widget _buildListView(PayrollGroupProvider provider) {
    final groups = provider.groups;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return PayrollGroupListCard(
            group: group,
            hasUpdatePermission: provider.hasUpdatePermission,
            hasDeletePermission: provider.hasDeletePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetailsModal(context, provider, group),
            onEdit: () => _openFormModal(context, provider, group: group),
            onDelete: () => _confirmDelete(context, provider, group),
            onViewHistory: () => _openHistoryByIdModal(context, group),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<PayrollGroupProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 2,
              // The company is the scope, so Reset clears the search and status.
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() => _searchController.clear());
              },
              children: [
                CompanyFilterDropdown<PayrollGroupCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectCompany(value as int?);
                    _filterCompanySearchController.clear();
                  },
                ),
                EntityFilterDropdown<bool>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  items: const [true, false],
                  displayText: (active) => active ? 'Active' : 'Inactive',
                  idOf: (active) => active,
                  selectedId: provider.isActiveFilter,
                  onChanged: (value) =>
                      provider.setActiveFilter(value as bool?),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _messageView(String message) {
    return SliverFillRemaining(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _noItemsView(PayrollGroupProvider provider) {
    final isFiltered = provider.hasActiveFilters;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.groups_2_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Payroll Groups Yet',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'Create a group to filter the payroll screens by it.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openFormModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Payroll Group'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Payroll Group List Card ───────────────────────────────────────────────────

/// One group: its name, status and member count, the description clipped to
/// three lines and when it was created. Tapping opens its members; the menu
/// holds the record's actions, each only when its permission is held (and the
/// menu is absent when none is).
class PayrollGroupListCard extends StatelessWidget {
  final PayrollGroupModel group;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  static const int _descriptionMaxLines = 3;

  const PayrollGroupListCard({
    super.key,
    required this.group,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canEdit = hasUpdatePermission && onEdit != null;
    final canDelete = hasDeletePermission && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final hasMenu = canEdit || canDelete || canViewHistory;
    final description = group.description.trim();
    final chipSize = theme.textTheme.labelLarge?.fontSize;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: hasMenu ? 8 : 0, right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      Text(
                        group.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          GenericChip(
                            label: group.isActive ? 'Active' : 'Inactive',
                            color: group.isActive ? Colors.green : Colors.grey,
                            fontSize: chipSize,
                          ),
                          GenericChip(
                            label:
                                '${group.memberCount} '
                                'member${group.memberCount == 1 ? '' : 's'}',
                            color: AppTheme.secondaryColor,
                            fontSize: chipSize,
                          ),
                        ],
                      ),
                      if (description.isNotEmpty)
                        Text(
                          description,
                          style: theme.textTheme.bodySmall,
                          maxLines: _descriptionMaxLines,
                          overflow: TextOverflow.ellipsis,
                        ),
                      TitleValueText(
                        title: 'Created:',
                        value: formatCompanyGroupDate(group.createdAt),
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),

              if (hasMenu)
                PopupMenuButton(
                  padding: EdgeInsets.zero,
                  itemBuilder: (context) => [
                    if (canEdit)
                      PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                    if (canDelete)
                      PopupMenuItem(
                        onTap: onDelete,
                        child: const Text('Delete'),
                      ),
                    if (canViewHistory)
                      PopupMenuItem(
                        onTap: onViewHistory,
                        child: const Text('View History'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
