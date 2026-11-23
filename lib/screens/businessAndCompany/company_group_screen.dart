import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/company_group_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/company_group_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/company_group_modals.dart';
import 'utils/company_group_utils.dart';
import '../../routes/app_navigation.dart';

/// Company Group (`company-group`): a paginated list with search (name or
/// website). There are no filters, so no filter drawer and no utils call. A
/// card opens the details page; the card's own menu holds delete and history.
class CompanyGroupScreen extends StatefulWidget {
  const CompanyGroupScreen({super.key});

  @override
  State<CompanyGroupScreen> createState() => _CompanyGroupScreenState();
}

class _CompanyGroupScreenState extends State<CompanyGroupScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<CompanyGroupProvider>();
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
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// The country names are a best-effort extra (the cards fall back to the
  /// stored code), so the list never waits on them.
  Future<void> _loadData(CompanyGroupProvider provider) {
    return Future.wait([
      provider.loadCountries(),
      provider.fetchCompanyGroups(),
    ]);
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyGroupProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<CompanyGroupProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<CompanyGroupProvider>().clearSearch();
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(CompanyGroupModel group) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.companyGroupDetails,
      arguments: group.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyGroupModelHistory,
        fallbackModelName: 'Company Group',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, CompanyGroupModel group) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyGroupProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: group.id, force: true),
            title: 'Company Group History',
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

  Future<void> _openCreateModal(
    BuildContext context,
    CompanyGroupProvider provider,
  ) async {
    final result = await showModalBottomSheet<CompanyGroupFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyGroupFormModal(geo: provider.geo),
    );

    if (result == null || !context.mounted) return;
    await provider.createCompanyGroup(result);
  }

  void _confirmDelete(
    BuildContext context,
    CompanyGroupProvider provider,
    CompanyGroupModel group,
  ) {
    var busy = false;
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Group',
        subtitle: 'Are you sure you want to delete this company group?',
        content: Text(
          group.name,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteCompanyGroup(group.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyGroupProvider>();

    return AppShell(
      currentRoute: AppRoutes.companyGroup,
      bottomNavBar: provider.companyGroups.isNotEmpty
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
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          key: const PageStorageKey('company_group_list'),
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              title: 'Company Group',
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
                    hint: 'Search by group name or website...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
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
                    PermissionFeature.companyGroup,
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
                provider.listError ?? 'Failed to load company groups',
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
      ),
    );
  }

  Widget? _buildFab(BuildContext context, CompanyGroupProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company Group History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (provider.hasCreatePermission)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company Group',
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

  Widget _buildListView(CompanyGroupProvider provider) {
    final groups = provider.companyGroups;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];
          return CompanyGroupListCard(
            group: group,
            countryName: provider.countryName(group.headquartersCountry),
            hasDeletePermission: provider.hasDeletePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetails(group),
            onDelete: () => _confirmDelete(context, provider, group),
            onViewHistory: () => _openHistoryByIdModal(context, group),
          );
        },
      ),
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

  Widget _noItemsView(CompanyGroupProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.apartment_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Company Groups Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search.'
                    : 'No company groups found. Create the first one.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Company Group'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Company Group List Card ───────────────────────────────────────────────────

/// One company group: its logo, name, headquarters, website and company count.
/// Tapping opens the details page; the menu holds delete and history, each only
/// when its permission is held (and the menu is absent when neither is).
class CompanyGroupListCard extends StatelessWidget {
  final CompanyGroupModel group;

  /// The country's display name ("Bangladesh" for `BD`); the code itself until
  /// the country list has loaded.
  final String countryName;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const CompanyGroupListCard({
    super.key,
    required this.group,
    required this.countryName,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onTap,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canDelete = hasDeletePermission && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;
    final hasMenu = canDelete || canViewHistory;
    final headquarters = formatHeadquarters(
      city: group.headquartersCity,
      countryName: countryName,
    );
    final companyLabel = group.companyCount == 1
        ? '1 company'
        : '${group.companyCount} companies';

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(10, hasMenu ? 0 : 10, hasMenu ? 0 : 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Padding(
                padding: EdgeInsets.only(top: hasMenu ? 10 : 0),
                child: CompanyGroupLogo(url: group.avatarUrl),
              ),

              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: hasMenu ? 10 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        group.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      if (headquarters != null)
                        _IconLine(
                          icon: Icons.location_on_outlined,
                          text: headquarters,
                        ),

                      if (group.website.isNotEmpty)
                        _IconLine(
                          icon: Icons.language_rounded,
                          text: websiteLabel(group.website),
                        ),

                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (group.companyCount > 0)...[
                              GenericChip(
                                label: companyLabel,
                                color: AppTheme.primaryColor,
                                fontSize: theme.textTheme.labelLarge?.fontSize,
                              ),
                            ],

                            Text(
                              'Created ${formatCompanyGroupDate(group.createdAt)}',
                              style: theme.textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (hasMenu)
                PopupMenuButton(
                  itemBuilder: (context) => [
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

class _IconLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _IconLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 14, color: theme.textTheme.labelLarge?.color),
        ),
        Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
      ],
    );
  }
}
