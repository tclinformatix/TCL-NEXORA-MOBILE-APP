import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/cards/outlined_cards.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/modals/audit_history_by_id_modal.dart';
import 'package:nexora/modals/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_from_header_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/searchable_dropdown.dart';
import 'package:nexora/widgets/forms/read_only_field.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/infinite_scroll.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:nexora/widgets/sections/signatory_details_section.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/projectManagement/budget/budget_items_models.dart';
import '../../models/projectManagement/budget/budget_management_models.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/common_primitives.dart';
import '../../utils/input_formatting.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/no_permission.dart';
import 'budget_items_screen.dart';
import '../../utils/date_formats.dart';

class BudgetItemsFromHeaderScreen extends StatefulWidget {
  final String budgetHeaderPk;
  final String companyId;

  const BudgetItemsFromHeaderScreen({
    super.key,
    required this.budgetHeaderPk,
    required this.companyId,
  });

  @override
  State<BudgetItemsFromHeaderScreen> createState() =>
      _BudgetItemsFromHeaderScreenState();
}

class _BudgetItemsFromHeaderScreenState
    extends State<BudgetItemsFromHeaderScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _editTitleController = TextEditingController();

  final _searchExpansibleController = ExpansibleController();

  Timer? _searchDebounce;

  void _openModelHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => const AuditHistoryModal(
        baseEndpoint: ApiEndpoints.budgetItemModelHistory,
        fallbackModelName: 'Budget Line',
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<BudgetItemsFromHeaderProvider>();
      provider.resetStateAndData();
      provider.initWithHeader(
        budgetHeaderPk: widget.budgetHeaderPk,
        companyId: widget.companyId,
      );

      await provider.checkActionPermissions(context: context);
      if (!mounted) return;
      await Future.wait([provider.fetchBudgetHeader()]);
      if (!mounted) return;
      provider.selectFilterVersion(
        provider.selectedBudgetHeader?.latestVersionPk,
      );
      await provider.fetchItems();
      if (!mounted) return;
      unawaited(provider.fetchModalUtils());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _editTitleController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    await provider.checkActionPermissions(context: context);
    if (!mounted) return;
    await Future.wait([provider.fetchBudgetHeader()]);
    if (!mounted) return;
    await provider.fetchItems();
    if (!mounted) return;
    unawaited(provider.fetchModalUtils());
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BudgetItemsFromHeaderProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BudgetItemsFromHeaderProvider>().clearSearch();
  }

  Future<void> _openFormModal({
    required BudgetItemFromHeaderFormMode mode,
    BudgetLineListDetail? existing,
  }) async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          _BudgetItemFromHeaderFormModal(mode: mode, existingItem: existing),
    );

    if (result == null || !context.mounted) return;

    if (mode == BudgetItemFromHeaderFormMode.create) {
      await provider.createBudgetItem(data: result);
    } else if (mode == BudgetItemFromHeaderFormMode.edit && existing != null) {
      await provider.updateBudgetItem(id: existing.uuid, data: result);
    }
  }

  Future<void> _openConfirmSubmitDialog() async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    if (header == null) return;

    await showAppDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: Icons.send,
        primaryColor: Colors.green,
        title: 'Confirm Submit',
        subtitle: 'Submit "${header.title}" for approval?',
        isIrreversible: true,
        onConfirm: () async {
          Navigator.pop(context);
          await provider.submitBudgetHeader();
        },
      ),
    );
  }

  Future<void> _openConfirmResubmitDialog() async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    if (header == null) return;

    await showAppDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: Icons.send,
        primaryColor: Colors.orange,
        title: 'Confirm Resubmit',
        subtitle: 'Resubmit "${header.title}" for re-approval?',
        isIrreversible: true,
        onConfirm: () async {
          Navigator.pop(context);
          await provider.resubmitBudgetHeader();
        },
      ),
    );
  }

  // ─── ITEMS TAB ──────────────────────────────────────────────────────────────

  Widget _buildItemsTab(BudgetItemsFromHeaderProvider provider) {
    final itemTypes = provider.itemTypes;
    final hasItems = itemTypes.isNotEmpty;

    return Scaffold(
      floatingActionButton: provider.itemsStatus == DataUiStatus.loading
          ? null
          : hasItems && provider.itemsStatus == DataUiStatus.loaded
          ? (provider.hasCreatePermission ||
                    provider.hasAuditViewModelPermission)
                ? ExpandableFab(
                    children: [
                      if (provider.hasAuditViewModelPermission)
                        ActionButton(
                          onPressed: () => _openModelHistoryModal(context),
                          icon: Icons.history_rounded,
                          color: AppTheme.secondaryColor,
                          tooltip: 'View History',
                        ),
                      if (provider.hasCreatePermission)
                        ActionButton(
                          onPressed: () => _openFormModal(
                            mode: BudgetItemFromHeaderFormMode.create,
                          ),
                          icon: Icons.add_rounded,
                          color: AppTheme.primaryColor,
                          tooltip: 'Add Budget Item',
                        ),
                    ],
                  )
                : null
          : provider.hasCreatePermission && provider.selectedCompanyId != null
          ? FloatingActionButton(
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onPressed: () =>
                  _openFormModal(mode: BudgetItemFromHeaderFormMode.create),
              tooltip: 'Add Budget Item',
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: InfiniteScroll(
          list: provider.list,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Expansible(
                    controller: _searchExpansibleController,
                    headerBuilder: (context, animation) => CustomTextFormField(
                      controller: _searchController,
                      hint: 'Search budget items...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffix: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                      suffixIcon: IconButton(
                        onPressed: () => setState(() {
                          if (_searchExpansibleController.isExpanded) {
                            _searchExpansibleController.collapse();
                          } else {
                            _searchExpansibleController.expand();
                          }
                        }),
                        icon: Icon(
                          _searchExpansibleController.isExpanded
                              ? Icons.filter_alt_rounded
                              : Icons.filter_alt_outlined,
                        ),
                        tooltip: _searchExpansibleController.isExpanded
                            ? 'Hide Filters'
                            : 'Open Filters',
                      ),
                      onChanged: (v) => _onSearchChanged(v ?? ''),
                      maxLines: 1,
                    ),
                    bodyBuilder: (context, animation) => Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: _buildVersionFilter(provider),
                    ),
                    expansibleBuilder: (context, header, body, animation) =>
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [header, body],
                        ),
                  ),
                ),
              ),

              if (!provider.hasViewPermission) ...[
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: NoPermissionDialog(
                    requiredPermission: PermissionCheckRequest(
                      PermissionFeature.budgetItems,
                      PermissionAction.view,
                    ),
                  ),
                ),
              ] else if (provider.itemsStatus == DataUiStatus.initial ||
                  provider.itemsStatus == DataUiStatus.loading) ...[
                const SliverFillRemaining(
                  child: GenericSkeletonLoader(itemCount: 5, itemHeight: 100),
                ),
              ] else if (provider.itemsStatus == DataUiStatus.error) ...[
                SliverFillRemaining(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        provider.itemsError ?? 'Failed to load budget items',
                      ),
                    ),
                  ),
                ),
              ] else if (provider.itemsStatus == DataUiStatus.empty) ...[
                _noItemsView(),
              ] else ...[
                SliverList.list(
                  children: [
                    const SizedBox(height: 12),
                    ...itemTypes.map(
                      (itemType) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ItemTypeSection(
                          itemType: itemType,
                          hasViewPermission: provider.hasViewPermission,
                          hasEditPermission: provider.hasEditPermission,
                          hasDeletePermission: provider.hasDeletePermission,
                          hasAuditViewPermission:
                              provider.hasAuditViewPermission,
                          onView: (context, line) => _openFormModal(
                            mode: BudgetItemFromHeaderFormMode.view,
                            existing: line,
                          ),
                          onEdit: (context, line) => _openFormModal(
                            mode: BudgetItemFromHeaderFormMode.edit,
                            existing: line,
                          ),
                          onDelete: (context, line) => showAppDialog(
                            context: context,
                            builder: (ctx) => DeleteDialog(
                              title: 'Delete Budget Item',
                              subtitle:
                                  'Are you sure you want to delete this budget item?',
                              content: Text(
                                '${line.boqItem.name} (${line.boqItem.sku})',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              isIrreversible: true,
                              onDelete: () {
                                provider.deleteBudgetItem(id: line.uuid);
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                              },
                            ),
                          ),
                          onAuditHistory: (context, line) =>
                              showAppSheet(
                                context: context,
                                useSafeArea: true,
                                isScrollControlled: true,
                                requestFocus: false,
                                builder: (ctx) =>
                                    Consumer<BudgetItemsFromHeaderProvider>(
                                      builder: (context, provider, _) {
                                        return AuditHistoryByIdModal(
                                          fetchAuditHistory: () =>
                                              provider.fetchHistoryById(
                                                id: line.uuid,
                                                force: true,
                                              ),
                                          title: 'Budget Line History',
                                          moduleHeaderWidget:
                                              BudgetLineHistoryHeader(
                                                response: provider
                                                    .historyById
                                                    ?.moduleData,
                                              ),
                                          data: provider.historyById,
                                          status: provider.historyByIdStatus,
                                          error: provider.historyByIdError,
                                        );
                                      },
                                    ),
                              ),
                        ),
                      ),
                    ),

                    TotalsFooter(
                      list: provider.list,
                      grandTotal: provider.grandTotal,
                    ),
                  ],
                ),
                PagedListFooter(list: provider.list),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _noItemsView() {
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _searchController.text.isNotEmpty
                    ? Icons.search_off_rounded
                    : Icons.receipt_long_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                _searchController.text.isNotEmpty
                    ? 'No Results Found'
                    : 'No Budget Items',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                _searchController.text.isNotEmpty
                    ? 'Try adjusting your search or version filter.'
                    : 'No budget items have been added to this header yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (_searchController.text.isEmpty &&
                  provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () =>
                      _openFormModal(mode: BudgetItemFromHeaderFormMode.create),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Budget Item'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVersionFilter(BudgetItemsFromHeaderProvider provider) {
    final versions = provider.filterVersions;
    if (versions == null || versions.isEmpty) return const SizedBox.shrink();

    final versionLabels = versions.map((v) => _versionLabel(v)).toList();
    final selectedLabel = provider.selectedFilterVersion != null
        ? _versionLabel(provider.selectedFilterVersion!)
        : null;

    return SearchableDropdown(
      isDense: false,
      label: 'Version',
      icon: Icons.layers_outlined,
      defaultValue: 'All Versions',
      selectedValue: selectedLabel,
      values: versionLabels,
      onChanged: (value) {
        if (value == null) {
          provider.selectFilterVersion(null);
          return;
        }
        final match = versions
            .where((v) => _versionLabel(v) == value)
            .firstOrNull;
        provider.selectFilterVersion(match?.id);
      },
    );
  }

  String _versionLabel(BudgetVersionDetail v) {
    final date = dateFormat('MMMM d, yyyy').format(v.createdAt);
    return 'Version ${v.versionNumber} ($date)';
  }

  // ─── SIGNATORIES TAB ────────────────────────────────────────────────────────

  SignatoryDetailsSection _signatoriesSection(BudgetHeaderDetail header) {
    return SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.boqbudgetingheader,
      taskObjectId: header.uuid,
      title: 'Budget Header Signatory',
      signatories: header.signatoryDetails,
      history: header.signatoryHistory,
      refreshData: _refresh,
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<BudgetItemsFromHeaderProvider, Object?>(
      (p) => (
        p.selectedBudgetHeader,
        p.hasCreatePermission,
        p.hasAuditViewModelPermission,
        p.selectedCompanyId,
        p.list.shown,
        p.grandTotal,
        p.hasViewPermission,
        p.itemsError,
        p.hasEditPermission,
        p.hasDeletePermission,
        p.hasAuditViewPermission,
        p.filterVersions,
        p.selectedFilterVersion,
        p.hasResubmitPermission,
        p.hasSubmitPermission,
      ),
    );
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    final hasSignatories = header != null && header.signatoryDetails.isNotEmpty;
    final showSubmitButton =
        (header?.canResubmit == true && provider.hasResubmitPermission) ||
        (header?.canSubmit == true && provider.hasSubmitPermission);

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'Budget Items',
            subtitle: header != null ? "Header: ${header.title}" : null,
            actions: buildDetailsAppBarActions(
              signatories: hasSignatories
                  ? DetailsBarAction(
                      label: 'Signatories',
                      icon: Icons.groups_rounded,
                      onPressed: () => showSignatoryModal(
                        context,
                        _signatoriesSection(header),
                      ),
                    )
                  : null,
              actions: [
                if (header != null) ...[
                  DetailsBarAction(
                    label: 'View Estimated Cost Summary',
                    icon: Icons.calculate_outlined,
                    onPressed: () => showDialog(
                      context: context,
                      builder: (context) =>
                          HeaderEstimatedCostSummaryDialog(onRefresh: _refresh),
                    ),
                  ),
                  DetailsBarAction(
                    label: 'View Header details',
                    icon: Icons.info_outline_rounded,
                    onPressed: () => showDialog(
                      context: context,
                      builder: (context) =>
                          HeaderInfoDialog(onRefresh: _refresh),
                    ),
                  ),
                  if (showSubmitButton)
                    DetailsBarAction(
                      label: header.canResubmit
                          ? 'Resubmit for Approval'
                          : 'Submit for Approval',
                      icon: Icons.send,
                      color: header.canResubmit ? Colors.orange : Colors.green,
                      onPressed: header.canResubmit
                          ? _openConfirmResubmitDialog
                          : _openConfirmSubmitDialog,
                    ),
                ],
              ],
            ),
          ),
        ],
        body: _buildItemsTab(provider),
      ),
    );
  }
}

