import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:toastification/toastification.dart';
import 'package:nexora/modals/accounting/audit_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_from_header_provider.dart';
import 'package:nexora/repositories/projectManagementRepositories/budget_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/forms/read_only_field.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import 'package:nexora/widgets/sections/signatory_details_section.dart';
import 'package:provider/provider.dart';

class BudgetItemsFromHeaderScreen extends StatefulWidget {
  final String budgetHeaderPk;
  final String companyId;

  const BudgetItemsFromHeaderScreen({
    super.key,
    required this.budgetHeaderPk,
    required this.companyId,
  });

  @override
  State<BudgetItemsFromHeaderScreen> createState() => _BudgetItemsFromHeaderScreenState();
}

class _BudgetItemsFromHeaderScreenState extends State<BudgetItemsFromHeaderScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _jumpController = TextEditingController();
  final TextEditingController _editTitleController = TextEditingController();
  final GlobalKey<FormState> _editTitleFormKey = GlobalKey<FormState>();

  final _searchExpansibleController = ExpansibleController();

  Timer? _searchDebounce;

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AuditHistoryModal(feature: HistoryFeature.budgetItems),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<BudgetItemsFromHeaderProvider>();
      provider.resetStateAndData();
      provider.initWithHeader(budgetHeaderPk: widget.budgetHeaderPk, companyId: widget.companyId);

      await provider.checkActionPermissions(context: context);
      if (!mounted) return;
      await Future.wait([
        provider.fetchBudgetHeader(),
        provider.fetchCanResubmit(),
      ]);
      if (!mounted) return;
      provider.selectFilterVersion(provider.selectedBudgetHeader?.latestVersionPk);
      await provider.fetchItems();
      if (!mounted) return;
      provider.fetchModalUtils();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _jumpController.dispose();
    _editTitleController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();
    await provider.checkActionPermissions(context: context);
    if (!mounted) return;
    await Future.wait([
      provider.fetchBudgetHeader(),
      provider.fetchCanResubmit(),
    ]);
    if (!mounted) return;
    await provider.fetchItems();
    if (!mounted) return;
    provider.fetchModalUtils();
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

  Future<void> _openFormModal({required BudgetItemFromHeaderFormMode mode, BudgetLineListDetail? existing}) async {
    final provider = context.read<BudgetItemsFromHeaderProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => _BudgetItemFromHeaderFormModal(mode: mode, existingItem: existing),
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

    await showDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: Icons.check_circle_outline_rounded,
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

    await showDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: Icons.check_circle_outline_rounded,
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
    final items = provider.items;
    final hasItems = items != null && items.count > 0;

    return Scaffold(
      floatingActionButton: provider.itemsStatus == BudgetItemsFromHeaderStatus.loading
        ? null
        : hasItems && provider.itemsStatus == BudgetItemsFromHeaderStatus.loaded
        ? (provider.hasCreatePermission || provider.hasAuditViewModelPermission)
        ? ExpandableFab(
            distance: 112,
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
                  onPressed: () => _openFormModal(mode: BudgetItemFromHeaderFormMode.create),
                  icon: Icons.add_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'Add Budget Item',
                ),
            ],
          )
        : null
        : provider.hasCreatePermission && provider.selectedCompanyId != null
        ? FloatingActionButton(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
            onPressed: () => _openFormModal(mode: BudgetItemFromHeaderFormMode.create),
            tooltip: 'Add Budget Item',
            child: const Icon(Icons.add_rounded),
          )
        : null,
      bottomNavigationBar: hasItems
          ? PaginationNavigationWidget(
              currentPage: provider.currentPage ?? 1,
              totalPages: provider.totalPages ?? 1,
              canGoPrevious: provider.canGoPrevious,
              canGoNext: provider.canGoNext,
              onPrevious: provider.goToPreviousPage,
              onNext: provider.goToNextPage,
              onFirst: provider.goToFirstPage,
              onLast: provider.goToLastPage,
              jumpToPage: provider.jumpToPage,
              isLoading: provider.itemsStatus == BudgetItemsFromHeaderStatus.loading,
              jumpController: _jumpController,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Expansible(
                  controller: _searchExpansibleController,
                  headerBuilder: (context, animation) => textFormField(
                    context: context,
                    controller: _searchController,
                    hint: 'Search budget items...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffix: _searchController.text.isNotEmpty
                        ? IconButton(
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
                  expansibleBuilder: (context, header, body, animation) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [header, body],
                  ),
                ),
              ),
            ),

            if (provider.itemsStatus == BudgetItemsFromHeaderStatus.loading) ...[
              const SliverFillRemaining(
                child: AccountingConfigSkeletonLoader(itemCount: 5, itemHeight: 100),
              ),
            ] else if (provider.itemsStatus == BudgetItemsFromHeaderStatus.error) ...[
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(provider.itemsError ?? 'Failed to load budget items'),
                  ),
                ),
              ),
            ] else if (provider.itemsStatus == BudgetItemsFromHeaderStatus.empty) ...[
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _searchController.text.isNotEmpty ? Icons.search_off_rounded : Icons.receipt_long_outlined,
                          size: 60,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _searchController.text.isNotEmpty ? 'No Results Found' : 'No Budget Items',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _searchController.text.isNotEmpty
                              ? 'Try adjusting your search or version filter.'
                              : 'No budget items have been added to this header yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        if (_searchController.text.isEmpty && provider.hasCreatePermission) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openFormModal(mode: BudgetItemFromHeaderFormMode.create),
                            icon: const Icon(Icons.add),
                            label: const Text('Add Budget Item'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ] else if (items != null) ...[
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 80),
                sliver: SliverList.list(
                  children: [
                    const SizedBox(height: 12),
                    ...items.itemTypes.map((itemType) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ItemTypeSection(
                            itemType: itemType,
                            onView: (line) => _openFormModal(mode: BudgetItemFromHeaderFormMode.view, existing: line),
                            onEdit: (line) => _openFormModal(mode: BudgetItemFromHeaderFormMode.edit, existing: line),
                            onDelete: (line) => showDialog(
                              context: context,
                              builder: (ctx) => DeleteDialog(
                                title: 'Delete Budget Item',
                                subtitle: 'Are you sure you want to delete this budget item?',
                                content: Text(
                                  '${line.boqItem.name} (${line.boqItem.sku})',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                isIrreversible: true,
                                onDelete: () {
                                  provider.deleteBudgetItem(id: line.uuid);
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                },
                              ),
                            ),
                            onAuditHistory: provider.hasAuditViewPermission
                                ? (line) => showModalBottomSheet(
                                      context: context,
                                      useSafeArea: true,
                                      isScrollControlled: true,
                                      builder: (ctx) => AuditHistoryByIdModal(
                                        feature: HistoryFeature.budgetItemsFromHeader,
                                        id: line.uuid,
                                      ),
                                    )
                                : null,
                            canEdit: provider.hasEditPermission && provider.selectedBudgetHeader?.statusDisplay.toLowerCase() == 'draft',
                            canDelete: provider.hasDeletePermission && provider.selectedBudgetHeader?.statusDisplay.toLowerCase() == 'draft',
                          ),
                        )),
                    _TotalsFooter(items: items),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ],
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

    return SearchFilterDropdown(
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
        final match = versions.where((v) => _versionLabel(v) == value).firstOrNull;
        provider.selectFilterVersion(match?.id);
      },
    );
  }

  String _versionLabel(BudgetVersionDetail v) {
    final date = DateFormat('MMMM d, yyyy').format(v.createdAt);
    return 'Version ${v.versionNumber} ($date)';
  }

  // ─── SIGNATORIES TAB ────────────────────────────────────────────────────────

  Widget _buildSignatoriesTab(BudgetItemsFromHeaderProvider provider) {
    final header = provider.selectedBudgetHeader;
    if (header == null) {
      return const Center(child: Text('Error loading header details'));
    }

    final signatories = header.signatoryDetails;
    if (signatories.isEmpty) {
      return const Center(child: Text('This budget header has no signatories yet'));
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: SignatoryDetailsSection(
        taskType: SignatoryTaskType.boqbudgetingheader,
        taskObjectId: header.uuid,
        title: 'Budget Header Signatory',
        signatories: signatories,
        hasApprovePermission: provider.hasApprovePermission,
        hasRejectPermission: provider.hasRejectPermission,
        hasOverridePermission: provider.hasOverridePermission,
        hasAuditViewPermission: provider.hasAuditViewPermission,
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    final hasSignatories = header != null && header.signatoryDetails.isNotEmpty;
    final tabCount = hasSignatories ? 2 : 1;

    return Scaffold(
      body: DefaultTabController(
        length: tabCount,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
              ),
              title: 'Budget Items',
              subtitle: "Header: ${header?.title}",
              actions: [
                if (header != null) ...[
                  IconButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => HeaderInfoDialog(onRefresh: _refresh),
                      );
                    },
                    icon: const Icon(Icons.info_outline_rounded),
                  ),
                  if (header.statusDisplay.toLowerCase() == 'draft' && (provider.hasSubmitPermission || provider.hasResubmitPermission))...[
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      onSelected: (value) async {
                        if (value == 'submit') {
                          await _openConfirmSubmitDialog();
                        } else if (value == 'resubmit') {
                          await _openConfirmResubmitDialog();
                        }
                      },
                      itemBuilder: (context) => [
                        if (provider.hasSubmitPermission) ...[
                          const PopupMenuItem(value: 'submit', child: Text('Submit')),
                        ],
                        if (provider.canResubmit && provider.hasResubmitPermission) ...[
                          const PopupMenuItem(value: 'resubmit', child: Text('Resubmit')),
                        ],
                      ],
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.more_vert_rounded),
                      ),
                    ),
                  ],

                ],
              ],
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(title: 'Budget Items', icon: Icons.list_rounded),
                    if (hasSignatories)
                      const TabHeader(title: 'Signatories', icon: Icons.groups_rounded),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _buildItemsTab(provider),
              if (hasSignatories) _buildSignatoriesTab(provider),
            ],
          ),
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
    await provider.updateBudgetHeader(id: header.uuid, title: _editTitleController.text.trim());
    if (mounted) setState(() => _isEditingTitle = false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BudgetItemsFromHeaderProvider>();
    final header = provider.selectedBudgetHeader;
    if (header == null) return const SizedBox.shrink();
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Title section ──
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Budget Header Details',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: widget.onRefresh,
                    icon: const Icon(Icons.refresh_rounded),
                  ),

                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              if (provider.budgetHeaderStatus == BudgetItemsFromHeaderStatus.error)...[
                Center(child: Text(provider.budgetHeaderError ?? 'Failed to load budget header'))
              ]
              else if (provider.budgetHeaderStatus == BudgetItemsFromHeaderStatus.loading)...[
                const Center(child: CircularProgressIndicator())
              ]
              else...[
                  if (!_isEditingTitle) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        TitleValueText(title: 'Title: ', value: header.title),
                        TitleValueText(title: 'BOQ Header: ', value: header.boqHeaderCode),
                        TitleValueText(title: 'Project Code: ', value: header.boqHeaderProjectCode),
                        TitleValueText(title: 'Project: ', value: header.boqHeaderProjectName),
                        TitleValueText(
                          title: 'Status: ',
                          widgetValue: SolidColorChip(
                            label: header.statusDisplay,
                            color: _statusColor(header.statusDisplay),
                          ),
                        ),
                        TitleValueText(
                          title: 'Created At: ',
                          value: DateFormat('dd MMM yyyy, h:mm a').format(header.createdAt),
                        ),
                        if (header.createdBy != null) ...[
                          TitleValueText(title: 'Created By: ', value: header.createdBy!.employeeFullName),
                          TitleValueText(title: 'Company: ', value: header.createdBy!.companyName),
                        ],
                      ],
                    ),

                    if (provider.hasEditPermission && header.statusDisplay.toLowerCase() == 'draft') ...[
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
                          textFormField(
                            context: context,
                            controller: _editTitleController,
                            label: 'Title',
                            isRequired: true,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'This field is required' : null,
                            maxLines: 1,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              ElevatedButton(
                                onPressed: () => setState(() => _isEditingTitle = false),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                onPressed: provider.budgetHeaderStatus == BudgetItemsFromHeaderStatus.loading ? null : _saveTitle,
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
                        color: Theme.of(context).textTheme.bodySmall?.color?.withAlpha(150),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...header.boqBudgetVersions.map((v) => _VersionCard(version: v)),
                  ],
                ],
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'DRAFT': return Colors.orange;
      case 'SUBMITTED': return Colors.blue;
      case 'APPROVED': return Colors.green;
      case 'REJECTED': return Colors.red;
      default: return AppTheme.secondaryColor;
    }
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
      color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 25: 40),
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
                  DateFormat('dd MMM yyyy').format(version.createdAt),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if ((version.description ?? '').isNotEmpty)
              Text(version.description!, style: Theme.of(context).textTheme.bodySmall),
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

