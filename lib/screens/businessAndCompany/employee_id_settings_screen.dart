import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/businessCompany/employee_id_settings_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/businessCompanyProviders/employee_id_settings_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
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
import 'modals/employee_id_settings_modals.dart';
import 'modals/employee_id_settings_tool_modals.dart';
import 'utils/company_group_utils.dart';
import 'utils/employee_id_settings_utils.dart';
import '../../routes/app_navigation.dart';

/// Employee ID Settings (`employee-id-settings`): how a company builds its
/// employee IDs — which prefixes, the format, the number's length and start.
/// The list is scoped to one company (it has at most one record), with search
/// (company, format template, case style, separator), an ID format and a status
/// filter. A card opens the details page, where the settings are edited or
/// deleted; the card's own menu holds the ID tools (preview, generate, analyze)
/// and the record's history.
class EmployeeIdSettingsScreen extends StatefulWidget {
  const EmployeeIdSettingsScreen({super.key});

  @override
  State<EmployeeIdSettingsScreen> createState() =>
      _EmployeeIdSettingsScreenState();
}

class _EmployeeIdSettingsScreenState extends State<EmployeeIdSettingsScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterFormatSearchController =
      TextEditingController();
  final TextEditingController _filterStatusSearchController =
      TextEditingController();

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<EmployeeIdSettingsProvider>();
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
    _filterFormatSearchController.dispose();
    _filterStatusSearchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  /// The list is scoped to a company, so the utils (which choose the first one)
  /// load first and the first page after them.
  Future<void> _loadData(
    EmployeeIdSettingsProvider provider, {
    bool force = false,
  }) async {
    await provider.fetchUtils(force: force);
    if (!mounted) return;
    await provider.fetchSettings();
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeIdSettingsProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await _loadData(provider, force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<EmployeeIdSettingsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<EmployeeIdSettingsProvider>().clearSearch();
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openDetails(EmployeeIdSettingsListItem settings) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.employeeIdSettingsDetails,
      arguments: settings.id,
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeIdSettingsModelHistory,
        fallbackModelName: 'Employee ID Settings',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    EmployeeIdSettingsListItem settings,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<EmployeeIdSettingsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: settings.id, force: true),
            title: 'Employee ID Settings History',
            moduleHeaderWidget: Text(
              settings.companyName,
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

  void _openSandbox(
    BuildContext context,
    EmployeeIdSettingsListItem settings,
    EmployeeIdSandboxMode mode,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeIdSandboxModal(setting: settings, mode: mode),
    );
  }

  void _openAnalysis(
    BuildContext context,
    EmployeeIdSettingsListItem settings,
  ) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeIdAnalysisModal(setting: settings),
    );
  }

  Future<void> _openCreateModal(
    BuildContext context,
    EmployeeIdSettingsProvider provider,
  ) async {
    final result = await showModalBottomSheet<EmployeeIdSettingsFormData>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeIdSettingsFormModal(
        companies: provider.companies,
        idFormats: provider.idFormats,
        paddingTypes: provider.paddingTypes,
        caseFormats: provider.caseFormats,
        preselectedCompanyId: provider.selectedCompanyId,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.createSettings(result);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeIdSettingsProvider>();

    return AppShell(
      currentRoute: AppRoutes.employeeIdSettings,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.settings.isNotEmpty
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
              key: const PageStorageKey('employee_id_settings_list'),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: 'Employee ID Settings',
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
                        hint: 'Search by company, format, case, separator...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Employee ID Settings Filters',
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
                        PermissionFeature.employeeIdSettings,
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
                        'Failed to load employee ID settings filters',
                  ),
                ] else if (provider.selectedCompanyId == null) ...[
                  _messageView('No companies are available to you.'),
                ] else if (provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
                  ),
                ] else if (provider.listStatus == DataUiStatus.error) ...[
                  _messageView(
                    provider.listError ?? 'Failed to load employee ID settings',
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

  Widget? _buildFab(BuildContext context, EmployeeIdSettingsProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Employee ID Settings History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      // New settings need a company to start in.
      if (provider.hasCreatePermission && provider.selectedCompanyId != null)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Employee ID Settings',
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

  Widget _buildListView(EmployeeIdSettingsProvider provider) {
    final settings = provider.settings;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: settings.length,
        itemBuilder: (context, index) {
          final item = settings[index];
          // The list is one company's; its short name is in the utils, not the
          // row.
          final company = provider.companies
              .where((c) => c.id == item.companyId)
              .firstOrNull;
          return EmployeeIdSettingsListCard(
            settings: item,
            companyShortName: company?.shortName ?? '',
            onTap: () => _openDetails(item),
            onPreview: () =>
                _openSandbox(context, item, EmployeeIdSandboxMode.preview),
            onGenerate: provider.hasGeneratePermission
                ? () => _openSandbox(
                    context,
                    item,
                    EmployeeIdSandboxMode.generate,
                  )
                : null,
            onAnalyze: () => _openAnalysis(context, item),
            onViewHistory: provider.hasAuditViewPermission
                ? () => _openHistoryByIdModal(context, item)
                : null,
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
        return Consumer<EmployeeIdSettingsProvider>(
          builder: (context, provider, _) {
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
                  _filterFormatSearchController.clear();
                  _filterStatusSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<EmployeeIdCompany>(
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
                EntityFilterDropdown<EmployeeIdChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'ID Format',
                  icon: Icons.pin_outlined,
                  defaultValue: 'All Formats',
                  items: provider.idFormats,
                  displayText: (f) => f.label,
                  idOf: (f) => f.value,
                  selectedId: provider.selectedIdFormat,
                  searchController: _filterFormatSearchController,
                  filterLocally: true,
                  onChanged: (value) {
                    provider.selectIdFormat(value as String?);
                    _filterFormatSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmployeeIdChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  defaultValue: 'All Statuses',
                  items: employeeIdStatusChoices,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: switch (provider.selectedIsActive) {
                    true => 'true',
                    false => 'false',
                    null => null,
                  },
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

  Widget _noItemsView(EmployeeIdSettingsProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.badge_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Employee ID Settings Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'This company has no employee ID settings yet. Create '
                          'them.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openCreateModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Employee ID Settings'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Employee ID Settings List Card ────────────────────────────────────────────

/// One company's ID settings. Tapping opens the details page; the menu holds
/// the ID tools (preview, generate, analyze) and the record's history, each
/// only when its callback is given (and the menu is absent with none).
///
/// Header: the case style (tinted chip) with the status chip (solid) at the
/// right, then the company name with its short name after it and a `Prefixes:`
/// line with one outlined chip per prefix in use. The translucent panel under the
/// header: the format, a sample
/// ID, the company prefix, the number's length and start, and when the settings
/// were created.
class EmployeeIdSettingsListCard extends StatelessWidget {
  final EmployeeIdSettingsListItem settings;

  /// The company's short name, which the row does not carry (empty to omit).
  final String companyShortName;
  final VoidCallback? onTap;
  final VoidCallback? onPreview;
  final VoidCallback? onGenerate;
  final VoidCallback? onAnalyze;
  final VoidCallback? onViewHistory;

  const EmployeeIdSettingsListCard({
    super.key,
    required this.settings,
    this.companyShortName = '',
    this.onTap,
    this.onPreview,
    this.onGenerate,
    this.onAnalyze,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final hasMenu =
        onPreview != null ||
        onGenerate != null ||
        onAnalyze != null ||
        onViewHistory != null;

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
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: hasMenu ? 8 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 2,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              Flexible(
                                child: EmployeeIdCaseChip(
                                  label: settings.caseLabel,
                                ),
                              ),

                              SolidColorChip(
                                label: settings.statusLabel,
                                color: employeeIdSettingsStatusColor(
                                  settings.isActive,
                                ),
                                fontSize: labelStyle?.fontSize,
                              ),
                            ],
                          ),

                          // The name in bodySmall's size with bodyMedium's
                          // colour; the short name follows it inline, in
                          // brackets, smaller and muted.
                          NameWithShortName(
                            name: settings.companyName,
                            shortName: companyShortName,
                          ),

                          // Each prefix in use is its own chip.
                          TitleValueText(
                            title: 'Prefixes:',
                            style: labelStyle,
                            widgetValue: Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: EmployeePrefixChips(
                                prefixes: settings.enabledPrefixes,
                              ),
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
                        if (onPreview != null)
                          PopupMenuItem(
                            onTap: onPreview,
                            child: const Text('Test Preview'),
                          ),
                        if (onGenerate != null)
                          PopupMenuItem(
                            onTap: onGenerate,
                            child: const Text('Generate Employee ID'),
                          ),
                        if (onAnalyze != null)
                          PopupMenuItem(
                            onTap: onAnalyze,
                            child: const Text('Analyze Sequences'),
                          ),
                        if (onViewHistory != null)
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
                    if (settings.formatLabel.isNotEmpty)
                      TitleValueText(
                        title: 'Format:',
                        value: settings.formatLabel,
                        style: labelStyle,
                      ),

                    if (settings.samplePreview.isNotEmpty)
                      TitleValueText(
                        title: 'Sample ID:',
                        value: settings.samplePreview,
                        style: labelStyle,
                        valueStyle: employeeIdTextStyle(
                          context,
                          base: labelStyle,
                        ),
                      ),

                    if (settings.companyPrefix.isNotEmpty)
                      TitleValueText(
                        title: 'Company prefix:',
                        value: settings.companyPrefix,
                        style: labelStyle,
                      ),

                    TitleValueText(
                      title: 'Number:',
                      value:
                          '${settings.idLength} digits, '
                          '${settings.paddingShortLabel}, '
                          'from #${settings.startingNumber}',
                      style: labelStyle,
                    ),

                    TitleValueText(
                      title: 'Created:',
                      value: formatCompanyGroupDate(settings.createdAt),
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
