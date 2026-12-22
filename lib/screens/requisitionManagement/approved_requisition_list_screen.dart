import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/requisitionManagement/requisition_list_models.dart';
import 'package:nexora/providers/requisitionManagementProviders/approved_requisition_list_provider.dart';
import 'package:nexora/screens/app_shell.dart';
import 'package:nexora/screens/requisitionManagement/requisition_analytics_modal.dart';
import 'package:nexora/screens/requisitionManagement/requisition_list_screen.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/general/custom_time_picker.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../modals/audit_history_modal.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/color_utils.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/loaders/skeleton/filters_list_skeleton_loader.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../routes/app_navigation.dart';
import '../../utils/date_formats.dart';

final _displayFmt = DateFormat('MMM dd, yyyy hh:mm a');
final _isoFmt = DateFormat("yyyy-MM-dd'T'HH:mm:ss");

// ignore: unused_element
String _formatDate(String? dateStr) {
  if (dateStr == null || dateStr.isEmpty) return 'N/A';
  final dt = DateTime.tryParse(dateStr);
  if (dt == null) return 'N/A';
  return dateFormat('MMM dd, yyyy').format(dt.toLocal());
}

const _poStatusOptions = {'true': 'PO Raised', 'false': 'Pending PO'};

class ApprovedRequisitionListScreen extends StatefulWidget {
  const ApprovedRequisitionListScreen({super.key});

  @override
  State<ApprovedRequisitionListScreen> createState() =>
      _ApprovedRequisitionListScreenState();
}

