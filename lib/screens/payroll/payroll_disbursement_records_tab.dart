import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../models/payroll/payroll_disbursement_models.dart';
import '../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/general/infinite_scroll.dart';
import '../../widgets/filters/entity_filter_dropdown.dart';
import '../../widgets/filters/feature_filter_bottom_sheet.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/selection_mode_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'payroll_disbursement_actions.dart';
import 'payroll_run_overview_tab.dart' show PayrollEmergencyBanner;
import 'utils/payroll_disbursement_cards.dart';
import 'utils/payroll_disbursement_utils.dart';
import 'utils/payroll_disbursement_widgets.dart';

/// The **To Pay** tab: everyone still owed something and not held, narrowed to
/// the not-paid-yet or part-paid and by location. Paged and searched on the
/// server, so a run of thousands opens as fast as a run of ten.
///
/// Selection mode ticks people **across pages and filters** (the server
/// re-checks every one, so a salary paid or held since it was ticked is refused
/// rather than paid twice), and Select All ticks everyone the filter matches.
/// The bulk bar holds or disburses whoever is ticked; without a selection the
/// FAB offers Select and Disburse (everyone payable).
class PayrollToPayTab extends StatefulWidget {
  const PayrollToPayTab({super.key});

  @override
  State<PayrollToPayTab> createState() => _PayrollToPayTabState();
}

