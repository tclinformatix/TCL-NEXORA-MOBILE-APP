import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../models/salaryAdvance/my_early_payout_models.dart';
import '../../providers/salaryAdvanceProviders/emergency_advance_payouts_provider.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../payroll/modals/payroll_locked_batch_pay_modal.dart';
import 'emergency_advance_payout_details_screen.dart'
    show EmergencyAdvancePayoutDetailsArgs;
import 'modals/emergency_advance_bulk_modal.dart';
import 'modals/emergency_advance_bulk_raise_modal.dart';
import 'modals/emergency_advance_payout_form_modal.dart';
import 'modals/emergency_advance_summary_modal.dart';
import 'modals/salary_advance_disburse_modal.dart';
import 'utils/emergency_advance_payout_widgets.dart';
import 'utils/my_early_payout_widgets.dart' show EarlyPayoutMessageSliver;
import '../../routes/app_navigation.dart';

/// Route arguments of [EmergencyAdvancePayoutsScreen]: the company and the next
/// step ([EmergencyAdvanceNextAction]) the list starts on.
class EmergencyAdvancePayoutsArgs {
  final int? companyId;
  final String? nextAction;

  const EmergencyAdvancePayoutsArgs({this.companyId, this.nextAction});
}

/// Emergency Advance & Early Payouts: requests for money an employee needs
/// before their salary is paid. A searchable, paginated list scoped to a company,
/// filtered by employee, pay period, status, next step and the flow that
/// resolved it; the app bar's summary button opens the KPI tiles, which apply
/// the same filters.
///
/// Create (FAB) only records a request — nothing is paid. It is resolved from its
/// own page, through payroll disbursement or a salary advance, so a successful
/// create goes straight there. Edit, delete and every resolving step live on the
/// details page; a card's menu offers the record's audit history (`audit-view`)
/// and the FAB the model-wide one (`audit-view-model`).
///
/// Filtered to a next step that can be taken for several records at once (pay
/// from payroll, raise the advance, disburse it), the list also has a selection
/// mode that takes it for the ticked rows — see
/// `EmergencyAdvanceBulkResolveMixin`.
class EmergencyAdvancePayoutsScreen extends StatefulWidget {
  /// Where a banner on another page sent the user: a company and a next step to
  /// start the list on. Null for a plain visit.
  final EmergencyAdvancePayoutsArgs? args;

  const EmergencyAdvancePayoutsScreen({super.key, this.args});

  @override
  State<EmergencyAdvancePayoutsScreen> createState() =>
      _EmergencyAdvancePayoutsScreenState();
}