// ─── ITEM TYPE SECTION ───────────────────────────────────────────────────────

class _ItemTypeSection extends StatefulWidget {
  final BudgetLineItemType itemType;
  final void Function(BudgetLineListDetail) onView;
  final void Function(BudgetLineListDetail) onEdit;
  final void Function(BudgetLineListDetail) onDelete;
  final void Function(BudgetLineListDetail)? onAuditHistory;
  final bool canEdit;
  final bool canDelete;

  const _ItemTypeSection({
    required this.itemType,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onAuditHistory,
    required this.canEdit,
    required this.canDelete,
  });

  @override
  State<_ItemTypeSection> createState() => _ItemTypeSectionState();
}

class _ItemTypeSectionState extends State<_ItemTypeSection> {
  final _controller = ExpansibleController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _displayName => widget.itemType.name
      .split('_')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  @override
  Widget build(BuildContext context) {
    final totalItems = widget.itemType.categories
        .fold<int>(0, (sum, cat) => sum + cat.budgetLines.length);

    return Expansible(
      controller: _controller,
      headerBuilder: (context, animation) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: InkWell(
          borderRadius: !_controller.isExpanded
              ? BorderRadius.circular(12)
              : const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
          onTap: () => setState(() {
            _controller.isExpanded ? _controller.collapse() : _controller.expand();
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: ShapeDecoration(
              color: AppTheme.primaryColor.withAlpha(20),
              shape: RoundedSuperellipseBorder(
                borderRadius: !_controller.isExpanded
                    ? BorderRadius.circular(12)
                    : const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                side: BorderSide(color: AppTheme.primaryColor.withAlpha(60), width: 1),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedRotation(
                  turns: _controller.isExpanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.chevron_right_rounded, color: AppTheme.primaryColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _displayName,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          GenericChip(
                            label: '$totalItems ${totalItems == 1 ? 'item' : 'items'}',
                            color: Theme.of(context).brightness == Brightness.dark
                                ? AppTheme.primaryColor.toMaterialColor.shade700
                                : AppTheme.primaryColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          TitleValueText(
                            title: 'Qty: ',
                            value: widget.itemType.totalQuantity.toStringAsFixed(3),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          TitleValueText(
                            title: 'Cost: ',
                            value: widget.itemType.totalCost.toStringAsFixed(3),
                            style: Theme.of(context).textTheme.bodySmall,
                            valueStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppTheme.secondaryColor.toMaterialColor.shade700
                                  : AppTheme.secondaryColor,
                            ),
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
      ),
      bodyBuilder: (context, animation) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.only(left: 12),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppTheme.secondaryColor, width: 2)),
        ),
        child: Column(
          spacing: 12,
          children: [
            for (final category in widget.itemType.categories) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
                  color: Colors.grey.withAlpha(60),
                ),
                child: Column(
                  children: [
                    _CategoryHeader(
                      name: category.name,
                      itemCount: category.budgetLines.length,
                      totalQuantity: category.totalQuantity.toStringAsFixed(3),
                      totalCost: category.totalCost.toStringAsFixed(3),
                    ),
                    const SizedBox(height: 8),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: category.budgetLines.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final line = category.budgetLines[index];
                        return _BudgetLineCard(
                          item: line,
                          canEdit: widget.canEdit,
                          canDelete: widget.canDelete,
                          onView: () => widget.onView(line),
                          onEdit: () => widget.onEdit(line),
                          onDelete: () => widget.onDelete(line),
                          onAuditHistory: widget.onAuditHistory != null
                              ? () => widget.onAuditHistory!(line)
                              : null,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      expansibleBuilder: (context, header, body, animation) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [header, body],
      ),
    );
  }
}

// ─── CATEGORY HEADER ─────────────────────────────────────────────────────────

class _CategoryHeader extends StatelessWidget {
  final String name;
  final int itemCount;
  final String totalQuantity;
  final String totalCost;

  const _CategoryHeader({
    required this.name,
    required this.itemCount,
    required this.totalQuantity,
    required this.totalCost,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              GenericChip(
                label: '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.blueGrey.shade300
                    : Colors.blueGrey,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              TitleValueText(title: 'Qty:', value: totalQuantity, style: Theme.of(context).textTheme.bodySmall),
              TitleValueText(title: 'Cost:', value: totalCost, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── BUDGET LINE CARD ─────────────────────────────────────────────────────────

class _BudgetLineCard extends StatelessWidget {
  final BudgetLineListDetail item;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onAuditHistory;

  const _BudgetLineCard({
    required this.item,
    required this.canEdit,
    required this.canDelete,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onAuditHistory,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 0, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            item.boqItem.name,
                            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (item.boqItem.sku.isNotEmpty)
                            GenericChip(
                              label: 'SKU: ${item.boqItem.sku}',
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppTheme.primaryColor.toMaterialColor.shade700
                                  : AppTheme.primaryColor,
                            ),
                        ],
                      ),
                      TitleValueText(
                        title: 'Sub-Category:',
                        value: item.boqItemSubCategory.name,
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton(
                  padding: EdgeInsets.zero,
                  itemBuilder: (context) => [
                    PopupMenuItem(onTap: onView, child: const Text('View Details')),
                    if (canEdit) PopupMenuItem(onTap: onEdit, child: const Text('Edit')),
                    if (canDelete) PopupMenuItem(onTap: onDelete, child: const Text('Delete')),
                    if (onAuditHistory != null)
                      PopupMenuItem(onTap: onAuditHistory, child: const Text('View Audit History')),
                  ],
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.only(right: 10),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                color: colorScheme.surfaceContainerHighest.withAlpha(80),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  TitleValueText(title: 'Qty:', value: item.plannedQuantity.toStringAsFixed(3), style: textTheme.bodySmall),
                  TitleValueText(title: 'Rate:', value: item.plannedRate.toStringAsFixed(2), style: textTheme.bodySmall),
                  TitleValueText(
                    title: 'Cost:',
                    value: item.plannedCost.toStringAsFixed(3),
                    style: textTheme.bodySmall,
                    valueStyle: textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.secondaryColor.toMaterialColor.shade700
                          : AppTheme.secondaryColor,
                    ),
                  ),
                  TitleValueText(title: 'Consumption:', value: item.consumption.toStringAsFixed(3), style: textTheme.bodySmall),
                ],
              ),
            ),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                TitleValueText(
                  title: 'Base:',
                  value: '${item.boqItem.baseUomName} (${item.boqItem.baseUomSymbol})',
                  style: textTheme.bodySmall,
                ),
                TitleValueText(
                  title: 'Purchase:',
                  value: '${item.boqItem.purchaseUomName} (${item.boqItem.purchaseUomSymbol})',
                  style: textTheme.bodySmall,
                ),
                TitleValueText(
                  title: 'Sale:',
                  value: '${item.boqItem.saleUomName} (${item.boqItem.saleUomSymbol})',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── TOTALS FOOTER ────────────────────────────────────────────────────────────

class _TotalsFooter extends StatelessWidget {
  final BudgetLineFetchResponse items;

  const _TotalsFooter({required this.items});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(25),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          _TotalsRow(
            label: 'Page Total',
            totalQuantity: items.pageTotal.totalQuantity,
            totalCost: items.pageTotal.totalCost,
            labelStyle: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.blueGrey),
          ),
          const Divider(),
          _TotalsRow(
            label: 'Grand Total',
            totalQuantity: items.grandTotal.totalQuantity,
            totalCost: items.grandTotal.totalCost,
            labelStyle: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
          ),
        ],
      ),
    );
  }
}

class _TotalsRow extends StatelessWidget {
  final String label;
  final double totalQuantity;
  final double totalCost;
  final TextStyle? labelStyle;

  const _TotalsRow({
    required this.label,
    required this.totalQuantity,
    required this.totalCost,
    this.labelStyle,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(label, style: labelStyle),
        Wrap(
          spacing: 24,
          runSpacing: 4,
          children: [
            LabelValueText(
              label: 'Quantity',
              value: totalQuantity.toStringAsFixed(3),
              textStyle: textTheme.bodyMedium,
            ),
            LabelValueText(
              label: 'Cost',
              value: totalCost.toStringAsFixed(3),
              textStyle: textTheme.bodyMedium,
              valueStyle: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.secondaryColor,
              ),
            ),
          ],
        ),
      ],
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
  State<_BudgetItemFromHeaderFormModal> createState() => _BudgetItemFromHeaderFormModalState();
}

class _BudgetItemFromHeaderFormModalState extends State<_BudgetItemFromHeaderFormModal> {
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
    final hasUnit = _selectedUnitId != null || (_isEdit && provider.editingDetail != null);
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
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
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
                      ReadOnlyField(label: 'Item Category', value: widget.existingItem!.boqItemCategory.name),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Item Sub-Category', value: widget.existingItem!.boqItemSubCategory.name),
                      const SizedBox(height: 12),
                      ReadOnlyField(
                        label: 'Item',
                        value: '${widget.existingItem!.boqItem.name} (${widget.existingItem!.boqItem.sku})',
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'BOQ Item Type', value: _formatItemType(widget.existingItem!.boqItemType)),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Planned Quantity', value: widget.existingItem!.plannedQuantity.toStringAsFixed(4)),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Planned Rate', value: widget.existingItem!.plannedRate.toStringAsFixed(2)),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Planned Cost', value: widget.existingItem!.plannedCost.toStringAsFixed(2)),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Consumption', value: widget.existingItem!.consumption.toStringAsFixed(4)),
                    ] else ...[
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading: provider.modalUtilsStatus == BudgetItemsFromHeaderStatus.loading && provider.modalItemCategories == null,
                        label: 'Item Category',
                        icon: Icons.category_outlined,
                        defaultValue: 'Select Item Category',
                        values: provider.modalItemCategories?.map((e) => '${e.name} (${e.code})').toList(),
                        selectedValue: provider.modalSelectedItemCategory != null
                            ? '${provider.modalSelectedItemCategory!.name} (${provider.modalSelectedItemCategory!.code})'
                            : null,
                        validator: (v) => v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) { provider.modalSelectItemCategory(null); return; }
                          final id = provider.modalItemCategories?.firstWhere(
                            (c) => '${c.name} (${c.code})' == value,
                            orElse: () => provider.modalItemCategories!.first,
                          ).uuid;
                          provider.modalSelectItemCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: provider.modalItemCategoryId != null,
                        isRequired: true,
                        isLoading: provider.modalUtilsStatus == BudgetItemsFromHeaderStatus.loading && provider.modalItemSubCategories == null,
                        label: 'Item Sub-Category',
                        icon: Icons.subdirectory_arrow_right_rounded,
                        defaultValue: 'Select Sub-Category',
                        values: provider.modalItemSubCategories?.map((e) => e.name).toList(),
                        selectedValue: provider.modalSelectedItemSubCategory?.name,
                        validator: (v) => v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) { provider.modalSelectItemSubCategory(null); return; }
                          final id = provider.modalItemSubCategories?.firstWhere(
                            (c) => c.name == value,
                            orElse: () => provider.modalItemSubCategories!.first,
                          ).uuid;
                          provider.modalSelectItemSubCategory(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: provider.modalItemSubCategoryId != null,
                        isRequired: true,
                        isLoading: provider.modalUtilsStatus == BudgetItemsFromHeaderStatus.loading && provider.modalBoqItemsList == null,
                        label: 'Item',
                        icon: Icons.inventory_2_outlined,
                        defaultValue: 'Select Item',
                        values: provider.modalBoqItemsList?.map((e) => '${e.name} (${e.sku})').toList(),
                        selectedValue: provider.modalSelectedBoqItemDetail != null
                            ? '${provider.modalSelectedBoqItemDetail!.name} (${provider.modalSelectedBoqItemDetail!.sku})'
                            : null,
                        validator: (v) => v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) { provider.modalSelectItem(null); return; }
                          final id = provider.modalBoqItemsList?.firstWhere(
                            (i) => '${i.name} (${i.sku})' == value,
                            orElse: () => provider.modalBoqItemsList!.first,
                          ).uuid;
                          provider.modalSelectItem(id);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading: provider.modalUtilsStatus == BudgetItemsFromHeaderStatus.loading && provider.modalItemTypes == null,
                        label: 'BOQ Item Type',
                        icon: Icons.label_outline_rounded,
                        defaultValue: 'Select BOQ Item Type',
                        values: provider.modalItemTypes?.map((e) => e.name).toList(),
                        selectedValue: _selectedItemTypeKey != null
                            ? provider.modalItemTypes?.firstWhere(
                                (t) => t.key == _selectedItemTypeKey,
                                orElse: () => provider.modalItemTypes!.first,
                              ).name
                            : null,
                        validator: (v) => v == null ? 'This field is required' : null,
                        onChanged: (value) {
                          if (value == null) { setState(() => _selectedItemTypeKey = null); return; }
                          final key = provider.modalItemTypes?.firstWhere(
                            (t) => t.name == value,
                            orElse: () => provider.modalItemTypes!.first,
                          ).key;
                          setState(() => _selectedItemTypeKey = key);
                        },
                      ),
                      const SizedBox(height: 12),
                      SearchFilterDropdown(
                        isDense: false,
                        enabled: !_isView,
                        isRequired: true,
                        isLoading: provider.editingDetailStatus == BudgetItemsFromHeaderStatus.loading && _isEdit,
                        label: 'Unit',
                        icon: Icons.straighten_outlined,
                        defaultValue: 'Select Unit',
                        values: provider.modalUnits?.map((e) => '${e.name} (${e.symbol})').toList(),
                        selectedValue: _selectedUnitId != null
                            ? provider.modalUnits
                                ?.where((u) => u.uuid == _selectedUnitId)
                                .map((u) => '${u.name} (${u.symbol})')
                                .firstOrNull
                            : (_isEdit && provider.editingDetail != null)
                                ? '${provider.editingDetail!.unit.name} (${provider.editingDetail!.unit.symbol})'
                                : null,
                        validator: (v) {
                          if (v == null && _selectedUnitId == null && !(_isEdit && provider.editingDetail != null)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          if (value == null) { setState(() => _selectedUnitId = null); return; }
                          final id = provider.modalUnits?.firstWhere(
                            (u) => '${u.name} (${u.symbol})' == value,
                            orElse: () => provider.modalUnits!.first,
                          ).uuid;
                          setState(() => _selectedUnitId = id);
                        },
                      ),
                      const SizedBox(height: 12),
                      textFormField(
                        context: context,
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedQtyController,
                        label: 'Planned Quantity',
                        hint: 'e.g. 10',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'This field is required' : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),
                      const SizedBox(height: 12),
                      textFormField(
                        context: context,
                        autoValidateMode: AutovalidateMode.onUserInteraction,
                        controller: _plannedRateController,
                        label: 'Planned Rate',
                        hint: 'e.g. 8.00',
                        isRequired: true,
                        textInputType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        maxLines: 1,
                        onChanged: (_) => _recalcCost(),
                      ),
                      const SizedBox(height: 12),
                      ReadOnlyField(label: 'Planned Cost', value: _plannedCost.toStringAsFixed(2)),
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

  String _formatItemType(String key) =>
      key.split('_').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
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
