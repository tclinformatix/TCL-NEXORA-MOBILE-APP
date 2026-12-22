import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/salaryProviders/bonus_record_provider.dart';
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
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'bonus_record_details_screen.dart';
import 'modals/bonus_record_decision_modals.dart';
import 'modals/bonus_record_form_modal.dart';
import 'utils/bonus_utils.dart';
import '../../routes/app_navigation.dart';

/// A filter dropdown's server-side search: debounces what is typed into its
/// search box and hands the text to [onSearch]. The box has no `onChanged` of
/// its own, so this listens on the controller.
///
/// [reset] empties the box without searching, for when the owner is reloading
/// the options itself (the drawer's Reset, a company change).
class _ServerSearch {
  final TextEditingController controller = TextEditingController();
  final void Function(String query) onSearch;
  Timer? _timer;
  String _last = '';

  _ServerSearch(this.onSearch) {
    controller.addListener(_changed);
  }

  void _changed() {
    final text = controller.text.trim();
    if (text == _last) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () {
      _last = text;
      onSearch(text);
    });
  }

  void reset() {
    _timer?.cancel();
    _last = '';
    controller.clear();
  }

  void dispose() {
    _timer?.cancel();
    controller.dispose();
  }
}

/// Bonus Records (`bonus-records`): a paginated list with a filter drawer and a
/// selection mode for bulk approve / reject. A card opens the details page,
/// where edit, delete and the single-record workflow live; the card's own menu
/// only holds the record's audit history.
class BonusRecordsScreen extends StatefulWidget {
  const BonusRecordsScreen({super.key});

  @override
  State<BonusRecordsScreen> createState() => _BonusRecordsScreenState();
}

