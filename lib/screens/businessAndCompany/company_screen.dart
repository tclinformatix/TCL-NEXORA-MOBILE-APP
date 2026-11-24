import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/company_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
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
import 'modals/company_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/company_utils.dart';
import '../../routes/app_navigation.dart';

/// Company (`company`): a paginated list with search (name, short name, city,
/// and the stored type / country / status codes) and two filters, company type
/// and status. A card opens the details page, where a company is edited; the
/// card's own menu holds the record's history. There is no delete: the API has
/// none.
class CompanyScreen extends StatefulWidget {
  const CompanyScreen({super.key});

  @override
  State<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends State<CompanyScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterTypeSearchController =
      TextEditingController();
  final TextEditingController _filterStatusSearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<CompanyProvider>();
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
    _filterTypeSearchController.dispose();
    _filterStatusSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// Nothing in the list is scoped by a utils value, so the filter options, the
  /// first page and the country names (a best-effort extra: the cards fall back
  /// to the stored code) all load together.
  Future<void> _loadData(CompanyProvider provider, {bool force = false}) {
    return Future.wait([
      provider.fetchUtils(force: force),
      provider.loadCountries(),
      provider.fetchCompanies(),
    ]);
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<CompanyProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<CompanyProvider>().clearSearch();
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(CompanyModel company) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyDetails,
      arguments: company.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyModelHistory,
        fallbackModelName: 'Company',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, CompanyModel company) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: company.id, force: true),
            title: 'Company History',
            moduleHeaderWidget: Text(
              company.name,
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
    CompanyProvider provider,
  ) async {
    final result = await showModalBottomSheet<CompanyFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyFormModal(geo: provider.geo),
    );

    if (result == null || !context.mounted) return;
    await provider.createCompany(result);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyProvider>();

    return AppShell(
      currentRoute: AppRoutes.company,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.companies.isNotEmpty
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
              key: const PageStorageKey('company_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Company',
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
                        hint:
                            'Search by name, short name, city, type or status...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Company Filters',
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
                        PermissionFeature.company,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load companies',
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

  Widget? _buildFab(BuildContext context, CompanyProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (provider.hasCreatePermission)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company',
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

  Widget _buildListView(CompanyProvider provider) {
    final companies = provider.companies;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: companies.length,
        itemBuilder: (context, index) {
          final company = companies[index];
          return CompanyListCard(
            company: company,
            countryName: provider.countryName(company.country),
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(company),
            onViewHistory: () => _openHistoryByIdModal(context, company),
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
        return Consumer<CompanyProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 2,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _filterTypeSearchController.clear();
                  _filterStatusSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                EntityFilterDropdown<CompanyChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Company Type',
                  icon: Icons.business_center_outlined,
                  defaultValue: 'All Company Types',
                  items: provider.companyTypes,
                  displayText: (t) => t.label,
                  idOf: (t) => t.value,
                  selectedId: provider.selectedCompanyType,
                  searchController: _filterTypeSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectCompanyType(value as String?);
                    _filterTypeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<CompanyChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.statuses,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedStatus,
                  searchController: _filterStatusSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectStatus(value as String?);
                    _filterStatusSearchController.clear();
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

  Widget _noItemsView(CompanyProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.business_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Companies Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No companies found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Company'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Company List Card ─────────────────────────────────────────────────────────

/// One company. Tapping opens the details page; the menu holds the record's
/// history, only when the user may view it (and is absent otherwise).
///
/// Header: the logo, then the company type chip with the status chip at the
/// right, the name with its short name inline after it (`Name [SHORT]`), and the
/// menu. The translucent panel under the header: the company group, where it is,
/// its role in the group (a parent only) and when it was created.
class CompanyListCard extends StatelessWidget {
  final CompanyModel company;

  /// The country's display name ("Bangladesh" for `BD`); the code itself until
  /// the country list has loaded.
  final String countryName;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onViewHistory;

  const CompanyListCard({
    super.key,
    required this.company,
    required this.countryName,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final location = formatHeadquarters(
      city: company.city,
      countryName: countryName,
    );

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
                spacing: 8,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: hasMenu ? 8 : 0),
                    child: CompanyLogo(url: company.avatarUrl, size: 44),
                  ),

                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasMenu ? 8 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 16,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              children: [
                                OutlinedChip(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  label: company.typeLabel,
                                  fontSize: labelStyle?.fontSize,
                                  color: Colors.blue
                                ),

                                SolidColorChip(
                                  label: company.statusLabel,
                                  color: companyStatusColor(company.status),
                                  fontSize: labelStyle?.fontSize,
                                ),
                              ],
                            ),
                          ),

                          // The short name follows the name inline, in
                          // brackets, smaller and muted (as on the company
                          // location card).
                          NameWithShortName(
                            name: company.name,
                            shortName: company.shortName,
                            nameStyle: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (hasMenu)
                    PopupMenuButton(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),

              Container(
                width: double.infinity,
                margin: EdgeInsets.only(right: hasMenu ? 8 : 0, top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                    if (company.companyGroupName.isNotEmpty)
                      TitleValueText(
                        title: 'Group:',
                        value: company.companyGroupName,
                        style: labelStyle,
                      ),

                    if (location != null)
                      TitleValueText(
                        title: 'Location:',
                        value: location,
                        style: labelStyle,
                      ),

                    if (company.isParentCompany)
                      TitleValueText(
                        title: 'Role:',
                        value: 'Parent company',
                        style: labelStyle,
                      ),

                    TitleValueText(
                      title: 'Created:',
                      value: formatCompanyGroupDate(company.createdAt),
                      style: labelStyle,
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
