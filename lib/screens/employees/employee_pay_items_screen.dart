import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_pay_item_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../providers/employeeProviders/employee_pay_items_provider.dart';
import '../../repositories/employeeRepositories/employee_bulk_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../salary/utils/salary_type_utils.dart';
import 'modals/employee_bulk_modals.dart';
import 'modals/employee_pay_item_bulk_assign_modal.dart';
import 'modals/employee_pay_item_form_modal.dart';
import 'utils/employee_pay_item_utils.dart';
import 'utils/employee_widgets.dart';
import '../../routes/app_navigation.dart';

/// The list of Employee Benefits or Employee Deductions: the allowances and
/// deductions each employee carries. One screen for both, driven by [config]
/// (the words, routes and feature key); `EmployeeBenefitsScreen` and
/// `EmployeeDeductionsScreen` only name the provider and the bulk repository.
///
/// A paginated list with a filter drawer (company → type, and the status) and a
/// search. A card opens the details page, where edit, delete and the full
/// record live; the card's own menu holds the record's audit history. The app
/// bar has **Bulk Assign** (its own button) and **Bulk** (a menu: upload and
/// upload history); the button at the bottom creates one record and shows the
/// feature's audit history.
class EmployeePayItemsScreen<P extends EmployeePayItemsProvider>
    extends StatefulWidget {
  final EmployeePayItemConfig config;

  /// The feature's bulk upload repository (its routes), read from the tree.
  final EmployeeBulkRepository Function(BuildContext context) bulkRepositoryOf;

  const EmployeePayItemsScreen({
    super.key,
    required this.config,
    required this.bulkRepositoryOf,
  });

  @override
  State<EmployeePayItemsScreen<P>> createState() =>
      _EmployeePayItemsScreenState<P>();
}