class _EmergencyAdvancePayoutsScreenState
    extends State<EmergencyAdvancePayoutsScreen> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  // One per searchable dropdown, owned here rather than in the filter drawer, so
  // EntityFilterDropdown keeps showing a server-searched pick when the drawer is
  // reopened.
  final _filterCompanySearchController = TextEditingController();
  final _filterEmployeeSearchController = TextEditingController();
  final _filterPeriodSearchController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterEmployeeSearchDebounce;
  Timer? _filterPeriodSearchDebounce;

  EmergencyAdvancePayoutsProvider get _provider =>
      context.read<EmergencyAdvancePayoutsProvider>();

  /// Opens the one-sheet bulk recorder; the list shows the new requests after.
  Future<void> _openBulkModal() async {
    final provider = _provider;
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    final result = await showModalBottomSheet<EmergencyAdvanceBulkResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmergencyAdvanceBulkModal(
        companyId: companyId,
        companyName: provider.selectedCompany?.name ?? '',
      ),
    );
    if (result == null || !mounted) return;
    CustomToast.showToast(
      'Recorded ${result.count} request${result.count == 1 ? '' : 's'} — '
      'waiting to be resolved. Nothing has been paid yet.',
      type: ToastType.success,
    );
    // Newest first, so the new requests are on page one.
    unawaited(provider.goToFirstPage());
  }

  void _openReports() {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.emergencyAdvancePayoutReports,
    );
  }

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side searches are driven by listening on the controllers.
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);
    _filterPeriodSearchController.addListener(_onFilterPeriodSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = _provider;
      provider.resetDataAndState();
      // A banner on another page links here with a company and a next step.
      final args = widget.args;
      if (args != null) {
        provider.preselect(
          companyId: args.companyId,
          nextAction: args.nextAction,
        );
      }
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'employee': _filterEmployeeSearchController,
            'payPeriod': _filterPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'employee': _filterEmployeeSearchController,
          'payPeriod': _filterPeriodSearchController,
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
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterEmployeeSearchController.dispose();
    _filterPeriodSearchController.dispose();
    _searchDebounce?.cancel();
    _filterEmployeeSearchDebounce?.cancel();
    _filterPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeSearchDebounce?.cancel();
    _filterEmployeeSearchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (!mounted) return;
        _provider.searchFilterEmployees(_filterEmployeeSearchController.text);
      },
    );
  }

  void _onFilterPeriodSearchChanged() {
    _filterPeriodSearchDebounce?.cancel();
    _filterPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFilterPayPeriods(_filterPeriodSearchController.text);
    });
  }

  Future<void> _refresh() async {
    final provider = _provider;
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      _provider.handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    _provider.clearSearch();
  }

  /// Takes the filtered step for the ticked requests, from their live state.
  Future<void> _resolveSelected() async {
    final provider = _provider;
    final step = provider.bulkStep;
    final companyId = provider.selectedCompanyId;
    if (step == null || companyId == null) return;
    final records = await provider.prepareBulk();
    if (records == null || !mounted) return;
    switch (step) {
      case EmergencyAdvanceNextAction.payFromPayroll:
        await _openBulkPay(companyId, records);
      case EmergencyAdvanceNextAction.startAdvance:
        await _openSheet(
          EmergencyAdvanceBulkRaiseModal(
            records: records,
            onRaise: provider.bulkStartAdvance,
          ),
        );
      case EmergencyAdvanceNextAction.disburseAdvance:
        await _openSheet(
          _BulkDisburseSheet(companyId: companyId, records: records),
        );
    }
  }

  Future<void> _openSheet(Widget sheet) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => sheet,
  );

  /// The payroll pay window with the ticked requests locked in: one voucher.
  Future<void> _openBulkPay(
    int companyId,
    List<EmergencyAdvanceBulkRecord> records,
  ) async {
    final provider = _provider;
    PayrollDisbursementSettingsModel? settings;
    try {
      settings = await context
          .read<PayrollDisbursementRepository>()
          .fetchSettings(companyId: companyId);
    } catch (_) {
      // The window opens on its own defaults; the server still refuses what
      // cannot be paid.
    }
    if (!mounted) return;
    await _openSheet(
      PayrollLockedBatchPayModal(
        title:
            'Pay ${records.length} Request${records.length == 1 ? '' : 's'} '
            'from Payroll',
        companyId: companyId,
        settings: settings,
        records: [
          for (final record in records)
            PayrollDisbursementRecord(
              id: record.id,
              employeeId: record.employeeId,
              employeeFullName: record.employeeName,
              isPaid: record.resolution.payroll.isPaid,
              onHold: record.resolution.payroll.onHold,
              netSalary: record.resolution.payroll.netSalary ?? 0,
              amountPaid: record.resolution.payroll.amountPaid ?? 0,
              outstanding: record.resolution.payroll.outstanding ?? 0,
              locationName: record.locationName,
              preferredMethod: '',
              lastPaymentMethod: '',
            ),
        ],
        // A request for less than is owed starts on what it asked for.
        initialAmounts: {
          for (final record in records)
            if ((record.resolution.payAmount ?? double.infinity) <
                (record.resolution.payroll.outstanding ?? 0))
              record.employeeId: record.resolution.payAmount!.toStringAsFixed(
                2,
              ),
        },
        onSubmit: (payment) => provider.bulkPayFromPayroll(records, payment),
      ),
    );
  }

  void _openDetails(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.emergencyAdvancePayoutDetails,
      arguments: id,
    );
  }

  /// A next-step chip: straight into the record with that step's sheet open.
  void _openStep(int id, String step) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.emergencyAdvancePayoutDetails,
      arguments: EmergencyAdvancePayoutDetailsArgs(
        recordId: id,
        openStep: step,
      ),
    );
  }

  Future<void> _openCreateModal() async {
    final provider = _provider;
    final result = await showModalBottomSheet<EmergencyAdvanceCreateResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmergencyAdvancePayoutCreateModal(
        companies: provider.companies,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    final openRecordId = result.openRecordId;
    if (openRecordId != null) {
      _openDetails(openRecordId);
      return;
    }
    final record = result.record;
    if (record == null) return;
    CustomToast.showToast(
      'Recorded — waiting to be resolved. Nothing has been paid yet.',
      type: ToastType.success,
    );
    // Newest first, so the new record is on page one. Resolving it is the next
    // thing anyone does with it, so go straight there.
    unawaited(provider.goToFirstPage());
    _openDetails(record.id);
  }

  Future<void> _openSummary() async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const EmergencyAdvanceSummaryModal(),
    );
  }

  void _openModelHistory() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.emergencyAdvancePayoutModelHistory,
        fallbackModelName: 'Emergency Advance / Early Payout',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryById(EmergencyAdvancePayoutListItem item) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmergencyAdvancePayoutsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(item.id, force: true),
          title: 'Emergency Advance History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ?? item.employeeName,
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
    final provider = context.watch<EmergencyAdvancePayoutsProvider>();
    final isSelecting = provider.isSelectionMode;
    final bulkStep = provider.bulkStep;
    return AppShell(
      currentRoute: AppRoutes.emergencyAdvancePayouts,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.items.isEmpty
          ? null
          : PaginationNavigationWidget(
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
            ),
      floatingActionButton: isSelecting
          ? BulkActionBar(
              actions: [
                ElevatedButton.icon(
                  onPressed:
                      provider.hasSelection &&
                          !provider.isPreparingBulk &&
                          !provider.selectionSpansRuns
                      ? _resolveSelected
                      : null,
                  icon: provider.isPreparingBulk
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(emergencyAdvanceNextActionIcon(bulkStep ?? '')),
                  label: Text(
                    '${_bulkVerb(bulkStep)} Selected '
                    '(${provider.selectedCount})',
                  ),
                ),
              ],
            )
          : _buildFab(provider),
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              key: const PageStorageKey(AppRoutes.emergencyAdvancePayouts),
              slivers: [
                CustomSliverAppBar(
                  floating: true,
                  pinned: true,
                  title: isSelecting
                      ? '${provider.selectedCount} Selected'
                      : 'Emergency Advance & Early Payouts',
                  subtitle: isSelecting ? null : provider.selectedCompany?.name,
                  actions: isSelecting
                      ? const []
                      : [
                          if (bulkStep != null &&
                              provider.listStatus == DataUiStatus.loaded)
                            IconButton(
                              tooltip: 'Select to ${_bulkVerb(bulkStep)}',
                              onPressed: provider.enterSelectionMode,
                              icon: const Icon(Icons.checklist_rounded),
                            ),
                          if (provider.hasViewPermission &&
                              provider.utilsStatus == DataUiStatus.loaded &&
                              provider.selectedCompanyId != null)
                            IconButton(
                              tooltip: 'Summary',
                              onPressed: _openSummary,
                              icon: const Icon(Icons.insights_rounded),
                            ),
                          if (provider.hasViewPermission)
                            IconButton(
                              tooltip: 'Reports',
                              onPressed: _openReports,
                              icon: const Icon(Icons.assessment_outlined),
                            ),
                        ],
                  appBarBottomWidget: PreferredSize(
                    preferredSize: Size.fromHeight(
                      kToolbarHeight + 6 + (isSelecting ? 44 : 0),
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
                            hint:
                                'Search by employee, pay period, reason, #record...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffix: _searchController.text.isNotEmpty
                                ? IconButton(
                                    onPressed: _clearSearch,
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                            suffixIcon: IconButton(
                              tooltip: 'Emergency Advance Filters',
                              onPressed: () =>
                                  Scaffold.of(context).openEndDrawer(),
                              icon: Badge(
                                isLabelVisible: provider.activeFilterCount > 0,
                                label: Text('${provider.activeFilterCount}'),
                                child: const Icon(Icons.filter_alt_rounded),
                              ),
                            ),
                            onChanged: (value) => _onSearchChanged(value ?? ''),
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
                ),
                if (isSelecting && provider.selectionSpansRuns)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: OutlinedInfoCard(
                        icon: Icons.warning_amber_rounded,
                        color: Colors.orange,
                        isExpanded: true,
                        message:
                            'These are in ${provider.selectedRunCount} payroll '
                            'runs. Filter by one pay period to pay them '
                            'together.',
                      ),
                    ),
                  ),
                ..._buildBody(provider),
              ],
            ),
          );
        },
      ),
    );
  }

  /// What the bulk step does to the ticked rows.
  static String _bulkVerb(String? step) => switch (step) {
    EmergencyAdvanceNextAction.startAdvance => 'Raise',
    EmergencyAdvanceNextAction.disburseAdvance => 'Disburse',
    _ => 'Pay',
  };

  Widget? _buildFab(EmergencyAdvancePayoutsProvider provider) {
    if (provider.permissionStatus != DataUiStatus.loaded ||
        !provider.hasViewPermission) {
      return null;
    }
    final canCreate =
        provider.hasCreatePermission &&
        provider.utilsStatus == DataUiStatus.loaded;
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _openModelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Emergency Advance Audit History',
        ),
      if (canCreate && provider.selectedCompanyId != null)
        ActionButton(
          onPressed: _openBulkModal,
          icon: Icons.playlist_add_rounded,
          color: Colors.teal,
          tooltip: 'Record Several Requests',
        ),
      if (canCreate)
        ActionButton(
          onPressed: _openCreateModal,
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Emergency Advance / Early Payout',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.first;
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        // A lone create button keeps the theme's own FAB colour.
        backgroundColor: canCreate ? null : action.color,
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  List<Widget> _buildBody(EmergencyAdvancePayoutsProvider provider) {
    const skeleton = [
      SliverFillRemaining(
        child: GenericSkeletonLoader(itemCount: 6, itemHeight: 138),
      ),
    ];
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.emergencyAdvancePayout,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading) {
      return skeleton;
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        EarlyPayoutMessageSliver(
          message: provider.utilsError ?? 'Failed to load filter data',
        ),
      ];
    }
    return _buildList(provider);
  }

  List<Widget> _buildList(EmergencyAdvancePayoutsProvider provider) {
    switch (provider.listStatus) {
      case DataUiStatus.initial:
        return const [];
      case DataUiStatus.loading:
        return [
          SliverList.list(
            children: const [
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
              SkeletonLoaderCard(height: 150),
            ],
          ),
        ];
      case DataUiStatus.error:
        return [
          EarlyPayoutMessageSliver(
            message: provider.listError ?? 'Failed to load emergency advances',
          ),
        ];
      case DataUiStatus.empty:
        return [
          EmergencyAdvanceEmptySliver(
            filtered: provider.hasActiveFilters,
            action: provider.hasCreatePermission
                ? ElevatedButton.icon(
                    onPressed: _openCreateModal,
                    icon: const Icon(Icons.add),
                    label: const Text('Create'),
                  )
                : null,
          ),
        ];
      case DataUiStatus.loaded:
        return [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 88),
            sliver: SliverList.builder(
              itemCount: provider.items.length,
              itemBuilder: (context, index) {
                final item = provider.items[index];
                final selecting = provider.isSelectionMode;
                return SelectableListItem(
                  isSelectionMode: selecting,
                  isSelected: provider.isSelected(item.id),
                  isSelectable: provider.isBulkSelectable(item),
                  onTap: () => _openDetails(item.id),
                  onLongPress: () => provider.startSelectionMode(item),
                  onToggleSelected: () => provider.toggleItemSelection(item),
                  child: EmergencyAdvancePayoutListCard(
                    item: item,
                    statusLabels: provider.statuses,
                    // A tap ticks the row while selecting, chip included.
                    onNextStep: selecting
                        ? null
                        : (step) => _openStep(item.id, step),
                    onViewHistory: !selecting && provider.hasAuditViewPermission
                        ? () => _openHistoryById(item)
                        : null,
                  ),
                );
              },
            ),
          ),
        ];
    }
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 600 ? 300.0 : constraints.maxWidth;
        return Consumer<EmergencyAdvancePayoutsProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: width,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 6,
              onReset: () {
                provider.resetFilters();
                setState(() {
                  _filterCompanySearchController.clear();
                  _filterEmployeeSearchController.clear();
                  _filterPeriodSearchController.clear();
                  _searchController.clear();
                });
              },
              children: [
                CompanyFilterDropdown<MyEarlyPayoutCompanyModel>(
                  isDense: true,
                  width: width,
                  items: provider.companies,
                  displayText: (company) => company.name,
                  idOf: (company) => company.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterEmployeeSearchController.clear();
                    _filterPeriodSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmergencyAdvanceEmployeeOption>(
                  isDense: true,
                  label: 'Employee',
                  icon: Icons.badge_outlined,
                  width: width,
                  defaultValue: 'All Employees',
                  items: provider.filterEmployees,
                  displayText: (employee) => employee.displayName,
                  idOf: (employee) => employee.employeeId,
                  selectedId: provider.selectedEmployeeId,
                  searchController: _filterEmployeeSearchController,
                  hasMore: provider.filterEmployeesHasMore,
                  isLoadingMore: provider.filterEmployeesLoadingMore,
                  onLoadMore: provider.loadMoreFilterEmployees,
                  onChanged: (id) {
                    provider.selectEmployee(id as String?);
                    _filterEmployeeSearchController.clear();
                  },
                ),
                EntityFilterDropdown<EmergencyAdvancePayPeriodOption>(
                  isDense: true,
                  label: 'Pay Period',
                  icon: Icons.calendar_month_outlined,
                  width: width,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: (period) => period.displayName,
                  idOf: (period) => period.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMoreFilterPayPeriods,
                  onChanged: (id) {
                    provider.selectPayPeriod(id as int?);
                    _filterPeriodSearchController.clear();
                  },
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Status',
                  icon: Icons.flag_outlined,
                  width: width,
                  defaultValue: 'All Statuses',
                  items: provider.statuses.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedStatus,
                  onChanged: (id) => provider.selectStatus(id as String?),
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Next Step',
                  icon: Icons.next_plan_outlined,
                  width: width,
                  defaultValue: 'All Next Steps',
                  items: provider.nextActionFilterOptions.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedNextAction,
                  onChanged: (id) => provider.selectNextAction(id as String?),
                ),
                EntityFilterDropdown<MapEntry<String, String>>(
                  isDense: true,
                  label: 'Resolved Through',
                  icon: Icons.alt_route_rounded,
                  width: width,
                  defaultValue: 'All',
                  items: provider.routes.entries.toList(),
                  displayText: (entry) => entry.value,
                  idOf: (entry) => entry.key,
                  selectedId: provider.selectedRoute,
                  onChanged: (id) => provider.selectRoute(id as String?),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// The bulk disbursement of the records' advances, through the Salary Advance
/// Management sheet. It owns the sheet's account pickers, so they live exactly
/// as long as the sheet does (its closing animation included).
class _BulkDisburseSheet extends StatefulWidget {
  final int companyId;
  final List<EmergencyAdvanceBulkRecord> records;

  const _BulkDisburseSheet({required this.companyId, required this.records});

  @override
  State<_BulkDisburseSheet> createState() => _BulkDisburseSheetState();
}

class _BulkDisburseSheetState extends State<_BulkDisburseSheet> {
  late final _repository = context.read<SalaryAdvanceManagementRepository>();
  late final _pickers = SalaryAdvanceErpPickers(_repository);

  @override
  void dispose() {
    _pickers.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<EmergencyAdvancePayoutsProvider>();
    return SalaryAdvanceBulkDisburseModal(
      title: 'Disburse Emergency Advances',
      companyId: widget.companyId,
      pickers: _pickers,
      items: [
        for (final record in widget.records)
          if (record.resolution.advance case final advance?)
            (
              id: advance.id,
              employeeName: record.employeeName,
              employeeId: record.employeeId,
              periodName: record.payPeriodName,
              outstanding: advance.toDisburse.toStringAsFixed(2),
            ),
      ],
      onSubmit: (payload) => provider.bulkDisburse(_repository, payload),
    );
  }
}