class _BonusRecordsScreenState extends State<BonusRecordsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _dateFromController = TextEditingController();
  final TextEditingController _dateToController = TextEditingController();

  late final _ServerSearch _employeeSearch = _ServerSearch(
    (q) => context.read<BonusRecordProvider>().searchEmployees(q),
  );
  late final _ServerSearch _bonusTypeSearch = _ServerSearch(
    (q) => context.read<BonusRecordProvider>().searchBonusTypes(q),
  );
  late final _ServerSearch _payPeriodSearch = _ServerSearch(
    (q) => context.read<BonusRecordProvider>().searchPayPeriods(q),
  );

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<BonusRecordProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _employeeSearch.controller,
            'bonusType': _bonusTypeSearch.controller,
            'payPeriod': _payPeriodSearch.controller,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        final from = restored['dateFrom'] as DateTime?;
        final to = restored['dateTo'] as DateTime?;
        _dateFromController.text = from == null ? '' : formatBonusDate(from);
        _dateToController.text = to == null ? '' : formatBonusDate(to);
        restoreFilterPicks(restored['picks'], {
          'employee': _employeeSearch.controller,
          'bonusType': _bonusTypeSearch.controller,
          'payPeriod': _payPeriodSearch.controller,
        });
        setState(() {});
      }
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
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _dateFromController.dispose();
    _dateToController.dispose();
    _employeeSearch.dispose();
    _bonusTypeSearch.dispose();
    _payPeriodSearch.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BonusRecordProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BonusRecordProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BonusRecordProvider>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openDetails(BonusRecordModel record, int? companyId) {
    if (companyId == null) return;
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.bonusRecordDetails,
      arguments: BonusRecordDetailsArgs(id: record.id, companyId: companyId),
    );
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.bonusRecordModelHistory,
        fallbackModelName: 'Bonus Record',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, BonusRecordModel record) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<BonusRecordProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: record.id, force: true),
            title: 'Bonus Record History',
            moduleHeaderWidget: Text(
              '${record.employeeFullName} - ${record.bonusTypeName}',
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
    BonusRecordProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => BonusRecordFormModal(companyId: companyId),
    );

    if (result == null || !context.mounted) return;
    await provider.createBonusRecord(result);
  }

  Future<void> _openBulkDecision(
    BuildContext context,
    BonusRecordProvider provider,
    String action,
  ) async {
    if (!provider.hasSelection) return;
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => BonusBulkDecisionModal(
        action: action,
        records: provider.selectedRecords,
      ),
    );
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final provider = context.read<BonusRecordProvider>();
    final current = isFrom ? provider.dateFrom : provider.dateTo;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final text = formatBonusDate(picked);
    if (isFrom) {
      _dateFromController.text = text;
      await provider.setDateRange(from: picked, to: provider.dateTo);
    } else {
      _dateToController.text = text;
      await provider.setDateRange(from: provider.dateFrom, to: picked);
    }
  }

  void _clearDate({required bool isFrom}) {
    final provider = context.read<BonusRecordProvider>();
    if (isFrom) {
      _dateFromController.clear();
      provider.setDateRange(from: null, to: provider.dateTo);
    } else {
      _dateToController.clear();
      provider.setDateRange(from: provider.dateFrom, to: null);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BonusRecordProvider>();
    final isSelecting = provider.isSelectionMode;

    return AppShell(
      currentRoute: AppRoutes.bonusRecords,
      endDrawer: _buildFilters(),
      floatingActionButton: isSelecting
          ? _buildBulkActionBar(context, provider)
          : _buildFab(context, provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                key: const PageStorageKey('bonus_records'),
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: isSelecting
                        ? '${provider.selectedCount} Selected'
                        : 'Bonus Records',
                    subtitle: isSelecting
                        ? null
                        : provider.selectedCompany?.name,
                    appBarBottomWidget: PreferredSize(
                      preferredSize: Size.fromHeight(
                        kToolbarHeight + 6 + (isSelecting ? 28 : 0),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                              left: 16,
                              right: 16,
                              bottom: isSelecting ? 4 : 8,
                              top: 6,
                            ),
                            child: CustomTextFormField(
                              controller: _searchController,
                              hint: 'Search by employee name or ID...',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffix: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      onPressed: _clearSearch,
                                      icon: const Icon(Icons.close_rounded),
                                    )
                                  : null,
                              suffixIcon: IconButton(
                                tooltip: 'Bonus Record Filters',
                                onPressed: () =>
                                    Scaffold.of(context).openEndDrawer(),
                                icon: Badge(
                                  isLabelVisible:
                                      provider.activeFilterCount > 0,
                                  label: Text('${provider.activeFilterCount}'),
                                  child: const Icon(Icons.filter_alt_rounded),
                                ),
                              ),
                              onChanged: (v) => _onSearchChanged(v ?? ''),
                              maxLines: 1,
                            ),
                          ),
                          if (isSelecting)
                            SelectionModeBar(
                              selectedCount: provider.selectedCount,
                              selectableCount: provider.selectableIds.length,
                              onToggleSelectAll: provider.toggleSelectAll,
                              onCancel: provider.exitSelectionMode,
                            ),
                        ],
                      ),
                    ),
                    actions: isSelecting
                        ? const []
                        : [
                            if (provider.canBulkDecide &&
                                provider.selectedCompany != null)
                              PopupMenuButton(
                                tooltip: 'More',
                                style: IconButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    onTap: provider.startBulkSelection,
                                    child: const Text('Multi-Select'),
                                  ),
                                ],
                              ),
                          ],
                  ),

                  if (provider.permissionStatus == DataUiStatus.initial ||
                      provider.permissionStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 130,
                      ),
                    ),
                  ] else if (!provider.hasViewPermission) ...[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: NoPermissionDialog(
                        requiredPermission: PermissionCheckRequest(
                          PermissionFeature.bonusRecords,
                          PermissionAction.view,
                        ),
                      ),
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.loading ||
                      provider.listStatus == DataUiStatus.loading) ...[
                    const SliverFillRemaining(
                      child: GenericSkeletonLoader(
                        itemCount: 7,
                        itemHeight: 130,
                      ),
                    ),
                  ] else if (provider.utilsStatus == DataUiStatus.error) ...[
                    _messageView(
                      provider.utilsError ?? 'Failed to load filters',
                    ),
                  ] else if (provider.selectedCompany == null &&
                      provider.utilsStatus == DataUiStatus.loaded) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    _messageView(
                      provider.listError ?? 'Failed to load bonus records',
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
        },
      ),
    );
  }

  Widget _buildBulkActionBar(
    BuildContext context,
    BonusRecordProvider provider,
  ) {
    return BulkActionBar(
      actions: [
        if (provider.hasApprovePermission)
          ElevatedButton.icon(
            onPressed: provider.hasSelection
                ? () => _openBulkDecision(context, provider, 'approve')
                : null,
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Approve'),
          ),
        if (provider.hasRejectPermission)
          ElevatedButton.icon(
            onPressed: provider.hasSelection
                ? () => _openBulkDecision(context, provider, 'reject')
                : null,
            icon: const Icon(Icons.cancel_outlined),
            label: const Text('Reject'),
          ),
      ],
    );
  }

  Widget? _buildFab(BuildContext context, BonusRecordProvider provider) {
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
          tooltip: 'View Bonus Record History',
          onPressed: () => _openModelHistoryModal(context),
        ),
      if (canCreate)
        (
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Bonus Record',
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

  Widget _buildListView(BonusRecordProvider provider) {
    final items = provider.bonusRecords;
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final isSelecting = provider.isSelectionMode;
            return SelectableListItem(
              isSelectionMode: isSelecting,
              onRangeSelect: () => provider.selectRangeTo(
                items,
                item,
                idOf: (e) => e.id,
                isSelectable: provider.isItemSelectable,
                select: provider.toggleItemSelection,
              ),
              isSelected: provider.isSelected(item.id),
              isSelectable: provider.isItemSelectable(item),
              onTap: () => _openDetails(item, provider.selectedCompanyId),
              onLongPress: () => provider.startSelectionMode(item),
              onToggleSelected: () => provider.toggleItemSelection(item),
              child: BonusRecordListCard(
                record: item,
                hasAuditViewPermission: provider.hasAuditViewPermission,
                // The card's own menu competes with the selection gestures.
                onViewHistory: isSelecting
                    ? null
                    : () => _openHistoryByIdModal(context, item),
              ),
            );
          },
        ),
        PagedListFooter(list: provider.list),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<BonusRecordProvider>(
          builder: (context, provider, _) {
            final optionsLoading =
                provider.optionsStatus == DataUiStatus.initial ||
                provider.optionsStatus == DataUiStatus.loading;
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 6,
              onReset: () {
                _searchDebounce?.cancel();
                _employeeSearch.reset();
                _bonusTypeSearch.reset();
                _payPeriodSearch.reset();
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _searchController.clear();
                  _dateFromController.clear();
                  _dateToController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<SalaryTypeCompanyModel>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    _employeeSearch.reset();
                    _bonusTypeSearch.reset();
                    _payPeriodSearch.reset();
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                  },
                ),

                EntityFilterDropdown<BonusEmployeeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Employee',
                  icon: Icons.person_outline_rounded,
                  defaultValue: 'All Employees',
                  items: provider.employeeOptions,
                  displayText: (e) => e.label,
                  idOf: (e) => e.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _employeeSearch.controller,
                  isLoading: optionsLoading,
                  hasMore: provider.employeesHasMore,
                  isLoadingMore: provider.employeesLoadingMore,
                  onLoadMore: provider.loadMoreEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _employeeSearch.controller.clear();
                  },
                ),

                EntityFilterDropdown<BonusTypeOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Bonus Type',
                  icon: Icons.card_giftcard_rounded,
                  defaultValue: 'All Bonus Types',
                  items: provider.bonusTypeOptions,
                  displayText: (t) => t.label,
                  idOf: (t) => t.id,
                  selectedId: provider.selectedBonusTypeId,
                  searchController: _bonusTypeSearch.controller,
                  isLoading: optionsLoading,
                  hasMore: provider.bonusTypesHasMore,
                  isLoadingMore: provider.bonusTypesLoadingMore,
                  onLoadMore: provider.loadMoreBonusTypes,
                  onChanged: (id) {
                    provider.selectBonusType(id as int?);
                    _bonusTypeSearch.controller.clear();
                  },
                ),

                EntityFilterDropdown<BonusPayPeriodOption>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Pay Period',
                  icon: Icons.calendar_month_outlined,
                  defaultValue: 'All Pay Periods',
                  items: provider.payPeriodOptions,
                  displayText: (p) => p.periodName,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _payPeriodSearch.controller,
                  isLoading: optionsLoading,
                  hasMore: provider.payPeriodsHasMore,
                  isLoadingMore: provider.payPeriodsLoadingMore,
                  onLoadMore: provider.loadMorePayPeriods,
                  onChanged: (id) {
                    provider.selectPayPeriod(id as int?);
                    _payPeriodSearch.controller.clear();
                  },
                ),

                EntityFilterDropdown<SalaryTypeChoice>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Status',
                  icon: Icons.toggle_on_outlined,
                  defaultValue: 'All Statuses',
                  items: provider.statuses,
                  displayText: (s) => s.label,
                  idOf: (s) => s.value,
                  selectedId: provider.selectedStatus,
                  onChanged: (value) => provider.selectStatus(value as String?),
                ),

                SizedBox(
                  width: filterWidth,
                  child: CustomTextFormField(
                    isDense: true,
                    controller: _dateFromController,
                    label: 'Bonus Date From',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: provider.dateFrom == null
                        ? const Icon(Icons.calendar_today_outlined, size: 18)
                        : IconButton(
                            tooltip: 'Clear',
                            onPressed: () => _clearDate(isFrom: true),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    onTap: () => _pickDate(isFrom: true),
                  ),
                ),

                SizedBox(
                  width: filterWidth,
                  child: CustomTextFormField(
                    isDense: true,
                    controller: _dateToController,
                    label: 'Bonus Date To',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: provider.dateTo == null
                        ? const Icon(Icons.calendar_today_outlined, size: 18)
                        : IconButton(
                            tooltip: 'Clear',
                            onPressed: () => _clearDate(isFrom: false),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    onTap: () => _pickDate(isFrom: false),
                  ),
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

  Widget _noItemsView(BonusRecordProvider provider) {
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
                isFiltered ? Icons.search_off_rounded : Icons.redeem_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Bonus Records Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No bonus records found. Create the first one.',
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
                  label: const Text('Create Bonus Record'),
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
            'No Company Selected.\nSelect a company from filters to load Bonus Records.',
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

// ── Bonus Record List Card ────────────────────────────────────────────────────

/// One bonus record. It drops its own horizontal margin: the list wraps it in a
/// `SelectableListItem`, which pads the row and puts the selection checkbox
/// beside it. The menu holds the record's audit history, and is absent when the
/// permission is not held (or while selecting).
class BonusRecordListCard extends StatelessWidget {
  final BonusRecordModel record;
  final bool hasAuditViewPermission;
  final VoidCallback? onViewHistory;

  const BonusRecordListCard({
    super.key,
    required this.record,
    required this.hasAuditViewPermission,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = hasAuditViewPermission && onViewHistory != null;
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final calculated = record.calculatedAmount;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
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
                              GenericChip(
                                label: record.employeeId,
                                color: AppTheme.primaryColor,
                                fontSize: chipFontSize,
                              ),

                              SolidColorChip(
                                label: bonusStatusLabel(
                                  record.status,
                                  record.statusDisplay,
                                ),
                                color: bonusStatusColor(record.status),
                                fontSize: chipFontSize,
                              ),
                            ],
                          ),
                        ),

                        Text(
                          record.employeeFullName.isEmpty
                              ? record.employeeId
                              : record.employeeFullName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        Text(
                          record.bonusTypeCode.isEmpty
                              ? record.bonusTypeName
                              : '${record.bonusTypeName} (${record.bonusTypeCode})',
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
                    title: 'Bonus:',
                    value: formatBonusAmount(record.bonusAmount),
                    style: theme.textTheme.labelLarge,
                  ),

                  if (calculated != null)
                    TitleValueText(
                      title: 'Calculated:',
                      value: formatBonusAmount(calculated),
                      style: theme.textTheme.labelLarge,
                    ),

                  TitleValueText(
                    title: 'Period:',
                    value: record.payPeriodName ?? '—',
                    style: theme.textTheme.labelLarge,
                  ),

                  TitleValueText(
                    title: 'Date:',
                    value: formatBonusDate(record.bonusDate),
                    style: theme.textTheme.labelLarge,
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
