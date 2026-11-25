import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/payroll_disbursement_provider.dart';
import '../../routes/app_routes.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import '../salaryAdvance/utils/emergency_open_records_banner.dart';
import 'modals/payroll_disbursement_hold_modals.dart';
import 'modals/payroll_disbursement_summary_modal.dart';
import 'utils/payroll_disbursement_cards.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';
import '../../routes/app_navigation.dart';

/// Payroll Disbursement: the queue. Only runs that still have somebody to pay
/// — approved, and not yet paid in full — so the list *is* the work left, and a
/// run drops off it the moment its last salary is paid.
///
/// The KPI totals (what is waiting, what a hold is stopping, ...) live in a
/// bottom sheet behind the app bar's overview icon, and the company's hold
/// register behind the hold icon. Tapping a run opens its page.
class PayrollDisbursementScreen extends StatefulWidget {
  const PayrollDisbursementScreen({super.key});

  @override
  State<PayrollDisbursementScreen> createState() =>
      _PayrollDisbursementScreenState();
}

class _PayrollDisbursementScreenState extends State<PayrollDisbursementScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filterCompanySearchController =
      TextEditingController();
  final TextEditingController _filterLocationSearchController =
      TextEditingController();
  final TextEditingController _filterPayPeriodSearchController =
      TextEditingController();
  final TextEditingController _jumpController = TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;
  Timer? _payPeriodDebounce;

  @override
  void initState() {
    super.initState();
    // The dropdowns' search boxes have no change hook of their own, so the
    // controllers are listened to and the server-side search debounced.
    _filterLocationSearchController.addListener(_onLocationSearchChanged);
    _filterPayPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<PayrollDisbursementProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(
        context,
        provider,
        extra: () => {
          'picks': captureFilterPicks({
            'location': _filterLocationSearchController,
            'payPeriod': _filterPayPeriodSearchController,
          }),
        },
      );
      if (restored != null) {
        provider.restoreNavigationState(restored);
        restoreFilterPicks(restored['picks'], {
          'location': _filterLocationSearchController,
          'payPeriod': _filterPayPeriodSearchController,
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
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    _payPeriodDebounce?.cancel();
    _searchController.dispose();
    _filterCompanySearchController.dispose();
    _filterLocationSearchController.dispose();
    _filterPayPeriodSearchController.dispose();
    _jumpController.dispose();
    super.dispose();
  }

  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<PayrollDisbursementProvider>().searchLocations(
        _filterLocationSearchController.text,
      );
    });
  }

  void _onPayPeriodSearchChanged() {
    _payPeriodDebounce?.cancel();
    _payPeriodDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<PayrollDisbursementProvider>().searchPayPeriods(
        _filterPayPeriodSearchController.text,
      );
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<PayrollDisbursementProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    if (provider.utilsStatus != DataUiStatus.loaded) {
      await provider.fetchUtils(force: true);
    } else {
      await provider.refresh();
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<PayrollDisbursementProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<PayrollDisbursementProvider>().clearSearch();
  }

  // ── Sheets ────────────────────────────────────────────────────────────────

  void _openSummary() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollDisbursementSummarySheet(
        onOpenHolds: () {
          Navigator.pop(context);
          _openHoldRegister();
        },
      ),
    );
  }

  void _openHoldRegister() {
    final provider = context.read<PayrollDisbursementProvider>();
    final company = provider.selectedCompany;
    if (company == null) return;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollHoldRegisterSheet(
        companyId: company.id,
        companyName: company.name,
        canRelease: provider.hasReleaseHoldPermission,
        // A release changes what the totals and each run's position say.
        onChanged: provider.refresh,
      ),
    );
  }

  Future<void> _openRun(PayrollDisbursementRun run) async {
    await AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.payrollDisbursementDetails,
      arguments: run.id,
    );
    if (!mounted) return;
    // Paying or holding on the run's page moves it up or off this queue.
    await context.read<PayrollDisbursementProvider>().refresh();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementProvider>();
    final status = provider.listStatus;

    return AppShell(
      currentRoute: AppRoutes.payrollDisbursement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.runs.isNotEmpty
          ? PayrollPageBar(
              currentPage: provider.currentPage,
              totalPages: provider.totalPages,
              pageSize: provider.pageSize,
              isLoading: status == DataUiStatus.loading,
              onGoToPage: provider.goToPage,
              onPageSizeChanged: provider.changePageSize,
            )
          : null,
      child: Builder(
        builder: (context) => RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            key: const PageStorageKey('payroll_disbursement_list'),
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                title: 'Payroll Disbursement',
                subtitle: provider.selectedCompany?.name,
                actions: [
                  if (provider.hasViewPermission &&
                      provider.selectedCompany != null) ...[
                    IconButton(
                      tooltip: 'Salary hold register',
                      onPressed: _openHoldRegister,
                      icon: Badge(
                        isLabelVisible: (provider.summary?.heldCount ?? 0) > 0,
                        label: Text('${provider.summary?.heldCount ?? 0}'),
                        child: const Icon(Icons.front_hand_outlined),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Disbursement overview',
                      onPressed: _openSummary,
                      icon: const Icon(Icons.insights_rounded),
                    ),
                  ],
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
                    child: _searchField(context, provider),
                  ),
                ),
              ),
              // Salaries that would settle an emergency request.
              if (provider.hasViewPermission &&
                  provider.selectedCompanyId != null)
                SliverToBoxAdapter(
                  child: EmergencyOpenRecordsBanner(
                    companyId: provider.selectedCompanyId!,
                    focus: EmergencyBannerFocus.payroll,
                  ),
                ),
              ..._statusSlivers(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField(BuildContext context, PayrollDisbursementProvider p) {
    return CustomTextFormField(
      controller: _searchController,
      hint: 'Search by run or pay period...',
      prefixIcon: const Icon(Icons.search_rounded),
      suffix: _searchController.text.isNotEmpty
          ? IconButton(
              onPressed: _clearSearch,
              icon: const Icon(Icons.close_rounded),
            )
          : null,
      suffixIcon: IconButton(
        tooltip: 'Payroll Disbursement Filters',
        onPressed: () => Scaffold.of(context).openEndDrawer(),
        icon: Badge(
          isLabelVisible: p.activeFilterCount > 0,
          label: Text('${p.activeFilterCount}'),
          child: const Icon(Icons.filter_alt_rounded),
        ),
      ),
      onChanged: (v) => _onSearchChanged(v ?? ''),
      maxLines: 1,
    );
  }

  List<Widget> _statusSlivers(PayrollDisbursementProvider provider) {
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
        ),
      ];
    }
    if (!provider.hasViewPermission) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: NoPermissionDialog(
            requiredPermission: PermissionCheckRequest(
              PermissionFeature.payrollDisbursement,
              PermissionAction.view,
            ),
          ),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.initial ||
        provider.utilsStatus == DataUiStatus.loading ||
        provider.listStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 6, itemHeight: 150),
        ),
      ];
    }
    if (provider.utilsStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the filters',
          message: provider.utilsError ?? 'Failed to load filter data',
          action: OutlinedButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.selectedCompany == null) {
      return const [
        PayrollListMessage(
          icon: Icons.apartment_rounded,
          title: 'No Company Selected',
          message:
              'There is no company you may disburse payroll for. Open the '
              'filters to choose one.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.error) {
      return [
        PayrollListMessage(
          icon: Icons.error_outline_rounded,
          title: 'Could not load the payroll runs',
          message: provider.listError ?? 'Failed to load the payroll runs',
          action: OutlinedButton.icon(
            onPressed: provider.refresh,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.empty) {
      final filtered =
          provider.searchQuery.isNotEmpty || provider.activeFilterCount > 0;
      return [
        PayrollListMessage(
          icon: filtered ? Icons.search_off_rounded : Icons.task_alt_rounded,
          title: filtered ? 'No Results Found' : 'Nothing to Pay',
          message: filtered
              ? 'No run matches your search and filters.'
              : 'Every approved payroll run is paid in full. A run appears '
                    'here once it is approved.',
        ),
      ];
    }
    if (provider.listStatus == DataUiStatus.initial) {
      return const [SliverToBoxAdapter(child: SizedBox.shrink())];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.only(top: 6, bottom: 24),
        sliver: SliverList.builder(
          itemCount: provider.runs.length,
          itemBuilder: (context, index) {
            final run = provider.runs[index];
            return PayrollRunCard(run: run, onTap: () => _openRun(run));
          },
        ),
      ),
    ];
  }

  // ── Filters ───────────────────────────────────────────────────────────────

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<PayrollDisbursementProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 3,
              onReset: () {
                provider.resetFilters();
                _filterCompanySearchController.clear();
                _filterLocationSearchController.clear();
                _filterPayPeriodSearchController.clear();
                _searchController.clear();
                setState(() {});
              },
              children: [
                CompanyFilterDropdown<PayrollDisbursementCompany>(
                  isDense: true,
                  width: filterWidth,
                  items: provider.filterCompanies,
                  displayText: (c) => c.name,
                  idOf: (c) => c.id,
                  selectedId: provider.selectedCompanyId,
                  searchController: _filterCompanySearchController,
                  onChanged: (id) {
                    provider.selectCompany(id as int?);
                    _filterCompanySearchController.clear();
                    _filterLocationSearchController.clear();
                    _filterPayPeriodSearchController.clear();
                  },
                ),
                EntityFilterDropdown<PayrollDisbursementLocation>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Location',
                  icon: Icons.place_outlined,
                  defaultValue: 'All Locations',
                  items: provider.filterLocations,
                  displayText: (l) => l.name,
                  idOf: (l) => l.id,
                  selectedId: provider.selectedLocationId,
                  searchController: _filterLocationSearchController,
                  hasMore: provider.filterLocationsHasMore,
                  isLoadingMore: provider.filterLocationsLoadingMore,
                  onLoadMore: provider.loadMoreLocations,
                  onChanged: (id) {
                    provider.selectLocation(id as int?);
                    _filterLocationSearchController.clear();
                  },
                ),
                EntityFilterDropdown<PayrollDisbursementPayPeriod>(
                  isDense: true,
                  width: filterWidth,
                  label: 'Pay Period',
                  icon: Icons.event_note_outlined,
                  defaultValue: 'All Pay Periods',
                  items: provider.filterPayPeriods,
                  displayText: payrollPeriodLabel,
                  idOf: (p) => p.id,
                  selectedId: provider.selectedPayPeriodId,
                  searchController: _filterPayPeriodSearchController,
                  hasMore: provider.filterPayPeriodsHasMore,
                  isLoadingMore: provider.filterPayPeriodsLoadingMore,
                  onLoadMore: provider.loadMorePayPeriods,
                  onChanged: (id) {
                    provider.selectPayPeriod(id as int?);
                    _filterPayPeriodSearchController.clear();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }
}
