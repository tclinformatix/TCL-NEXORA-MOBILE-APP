import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/manual_tax_models.dart';
import '../../models/payroll/tax_common_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/payrollProviders/manual_tax_provider.dart';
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
import 'modals/manual_tax_modals.dart';
import 'utils/tax_utils.dart';

/// Manual Tax (`manual-tax`): the fixed tax amount set for individual
/// employees. A paginated list with a filter drawer; the details endpoint
/// answers the same serializer as the list, so tapping a card opens a read-only
/// sheet and edit / delete / history are the card's own menu.
class ManualTaxScreen extends StatefulWidget {
  const ManualTaxScreen({super.key});

  @override
  State<ManualTaxScreen> createState() => _ManualTaxScreenState();
}

class _ManualTaxScreenState extends State<ManualTaxScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  // One controller per searchable dropdown, never shared (the dropdown
  // remembers its pick against it) and kept here so a closed drawer does not
  // lose a server-searched selection.
  final TextEditingController _companySearchController =
      TextEditingController();
  final TextEditingController _locationSearchController =
      TextEditingController();
  final TextEditingController _departmentSearchController =
      TextEditingController();
  final TextEditingController _designationSearchController =
      TextEditingController();
  final TextEditingController _employeeSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _departmentDebounce;
  Timer? _designationDebounce;
  Timer? _employeeDebounce;

  @override
  void initState() {
    super.initState();
    _locationSearchController.addListener(_onLocationSearchChanged);
    _departmentSearchController.addListener(_onDepartmentSearchChanged);
    _designationSearchController.addListener(_onDesignationSearchChanged);
    _employeeSearchController.addListener(_onEmployeeSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<ManualTaxProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
    });
  }

  @override
  void dispose() {
    _jumpController.dispose();
    _searchController.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    _designationSearchController.dispose();
    _employeeSearchController.dispose();
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _designationDebounce?.cancel();
    _employeeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<ManualTaxProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ManualTaxProvider>().clearSearch();
  }

  // The four pickers are server-searched: the dropdown's own search box filters
  // nothing, so its controller is listened to and the text sent on, debounced.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().searchLocations(
        _locationSearchController.text,
      );
    });
  }

  void _onDepartmentSearchChanged() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().searchDepartments(
        _departmentSearchController.text,
      );
    });
  }

  void _onDesignationSearchChanged() {
    _designationDebounce?.cancel();
    _designationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().searchDesignations(
        _designationSearchController.text,
      );
    });
  }

  void _onEmployeeSearchChanged() {
    _employeeDebounce?.cancel();
    _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<ManualTaxProvider>().searchEmployees(
        _employeeSearchController.text,
      );
    });
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetailsModal(BuildContext context, ManualTaxModel record) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => ManualTaxDetailsModal(record: record),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.manualTaxModelHistory,
        fallbackModelName: 'Manual Tax',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, ManualTaxModel record) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ManualTaxProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: record.id, force: true),
            title: 'Manual Tax History',
            moduleHeaderWidget: Text(
              record.employeeName.isEmpty
                  ? record.employeeId
                  : '${record.employeeName} (${record.employeeId})',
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

  Future<void> _openCreateModal(
    BuildContext context,
    ManualTaxProvider provider,
  ) async {
    // The form's own employee list is loaded as it opens (the sheet shows what
    // has arrived so far).
    unawaited(provider.loadFormEmployees());
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          ManualTaxFormModal(companyName: provider.selectedCompany?.name ?? ''),
    );

    if (result == null || !context.mounted) return;
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    await provider.createManualTax({'company': companyId, ...result});
  }

  Future<void> _openEditModal(
    BuildContext context,
    ManualTaxProvider provider,
    ManualTaxModel record,
  ) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          ManualTaxFormModal(companyName: record.companyName, initial: record),
    );

    if (result == null || !context.mounted) return;
    await provider.updateManualTax(record.id, result);
  }

  void _confirmDelete(
    BuildContext context,
    ManualTaxProvider provider,
    ManualTaxModel record,
  ) {
    var busy = false;
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Manual Tax',
        subtitle:
            'Are you sure you want to delete this manual tax? The employee\'s '
            'tax is worked out from the tax brackets again.',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              record.employeeName.isEmpty
                  ? record.employeeId
                  : record.employeeName,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              '${record.employeeId} · ${formatTaxAmount(record.amount)}',
              style: Theme.of(dialogContext).textTheme.labelLarge,
            ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteManualTax(record.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ManualTaxProvider>();

    return AppShell(
      currentRoute: AppRoutes.taxManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.manualTaxes.isNotEmpty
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
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  leading: IconButton(
                    tooltip: 'Back to tax management',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  title: 'Manual Tax',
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
                        hint: 'Search by employee name or ID...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Manual Tax Filters',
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
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 90),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.manualTax,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 90),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.utilsError ?? 'Failed to load filter data',
                  ),
                ] else if (provider.selectedCompany == null &&
                    provider.utilsStatus == DataUiStatus.loaded) ...[
                  _noCompanySelectedView(),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load manual taxes',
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

  Widget? _buildFab(BuildContext context, ManualTaxProvider provider) {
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
          tooltip: 'View Manual Tax History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Add Manual Tax',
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

  Widget _buildListView(ManualTaxProvider provider) {
    final records = provider.manualTaxes;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: records.length,
        itemBuilder: (context, index) {
          final record = records[index];
          return ManualTaxListCard(
            record: record,
            hasUpdatePermission: provider.hasUpdatePermission,
            hasDeletePermission: provider.hasDeletePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetailsModal(context, record),
            onEdit: () => _openEditModal(context, provider, record),
            onDelete: () => _confirmDelete(context, provider, record),
            onViewHistory: () => _openHistoryByIdModal(context, record),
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
        return Consumer<ManualTaxProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 5,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _companySearchController.clear();
                  _locationSearchController.clear();
                  _departmentSearchController.clear();
                  _designationSearchController.clear();
                  _employeeSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<TaxCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _companySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _companySearchController.clear();
                  },
                ),

                EntityFilterDropdown<TaxScopeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  items: provider.locationOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _locationSearchController,
                  hasMore: provider.locationOptions.hasMore,
                  isLoadingMore: provider.locationOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _locationSearchController.clear();
                  },
                ),

                EntityFilterDropdown<TaxScopeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department',
                  icon: Icons.groups_2_outlined,
                  defaultValue: 'All Departments',
                  items: provider.departmentOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _departmentSearchController,
                  hasMore: provider.departmentOptions.hasMore,
                  isLoadingMore: provider.departmentOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _departmentSearchController.clear();
                  },
                ),

                EntityFilterDropdown<TaxScopeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Designation',
                  icon: Icons.work_outline_rounded,
                  defaultValue: 'All Designations',
                  items: provider.designationOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.id,
                  selectedId: provider.selectedDesignationId,
                  searchController: _designationSearchController,
                  hasMore: provider.designationOptions.hasMore,
                  isLoadingMore: provider.designationOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreDesignations,
                  onChanged: (id) {
                    provider.selectDesignation(id as int?);
                    _designationSearchController.clear();
                  },
                ),

                EntityFilterDropdown<ManualTaxEmployeeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Employee',
                  icon: Icons.person_outline_rounded,
                  defaultValue: 'All Employees',
                  searchHint: 'Search by name or ID',
                  items: provider.employeeOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _employeeSearchController,
                  hasMore: provider.employeeOptions.hasMore,
                  isLoadingMore: provider.employeeOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _employeeSearchController.clear();
                  },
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

  Widget _noItemsView(ManualTaxProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.payments_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Manual Taxes Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No manual taxes found. Add the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Manual Tax'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _noCompanySelectedView() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No Company Selected.\nSelect a company from filters to load Manual Taxes.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

// ── Manual Tax List Card ──────────────────────────────────────────────────────

/// One manual tax. The card opens the details sheet; the menu holds the
/// record's actions, each only when its permission is held (and the menu is
/// absent when none is).
class ManualTaxListCard extends StatelessWidget {
  final ManualTaxModel record;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const ManualTaxListCard({
    super.key,
    required this.record,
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
                        spacing: 2,
                        children: [
                          GenericChip(
                            label: record.employeeId,
                            color: AppTheme.primaryColor,
                            fontSize: theme.textTheme.labelLarge?.fontSize,
                          ),
                          Text(
                            record.employeeName.isEmpty
                                ? record.employeeId
                                : record.employeeName,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu) ...[
                    PopupMenuButton(
                      itemBuilder: (context) => [
                        if (canEdit)
                          PopupMenuItem(
                            onTap: onEdit,
                            child: const Text('Edit'),
                          ),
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
                ],
              ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: ShapeDecoration(
                  color: Colors.blueGrey.withAlpha(40),
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Wrap(
                  spacing: 30,
                  runSpacing: 2,
                  children: [
                    TitleValueText(
                      title: 'Tax Amount:',
                      value: formatTaxAmount(record.amount),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Updated:',
                      value: formatTaxDate(record.updatedAt?.toLocal()),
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
