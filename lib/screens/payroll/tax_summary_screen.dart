import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';

import '../../models/payroll/tax_common_models.dart';
import '../../models/payroll/tax_summary_models.dart';
import '../../models/permission_models.dart';
import '../../providers/payrollProviders/tax_summary_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/filters/company_filter_dropdown.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_drawer.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/pagination_navigation_widget.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../app_shell.dart';
import 'modals/tax_summary_modals.dart';
import 'utils/tax_utils.dart';

/// Tax Summary (`tax-summary`): the company's payroll runs and the tax each one
/// took. Read-only: a card opens the run's tax summary, from which the employees
/// it taxed and each one's calculation are a tap away, and the fiscal range in
/// the filters rolls the runs up into a fiscal-year summary. Summaries can be
/// downloaded as PDF / Excel.
class TaxSummaryScreen extends StatefulWidget {
  const TaxSummaryScreen({super.key});

  @override
  State<TaxSummaryScreen> createState() => _TaxSummaryScreenState();
}

class _TaxSummaryScreenState extends State<TaxSummaryScreen> {
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _companySearchController =
      TextEditingController();
  final TextEditingController _locationSearchController =
      TextEditingController();

  Timer? _searchDebounce;
  Timer? _locationDebounce;

  @override
  void initState() {
    super.initState();
    _locationSearchController.addListener(_onLocationSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<TaxSummaryProvider>();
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
    _searchDebounce?.cancel();
    _locationDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<TaxSummaryProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils(force: true);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<TaxSummaryProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<TaxSummaryProvider>().clearSearch();
  }

  // The location filter is server-searched: its own search box filters nothing,
  // so the controller is listened to and the text sent on, debounced.
  void _onLocationSearchChanged() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<TaxSummaryProvider>().searchLocations(
        _locationSearchController.text,
      );
    });
  }

  // ── Fiscal range ──────────────────────────────────────────────────────────

  void _setFiscalStart(TaxSummaryProvider provider, DateTime? start) {
    final end = provider.fiscalEnd;
    if (start != null && end != null && start.isAfter(end)) {
      CustomToast.showToast(
        'Fiscal start date cannot be after the fiscal end date',
        type: ToastType.warning,
      );
      return;
    }
    provider.setFiscalRange(start: start, end: end);
  }

  void _setFiscalEnd(TaxSummaryProvider provider, DateTime? end) {
    final start = provider.fiscalStart;
    if (start != null && end != null && end.isBefore(start)) {
      CustomToast.showToast(
        'Fiscal end date cannot be before the fiscal start date',
        type: ToastType.warning,
      );
      return;
    }
    provider.setFiscalRange(start: start, end: end);
  }

  void _openFiscalSummary(TaxSummaryProvider provider) {
    if (!provider.hasFiscalRange) {
      CustomToast.showToast(
        'Set a fiscal start and end date in the filters first',
        type: ToastType.warning,
      );
      return;
    }
    showTaxFiscalSummarySheet(context);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaxSummaryProvider>();

    return AppShell(
      currentRoute: AppRoutes.taxManagement,
      endDrawer: _buildFilters(),
      bottomNavBar: provider.runs.isNotEmpty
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
                  title: 'Tax Summary',
                  subtitle: provider.selectedCompany?.name,
                  actions: [
                    if (provider.hasViewPermission &&
                        provider.selectedCompany != null)
                      IconButton(
                        tooltip: 'Fiscal Year Summary',
                        onPressed: () => _openFiscalSummary(provider),
                        icon: const Icon(Icons.insights_rounded),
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
                        hint: 'Search by run name or pay period...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffix: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        suffixIcon: IconButton(
                          tooltip: 'Tax Summary Filters',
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
                        PermissionFeature.taxSummary,
                        PermissionAction.view,
                      ),
                    ),
                  ),
                ] else if (provider.utilsStatus == DataUiStatus.loading ||
                    provider.listStatus == DataUiStatus.loading) ...[
                  const SliverFillRemaining(
                    child: GenericSkeletonLoader(itemCount: 7, itemHeight: 110),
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
                    provider.listError ?? 'Failed to load payroll runs',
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

  Widget _buildListView(TaxSummaryProvider provider) {
    final runs = provider.runs;
    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 64),
      sliver: SliverList.builder(
        itemCount: runs.length,
        itemBuilder: (context, index) {
          final run = runs[index];
          return TaxPayrollRunCard(
            run: run,
            onTap: () => showTaxRunSummarySheet(context, run),
            onViewSummary: () => showTaxRunSummarySheet(context, run),
            onViewEmployees: () => showTaxEmployeesSheet(
              context,
              runId: run.id,
              runName: run.runName,
            ),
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
        return Consumer<TaxSummaryProvider>(
          builder: (context, provider, _) {
            return FeatureFilterDrawer(
              width: filterWidth,
              maxHeight: constraints.maxHeight,
              utilsStatus: provider.utilsStatus,
              utilsError: provider.utilsError,
              skeletonItemCount: 4,
              onReset: () {
                _searchDebounce?.cancel();
                provider.resetFilters();
                setState(() {
                  _companySearchController.clear();
                  _locationSearchController.clear();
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

                SizedBox(
                  width: filterWidth,
                  child: TaxDateField(
                    isDense: true,
                    label: 'Fiscal Start Date',
                    value: provider.fiscalStart,
                    onChanged: (d) => _setFiscalStart(provider, d),
                  ),
                ),

                SizedBox(
                  width: filterWidth,
                  child: TaxDateField(
                    isDense: true,
                    label: 'Fiscal End Date',
                    value: provider.fiscalEnd,
                    onChanged: (d) => _setFiscalEnd(provider, d),
                  ),
                ),

                SizedBox(
                  width: filterWidth,
                  child: Text(
                    'Set both dates to keep the runs of that fiscal year and '
                    'to roll them up with Fiscal Year Summary.',
                    style: Theme.of(context).textTheme.labelLarge,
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

  Widget _noItemsView(TaxSummaryProvider provider) {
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
                    : Icons.pie_chart_outline_rounded,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No Payroll Runs Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'This company has no payroll runs yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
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
            'No Company Selected.\nSelect a company from filters to load Payroll Runs.',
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

// ── Payroll Run Card ──────────────────────────────────────────────────────────

/// One payroll run. The card opens its tax summary; the menu offers the
/// summary and the employees the run taxed.
class TaxPayrollRunCard extends StatelessWidget {
  final TaxPayrollRunModel run;
  final VoidCallback? onTap;
  final VoidCallback? onViewSummary;
  final VoidCallback? onViewEmployees;

  const TaxPayrollRunCard({
    super.key,
    required this.run,
    this.onTap,
    this.onViewSummary,
    this.onViewEmployees,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipFontSize = theme.textTheme.labelLarge?.fontSize;
    final hasMenu = onViewSummary != null || onViewEmployees != null;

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
                                if (run.payPeriodName.isNotEmpty)
                                  GenericChip(
                                    label: run.payPeriodName,
                                    color: AppTheme.primaryColor,
                                    fontSize: chipFontSize,
                                  ),
                                if (run.statusDisplay.isNotEmpty)
                                  SolidColorChip(
                                    label: run.statusDisplay,
                                    color: _statusColor(run.status),
                                    fontSize: chipFontSize,
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            run.runName,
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
                        if (onViewSummary != null)
                          PopupMenuItem(
                            onTap: onViewSummary,
                            child: const Text('Tax Summary'),
                          ),
                        if (onViewEmployees != null)
                          PopupMenuItem(
                            onTap: onViewEmployees,
                            child: const Text('Employees with Tax'),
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
                      title: 'Fiscal Year:',
                      value: formatTaxFiscalRange(
                        run.fiscalStartYear,
                        run.fiscalEndYear,
                      ),
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Employees:',
                      value: '${run.totalEmployees}',
                      style: theme.textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Total Net Pay:',
                      value: formatTaxAmount(run.totalNetPay),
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

  /// The run's `status` is the backend's own code (`DRAFT`, `APPROVED`, …).
  static Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'APPROVED':
      case 'PAID':
        return Colors.green;
      case 'REJECTED':
      case 'CANCELLED':
        return Colors.red;
      case 'DRAFT':
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }
}
