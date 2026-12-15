import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/overtime_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/overtime_record_provider.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

Color overtimeRecordStatusColor(String status) {
  return switch (status.toUpperCase()) {
    'PENDING' => Colors.orange,
    'APPROVED' => Colors.green,
    'REJECTED' => AppTheme.dangerColor,
    'PAID' => Colors.blue,
    _ => Colors.grey,
  };
}

String formatOvertimeDate(DateTime? dt) {
  if (dt == null) return 'N/A';
  return dateFormat('MMM dd, yyyy').format(dt.toLocal());
}

String employeeOptionDisplay(OvertimeEmployeeOptionModel e) =>
    '${e.employeeId} - ${e.fullName}';

String overtimeTypeOptionDisplay(OvertimeTypeRefModel o) =>
    '${o.overtimeName} (${o.overtimeCode})';

String payPeriodOptionDisplay(OvertimePayPeriodModel p) {
  final start = p.startDate == null
      ? null
      : DateFormat('MMM d').format(p.startDate!);
  final end = p.endDate == null
      ? null
      : DateFormat('MMM d, y').format(p.endDate!);
  if (start == null || end == null) return p.periodName;
  return '${p.periodName} ($start - $end)';
}

// ── Overtime Record Tab ───────────────────────────────────────────────────────

class OvertimeRecordTab extends StatefulWidget {
  const OvertimeRecordTab({super.key});

  @override
  State<OvertimeRecordTab> createState() => _OvertimeRecordTabState();
}