class _ApprovedRequisitionListScreenState
    extends State<ApprovedRequisitionListScreen> {
  final TextEditingController _searchController = TextEditingController();

  final TextEditingController _filterProjectSearchController =
      TextEditingController();
  final TextEditingController _filterApprovalDateFromController =
      TextEditingController();
  final TextEditingController _filterApprovalDateToController =
      TextEditingController();

  DateTime? _filterApprovalDateFrom;
  DateTime? _filterApprovalDateTo;

  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<ApprovedRequisitionListProvider>();
      provider.resetDataAndState();
      // Back navigation returning here brings the user's filters back; any
      // other visit starts fresh.
      final restored = AppNavigation.bindRestorable(context, provider);
      if (restored != null) {
        provider.restoreNavigationState(restored);
        setState(() {});
      }

      final initialTo = DateTime.now();
      _filterApprovalDateTo = initialTo.toLocal();
      _filterApprovalDateToController.text = _displayFmt.format(
        _filterApprovalDateTo!,
      );

      await provider.checkActionPermissions(
        context: context,
        forceRefresh: true,
      );
      if (!mounted) return;
      if (!provider.hasViewPermission) return;
      await provider.fetchUtils();
      if (!mounted) return;
      await provider.fetchRequisitions();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterProjectSearchController.dispose();
    _filterApprovalDateFromController.dispose();
    _filterApprovalDateToController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<ApprovedRequisitionListProvider>();
    await provider.checkActionPermissions(context: context, forceRefresh: true);
    if (!mounted) return;
    if (!provider.hasViewPermission) return;
    await provider.fetchUtils();
    if (!mounted) return;
    await provider.fetchRequisitions();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<ApprovedRequisitionListProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<ApprovedRequisitionListProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.requisitionModelHistory,
        fallbackModelName: 'Requisition',
      ),
    );
  }

  /// Shows a date picker followed by a time picker and returns the combined DateTime.
  /// If [preventFuture] is true, the result is capped at DateTime.now().
  Future<DateTime?> _pickDateTime({
    DateTime? initial,
    bool preventFuture = false,
  }) async {
    final now = DateTime.now();
    final initDate = initial ?? now;
    final lastDate = preventFuture ? now : DateTime(2100);

    final pickedDate = await showAppDatePicker(
      context: context,
      initialDate: initDate,
      firstDate: DateTime(2000),
      lastDate: lastDate,
    );
    if (pickedDate == null || !mounted) return null;

    final initDuration = initial != null
        ? Duration(
            hours: initial.hour,
            minutes: initial.minute,
            seconds: initial.second,
          )
        : Duration(hours: now.hour, minutes: now.minute, seconds: now.second);

    final pickedDuration = await showCustomTimePicker(
      context: context,
      initialTime: initDuration,
    );
    if (pickedDuration == null || !mounted) return null;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedDuration.inHours,
      pickedDuration.inMinutes % 60,
      pickedDuration.inSeconds % 60,
    );

    if (preventFuture && combined.isAfter(now)) return now;
    return combined;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ApprovedRequisitionListProvider>();

    return AppShell(
      currentRoute: AppRoutes.approvedRequisitionList,
      endDrawer: _buildFilters(),
      floatingActionButton: provider.listStatus == DataUiStatus.loading
          ? null
          : provider.hasAuditViewModelPermission
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () => _openModelHistoryModal(context),
              tooltip: 'View Requisition History',
              child: const Icon(Icons.history_rounded),
            )
          : null,
      child: Builder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: InfiniteScroll(
              list: provider.list,
              child: CustomScrollView(
                slivers: [
                  CustomSliverAppBar(
                    floating: true,
                    pinned: true,
                    title: 'Approved Requisitions',
                    subtitle: provider.selectedCompany?.companyName,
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
                          hint: 'Search requisitions...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                          suffixIcon: IconButton(
                            tooltip: 'Filters',
                            onPressed: () =>
                                Scaffold.of(context).openEndDrawer(),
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
                    actions: provider.statistics != null
                        ? [
                            IconButton(
                              tooltip: 'View Analytics',
                              onPressed: () {
                                showAppSheet(
                                  context: context,
                                  useSafeArea: true,
                                  requestFocus: false,
                                  enableDrag: false,
                                  scrollControlDisabledMaxHeightRatio: 0.6,
                                  builder: (context) =>
                                      const RequisitionAnalyticsModal(
                                        analyticsContext:
                                            RequisitionAnalyticsContext
                                                .approvedList,
                                      ),
                                );
                              },
                              icon: const Icon(
                                Icons.insert_chart_outlined_rounded,
                              ),
                            ),
                          ]
                        : null,
                  ),

                  if (!provider.hasViewPermission) ...[
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: NoPermissionDialog(
                        requiredPermission: PermissionCheckRequest(
                          PermissionFeature.requisitionList,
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
                  ] else if (provider.listStatus == DataUiStatus.error) ...[
                    SliverFillRemaining(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            provider.listError ?? 'Failed to load requisitions',
                          ),
                        ),
                      ),
                    ),
                  ] else if (provider.listStatus == DataUiStatus.empty) ...[
                    _noItemsView(),
                  ] else if (provider.selectedCompany == null) ...[
                    _noCompanySelectedView(),
                  ] else if (provider.listStatus == DataUiStatus.initial) ...[
                    const SliverToBoxAdapter(child: SizedBox.shrink()),
                  ] else ...[
                    _buildListView(provider.requisitions, provider),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openHistoryModal(BuildContext context, String id) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<ApprovedRequisitionListProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchHistoryById(id: id, force: true),
            title: 'Requisition History',
            moduleHeaderWidget: _historyHeader(
              context,
              provider.historyById?.moduleData,
            ),
            data: provider.historyById,
            status: provider.historyByIdStatus,
            error: provider.historyByIdError,
          );
        },
      ),
    );
  }

  Widget _historyHeader(
    BuildContext context,
    RequisitionHistoryByIdData? data,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (data?.requisitionNo != null)
          GenericChip(
            label: data!.requisitionNo!,
            color: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.secondaryColor.toMaterialColor.shade700
                : AppTheme.secondaryColor,
          ),
        Text(
          data?.projectName ?? 'N/A',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildListView(
    List<RequisitionListItemModel> items,
    ApprovedRequisitionListProvider provider,
  ) {
    return SliverMainAxisGroup(
      slivers: [
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) => RequisitionListCard(
            item: items[index],
            hasAuditViewPermission: provider.hasAuditViewModelPermission,
            hasDeletePermission: provider.hasDeletePermission,
            hasRaiseForPoPermission:
                provider.hasRaiseRequisitionForPoPermission,
            openAuditHistoryModal: _openHistoryModal,
            deleteItem: () => provider.deleteRequisition(items[index].id),
          ),
          // itemBuilder: (context, index) => _ApprovedRequisitionListCard(
          //   item: items[index],
          //   fetchHistory: () => provider.fetchHistoryById(id: items[index].id, force: true),
          // ),
        ),
        PagedListFooter(
          list: context.read<ApprovedRequisitionListProvider>().list,
        ),
      ],
    );
  }

  Widget _buildFilters() {
    return LayoutBuilder(
      builder: (context, constraints) {
        double filterWidth = constraints.maxWidth > 600
            ? 300
            : constraints.maxWidth;
        return Consumer<ApprovedRequisitionListProvider>(
          builder: (context, provider, _) {
            final companyValues = provider.filterCompanies
                .map((e) => e.companyName)
                .toList();
            final projectValues = provider.filterProjects
                .map((e) => '${e.projectName} (${e.projectCode})')
                .toList();
            final priorityValues = provider.priorityMap.values.toList();
            final poStatusValues = _poStatusOptions.values.toList();

            final selectedCompanyName = provider.selectedCompany?.companyName;
            final selectedProjectDisplay = provider.filterProjects
                .where((p) => p.projectCode == provider.selectedProjectCode)
                .map((p) => '${p.projectName} (${p.projectCode})')
                .firstOrNull;
            final selectedPriorityDisplay = provider.priorityMap.entries
                .where((e) => e.key == provider.selectedPriority)
                .map((e) => e.value)
                .firstOrNull;
            final selectedPoStatusDisplay = provider.selectedRaisedForPo == null
                ? null
                : _poStatusOptions[provider.selectedRaisedForPo.toString()];

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight,
                maxWidth: filterWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DrawerHeader(
                    padding: const EdgeInsetsGeometry.only(top: 30),
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Expanded(child: Text('Filters')),
                              IconButton(
                                tooltip: 'Close',
                                onPressed: () =>
                                    Scaffold.of(context).closeEndDrawer(),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          if (provider.utilsStatus == DataUiStatus.loading) ...[
                            const FiltersListSkeletonLoader(itemCount: 5),
                          ] else if (provider.utilsStatus ==
                              DataUiStatus.error) ...[
                            OutlinedErrorCard(
                              title: 'Filter Data Error',
                              message:
                                  provider.utilsError ??
                                  'Failed to load filter data',
                              isExpanded: true,
                            ),
                          ] else ...[
                            SearchableDropdown(
                              isDense: false,
                              label: 'Company',
                              icon: Icons.apartment_rounded,
                              width: filterWidth,
                              defaultValue: 'Select Company',
                              selectedValue: selectedCompanyName,
                              values: companyValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectCompany(null);
                                  return;
                                }
                                final match = provider.filterCompanies
                                    .where((c) => c.companyName == value)
                                    .firstOrNull;
                                provider.selectCompany(match?.id);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: false,
                              label: 'Project',
                              icon: Icons.work_outline_rounded,
                              width: filterWidth,
                              searchController: _filterProjectSearchController,
                              defaultValue: 'All Projects',
                              selectedValue: selectedProjectDisplay,
                              values: projectValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectProject(null);
                                  return;
                                }
                                final match = provider.filterProjects
                                    .where(
                                      (p) =>
                                          '${p.projectName} (${p.projectCode})' ==
                                          value,
                                    )
                                    .firstOrNull;
                                provider.selectProject(match?.projectCode);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: false,
                              label: 'Priority',
                              icon: Icons.priority_high_rounded,
                              width: filterWidth,
                              defaultValue: 'All Priorities',
                              selectedValue: selectedPriorityDisplay,
                              values: priorityValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectPriority(null);
                                  return;
                                }
                                final match = provider.priorityMap.entries
                                    .where((e) => e.value == value)
                                    .firstOrNull;
                                provider.selectPriority(match?.key);
                              },
                            ),

                            const SizedBox(height: 12),
                            SearchableDropdown(
                              isDense: false,
                              label: 'PO Status',
                              icon: Icons.shopping_cart_outlined,
                              width: filterWidth,
                              defaultValue: 'All PO',
                              selectedValue: selectedPoStatusDisplay,
                              values: poStatusValues,
                              onChanged: (value) {
                                if (value == null) {
                                  provider.selectRaisedForPo(null);
                                  return;
                                }
                                final match = _poStatusOptions.entries
                                    .where((e) => e.value == value)
                                    .firstOrNull;
                                if (match == null) return;
                                provider.selectRaisedForPo(match.key == 'true');
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              controller: _filterApprovalDateFromController,
                              label: 'Approval Date From',
                              hint: 'Select date & time',
                              isReadOnly: true,
                              suffixIcon:
                                  _filterApprovalDateFromController
                                      .text
                                      .isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _filterApprovalDateFrom = null;
                                          _filterApprovalDateFromController
                                              .clear();
                                        });
                                        provider.selectApprovalDateFrom(null);
                                      },
                                    )
                                  : const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                    ),
                              onTap: () async {
                                final picked = await _pickDateTime(
                                  initial: _filterApprovalDateFrom,
                                );
                                if (picked == null || !mounted) return;
                                setState(() {
                                  _filterApprovalDateFrom = picked;
                                  _filterApprovalDateFromController.text =
                                      _displayFmt.format(picked);
                                });
                                unawaited(
                                  provider.selectApprovalDateFrom(
                                    _isoFmt.format(picked),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 12),
                            CustomTextFormField(
                              controller: _filterApprovalDateToController,
                              label: 'Approval Date To',
                              hint: 'Select date & time',
                              isReadOnly: true,
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                              onTap: () async {
                                final picked = await _pickDateTime(
                                  initial: _filterApprovalDateTo,
                                  preventFuture: true,
                                );
                                if (picked == null || !mounted) return;
                                setState(() {
                                  _filterApprovalDateTo = picked;
                                  _filterApprovalDateToController.text =
                                      _displayFmt.format(picked);
                                });
                                unawaited(
                                  provider.selectApprovalDateTo(
                                    _isoFmt.format(picked),
                                  ),
                                );
                              },
                            ),

                            const Divider(height: 40),

                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: ElevatedButton(
                                onPressed: () {
                                  final now = DateTime.now();
                                  provider.resetFilters();
                                  setState(() {
                                    _filterApprovalDateFrom = null;
                                    _filterApprovalDateTo = now;
                                    _filterProjectSearchController.clear();
                                    _filterApprovalDateFromController.clear();
                                    _filterApprovalDateToController.text =
                                        _displayFmt.format(now);
                                    _searchController.clear();
                                  });
                                },
                                child: const Text('Reset Filters'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _noItemsView() {
    final provider = context.read<ApprovedRequisitionListProvider>();
    final isFiltered =
        _searchController.text.isNotEmpty ||
        provider.selectedProjectCode != null ||
        provider.selectedPriority != null ||
        provider.selectedRaisedForPo != null ||
        provider.approvalDateFrom != null;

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
                    : Icons.receipt_long_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered
                    ? 'No Results Found'
                    : 'No Approved Requisitions Found',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search or filters.'
                    : 'No approved requisitions found for the selected filters.',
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
            'No Company Selected.\nSelect a company from filters to load Requisitions.',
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
