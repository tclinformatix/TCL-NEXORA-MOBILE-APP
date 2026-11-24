import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/attendance/holiday_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../providers/attendanceProviders/company_holiday_provider.dart';
import '../../providers/attendanceProviders/employee_specific_holiday_provider.dart';
import '../../providers/attendanceProviders/holiday_provider.dart';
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
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/holiday_modals.dart';
import '../../routes/app_navigation.dart';

String formatHolidayDate(DateTime? date) =>
    date == null ? 'N/A' : DateFormat('MMM dd, yyyy').format(date);

String formatHolidayDateTime(DateTime? date) => date == null
    ? 'N/A'
    : DateFormat('MMM dd, yyyy • hh:mm a').format(date.toLocal());

class HolidayScreen extends StatefulWidget {
  const HolidayScreen({super.key});

  @override
  State<HolidayScreen> createState() => _HolidayScreenState();
}

class _HolidayScreenState extends State<HolidayScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<HolidayProvider>();
      provider.resetState();
      await provider.checkPermissions(context: context, forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HolidayProvider>();
    return AppShell(
      currentRoute: AppRoutes.attendanceHoliday,
      child: Builder(
        builder: (context) {
          if (provider.permissionStatus == DataUiStatus.initial ||
              provider.permissionStatus == DataUiStatus.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!provider.hasViewPermission) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: NoPermissionDialog(
                  requiredPermission: PermissionCheckRequest(
                    PermissionFeature.holiday,
                    PermissionAction.view,
                  ),
                ),
              ),
            );
          }
          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Holiday Management',
                appBarBottomWidget: PreferredSize(
                  preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: const [
                      TabHeader(
                        title: 'Company Holiday',
                        icon: Icons.apartment_rounded,
                      ),
                      TabHeader(
                        title: 'Employee Specific Holiday',
                        icon: Icons.person_pin_circle_outlined,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            body: TabBarView(
              controller: _tabController,
              children: [
                provider.hasCompanyHolidayViewPermission
                    ? const CompanyHolidayTab()
                    : const _TabNoPermission(
                        feature: PermissionFeature.companyHoliday,
                      ),
                provider.hasEmployeeHolidayViewPermission
                    ? const EmployeeSpecificHolidayTab()
                    : const _TabNoPermission(
                        feature: PermissionFeature.employeeSpecificHoliday,
                      ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabNoPermission extends StatelessWidget {
  final String feature;

  const _TabNoPermission({required this.feature});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: NoPermissionDialog(
          requiredPermission: PermissionCheckRequest(
            feature,
            PermissionAction.view,
          ),
        ),
      ),
    );
  }
}

class CompanyHolidayTab extends StatefulWidget {
  const CompanyHolidayTab({super.key});

  @override
  State<CompanyHolidayTab> createState() => _CompanyHolidayTabState();
}

class _CompanyHolidayTabState extends State<CompanyHolidayTab> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _locationDebounce;

  @override
  void initState() {
    super.initState();
    _locationSearchController.addListener(_onLocationSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<CompanyHolidayProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        slot: 'company',
        extra: () => {
          'picks': captureFilterPicks({'location': _locationSearchController}),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'location': _locationSearchController,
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
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) context.read<CompanyHolidayProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _onLocationSearch() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<CompanyHolidayProvider>().searchLocations(
          _locationSearchController.text,
        );
      }
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<CompanyHolidayProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _create(CompanyHolidayProvider provider) async {
    final companyId = provider.selectedCompanyId;
    if (companyId == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          CompanyHolidayFormModal(defaultCompanyId: companyId),
    );
    if (result != null && mounted) await provider.createHoliday(result);
  }

  Future<void> _edit(
    CompanyHolidayProvider provider,
    CompanyHolidayListItemModel item,
  ) async {
    final details = await provider.fetchDetailsForEdit(item.id);
    if (!mounted || details == null) return;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => CompanyHolidayFormModal(initialData: details),
    );
    if (result != null && mounted) {
      await provider.updateHoliday(item.id, result);
    }
  }

  void _delete(
    CompanyHolidayProvider provider,
    CompanyHolidayListItemModel item,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Company Holiday',
        subtitle: 'Are you sure you want to delete this holiday?',
        content: Text(
          item.name,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          await provider.deleteHoliday(item.id);
        },
      ),
    );
  }

  void _history(CompanyHolidayProvider provider, int id) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<CompanyHolidayProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => current.fetchHistory(id, force: true),
          title: 'Company Holiday History',
          moduleHeaderWidget: Text(
            current.history?.moduleData?.name ?? 'Company Holiday',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: current.history,
          status: current.historyStatus,
          error: current.historyError,
        ),
      ),
    );
  }

  void _modelHistory() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.companyHolidayModelHistory,
        fallbackModelName: 'Company Holiday',
        backend: BackendSource.hrm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyHolidayProvider>();
    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: provider.holidays.isEmpty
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
      floatingActionButton: _fab(provider),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            _searchField(
              controller: _searchController,
              hint: 'Search company holidays...',
              onChanged: _onSearch,
              onClear: () {
                _searchController.clear();
                _onSearch('');
              },
              onFilter: _openFilters,
              filterCount: provider.activeFilterCount,
            ),
            ..._statusSlivers(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _statusSlivers(CompanyHolidayProvider provider) {
    if (provider.actionPermissionStatus == DataUiStatus.initial ||
        provider.actionPermissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 112),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.companyHoliday,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error ||
        provider.listStatus == DataUiStatus.error) {
      return [
        _messageSliver(
          provider.utilsError ??
              provider.listError ??
              'Failed to load holidays',
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return [_messageSliver('Select a company to load holidays.')];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [
        _emptySliver(
          context,
          icon: Icons.event_busy_outlined,
          title: 'No Company Holidays Found',
          subtitle: 'Try adjusting the search or filters.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 72),
        sliver: SliverList.builder(
          itemCount: provider.holidays.length,
          itemBuilder: (context, index) {
            final item = provider.holidays[index];
            return CompanyHolidayCard(
              item: item,
              hasUpdatePermission: provider.hasUpdatePermission,
              hasDeletePermission: provider.hasDeletePermission,
              hasAuditPermission: provider.hasAuditViewPermission,
              onView: () => AppRoutes.navigatorKey.currentState?.pushNamed(
                AppRoutes.attendanceCompanyHolidayDetails,
                arguments: item.id,
              ),
              onEdit: () => _edit(provider, item),
              onDelete: () => _delete(provider, item),
              onHistory: () => _history(provider, item.id),
            );
          },
        ),
      ),
    ];
  }

  Widget? _fab(CompanyHolidayProvider provider) {
    if (!provider.hasViewPermission ||
        provider.listStatus == DataUiStatus.loading) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _modelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Company Holiday History',
        ),
      if (provider.hasCreatePermission && provider.selectedCompany != null)
        ActionButton(
          onPressed: () => _create(provider),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Company Holiday',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(distance: 112, children: actions);
  }

  void _openFilters() {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<CompanyHolidayProvider>(
        builder: (context, provider, _) => FeatureFilterBottomSheet(
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          skeletonItemCount: 2,
          onReset: () {
            _searchController.clear();
            _companySearchController.clear();
            _locationSearchController.clear();
            provider.resetFilters();
          },
          children: [
            CompanyFilterDropdown<HolidayCompanyModel>(
              isDense: true,
              items: provider.companies,
              displayText: (item) => item.name,
              idOf: (item) => item.id,
              selectedId: provider.selectedCompanyId,
              searchController: _companySearchController,
              onChanged: (id) => provider.selectCompany(id as int?),
            ),
            EntityFilterDropdown<HolidayLocationModel>(
              isDense: true,
              label: 'Location',
              icon: Icons.location_on_outlined,
              defaultValue: 'All Locations',
              enabled: provider.selectedCompanyId != null,
              items: provider.locations,
              displayText: (item) => holidayEntityDisplay(item.name, item.code),
              idOf: (item) => item.id,
              selectedId: provider.selectedLocationId,
              searchController: _locationSearchController,
              hasMore: provider.locationsHasMore,
              isLoadingMore: provider.locationsLoadingMore,
              onLoadMore: provider.loadMoreLocations,
              onChanged: (id) => provider.selectLocation(id as int?),
            ),
          ],
        ),
      ),
    );
  }
}

class EmployeeSpecificHolidayTab extends StatefulWidget {
  const EmployeeSpecificHolidayTab({super.key});

  @override
  State<EmployeeSpecificHolidayTab> createState() =>
      _EmployeeSpecificHolidayTabState();
}

class _EmployeeSpecificHolidayTabState
    extends State<EmployeeSpecificHolidayTab> {
  final _jumpController = TextEditingController();
  final _searchController = TextEditingController();
  final _companySearch = TextEditingController();
  final _locationSearch = TextEditingController();
  final _departmentSearch = TextEditingController();
  final _designationSearch = TextEditingController();
  final _employeeSearch = TextEditingController();
  final Map<HolidayFormEntity, Timer?> _filterDebounces = {};
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    for (final pair in [
      (HolidayFormEntity.location, _locationSearch),
      (HolidayFormEntity.department, _departmentSearch),
      (HolidayFormEntity.designation, _designationSearch),
      (HolidayFormEntity.employee, _employeeSearch),
    ]) {
      pair.$2.addListener(() => _filterSearch(pair.$1, pair.$2.text));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<EmployeeSpecificHolidayProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        slot: 'employee',
        extra: () => {
          'picks': captureFilterPicks({
            'location': _locationSearch,
            'department': _departmentSearch,
            'designation': _designationSearch,
            'employee': _employeeSearch,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        _searchController.text = restored['search'] as String? ?? '';
        restoreFilterPicks(restored['picks'], {
          'location': _locationSearch,
          'department': _departmentSearch,
          'designation': _designationSearch,
          'employee': _employeeSearch,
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
    _companySearch.dispose();
    _locationSearch.dispose();
    _departmentSearch.dispose();
    _designationSearch.dispose();
    _employeeSearch.dispose();
    _searchDebounce?.cancel();
    for (final timer in _filterDebounces.values) {
      timer?.cancel();
    }
    super.dispose();
  }

  void _filterSearch(HolidayFormEntity entity, String query) {
    _filterDebounces[entity]?.cancel();
    _filterDebounces[entity] = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<EmployeeSpecificHolidayProvider>().searchFilterEntity(
          entity,
          query,
        );
      }
    });
  }

  void _onSearch(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) {
        context.read<EmployeeSpecificHolidayProvider>().handleSearch(value);
      }
    });
    setState(() {});
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  Future<void> _openForm({EmployeeSpecificHolidayModel? item}) async {
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeHolidayFormModal(
        initialData: item,
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
    if (result == null || !mounted) return;
    if (item == null) {
      await provider.createHoliday(result);
    } else {
      await provider.updateHoliday(item.id, result);
    }
  }

  Future<void> _openBulk() async {
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => EmployeeHolidayBulkUpdateModal(
        defaultCompanyId: provider.selectedCompanyId,
      ),
    );
  }

  void _delete(EmployeeSpecificHolidayModel item) {
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    showDialog(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Employee Holiday',
        subtitle: 'Are you sure you want to delete this employee holiday?',
        content: Text(
          item.employeeDetails.employeeName,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          await provider.deleteHoliday(item.id);
        },
      ),
    );
  }

  void _history(int id) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<EmployeeSpecificHolidayProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistory(id, force: true),
          title: 'Employee Holiday History',
          moduleHeaderWidget: Text(
            provider.history?.moduleData?.name ?? 'Employee Holiday',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: provider.history,
          status: provider.historyStatus,
          error: provider.historyError,
        ),
      ),
    );
  }

  void _modelHistory() {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.employeeSpecificHolidayModelHistory,
        fallbackModelName: 'Employee Specific Holiday',
        backend: BackendSource.hrm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeSpecificHolidayProvider>();
    return Scaffold(
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: provider.holidays.isEmpty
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
      floatingActionButton: _fab(provider),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            _searchField(
              controller: _searchController,
              hint: 'Search employee holidays...',
              onChanged: _onSearch,
              onClear: () {
                _searchController.clear();
                _onSearch('');
              },
              onFilter: _openFilters,
              filterCount: provider.activeFilterCount,
            ),
            ..._statusSlivers(provider),
          ],
        ),
      ),
    );
  }

  List<Widget> _statusSlivers(EmployeeSpecificHolidayProvider provider) {
    if (provider.actionPermissionStatus == DataUiStatus.initial ||
        provider.actionPermissionStatus == DataUiStatus.loading ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 7, itemHeight: 124),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.employeeSpecificHoliday,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error ||
        provider.listStatus == DataUiStatus.error) {
      return [
        _messageSliver(
          provider.utilsError ??
              provider.listError ??
              'Failed to load holidays',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      return [
        _emptySliver(
          context,
          icon: Icons.person_off_outlined,
          title: 'No Employee Holidays Found',
          subtitle: 'Try adjusting the search or filters.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 72),
        sliver: SliverList.builder(
          itemCount: provider.holidays.length,
          itemBuilder: (context, index) {
            final item = provider.holidays[index];
            return EmployeeHolidayCard(
              item: item,
              dayChoices: provider.dayChoices,
              hasUpdatePermission: provider.hasUpdatePermission,
              hasDeletePermission: provider.hasDeletePermission,
              hasAuditPermission: provider.hasAuditViewPermission,
              onEdit: () => _openForm(item: item),
              onDelete: () => _delete(item),
              onHistory: () => _history(item.id),
            );
          },
        ),
      ),
    ];
  }

  Widget? _fab(EmployeeSpecificHolidayProvider provider) {
    if (!provider.hasViewPermission ||
        provider.listStatus == DataUiStatus.loading) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewModelPermission)
        ActionButton(
          onPressed: _modelHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Employee Holiday History',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: _openBulk,
          icon: Icons.group_work_outlined,
          color: Colors.teal,
          tooltip: 'Bulk Update Employee Holidays',
        ),
      if (provider.hasCreatePermission)
        ActionButton(
          onPressed: () => _openForm(),
          icon: Icons.add_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Create Employee Holiday',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      final action = actions.single;
      return FloatingActionButton(
        onPressed: action.onPressed,
        tooltip: action.tooltip,
        child: Icon(action.icon),
      );
    }
    return ExpandableFab(distance: 112, children: actions);
  }

  void _openFilters() {
    showFeatureFilterBottomSheet(
      context,
      builder: (context) => Consumer<EmployeeSpecificHolidayProvider>(
        builder: (context, provider, _) => FeatureFilterBottomSheet(
          utilsStatus: provider.utilsStatus,
          utilsError: provider.utilsError,
          skeletonItemCount: 5,
          onReset: () {
            _searchController.clear();
            _companySearch.clear();
            _locationSearch.clear();
            _departmentSearch.clear();
            _designationSearch.clear();
            _employeeSearch.clear();
            provider.resetFilters();
          },
          children: [
            CompanyFilterDropdown<HolidayCompanyModel>(
              isDense: true,
              items: provider.companies,
              displayText: (item) => item.name,
              idOf: (item) => item.id,
              selectedId: provider.selectedCompanyId,
              searchController: _companySearch,
              onChanged: (id) => provider.selectCompany(id as int?),
            ),
            _filterField<HolidayLocationModel>(
              provider,
              HolidayFormEntity.location,
              'Location',
              Icons.location_on_outlined,
              provider.locations,
              (item) => holidayEntityDisplay(item.name, item.code),
              (item) => item.id,
              provider.selectedLocationId,
              _locationSearch,
              (id) => provider.selectLocation(id as int?),
            ),
            _filterField<HolidayDepartmentModel>(
              provider,
              HolidayFormEntity.department,
              'Department',
              Icons.groups_2_outlined,
              provider.departments,
              (item) => holidayEntityDisplay(item.name, item.code),
              (item) => item.id,
              provider.selectedDepartmentId,
              _departmentSearch,
              (id) => provider.selectDepartment(id as int?),
            ),
            _filterField<HolidayDesignationModel>(
              provider,
              HolidayFormEntity.designation,
              'Designation',
              Icons.workspace_premium_outlined,
              provider.designations,
              (item) => holidayEntityDisplay(item.title, item.code),
              (item) => item.id,
              provider.selectedDesignationId,
              _designationSearch,
              (id) => provider.selectDesignation(id as int?),
            ),
            _filterField<HolidayEmployeeOptionModel>(
              provider,
              HolidayFormEntity.employee,
              'Employee',
              Icons.badge_outlined,
              provider.employees,
              holidayEmployeeDisplay,
              (item) => item.employeeId,
              provider.selectedEmployeeId,
              _employeeSearch,
              (id) => provider.selectEmployee(id as String?),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterField<T>(
    EmployeeSpecificHolidayProvider provider,
    HolidayFormEntity entity,
    String label,
    IconData icon,
    List<T> items,
    String Function(T) display,
    Object Function(T) idOf,
    Object? selectedId,
    TextEditingController controller,
    ValueChanged<Object?> onChanged,
  ) {
    return EntityFilterDropdown<T>(
      isDense: true,
      label: label,
      icon: icon,
      defaultValue: 'All $label',
      enabled: provider.selectedCompanyId != null,
      items: items,
      displayText: display,
      idOf: idOf,
      selectedId: selectedId,
      searchController: controller,
      hasMore: provider.filterHasMore(entity),
      isLoadingMore: provider.filterIsLoadingMore(entity),
      onLoadMore: () => provider.loadMoreFilterEntity(entity),
      onChanged: onChanged,
    );
  }
}

class CompanyHolidayCard extends StatelessWidget {
  final CompanyHolidayListItemModel item;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditPermission;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onHistory;

  const CompanyHolidayCard({
    super.key,
    required this.item,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditPermission,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onView,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, right: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          GenericChip(
                            label: item.date == item.endDate
                                ? formatHolidayDate(item.date)
                                : '${formatHolidayDate(item.date)}  →  ${formatHolidayDate(item.endDate)}',
                            color: Colors.grey,
                          ),
                          Text(
                            item.name,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      PopupMenuItem(onTap: onView, child: const Text('View')),
                      if (hasUpdatePermission)
                        PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                      if (hasDeletePermission)
                        PopupMenuItem(
                          onTap: onDelete,
                          child: const Text('Delete'),
                        ),
                      if (hasAuditPermission)
                        PopupMenuItem(
                          onTap: onHistory,
                          child: const Text('Audit History'),
                        ),
                    ],
                  ),
                ],
              ),
              Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: Colors.blueGrey.withAlpha(60),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconLeadingRow(
                      icon: Icons.business_rounded,
                      textChild: item.companyName,
                      textStyle: Theme.of(context).textTheme.labelLarge,
                      iconSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      iconAlignment: CrossAxisAlignment.start,
                    ),
                    IconLeadingRow(
                      icon: Icons.location_on_rounded,
                      textChild: item.locationName,
                      textStyle: Theme.of(context).textTheme.labelLarge,
                      iconSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      iconAlignment: CrossAxisAlignment.start,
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

class EmployeeHolidayCard extends StatelessWidget {
  final EmployeeSpecificHolidayModel item;
  final Map<String, String> dayChoices;
  final bool hasUpdatePermission;
  final bool hasDeletePermission;
  final bool hasAuditPermission;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onHistory;

  const EmployeeHolidayCard({
    super.key,
    required this.item,
    required this.dayChoices,
    required this.hasUpdatePermission,
    required this.hasDeletePermission,
    required this.hasAuditPermission,
    required this.onEdit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final details = item.employeeDetails;
    return InkWell(
      onTap: hasUpdatePermission ? onEdit : null,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            details.employeeName,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'ID: ${item.employeeId}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton(
                    itemBuilder: (context) => [
                      if (hasUpdatePermission)
                        PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                      if (hasDeletePermission)
                        PopupMenuItem(
                          onTap: onDelete,
                          child: const Text('Delete'),
                        ),
                      if (hasAuditPermission)
                        PopupMenuItem(
                          onTap: onHistory,
                          child: const Text('Audit History'),
                        ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    IconLeadingRow(
                      icon: Icons.badge_outlined,
                      iconSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      iconAlignment: CrossAxisAlignment.start,
                      textChild: [
                        details.department,
                        details.designation,
                        details.location,
                      ].where((value) => value.isNotEmpty).join(' • '),
                      textStyle: Theme.of(context).textTheme.labelLarge,
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: item.holidayDays
                          .map(
                            (day) => GenericChip(
                              label: dayChoices[day] ?? day,
                              color: Colors.grey,
                            ),
                          )
                          .toList(growable: false),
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

SliverToBoxAdapter _searchField({
  required TextEditingController controller,
  required String hint,
  required ValueChanged<String> onChanged,
  required VoidCallback onClear,
  required VoidCallback onFilter,
  int filterCount = 0,
}) {
  return SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: CustomTextFormField(
        controller: controller,
        hint: hint,
        isDense: true,
        prefixIcon: const Icon(Icons.search_rounded),
        suffix: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.text.isNotEmpty)
              IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              ),
            IconButton(
              onPressed: onFilter,
              icon: Badge(
                isLabelVisible: filterCount > 0,
                label: Text('$filterCount'),
                child: const Icon(Icons.filter_alt_rounded),
              ),
            ),
          ],
        ),
        onChanged: (value) => onChanged(value ?? ''),
        maxLines: 1,
      ),
    ),
  );
}

SliverFillRemaining _messageSliver(String message) {
  return SliverFillRemaining(
    hasScrollBody: false,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(message, textAlign: TextAlign.center),
      ),
    ),
  );
}

SliverFillRemaining _emptySliver(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
}) {
  return SliverFillRemaining(
    hasScrollBody: false,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 60),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(subtitle, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}