class _OvertimeRecordTabState extends State<OvertimeRecordTab> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterOvertimeTypeSearchController =
      TextEditingController();
  final TextEditingController _filterEmployeeSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _filterOvertimeTypeDebounce;
  Timer? _filterEmployeeDebounce;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged hook of its own — see
    // the matching comment in workshifts_screen.dart.
    _filterOvertimeTypeSearchController.addListener(
      _onFilterOvertimeTypeSearchChanged,
    );
    _filterEmployeeSearchController.addListener(_onFilterEmployeeSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<OvertimeRecordProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        slot: 'records',
        extra: () => {
          'picks': captureFilterPicks({
            'overtimeType': _filterOvertimeTypeSearchController,
            'employee': _filterEmployeeSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'overtimeType': _filterOvertimeTypeSearchController,
          'employee': _filterEmployeeSearchController,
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
    _jumpController.dispose();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterOvertimeTypeSearchController.dispose();
    _filterEmployeeSearchController.dispose();
    _searchDebounce?.cancel();
    _filterOvertimeTypeDebounce?.cancel();
    _filterEmployeeDebounce?.cancel();
    super.dispose();
  }

  void _onFilterOvertimeTypeSearchChanged() {
    _filterOvertimeTypeDebounce?.cancel();
    _filterOvertimeTypeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().searchFilterOvertimeTypes(
        _filterOvertimeTypeSearchController.text,
      );
    });
  }

  void _onFilterEmployeeSearchChanged() {
    _filterEmployeeDebounce?.cancel();
    _filterEmployeeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().searchFilterEmployees(
        _filterEmployeeSearchController.text,
      );
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<OvertimeRecordProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<OvertimeRecordProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.overtimeRecordModelHistory,
        fallbackModelName: 'Overtime Record',
        backend: BackendSource.hrm,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, int id) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<OvertimeRecordProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Overtime Record History',
            moduleHeaderWidget: Text(
              provider.historyById?.moduleData?.name ?? 'Overtime Record',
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
    OvertimeRecordProvider provider,
  ) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          OvertimeRecordFormModal(isEdit: false, defaultCompanyId: companyId),
    );

    if (result == null || !context.mounted) return;
    await context.read<OvertimeRecordProvider>().createRecord(result);
  }

  void _confirmDelete(BuildContext context, OvertimeRecordListItemModel item) {
    final provider = context.read<OvertimeRecordProvider>();
    showDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Delete Overtime Record',
        subtitle: 'Are you sure you want to delete this overtime record?',
        content: Text(
          '${item.employeeIdDisplay} - ${item.employeeName}',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          await provider.deleteRecord(item.id);
          if (!context.mounted) return;
          Navigator.pop(context);
        },
      ),
    );
  }

  void _openDetails(OvertimeRecordListItemModel item) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.attendanceOvertimeRecordDetails,
      arguments: item.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OvertimeRecordProvider>();

    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: provider.records.isNotEmpty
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
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: CustomTextFormField(
                  controller: _searchController,
                  hint: 'Search Employee name, ID, Overtime type...',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      IconButton(
                        tooltip: 'Overtime Record Filters',
                        onPressed: () => _openFiltersSheet(context),
                        icon: Badge(
                          isLabelVisible: provider.activeFilterCount > 0,
                          label: Text('${provider.activeFilterCount}'),
                          child: const Icon(Icons.filter_alt_rounded),
                        ),
                      ),
                    ],
                  ),
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),

            if (provider.actionPermissionStatus == DataUiStatus.initial ||
                provider.actionPermissionStatus == DataUiStatus.loading ||
                provider.utilsStatus == DataUiStatus.loading ||
                provider.listStatus == DataUiStatus.loading) ...[
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 7, itemHeight: 120),
              ),
            ] else if (!provider.hasViewPermission) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.overtimeRecord,
                    PermissionAction.view,
                  ),
                ),
              ),
            ] else if (provider.utilsStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.utilsError ?? 'Failed to load filter data',
                    ),
                  ),
                ),
              ),
            ] else if (provider.selectedCompany == null) ...[
              _noCompanySelectedView(),
            ] else if (provider.listStatus == DataUiStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.listError ?? 'Failed to load overtime records',
                    ),
                  ),
                ),
              ),
            ] else if (provider.listStatus == DataUiStatus.empty) ...[
              _noItemsView(provider),
            ] else if (provider.listStatus == DataUiStatus.initial) ...[
              const SliverToBoxAdapter(child: SizedBox.shrink()),
            ] else ...[
              _buildListView(provider.records, provider),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(BuildContext context, OvertimeRecordProvider provider) {
    if (!provider.hasViewPermission) return null;
    if (provider.listStatus == DataUiStatus.loading) return null;

    final canCreate =
        provider.hasCreatePermission && provider.selectedCompany != null;
    final canShowModelHistory = provider.hasAuditViewModelPermission;

    if (provider.records.isNotEmpty &&
        provider.listStatus == DataUiStatus.loaded) {
      if (!canCreate && !canShowModelHistory) return null;
      return ExpandableFab(
        children: [
          if (canShowModelHistory)
            ActionButton(
              onPressed: () => _openModelHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'View Overtime Record History',
            ),
          if (canCreate)
            ActionButton(
              onPressed: () => _openCreateModal(context, provider),
              icon: Icons.add_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Create Overtime Record',
            ),
        ],
      );
    }

    if (canCreate) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onPressed: () => _openCreateModal(context, provider),
        tooltip: 'Create Overtime Record',
        child: const Icon(Icons.add_rounded),
      );
    }

    return null;
  }

  Widget _buildListView(
    List<OvertimeRecordListItemModel> items,
    OvertimeRecordProvider provider,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, index) => OvertimeRecordCard(
          item: items[index],
          statusLabel: provider.statusLabel(items[index].status),
          hasDeletePermission: provider.hasDeletePermission,
          hasAuditViewPermission: provider.hasAuditViewPermission,
          onViewDetails: () => _openDetails(items[index]),
          onDelete: () => _confirmDelete(context, items[index]),
          onViewHistory: () => _openHistoryByIdModal(context, items[index].id),
        ),
      ),
    );
  }

  void _openFiltersSheet(BuildContext context) {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<OvertimeRecordProvider>(
        builder: (context, provider, _) {
          return FeatureFilterBottomSheet(
            utilsStatus: provider.utilsStatus,
            utilsError: provider.utilsError,
            skeletonItemCount: 4,
            onReset: () {
              provider.resetFilters();
              setState(() {
                _filterCompanySearchController.clear();
                _filterOvertimeTypeSearchController.clear();
                _filterEmployeeSearchController.clear();
                _searchController.clear();
              });
            },
            children: [
              CompanyFilterDropdown<OvertimeCompanyModel>(
                isDense: true,
                items: provider.filterCompanies,
                displayText: (c) => c.name,
                idOf: (c) => c.id,
                selectedId: provider.selectedCompanyId,
                searchController: _filterCompanySearchController,
                onChanged: (id) {
                  provider.selectCompany(id as int?);
                  _filterCompanySearchController.clear();
                  _filterOvertimeTypeSearchController.clear();
                  _filterEmployeeSearchController.clear();
                },
              ),

              EntityFilterDropdown<OvertimeTypeRefModel>(
                isDense: true,
                label: 'Overtime Type',
                icon: Icons.timelapse_rounded,
                defaultValue: 'All Overtime Types',
                items: provider.filterOvertimeTypes,
                displayText: overtimeTypeOptionDisplay,
                idOf: (o) => o.id,
                selectedId: provider.selectedOvertimeTypeId,
                searchController: _filterOvertimeTypeSearchController,
                hasMore: provider.filterOvertimeTypesHasMore,
                isLoadingMore: provider.filterOvertimeTypesLoadingMore,
                onLoadMore: provider.loadMoreFilterOvertimeTypes,
                onChanged: (id) {
                  provider.selectOvertimeType(id as int?);
                  _filterOvertimeTypeSearchController.clear();
                },
              ),

              EntityFilterDropdown<OvertimeEmployeeOptionModel>(
                isDense: true,
                label: 'Employee',
                icon: Icons.badge_outlined,
                defaultValue: 'All Employees',
                items: provider.filterEmployees,
                displayText: employeeOptionDisplay,
                idOf: (e) => e.employeeId,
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

              EntityFilterDropdown<KeyLabelOption>(
                isDense: true,
                label: 'Status',
                icon: Icons.rule_rounded,
                defaultValue: 'All Statuses',
                items: provider.statusOptions,
                displayText: (o) => o.label,
                idOf: (o) => o.key,
                selectedId: provider.selectedStatus,
                onChanged: (id) => provider.selectStatus(id as String?),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _noItemsView(OvertimeRecordProvider provider) {
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedOvertimeTypeId != null ||
        provider.selectedEmployeeId != null ||
        provider.selectedStatus != null;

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
                    : Icons.fact_check_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Overtime Records Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No overtime records found. Create the first one.',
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
                  label: const Text('Create Overtime Record'),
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
            'No Company Selected.\nSelect a company from filters to load Overtime Records.',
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

// ── Overtime Record Card ─────────────────────────────────────────────────────

class OvertimeRecordCard extends StatelessWidget {
  final OvertimeRecordListItemModel item;
  final String statusLabel;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? onViewDetails;
  final VoidCallback? onDelete;
  final VoidCallback? onViewHistory;

  const OvertimeRecordCard({
    super.key,
    required this.item,
    required this.statusLabel,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.onViewDetails,
    this.onDelete,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final canDelete = hasDeletePermission && item.canDelete && onDelete != null;
    final canViewHistory = hasAuditViewPermission && onViewHistory != null;

    return InkWell(
      onTap: onViewDetails,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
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
                      padding: const EdgeInsets.fromLTRB(0, 8, 6, 0),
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
                              children: [
                                GenericChip(
                                  label: item.employeeIdDisplay,
                                  color: AppTheme.secondaryColor,
                                ),
                                SolidColorChip(
                                  label: statusLabel,
                                  color: overtimeRecordStatusColor(item.status),
                                  labelStyle: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            item.employeeName,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),

                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        onTap: onViewDetails,
                        child: const Text('View Details'),
                      ),
                      if (canDelete)
                        PopupMenuItem(
                          onTap: () => onDelete?.call(),
                          child: const Text('Delete'),
                        ),
                      if (canViewHistory)
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('Audit History'),
                        ),
                    ],
                  ),
                ],
              ),

              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(6),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  color: Colors.blueGrey.withAlpha(60),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'OT Type:',
                          value:
                              '${item.overtimeTypeName} (${item.overtimeCode})',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'OT Date:',
                          value: formatOvertimeDate(item.overtimeDate),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Pay Period:',
                          value: item.payPeriodName,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Worked:',
                          value: '${item.hoursWorked} hrs',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Total:',
                          value: '৳${item.totalAmount}',
                          style: Theme.of(context).textTheme.labelLarge,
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

// ── Overtime Record Form Modal (Create / Edit) ───────────────────────────────

class OvertimeRecordFormModal extends StatefulWidget {
  final bool isEdit;
  final int? recordId;

  /// Only used to scope the Employee/Overtime Type/Pay Period searches — the
  /// record's company isn't part of the create/update payload nor the detail
  /// response, so it's never submitted.
  final int? defaultCompanyId;

  /// Already-loaded detail to prefill from when editing (the Details screen
  /// always has this loaded already, so the modal never re-fetches it).
  final OvertimeRecordDetailModel? initialData;

  const OvertimeRecordFormModal({
    super.key,
    required this.isEdit,
    this.recordId,
    this.defaultCompanyId,
    this.initialData,
  });

  @override
  State<OvertimeRecordFormModal> createState() =>
      _OvertimeRecordFormModalState();
}

class _OvertimeRecordFormModalState extends State<OvertimeRecordFormModal> {
  final _overtimeDateController = TextEditingController();
  final _hoursWorkedController = TextEditingController();
  final _hourlyRateController = TextEditingController(text: '0');
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _overtimeTypeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _overtimeTypeSearchDebounce;
  Timer? _payPeriodSearchDebounce;

  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedOvertimeTypeId;
  int? _selectedPayPeriodId;
  DateTime? _overtimeDate;

  // The detail response carries no company id, so on edit there's no scope
  // to re-search Employee/Overtime Type/Pay Period by until the user picks
  // one explicitly — these refs keep the original selections visible (and
  // submittable unchanged) in the meantime. See the `defaultCompanyId` doc
  // comment above.
  OvertimeEmployeeOptionModel? _editEmployeeRef;
  OvertimeTypeRefModel? _editOvertimeTypeRef;
  OvertimePayPeriodModel? _editPayPeriodRef;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.defaultCompanyId;

    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _overtimeTypeSearchController.addListener(_onOvertimeTypeSearchChanged);
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    final data = widget.initialData;
    if (data != null) {
      _selectedEmployeeId = data.employeeId.isEmpty ? null : data.employeeId;
      _selectedOvertimeTypeId = data.overtimeTypeId;
      _selectedPayPeriodId = data.payPeriodId;
      _overtimeDate = data.overtimeDate;
      _overtimeDateController.text = formatOvertimeDate(_overtimeDate);
      _hoursWorkedController.text = data.hoursWorked;
      _hourlyRateController.text = data.hourlyRate;

      if (_selectedEmployeeId != null) {
        _editEmployeeRef = OvertimeEmployeeOptionModel(
          employeeId: _selectedEmployeeId!,
          firstName: data.employeeName,
          middleName: '',
          lastName: '',
        );
      }
      if (data.overtimeTypeId != null) {
        _editOvertimeTypeRef = OvertimeTypeRefModel(
          id: data.overtimeTypeId!,
          overtimeName: data.overtimeTypeName,
          overtimeCode: '',
        );
      }
      if (data.payPeriodId != null) {
        _editPayPeriodRef = OvertimePayPeriodModel(
          id: data.payPeriodId!,
          periodName: data.payPeriodName,
        );
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _selectedCompanyId;
      if (companyId != null) {
        context.read<OvertimeRecordProvider>().loadFormEntities(
          companyId: companyId,
        );
      }
    });
  }

  @override
  void dispose() {
    _overtimeDateController.dispose();
    _hoursWorkedController.dispose();
    _hourlyRateController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _overtimeTypeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _overtimeTypeSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
    });
  }

  void _onOvertimeTypeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _overtimeTypeSearchDebounce?.cancel();
    _overtimeTypeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().searchFormOvertimeTypes(
        companyId: companyId,
        query: _overtimeTypeSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<OvertimeRecordProvider>().searchFormPayPeriods(
        companyId: companyId,
        query: _payPeriodSearchController.text,
      );
    });
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedOvertimeTypeId = null;
      _selectedPayPeriodId = null;
      _editEmployeeRef = null;
      _editOvertimeTypeRef = null;
      _editPayPeriodRef = null;
    });
    _employeeSearchController.clear();
    _overtimeTypeSearchController.clear();
    _payPeriodSearchController.clear();
    if (id != null) {
      await context.read<OvertimeRecordProvider>().loadFormEntities(
        companyId: id,
      );
    }
  }

  Future<void> _pickOvertimeDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _overtimeDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _overtimeDate = picked;
      _overtimeDateController.text = formatOvertimeDate(picked);
    });
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'employee': _selectedEmployeeId,
      'overtime_type': _selectedOvertimeTypeId,
      'pay_period': _selectedPayPeriodId,
      'overtime_date': DateFormat('yyyy-MM-dd').format(_overtimeDate!),
      'hours_worked': double.tryParse(_hoursWorkedController.text.trim()) ?? 0,
      'hourly_rate': double.tryParse(_hourlyRateController.text.trim()) ?? 0,
    };
  }

  void _submit() {
    if (_selectedEmployeeId == null) {
      CustomToast.showToast(
        'Please select an employee',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedOvertimeTypeId == null) {
      CustomToast.showToast(
        'Please select an overtime type',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(
        'Please select a pay period',
        type: ToastType.warning,
      );
      return;
    }
    if (_overtimeDate == null) {
      CustomToast.showToast(
        'Please select the overtime date',
        type: ToastType.warning,
      );
      return;
    }
    final hoursWorked = double.tryParse(_hoursWorkedController.text.trim());
    if (hoursWorked == null || hoursWorked <= 0) {
      CustomToast.showToast(
        'Please enter valid hours worked',
        type: ToastType.warning,
      );
      return;
    }

    Navigator.pop(context, _buildPayload());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OvertimeRecordProvider>();

    final employeeItems = List<OvertimeEmployeeOptionModel>.from(
      provider.formEmployees,
    );
    final employeeRef = _editEmployeeRef;
    if (employeeRef != null &&
        !employeeItems.any((e) => e.employeeId == employeeRef.employeeId)) {
      employeeItems.insert(0, employeeRef);
    }

    final overtimeTypeItems = List<OvertimeTypeRefModel>.from(
      provider.formOvertimeTypes,
    );
    final overtimeTypeRef = _editOvertimeTypeRef;
    if (overtimeTypeRef != null &&
        !overtimeTypeItems.any((o) => o.id == overtimeTypeRef.id)) {
      overtimeTypeItems.insert(0, overtimeTypeRef);
    }

    final payPeriodItems = List<OvertimePayPeriodModel>.from(
      provider.formPayPeriods,
    );
    final payPeriodRef = _editPayPeriodRef;
    if (payPeriodRef != null &&
        !payPeriodItems.any((p) => p.id == payPeriodRef.id)) {
      payPeriodItems.insert(0, payPeriodRef);
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Overtime Record'
                  : 'Create Overtime Record',
              onClose: () => Navigator.pop(context),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<OvertimeCompanyModel>(
                    isRequired: true,
                    items: provider.filterCompanies,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: _selectedCompanyId,
                    searchController: _companySearchController,
                    onChanged: (id) => _onCompanyChanged(id as int?),
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<OvertimeEmployeeOptionModel>(
                    isRequired: true,
                    label: 'Employee',
                    icon: Icons.badge_outlined,
                    defaultValue: 'Select Employee',
                    enabled: _selectedCompanyId != null,
                    items: employeeItems,
                    displayText: employeeOptionDisplay,
                    idOf: (e) => e.employeeId,
                    selectedId: _selectedEmployeeId,
                    searchController: _employeeSearchController,
                    isLoading: provider.formEmployeesLoading,
                    hasMore: provider.formEmployeesHasMore,
                    isLoadingMore: provider.formEmployeesLoadingMore,
                    onLoadMore: _selectedCompanyId == null
                        ? null
                        : () => provider.loadMoreFormEmployees(
                            companyId: _selectedCompanyId!,
                          ),
                    onChanged: (id) {
                      setState(() => _selectedEmployeeId = id as String?);
                      _employeeSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<OvertimeTypeRefModel>(
                    isRequired: true,
                    label: 'Overtime Type',
                    icon: Icons.timelapse_rounded,
                    defaultValue: 'Select Overtime Type',
                    enabled: _selectedCompanyId != null,
                    items: overtimeTypeItems,
                    displayText: overtimeTypeOptionDisplay,
                    idOf: (o) => o.id,
                    selectedId: _selectedOvertimeTypeId,
                    searchController: _overtimeTypeSearchController,
                    isLoading: provider.formOvertimeTypesLoading,
                    hasMore: provider.formOvertimeTypesHasMore,
                    isLoadingMore: provider.formOvertimeTypesLoadingMore,
                    onLoadMore: _selectedCompanyId == null
                        ? null
                        : () => provider.loadMoreFormOvertimeTypes(
                            companyId: _selectedCompanyId!,
                          ),
                    onChanged: (id) {
                      setState(() => _selectedOvertimeTypeId = id as int?);
                      _overtimeTypeSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<OvertimePayPeriodModel>(
                    isRequired: true,
                    label: 'Pay Period',
                    icon: Icons.calendar_month_outlined,
                    defaultValue: 'Select Pay Period',
                    enabled: _selectedCompanyId != null,
                    items: payPeriodItems,
                    displayText: payPeriodOptionDisplay,
                    idOf: (p) => p.id,
                    selectedId: _selectedPayPeriodId,
                    searchController: _payPeriodSearchController,
                    isLoading: provider.formPayPeriodsLoading,
                    hasMore: provider.formPayPeriodsHasMore,
                    isLoadingMore: provider.formPayPeriodsLoadingMore,
                    onLoadMore: _selectedCompanyId == null
                        ? null
                        : () => provider.loadMoreFormPayPeriods(
                            companyId: _selectedCompanyId!,
                          ),
                    onChanged: (id) {
                      setState(() => _selectedPayPeriodId = id as int?);
                      _payPeriodSearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _overtimeDateController,
                    label: 'Overtime Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: const Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                    ),
                    onTap: _pickOvertimeDate,
                  ),
                  const SizedBox(height: 16),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final hoursField = CustomTextFormField(
                        isRequired: true,
                        controller: _hoursWorkedController,
                        label: 'Hours Worked',
                        hint: 'e.g. 2.5',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      );
                      final rateField = CustomTextFormField(
                        controller: _hourlyRateController,
                        label: 'Hourly Rate',
                        hint: 'e.g. 200',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      );

                      if (constraints.maxWidth > 500) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: hoursField),
                            const SizedBox(width: 16),
                            Expanded(child: rateField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          hoursField,
                          const SizedBox(height: 16),
                          rateField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit
                          ? 'Update Overtime Record'
                          : 'Create Overtime Record',
                    ),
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
