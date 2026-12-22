import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/attendance_pay_rule_models.dart';
import '../../models/payroll/payroll_settings_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/payrollProviders/attendance_pay_rule_provider.dart';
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
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/attendance_pay_preview_modal.dart';
import 'modals/attendance_pay_rule_modals.dart';
import 'utils/payroll_settings_utils.dart';

/// Attendance Pay Rules: what a day of each attendance status is worth, as a
/// list. It is a page of Payroll Settings (same `payroll-settings` permission),
/// opened from a tile there on the company that screen was on.
///
/// No pagination: the endpoint returns a company's whole rule set at once,
/// because a narrower rule only reads correctly beside the one it overrides.
/// There is no details endpoint either, so tapping a card opens a read-only
/// sheet of what the row carries and the actions are the card's menu.
class AttendancePayRulesScreen extends StatefulWidget {
  /// The company to open on, when the user may see it.
  final int? initialCompanyId;

  const AttendancePayRulesScreen({super.key, this.initialCompanyId});

  @override
  State<AttendancePayRulesScreen> createState() =>
      _AttendancePayRulesScreenState();
}

class _AttendancePayRulesScreenState extends State<AttendancePayRulesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterDepartmentSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _departmentDebounce;

  @override
  void initState() {
    super.initState();
    _filterLocationSearchController.addListener(_onLocationSearchChanged);
    _filterDepartmentSearchController.addListener(_onDepartmentSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<AttendancePayRuleProvider>();
      provider.resetDataAndState();
      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils(preferredCompanyId: widget.initialCompanyId);
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _departmentDebounce?.cancel();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterDepartmentSearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<AttendancePayRuleProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<AttendancePayRuleProvider>().clearSearch();
  }

  // The dropdowns' search boxes have no change hook, so the controllers are
  // listened to and the server-side search debounced.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().searchLocations(
        _filterLocationSearchController.text,
      );
    });
  }

  void _onDepartmentSearchChanged() {
    _departmentDebounce?.cancel();
    _departmentDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<AttendancePayRuleProvider>().searchDepartments(
        _filterDepartmentSearchController.text,
      );
    });
  }

  // ── Sheets and dialogs ────────────────────────────────────────────────────

  void _openInfoSheet(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AttendancePayRulesInfoSheet(),
    );
  }

  void _openPreviewSheet(
    BuildContext context,
    AttendancePayRuleProvider provider,
  ) {
    final company = provider.selectedCompany;
    if (company == null) return;
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AttendancePayPreviewSheet(
        companyId: company.id,
        companyName: company.name,
      ),
    );
  }

  void _openDetailsModal(BuildContext context, AttendancePayRuleModel rule) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AttendancePayRuleDetailsModal(rule: rule),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.attendancePayRulesModelHistory,
        fallbackModelName: 'Attendance Pay Rule',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(
    BuildContext context,
    AttendancePayRuleModel rule,
  ) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<AttendancePayRuleProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: rule.id, force: true),
            title: 'Attendance Pay Rule History',
            moduleHeaderWidget: Text(
              '${rule.statusLabel} — ${rule.scopeLabel}',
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

  Future<void> _openFormModal(
    BuildContext context,
    AttendancePayRuleProvider provider, {
    AttendancePayRuleModel? rule,
  }) async {
    final company = provider.selectedCompany;
    if (company == null) return;

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => AttendancePayRuleFormModal(
        companyId: company.id,
        companyName: company.name,
        statusChoices: provider.statusChoices,
        modeChoices: provider.modeChoices,
        initial: rule,
      ),
    );

    if (result == null || !context.mounted) return;
    final notifier = context.read<AttendancePayRuleProvider>();
    if (rule == null) {
      await notifier.createRule(result);
    } else {
      await notifier.updateRule(rule.id, result);
    }
  }

  void _confirmDelete(
    BuildContext context,
    AttendancePayRuleProvider provider,
    AttendancePayRuleModel rule,
  ) {
    var busy = false;
    showAppDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Attendance Pay Rule',
        subtitle: rule.isCompanyWide
            ? 'Deleting a company-wide rule makes this status paid in full '
                  'again unless a broader rule still covers it. Deactivating '
                  'is the reversible way to say the same thing.'
            : 'Are you sure you want to delete this attendance pay rule?',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(
              rule.statusLabel,
              style: Theme.of(
                dialogContext,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              rule.scopeLabel,
              style: Theme.of(dialogContext).textTheme.labelLarge,
            ),
          ],
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          await provider.deleteRule(rule.id);
          if (!dialogContext.mounted) return;
          Navigator.pop(dialogContext);
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendancePayRuleProvider>();

    return AppShell(
      currentRoute: AppRoutes.payrollSettings,
      endDrawer: _buildFilters(),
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
                    tooltip: 'Back to payroll settings',
                    onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  ),
                  title: 'Attendance Pay Rules',
                  subtitle: provider.selectedCompany?.name,
                  actions: [
                    IconButton(
                      tooltip: 'About attendance pay rules',
                      onPressed: () => _openInfoSheet(context),
                      icon: const Icon(Icons.info_outline_rounded),
                    ),
                    if (provider.hasViewPermission &&
                        provider.selectedCompany != null)
                      IconButton(
                        tooltip: 'Preview deductions',
                        onPressed: () => _openPreviewSheet(context, provider),
                        icon: const Icon(Icons.calculate_outlined),
                      ),
                  ],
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
                        hint: 'Search by status, scope or rule type...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Attendance Pay Rule Filters',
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
                    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
                  ),
                ] else if (!provider.hasViewPermission) ...[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: NoPermissionDialog(
                      requiredPermission: PermissionCheckRequest(
                        PermissionFeature.payrollSettings,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 6, itemHeight: 110),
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
                    provider.listError ?? 'Failed to load attendance pay rules',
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

  Widget? _buildFab(BuildContext context, AttendancePayRuleProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;

    final actions = [
      if (provider.hasAuditViewModelPermission)
        (
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Attendance Pay Rule History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Attendance Pay Rule',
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

  Widget _buildListView(AttendancePayRuleProvider provider) {
    final rules = provider.rules;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 80),
      sliver: SliverList.builder(
        itemCount: rules.length,
        itemBuilder: (context, index) {
          final rule = rules[index];
          return AttendancePayRuleListCard(
            rule: rule,
            hasUpdatePermission: provider.hasUpdatePermission,
            hasDeletePermission: provider.hasDeletePermission,
            hasAuditViewPermission: provider.hasAuditViewPermission,
            onTap: () => _openDetailsModal(context, rule),
            onEdit: () => _openFormModal(context, provider, rule: rule),
            onDelete: () => _confirmDelete(context, provider, rule),
            onViewHistory: () => _openHistoryByIdModal(context, rule),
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
        return Consumer<AttendancePayRuleProvider>(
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
                  _searchController.clear();
                  _filterCompanySearchController.clear();
                  _filterLocationSearchController.clear();
                  _filterDepartmentSearchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<PayrollSettingsCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompany?.id,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterLocationSearchController.clear();
                    _filterDepartmentSearchController.clear();
                  },
                ),

                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Attendance Status',
                  icon: Icons.event_available_rounded,
                  defaultValue: 'All Statuses',
                  items: provider.statusChoices.entries.toList(growable: false),
                  displayText: (e) => e.value,
                  idOf: (e) => e.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (key) => provider.selectStatus(key as String?),
                ),

                EntityFilterDropdown<AttendancePayRuleScopeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  defaultValue: 'All Locations',
                  items: provider.locationOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  hasMore: provider.locationOptions.hasMore,
                  isLoadingMore: provider.locationOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _filterLocationSearchController.clear();
                  },
                ),

                EntityFilterDropdown<AttendancePayRuleScopeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Department',
                  icon: Icons.groups_2_outlined,
                  defaultValue: 'All Departments',
                  items: provider.departmentOptions.items,
                  displayText: (o) => o.label,
                  idOf: (o) => o.id,
                  selectedId: provider.selectedDepartmentId,
                  searchController: _filterDepartmentSearchController,
                  hasMore: provider.departmentOptions.hasMore,
                  isLoadingMore: provider.departmentOptions.isLoadingMore,
                  onLoadMore: provider.loadMoreDepartments,
                  onChanged: (id) {
                    provider.selectDepartment(id as int?);
                    _filterDepartmentSearchController.clear();
                  },
                ),

                EntityFilterDropdown<AttendancePayRuleActiveOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.activeOptions,
                  displayText: (o) => o.label,
                  idOf: (o) => o.value,
                  selectedId: provider.selectedActive,
                  onChanged: (value) => provider.selectActive(value as bool?),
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

  Widget _noItemsView(AttendancePayRuleProvider provider) {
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
                isFiltered
                    ? Icons.search_off_rounded
                    : Icons.event_available_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Attendance Pay Rules',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'No attendance pay rules match these filters.'
                    : 'No attendance pay rules for this company yet. '
                          'Every status is paid in full until one is set.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered &&
                  provider.hasCreatePermission &&
                  provider.selectedCompany != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openFormModal(context, provider),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Attendance Pay Rule'),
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
            'No Company Selected.\nSelect a company from filters to load Attendance Pay Rules.',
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

// ── Attendance Pay Rule List Card ─────────────────────────────────────────────

/// One rule. The card opens the details sheet; the menu holds the record's
/// actions, each only when its permission is held (and the menu is absent when
/// none is).
class AttendancePayRuleListCard extends StatelessWidget {
  final AttendancePayRuleModel rule;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const AttendancePayRuleListCard({
    super.key,
    required this.rule,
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
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final statusColor = attendancePayRuleStatusColor(rule.status);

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
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedChip(
                                  label: rule.scopeLabel,
                                  color: Colors.blue,
                                  fontSize: chipFontSize,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                ),
                                SolidColorChip(
                                  label: attendancePayRuleActiveLabel(
                                    rule.isActive,
                                  ),
                                  color: attendancePayRuleActiveColor(
                                    rule.isActive,
                                  ),
                                  fontSize: chipFontSize,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            rule.summary.isEmpty
                                ? rule.scopeLabel
                                : rule.summary,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.bodyMedium?.color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TitleValueText(
                            title: 'Attendance Status:',
                            style: theme.textTheme.labelLarge,
                            widgetValue: Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: GenericChip(
                                label: rule.statusLabel,
                                color: statusColor,
                                fontSize: chipFontSize,
                                padding: const EdgeInsets.symmetric(horizontal: 6,),
                              ),
                            ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Wrap(
                      spacing: 30,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Rule Type:',
                          value: rule.modeDisplay.isEmpty
                              ? rule.mode
                              : rule.modeDisplay,
                          style: theme.textTheme.labelLarge,
                        ),
                        if (rule.isThreshold)
                          TitleValueText(
                            title: 'Penalty:',
                            value:
                                'every ${formatPayrollDays(rule.occurrenceThreshold.toDouble())}'
                                ' · ${formatPayrollDays(rule.penaltyDays)}'
                                ' × ${formatPayrollPercent(rule.penaltyPercentage)}',
                            style: theme.textTheme.labelLarge,
                            valueStyle: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.dangerColor,
                            ),
                          )
                        else
                          TitleValueText(
                            title: 'Paid:',
                            value: formatPayrollPercent(rule.payPercentage),
                            style: theme.textTheme.labelLarge,
                          ),
                        TitleValueText(
                          title: 'Effective:',
                          value: attendancePayRuleEffectiveLabel(rule),
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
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