class HeaderEstimatedCostSummaryDialog extends StatefulWidget {
  final VoidCallback onRefresh;
  const HeaderEstimatedCostSummaryDialog({super.key, required this.onRefresh});

  @override
  State<HeaderEstimatedCostSummaryDialog> createState() =>
      _HeaderEstimatedCostSummaryDialogState();
}

class _HeaderEstimatedCostSummaryDialogState
    extends State<HeaderEstimatedCostSummaryDialog> {
  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<BudgetItemsFromHeaderProvider, Object?>(
      (p) => (
        p.selectedBudgetHeader,
        p.budgetHeaderStatus,
        p.budgetHeaderError,
        p.itemsError,
      ),
    );
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    final results = provider.grandTotal;
    final numberFormat = NumberFormat.currency(decimalDigits: 3, symbol: "");

    final totalEstimatedCost = header?.estimatedCost ?? 0;
    final allocatedBudget = results?.totalCost ?? 0;
    final allocatedQuantity = results?.totalQuantity ?? 0;
    final remainingBalance = totalEstimatedCost - allocatedBudget;

    final labelStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(letterSpacing: 1.3);

    if (header == null) return const SizedBox.shrink();
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 12, 24),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            SliverAppBar(
              automaticallyImplyLeading: false,
              titleSpacing: 0,
              actionsPadding: EdgeInsets.zero,
              pinned: true,
              backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
              title: const Text('Estimated Cost Summary', maxLines: 3),
              titleTextStyle: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: () {
                    widget.onRefresh();
                    setState(() {});
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),

                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 4)),

            SliverPadding(
              padding: const EdgeInsets.only(right: 12),
              sliver: SliverList.list(
                children: [
                  if (provider.budgetHeaderStatus == DataUiStatus.error ||
                      provider.itemsStatus == DataUiStatus.error) ...[
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (provider.budgetHeaderStatus ==
                              DataUiStatus.error) ...[
                            Text(
                              provider.budgetHeaderError ??
                                  'Failed to load budget header',
                            ),
                          ],
                          if (provider.itemsStatus == DataUiStatus.error) ...[
                            Text(
                              provider.itemsError ??
                                  'Failed to load budget items',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ] else if (provider.budgetHeaderStatus ==
                          DataUiStatus.loading ||
                      provider.itemsStatus == DataUiStatus.loading) ...[
                    const Center(child: CircularProgressIndicator()),
                  ] else ...[
                    if (remainingBalance < 0) ...[
                      OutlinedErrorCard(
                        icon: Icons.warning_amber_rounded,
                        child: TitleValueText(
                          title: 'Warning:',
                          value:
                              'The allocated budget (Grand Total) exceeds the BOQ Estimated Cost.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppTheme.dangerColorActive,
                                fontWeight: FontWeight.bold,
                              ),
                          valueStyle: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppTheme.dangerColor),
                        ),
                      ),

                      const SizedBox(height: 16),
                    ],

                    LabelValueText(
                      label: 'TOTAL BOQ ESTIMATED COST',
                      textStyle: labelStyle,
                      value: numberFormat.format(totalEstimatedCost),
                      valueStyle: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    LabelValueText(
                      label: 'TOTAL ALLOCATED BUDGET',
                      textStyle: labelStyle,
                      value: numberFormat.format(allocatedBudget),
                      valueStyle: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 16),
                    LabelValueText(
                      label: 'TOTAL ALLOCATED QUANTITY',
                      textStyle: labelStyle,
                      value: numberFormat.format(allocatedQuantity),
                      valueStyle: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    LabelValueText(
                      label: 'REMAINING BALANCE',
                      textStyle: labelStyle,
                      widgetValue: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          alignment: WrapAlignment.start,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              numberFormat.format(remainingBalance),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: remainingBalance < 0
                                        ? AppTheme.dangerColor
                                        : Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),

                            if (remainingBalance < 0) ...[
                              const GenericChip(
                                label: 'Over Budget',
                                color: AppTheme.dangerColor,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HeaderInfoDialog extends StatefulWidget {
  final VoidCallback onRefresh;
  const HeaderInfoDialog({super.key, required this.onRefresh});

  @override
  State<HeaderInfoDialog> createState() => _HeaderInfoDialogState();
}

class _HeaderInfoDialogState extends State<HeaderInfoDialog> {
  final GlobalKey<FormState> _editTitleFormKey = GlobalKey<FormState>();
  final TextEditingController _editTitleController = TextEditingController();

  bool _isEditingTitle = false;

  @override
  void dispose() {
    super.dispose();
    _editTitleController.dispose();
  }

  Future<void> _saveTitle() async {
    if (!(_editTitleFormKey.currentState?.validate() ?? false)) return;
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    if (header == null) return;
    await provider.updateBudgetHeader(
      id: header.uuid,
      title: _editTitleController.text.trim(),
    );
    if (mounted) setState(() => _isEditingTitle = false);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only for what is shown here, not for every change in the provider.
    context.select<BudgetItemsFromHeaderProvider, Object?>(
      (p) => (
        p.selectedBudgetHeader,
        p.budgetHeaderStatus,
        p.budgetHeaderError,
        p.hasEditPermission,
      ),
    );
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    if (header == null) return const SizedBox.shrink();
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: CustomScrollView(
            shrinkWrap: true,
            // mainAxisSize: MainAxisSize.min,
            // crossAxisAlignment: CrossAxisAlignment.start,
            slivers: [
              // ── Title section ──
              SliverAppBar(
                automaticallyImplyLeading: false,
                titleSpacing: 0,
                actionsPadding: EdgeInsets.zero,
                pinned: true,
                backgroundColor: Theme.of(context).dialogTheme.backgroundColor,
                title: Text(
                  'Budget Header Details',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () {
                      widget.onRefresh();
                      setState(() {
                        _isEditingTitle = false;
                      });
                    },
                    icon: const Icon(Icons.refresh_rounded),
                  ),

                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 16)),

              SliverList.list(
                children: [
                  if (provider.budgetHeaderStatus == DataUiStatus.error) ...[
                    Center(
                      child: Text(
                        provider.budgetHeaderError ??
                            'Failed to load budget header',
                      ),
                    ),
                  ] else if (provider.budgetHeaderStatus ==
                      DataUiStatus.loading) ...[
                    const Center(child: CircularProgressIndicator()),
                  ] else ...[
                    if (!_isEditingTitle) ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          TitleValueText(title: 'Title: ', value: header.title),
                          TitleValueText(
                            title: 'BOQ Header: ',
                            value: header.boqHeaderCode,
                          ),
                          TitleValueText(
                            title: 'Project Code: ',
                            value: header.boqHeaderProjectCode,
                          ),
                          TitleValueText(
                            title: 'Project: ',
                            value: header.boqHeaderProjectName,
                          ),
                          TitleValueText(
                            title: 'Status: ',
                            widgetValue: SolidColorChip(
                              label: header.statusDisplay,
                              color: _statusColor(header.statusDisplay),
                            ),
                          ),
                          TitleValueText(
                            title: 'Created At: ',
                            value: dateFormat(
                              'dd MMM yyyy, h:mm a',
                            ).format(header.createdAt),
                          ),
                          if (header.createdBy != null) ...[
                            TitleValueText(
                              title: 'Created By: ',
                              value: header.createdBy!.employeeFullName,
                            ),
                            TitleValueText(
                              title: 'Company: ',
                              value: header.createdBy!.companyName,
                            ),
                          ],
                        ],
                      ),

                      if (provider.hasEditPermission &&
                          header.statusDisplay.toLowerCase() == 'draft') ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              _editTitleController.text = header.title;
                              setState(() => _isEditingTitle = true);
                            },
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit Title'),
                          ),
                        ),
                      ],
                    ] else ...[
                      Form(
                        key: _editTitleFormKey,
                        child: Column(
                          spacing: 16,
                          children: [
                            CustomTextFormField(
                              controller: _editTitleController,
                              label: 'Title',
                              isRequired: true,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'This field is required'
                                  : null,
                              maxLines: 1,
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                ElevatedButton(
                                  onPressed: () =>
                                      setState(() => _isEditingTitle = false),
                                  child: const Text('Cancel'),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  onPressed:
                                      provider.budgetHeaderStatus ==
                                          DataUiStatus.loading
                                      ? null
                                      : _saveTitle,
                                  icon: const Icon(Icons.save_outlined),
                                  label: const Text('Save'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // ── Versions section ──
                    if (header.boqBudgetVersions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'VERSIONS',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          letterSpacing: 1.2,
                          color: Theme.of(
                            context,
                          ).textTheme.bodySmall?.color?.withAlpha(150),
                        ),
                      ),
                      const SizedBox(height: 8),

                      ...header.boqBudgetVersions.map(
                        (v) => _VersionCard(version: v),
                      ),
                    ],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    return switch (status.toLowerCase()) {
      'approved' => Colors.green,
      'submitted' => Colors.orange,
      'rejected' => AppTheme.dangerColor,
      'draft' => AppTheme.primaryColor,
      'deleted' => Colors.grey.shade700,
      _ => Colors.blueGrey,
    };
  }
}

// ─── VERSION CARD ────────────────────────────────────────────────────────────

class _VersionCard extends StatelessWidget {
  final BudgetVersionDetail version;

  const _VersionCard({required this.version});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.grey.withAlpha(
        Theme.of(context).brightness == Brightness.dark ? 25 : 40,
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                GenericChip(
                  label: 'Version ${version.versionNumber}',
                  color: AppTheme.primaryColor,
                ),
                const Spacer(),
                Text(
                  dateFormat('dd MMM yyyy').format(version.createdAt),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if ((version.description ?? '').isNotEmpty)
              Text(
                version.description!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (version.createdBy != null)
              TitleValueText(
                title: 'Created by: ',
                value: version.createdBy!.employeeFullName,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

// ─── FORM MODAL ───────────────────────────────────────────────────────────────

enum BudgetItemFromHeaderFormMode { create, edit, view }

class _BudgetItemFromHeaderFormModal extends StatefulWidget {
  final BudgetItemFromHeaderFormMode mode;
  final BudgetLineListDetail? existingItem;

  const _BudgetItemFromHeaderFormModal({required this.mode, this.existingItem});

  @override
  State<_BudgetItemFromHeaderFormModal> createState() =>
      _BudgetItemFromHeaderFormModalState();
}

class _BudgetItemFromHeaderFormModalState
    extends State<_BudgetItemFromHeaderFormModal> {
  final _formKey = GlobalKey<FormState>();
  final _plannedQtyController = TextEditingController();
  final _plannedRateController = TextEditingController();
  double _plannedCost = 0;

  String? _selectedItemTypeKey;
  String? _selectedUnitId;

  bool get _isCreate => widget.mode == BudgetItemFromHeaderFormMode.create;
  bool get _isEdit => widget.mode == BudgetItemFromHeaderFormMode.edit;
  bool get _isView => widget.mode == BudgetItemFromHeaderFormMode.view;

  String _modalTitle() => switch (widget.mode) {
    BudgetItemFromHeaderFormMode.create => 'Add Budget Item',
    BudgetItemFromHeaderFormMode.edit => 'Edit Budget Item',
    BudgetItemFromHeaderFormMode.view => 'Budget Item Details',
  };

  IconData _modalIcon() => switch (widget.mode) {
    BudgetItemFromHeaderFormMode.create => Icons.add_circle_outline,
    BudgetItemFromHeaderFormMode.edit => Icons.edit_outlined,
    BudgetItemFromHeaderFormMode.view => Icons.visibility_outlined,
  };

  void _recalcCost() {
    final qty = double.tryParse(_plannedQtyController.text);
    final rate = double.tryParse(_plannedRateController.text);
    setState(() {
      if (qty != null && rate != null) _plannedCost = qty * rate;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<BudgetItemsFromHeaderProvider>();
      if (_isCreate) {
        provider.clearModalState();
      } else if (widget.existingItem != null) {
        final item = widget.existingItem!;
        _plannedQtyController.text = item.plannedQuantity.toStringAsFixed(4);
        _plannedRateController.text = item.plannedRate.toStringAsFixed(2);
        setState(() {
          _plannedCost = item.plannedCost;
          _selectedItemTypeKey = item.boqItemType;
        });
        provider.initModalForEdit(item);
      }
    });
  }

  @override
  void dispose() {
    _plannedQtyController.dispose();
    _plannedRateController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    if (_isView) return false;
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final hasItem = provider.modalItemId != null;
    final hasItemType = _selectedItemTypeKey != null;
    final hasUnit =
        _selectedUnitId != null || (_isEdit && provider.editingDetail != null);
    final hasQty = _plannedQtyController.text.trim().isNotEmpty;
    final hasRate = _plannedRateController.text.trim().isNotEmpty;
    return hasItem && hasItemType && hasUnit && hasQty && hasRate;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    final unitId = _selectedUnitId ?? provider.editingDetail?.unit.uuid;
    if (unitId == null) return;

    final header = provider.selectedBudgetHeader;

    final payload = <String, dynamic>{
      'boq_item': provider.modalItemId,
      'boq_item_type': _selectedItemTypeKey,
      'planned_quantity': double.tryParse(_plannedQtyController.text) ?? 0,
      'unit': unitId,
      'planned_rate': double.tryParse(_plannedRateController.text) ?? 0,
      'planned_cost': _plannedCost.toStringAsFixed(2),
      if (_isCreate) 'consumption': 0,
      if (_isCreate && header != null) 'boq_budgeting_header': header.uuid,
      if (_isCreate && header != null) 'version_id': header.latestVersionPk,
    };

    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsFromHeaderProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: _modalIcon(),
                title: _modalTitle(),
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    const _SectionLabel(label: 'ITEM DETAILS'),
                    const SizedBox(height: 12),

                    if (_isView && widget.existingItem != null) ...[
                      ReadOnlyField(
                        label: 'Item Category',
                        value: widget.existingItem!.boqItemCategory.name,
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Item Sub-Category',
                        value: widget.existingItem!.boqItemSubCategory.name,
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Item',
                        value:
                            '${widget.existingItem!.boqItem.name} (${widget.existingItem!.boqItem.sku})',
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'BOQ Item Type',
                        value: _formatItemType(
                          widget.existingItem!.boqItemType,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Quantity',
                        value: widget.existingItem!.plannedQuantity
                            .toStringAsFixed(4),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Rate',
                        value: widget.existingItem!.plannedRate.toStringAsFixed(
                          2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Cost',
                        value: widget.existingItem!.plannedCost.toStringAsFixed(
                          2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Consumption',
                        value: widget.existingItem!.consumption.toStringAsFixed(
                          4,
                        ),
                      ),
                    ] else ...[
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemCategories == null,
                        label: 'Item Category',
                        icon: Icons.category_outlined,
                        defaultValue: 'Select Item Category',
                        values: provider.modalItemCategories
                            ?.map((e) => '${e.name} (${e.code})')
                            .toList(),
                        selectedValue:
                            provider.modalSelectedItemCategory != null
                            ? '${provider.modalSelectedItemCategory!.name} (${provider.modalSelectedItemCategory!.code})'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItemCategory(null);
                            return;
                          }
                          final id =
                              (provider.modalItemCategories
                                          ?.where(
                                            (c) =>
                                                '${c.name} (${c.code})' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalItemCategories?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItemCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalItemCategoryId != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemSubCategories == null,
                        label: 'Item Sub-Category',
                        icon: Icons.subdirectory_arrow_right_rounded,
                        defaultValue: 'Select Sub-Category',
                        values: provider.modalItemSubCategories
                            ?.map((e) => e.name)
                            .toList(),
                        selectedValue:
                            provider.modalSelectedItemSubCategory?.name,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItemSubCategory(null);
                            return;
                          }
                          final id =
                              (provider.modalItemSubCategories
                                          ?.where((c) => c.name == value)
                                          .firstOrNull ??
                                      provider
                                          .modalItemSubCategories
                                          ?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItemSubCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: provider.modalItemSubCategoryId != null,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalBoqItemsList == null,
                        label: 'Item',
                        icon: Icons.inventory_2_outlined,
                        defaultValue: 'Select Item',
                        values: provider.modalBoqItemsList
                            ?.map((e) => '${e.name} (${e.sku})')
                            .toList(),
                        selectedValue:
                            provider.modalSelectedBoqItemDetail != null
                            ? '${provider.modalSelectedBoqItemDetail!.name} (${provider.modalSelectedBoqItemDetail!.sku})'
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            provider.modalSelectItem(null);
                            return;
                          }
                          final id =
                              (provider.modalBoqItemsList
                                          ?.where(
                                            (i) =>
                                                '${i.name} (${i.sku})' == value,
                                          )
                                          .firstOrNull ??
                                      provider.modalBoqItemsList?.firstOrNull)
                                  ?.uuid;
                          provider.modalSelectItem(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.modalUtilsStatus == DataUiStatus.loading &&
                            provider.modalItemTypes == null,
                        label: 'BOQ Item Type',
                        icon: Icons.label_outline_rounded,
                        defaultValue: 'Select BOQ Item Type',
                        values: provider.modalItemTypes
                            ?.map((e) => e.name)
                            .toList(),
                        selectedValue: _selectedItemTypeKey != null
                            ? (provider.modalItemTypes
                                          ?.where(
                                            (t) =>
                                                t.key == _selectedItemTypeKey,
                                          )
                                          .firstOrNull ??
                                      provider.modalItemTypes?.firstOrNull)
                                  ?.name
                            : null,
                        validator: (v) =>
                            v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) {
                            setState(() => _selectedItemTypeKey = null);
                            return;
                          }
                          final key =
                              (provider.modalItemTypes
                                          ?.where((t) => t.name == value)
                                          .firstOrNull ??
                                      provider.modalItemTypes?.firstOrNull)
                                  ?.key;
                          setState(() => _selectedItemTypeKey = key);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchableDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading:
                            provider.editingDetailStatus ==
                                DataUiStatus.loading &&
                            _isEdit,
                        label: 'Unit',
                        icon: Icons.straighten_outlined,
                        defaultValue: 'Select Unit',
                        values: provider.modalUnits
                            ?.map((e) => '${e.name} (${e.symbol})')
                            .toList(),
                        selectedValue: _selectedUnitId != null
                            ? provider.modalUnits
                                  ?.where((u) => u.uuid == _selectedUnitId)
                                  .map((u) => '${u.name} (${u.symbol})')
                                  .firstOrNull
                            : (_isEdit && provider.editingDetail != null)
                            ? '${provider.editingDetail!.unit.name} (${provider.editingDetail!.unit.symbol})'
                            : null,
                        validator: (v) {
                          if (v == null &&
                              _selectedUnitId == null &&
                              !(_isEdit && provider.editingDetail != null)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          if (value == null) {
                            setState(() => _selectedUnitId = null);
                            return;
                          }
                          final id =
                              (provider.modalUnits
                                          ?.where(
                                            (u) =>
                                                '${u.name} (${u.symbol})' ==
                                                value,
                                          )
                                          .firstOrNull ??
                                      provider.modalUnits?.firstOrNull)
                                  ?.uuid;
                          setState(() => _selectedUnitId = id);
                        },
                      ),
                      const SizedBox(height: 12),
                      CustomTextFormField(
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedQtyController,
                        label: 'Planned Quantity',
                        hint: 'e.g. 10',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'This field is required'
                            : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),
                      const SizedBox(height: 12),
                      CustomTextFormField(
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedRateController,
                        label: 'Planned Rate',
                        hint: 'e.g. 8.00',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          InputFormatting.toDecimalPlaces(decimalPlaces: 3),
                        ],
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Required' : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Planned Cost',
                        value: _plannedCost.toStringAsFixed(2),
                      ),
                      const SizedBox(height: 16),
                      InfoCard(
                        info: _isCreate
                            ? 'This item will be added to the latest version of this budget header.'
                            : 'Budget header and version cannot be changed.',
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _canSubmit ? _submit : null,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_isCreate ? 'Add Item' : 'Save Changes'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatItemType(String key) => key
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        letterSpacing: 1.2,
        color: Theme.of(context).textTheme.bodySmall?.color?.withAlpha(150),
      ),
    );
  }
}