class _EmployeePayItemsScreenState<P extends EmployeePayItemsProvider>
    extends State<EmployeePayItemsScreen<P>> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();

  // Owned here rather than in the filter drawer, so EntityFilterDropdown keeps
  // showing a server-searched pick when the drawer is reopened.
  final _companySearchController = TextEditingController();
  final _typeSearchController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _typeDebounce;

  EmployeePayItemConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _typeSearchController.addListener(() {
      _typeDebounce?.cancel();
      _typeDebounce = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        context.read<P>().searchTypes(_typeSearchController.text);
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<P>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({'type': _typeSearchController}),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {'type': _typeSearchController});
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
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _typeSearchController.dispose();
    _searchDebounce?.cancel();
    _typeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<P>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<P>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<P>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openDetails(EmployeePayItem item, P provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    AppRoutes.navigatorKey.currentState?.pushNamed(
      _config.detailsRoute,
      arguments: EmployeePayItemDetailsArgs(id: item.id, companyId: company.id),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AuditHistoryModal(
        baseEndpoint: _config.modelHistoryEndpoint,
        fallbackModelName: _config.modelName,
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, EmployeePayItem item) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<P>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById('${item.id}', force: true),
            title: '${_config.modelName} History',
            moduleHeaderWidget: Text(
              '${item.displayName} - ${item.typeName}',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            data: provider.historyById,
            status: provider.historyStatus,
            error: provider.historyError,
          );
        },
      ),
    );
  }

  Future<void> _openCreateModal(BuildContext context, P provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeePayItemFormModal(
        config: _config,
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createItem(result);
  }

  Future<void> _openBulkAssign(BuildContext context, P provider) async {
    final company = provider.selectedCompany;
    if (company == null) return;
    final result = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeePayItemBulkAssignModal(
        config: _config,
        repository: provider.repository,
        companyId: company.id,
        companies: provider.companies,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.bulkCreate(result);
  }

  void _openBulkUpload(P provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeBulkUploadModal(
        companyId: company.id,
        companyName: company.name,
        repository: widget.bulkRepositoryOf(context),
        formats: provider.bulkFormats,
        title: 'Bulk Upload ${_config.title}',
        intro: _config.bulkIntro,
        rowNoun: _config.modelName.toLowerCase(),
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  void _openBulkHistory(P provider) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeBulkHistoryModal(
        companyId: company.id,
        repository: widget.bulkRepositoryOf(context),
        title: '${_config.modelName} Bulk Upload History',
        onCompleted: (_) {
          if (mounted) provider.refreshList();
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();

    return AppShell(
      currentRoute: _config.listRoute,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isNotEmpty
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
              key: PageStorageKey(_config.listRoute),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: _config.title,
                  subtitle: provider.selectedCompany?.name,
                  actions: _buildAppBarActions(context, provider),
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
                        hint: _config.searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: '${_config.title} Filters',
                          onPressed: () => Scaffold.of(context).openEndDrawer(),
                          icon: Badge(
                            isLabelVisible: provider.activeFilterCount > 0,
                            label: Text('${provider.activeFilterCount}'),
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
                        _config.feature,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  EmployeeMessageSliver(
                    message: provider.utilsError ?? 'Failed to load filters',
                    onRetry: () => provider.fetchUtils(force: true),
                  ),
                ] else if (provider.selectedCompany == null &&
                    provider.utilsStatus == DataUiStatus.loaded) ...[
                  EmployeeMessageSliver(
                    message:
                        'No Company Selected.\nSelect a company from filters '
                        'to load ${_config.title}.',
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  EmployeeMessageSliver(
                    message:
                        provider.listError ??
                        'Failed to load ${_config.title.toLowerCase()}',
                    onRetry: () =>
                        provider.fetchItems(page: provider.currentPage),
                  ),
                ] else if (provider.listStatus == DataUiStatus.empty) ...[
                  EmployeeEmptySliver(
                    filtered: provider.hasActiveFilters,
                    title: 'No ${_config.title} Found',
                    emptyMessage:
                        'No employee has a ${_config.lowerSingular} yet. '
                        'Create the first one.',
                    action: provider.hasCreatePermission
                        ? ElevatedButton.icon(
                            onPressed: () =>
                                _openCreateModal(context, provider),
                            icon: const Icon(Icons.add),
                            label: Text('Create ${_config.singular}'),
                          )
                        : null,
                  ),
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

  /// Bulk Assign and the Bulk menu, each only for those who may use it. Both
  /// need a company to act on.
  List<Widget> _buildAppBarActions(BuildContext context, P provider) {
    final hasCompany = provider.selectedCompany != null;
    final ready =
        provider.permissionStatus == DataUiStatus.loaded &&
        provider.hasViewPermission &&
        hasCompany;
    return [
      if (ready && provider.hasCreatePermission)
        IconButton(
          tooltip: 'Bulk Assign',
          onPressed: () => _openBulkAssign(context, provider),
          icon: const Icon(Icons.group_add_rounded),
        ),
      if (ready && provider.hasBulkUploadPermission) _buildBulkMenu(provider),
    ];
  }

  Widget _buildBulkMenu(P provider) {
    return PopupMenuButton<void>(
      tooltip: 'Bulk',
      icon: const Icon(Icons.layers_outlined),
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        PopupMenuItem(
          onTap: () => _openBulkUpload(provider),
          child: const _BulkMenuRow(
            icon: Icons.upload_file_rounded,
            label: 'Bulk Upload',
          ),
        ),
        PopupMenuItem(
          onTap: () => _openBulkHistory(provider),
          child: const _BulkMenuRow(
            icon: Icons.manage_history_rounded,
            label: 'Upload History',
          ),
        ),
      ],
    );
  }

  Widget? _buildFab(BuildContext context, P provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    final actions = [
      if (canShowModelHistory)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View ${_config.modelName} History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create ${_config.singular}',
          onPressed: () => _openCreateModal(context, provider),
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

  Widget _buildListView(P provider) {
    final items = provider.items;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return EmployeePayItemListCard(
            config: _config,
            item: item,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(item, provider),
            onViewHistory: () => _openHistoryByIdModal(context, item),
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
        return Consumer<P>(
          builder: (context, provider, _) {
            final optionsLoading =
                provider.optionsStatus == DataUiStatus.initial ||
                provider.optionsStatus == DataUiStatus.loading;
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _companySearchController.clear();
                  _typeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<EmployeeCompanyOption>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.companies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                    _typeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<EmployeePayItemTypeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: _config.typeLabel,
                  icon: _config.typeIcon,
                  defaultValue: 'All ${_config.typeLabel}s',
                  enabled: provider.selectedCompanyId != null,
                  disabledHint: 'Select a company first',
                  items: provider.typeOptions,
                  displayText: (t) => t.label,
                  idOf: (t) => t.id,
                  selectedId: provider.selectedTypeId,
                  searchController: _typeSearchController,
                  isLoading: optionsLoading,
                  hasMore: provider.typesHasMore,
                  isLoadingMore: provider.typesLoadingMore,
                  onLoadMore: provider.loadMoreTypes,
                  onChanged: (id) {
                    provider.selectType(id as int?);
                    _typeSearchController.clear();
                  },
                ),

                EntityFilterDropdown<SalaryTypeFlagOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  enabled: provider.selectedCompanyId != null,
                  disabledHint: 'Select a company first',
                  items: employeePayItemStatusOptions,
                  displayText: (o) => o.label,
                  idOf: (o) => o.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as bool?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// One line of the Bulk menu: an icon and what it does.
class _BulkMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _BulkMenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Icon(icon, size: 20),
        Flexible(child: Text(label)),
      ],
    );
  }
}

// ── List card ───────────────────────────────────────────────────────────────

/// One record. The card opens the details page; the menu holds the record's
/// audit history, and is absent when that permission is not held.
///
/// Header: the employee's ID and the status (a deduction adds its category), the
/// name, then the type. The panel under it: the amount and how it is worked out,
/// the period and — a benefit — whether it is taxable, or — a deduction — its
/// cap.
class EmployeePayItemListCard extends StatelessWidget {
  final EmployeePayItemConfig config;
  final EmployeePayItem item;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const EmployeePayItemListCard({
    super.key,
    required this.config,
    required this.item,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final maxAmount = item.maxAmount;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, hasMenu ? 0 : 8, hasMenu ? 0 : 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GenericChip(
                                  label: item.employeeId,
                                  color: AppTheme.secondaryColor,
                                  fontSize: chipFontSize,
                                ),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 2,
                                  children: [
                                    if (config.isDeduction &&
                                        item.category != null)
                                      OutlinedChip(
                                        label: employeePayItemCategoryLabel(
                                          item.category,
                                        ),
                                        color: employeePayItemCategoryColor(
                                          item.category,
                                        ),
                                        fontSize: chipFontSize,
                                      ),
                                    SolidColorChip(
                                      label: salaryTypeStatusLabel(
                                        item.isActive,
                                      ),
                                      color: salaryTypeStatusColor(
                                        item.isActive,
                                      ),
                                      fontSize: chipFontSize,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          Text(
                            item.displayName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          Text(
                            item.typeLabel,
                            style: theme.textTheme.labelLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu) ...[
                    PopupMenuButton(
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8, top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  children: [
                    TitleValueText(
                      title: 'Amount:',
                      value: employeePayItemAmount(item.amount),
                      style: theme.textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Type:',
                      value: employeePayItemCalculationLabel(
                        item.calculationType,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),

                    if (config.isDeduction &&
                        maxAmount != null &&
                        maxAmount > 0)
                      TitleValueText(
                        title: 'Max:',
                        value: employeePayItemAmount(maxAmount),
                        style: theme.textTheme.labelLarge,
                      ),

                    if (!config.isDeduction && item.isTaxable != null)
                      TitleValueText(
                        title: 'Tax:',
                        value: item.isTaxable! ? 'Taxable' : 'Exempt',
                        style: theme.textTheme.labelLarge,
                      ),

                    TitleValueText(
                      title: 'Period:',
                      value: employeePayItemPeriodLabel(
                        item.effectiveFrom,
                        item.effectiveTo,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