class _PayrollToPayTabState extends State<PayrollToPayTab>
    with AutomaticKeepAliveClientMixin {
  // One per dropdown, owned here and not by the filter sheet, so a picked
  // location keeps showing when the sheet is reopened.
  final _locationSearch = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PayrollDisbursementDetailsProvider>();
      if (provider.toPay.status == DataUiStatus.initial) provider.fetchToPay();
    });
  }

  @override
  void dispose() {
    _locationSearch.dispose();
    super.dispose();
  }

  void _openFilters() {
    showFeatureFilterBottomSheet(
      context,
      builder: (_) => Consumer<PayrollDisbursementDetailsProvider>(
        builder: (context, provider, _) {
          final run = provider.run;
          return FeatureFilterBottomSheet(
            utilsStatus: DataUiStatus.loaded,
            onReset: () {
              provider.resetToPayFilters();
              _locationSearch.clear();
            },
            children: [
              EntityFilterDropdown<String>(
                isDense: true,
                label: 'Who is owed',
                icon: Icons.groups_2_outlined,
                defaultValue: 'All owed',
                items: PayrollRecordState.toPayFilters,
                displayText: (s) =>
                    '${PayrollRecordState.toPayLabel(s)} '
                    '(${provider.counts[s] ?? 0})',
                idOf: (s) => s,
                selectedId: provider.toPayState,
                onChanged: (id) => provider.setToPayState(
                  (id as String?) ?? PayrollRecordState.payable,
                ),
              ),
              if (run != null && run.locations.isNotEmpty)
                EntityFilterDropdown<PayrollDisbursementLocation>(
                  isDense: true,
                  label: 'Location',
                  icon: Icons.place_outlined,
                  defaultValue: 'All Locations',
                  items: run.locations,
                  displayText: (l) => l.name,
                  idOf: (l) => l.id,
                  selectedId: provider.toPayLocationId,
                  searchController: _locationSearch,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.setToPayLocation(id as int?);
                    _locationSearch.clear();
                  },
                ),
              if (provider.payrollGroups.isNotEmpty)
                EntityFilterDropdown<PayrollGroupOption>(
                  isDense: true,
                  label: 'Payroll Group',
                  icon: Icons.workspaces_outline,
                  defaultValue: 'All Groups',
                  items: provider.payrollGroups,
                  displayText: (g) => '${g.name} (${g.memberCount})',
                  idOf: (g) => g.id,
                  selectedId: provider.toPayGroupId,
                  filterLocally: true,
                  onChanged: (id) => provider.setToPayGroup(id as int?),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget? _buildFab(PayrollDisbursementDetailsProvider provider) {
    if (provider.run == null || provider.toPay.status == DataUiStatus.loading) {
      return null;
    }

    if (provider.isSelectionMode) {
      final none = !provider.hasSelection;
      return BulkActionBar(
        actions: [
          if (provider.canHold)
            ElevatedButton.icon(
              onPressed: none || provider.holding
                  ? null
                  : () => openPayrollHoldSheet(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.dangerColor,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.front_hand_outlined),
              label: Text('Hold (${provider.selectedCount})'),
            ),
          if (provider.canPay)
            ElevatedButton.icon(
              onPressed: none || provider.rosterLoading
                  ? null
                  : () => openPayrollDisburseSheet(
                      context,
                      initialSelection: provider.selectedIds.toSet(),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              icon: provider.rosterLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.payments_outlined),
              label: Text('Disburse (${provider.selectedCount})'),
            ),
        ],
      );
    }

    final actions = [
      if (provider.canSelect && provider.toPay.items.isNotEmpty)
        (
          icon: Icons.checklist_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Select Employees',
          onPressed: () => provider.beginSelection(),
        ),
      if (provider.canPay && provider.toPay.items.isNotEmpty)
        (
          icon: Icons.payments_outlined,
          color: Colors.green,
          tooltip: 'Disburse',
          onPressed: () => openPayrollDisburseSheet(context),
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

  String _emptyMessage(PayrollDisbursementDetailsProvider provider) {
    if (provider.toPayState == PayrollRecordState.partial) {
      return 'Nobody is part-paid.';
    }
    if ((provider.run?.heldCount ?? 0) > 0) {
      return 'Everyone left to pay is on hold.';
    }
    return 'Nobody is left to pay.';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final list = provider.toPay;
    final status = list.status;
    final filtered =
        provider.toPaySearch.isNotEmpty || provider.toPayFilterCount > 0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      floatingActionButton: _buildFab(provider),
      body: RefreshIndicator(
        onRefresh: provider.refreshAfterChange,
        child: InfiniteScroll(
          list: list,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PayrollSearchBar(
                  hint: 'Search name, ID or location...',
                  initialText: provider.toPaySearch,
                  onSearch: provider.searchToPay,
                  onFilter: _openFilters,
                  filterCount: provider.toPayFilterCount,
                  filterTooltip: 'Who is owed filters',
                ),
              ),
              if (provider.emergency != null && !provider.isSelectionMode)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: PayrollEmergencyBanner(records: provider.emergency!),
                  ),
                ),
              if (provider.isSelectionMode) ...[
                SliverToBoxAdapter(
                  child: SelectionModeBar(
                    selectedCount: provider.selectedCount,
                    selectableCount: list.count,
                    allSelected: provider.allMatchingSelected,
                    onToggleSelectAll: provider.toggleSelectAllMatching,
                    onCancel: provider.endSelection,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      selectionModeLeadingInset,
                      0,
                      16,
                      4,
                    ),
                    child: provider.selectingAll
                        ? const LinearProgressIndicator(minHeight: 2)
                        : Text(
                            '${payrollMoney(provider.selectedOutstanding)} owed '
                            'to the ticked people'
                            '${provider.allMatchingSelected ? ' — everyone matching' : ''}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                  ),
                ),
              ],
              if (status == DataUiStatus.initial ||
                  status == DataUiStatus.loading)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 5, itemHeight: 140),
                )
              else if (status == DataUiStatus.error)
                PayrollListMessage(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load the list',
                  message: list.error ?? 'Failed to load who is left to pay',
                  action: OutlinedButton.icon(
                    onPressed: () => provider.fetchToPay(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                )
              else if (status == DataUiStatus.empty)
                PayrollListMessage(
                  icon: filtered
                      ? Icons.search_off_rounded
                      : Icons.task_alt_rounded,
                  title: filtered ? 'No Results Found' : 'Nothing to Pay',
                  message: filtered
                      ? 'Nobody matches your search and filters.'
                      : _emptyMessage(provider),
                )
              else ...[
                SliverList.builder(
                  itemCount: list.items.length,
                  itemBuilder: (context, index) {
                    final record = list.items[index];
                    return SelectableListItem(
                      isSelectionMode: provider.isSelectionMode,
                      onRangeSelect: () => provider.selectRangeTo(
                        list.items,
                        record,
                        idOf: (e) => e.employeeId,
                        isSelectable: (e) => e.isPayable,
                        select: provider.toggleRow,
                      ),
                      isSelected: provider.isSelected(record.employeeId),
                      isSelectable: record.isPayable,
                      onLongPress:
                          provider.canSelect && !provider.isSelectionMode
                          ? () => provider.beginSelection(record)
                          : null,
                      onToggleSelected: () => provider.toggleRow(record),
                      child: PayrollRecordCard(
                        record: record,
                        hasEmergencyRequest: provider.hasEmergencyRequest(
                          record.employeeId,
                        ),
                      ),
                    );
                  },
                ),
                PagedListFooter(list: list),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The **Paid** tab: everyone paid in full, with the date they were settled.
/// Filterable by payment date range and location. Read-only evidence — there
/// is nothing to select here.
class PayrollPaidTab extends StatefulWidget {
  const PayrollPaidTab({super.key});

  @override
  State<PayrollPaidTab> createState() => _PayrollPaidTabState();
}

class _PayrollPaidTabState extends State<PayrollPaidTab>
    with AutomaticKeepAliveClientMixin {
  final _startController = TextEditingController();
  final _endController = TextEditingController();
  final _locationSearch = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<PayrollDisbursementDetailsProvider>();
      if (provider.paid.status == DataUiStatus.initial) provider.fetchPaid();
    });
  }

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    _locationSearch.dispose();
    super.dispose();
  }

  Future<void> _pickDate({
    required TextEditingController controller,
    required String current,
    required bool isStart,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    final provider = context.read<PayrollDisbursementDetailsProvider>();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current) ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100),
    );
    if (picked == null) return;
    final text = payrollApiDate(picked);
    controller.text = text;
    if (isStart) {
      await provider.setPaidFilters(start: text);
    } else {
      await provider.setPaidFilters(end: text);
    }
  }

  void _clearDate(TextEditingController controller, bool isStart) {
    controller.clear();
    final provider = context.read<PayrollDisbursementDetailsProvider>();
    if (isStart) {
      provider.setPaidFilters(start: '');
    } else {
      provider.setPaidFilters(end: '');
    }
  }

  void _openVoucher(String journalEntryId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.accountingVoucherDetails,
      arguments: journalEntryId,
    );
  }

  void _openFilters() {
    showFeatureFilterBottomSheet(
      context,
      builder: (_) => Consumer<PayrollDisbursementDetailsProvider>(
        builder: (context, provider, _) {
          final run = provider.run;
          return FeatureFilterBottomSheet(
            utilsStatus: DataUiStatus.loaded,
            onReset: () {
              provider.resetPaidFilters();
              _startController.clear();
              _endController.clear();
              _locationSearch.clear();
            },
            children: [
              CustomTextFormField(
                controller: _startController,
                label: 'Paid from',
                hint: 'Select date',
                isDense: true,
                isReadOnly: true,
                suffixIcon: provider.paidStart.isEmpty
                    ? const Icon(Icons.calendar_today_outlined, size: 18)
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: () => _clearDate(_startController, true),
                        icon: const Icon(Icons.close_rounded),
                      ),
                onTap: () => _pickDate(
                  controller: _startController,
                  current: provider.paidStart,
                  isStart: true,
                  lastDate: DateTime.tryParse(provider.paidEnd),
                ),
              ),
              CustomTextFormField(
                controller: _endController,
                label: 'Paid to',
                hint: 'Select date',
                isDense: true,
                isReadOnly: true,
                suffixIcon: provider.paidEnd.isEmpty
                    ? const Icon(Icons.calendar_today_outlined, size: 18)
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: () => _clearDate(_endController, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                onTap: () => _pickDate(
                  controller: _endController,
                  current: provider.paidEnd,
                  isStart: false,
                  firstDate: DateTime.tryParse(provider.paidStart),
                ),
              ),
              if (run != null && run.locations.isNotEmpty)
                EntityFilterDropdown<PayrollDisbursementLocation>(
                  isDense: true,
                  label: 'Location',
                  icon: Icons.place_outlined,
                  defaultValue: 'All Locations',
                  items: run.locations,
                  displayText: (l) => l.name,
                  idOf: (l) => l.id,
                  selectedId: provider.paidLocationId,
                  searchController: _locationSearch,
                  filterLocally: true,
                  onChanged: (id) {
                    provider.setPaidFilters(
                      locationId: id as int?,
                      clearLocation: id == null,
                    );
                    _locationSearch.clear();
                  },
                ),
              if (provider.payrollGroups.isNotEmpty)
                EntityFilterDropdown<PayrollGroupOption>(
                  isDense: true,
                  label: 'Payroll Group',
                  icon: Icons.workspaces_outline,
                  defaultValue: 'All Groups',
                  items: provider.payrollGroups,
                  displayText: (g) => '${g.name} (${g.memberCount})',
                  idOf: (g) => g.id,
                  selectedId: provider.paidGroupId,
                  filterLocally: true,
                  onChanged: (id) => provider.setPaidGroup(id as int?),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final list = provider.paid;
    final status = list.status;
    final filtered =
        provider.paidSearch.isNotEmpty || provider.paidFilterCount > 0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: provider.refreshAfterChange,
        child: InfiniteScroll(
          list: list,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PayrollSearchBar(
                  hint: 'Search name, ID or location...',
                  initialText: provider.paidSearch,
                  onSearch: provider.searchPaid,
                  onFilter: _openFilters,
                  filterCount: provider.paidFilterCount,
                  filterTooltip: 'Paid filters',
                ),
              ),
              if (status == DataUiStatus.initial ||
                  status == DataUiStatus.loading)
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 5, itemHeight: 130),
                )
              else if (status == DataUiStatus.error)
                PayrollListMessage(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load the list',
                  message: list.error ?? 'Failed to load who was paid',
                  action: OutlinedButton.icon(
                    onPressed: () => provider.fetchPaid(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
                  ),
                )
              else if (status == DataUiStatus.empty)
                PayrollListMessage(
                  icon: filtered
                      ? Icons.search_off_rounded
                      : Icons.hourglass_empty_rounded,
                  title: filtered ? 'No Results Found' : 'Nobody Paid Yet',
                  message: filtered
                      ? 'Nobody paid in full matches these filters.'
                      : 'Nobody has been paid in full yet.',
                )
              else ...[
                SliverList.builder(
                  itemCount: list.items.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: PayrollRecordCard(
                      record: list.items[index],
                      showOwed: false,
                      showPaymentDate: true,
                      showVouchers: true,
                      onOpenVoucher: _openVoucher,
                    ),
                  ),
                ),
                // The web's "Disbursed Amount" footer, over the rows loaded.
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: PayrollPaidTotalCard(
                      records: list.items,
                      hasMore: list.hasMore,
                    ),
                  ),
                ),
                PagedListFooter(list: list),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
