import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/modals/accounting/audit_history_by_id_modal.dart';
import 'package:nexora/modals/accounting/audit_history_modal.dart';
import 'package:nexora/providers/projectManagementProviders/boq_header_line_items_provider.dart';
import 'package:nexora/repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import 'package:nexora/screens/projectManagement/boq_management_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/filters/search_filter_dropdown.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:nexora/widgets/general/pagination_navigation_widget.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/accounting_configuration_skeleton_loaders.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../models/permission_models.dart';
import '../../routes/app_routes.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_cards.dart';

class BoqHeaderLineItemsScreen extends StatefulWidget {
  final int boqHeaderId;
  final String boqHeaderCode;
  final String companyId;

  const BoqHeaderLineItemsScreen({
    super.key,
    required this.boqHeaderId,
    required this.boqHeaderCode,
    required this.companyId,
  });

  @override
  State<BoqHeaderLineItemsScreen> createState() => _BoqHeaderLineItemsScreenState();
}

class _BoqHeaderLineItemsScreenState extends State<BoqHeaderLineItemsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _jumpController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BoqHeaderLineItemsProvider>().initialize(
            boqHeaderId: widget.boqHeaderId,
            boqHeaderCode: widget.boqHeaderCode,
            companyId: widget.companyId,
            context: context,
          );
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _jumpController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final provider = context.read<BoqHeaderLineItemsProvider>();
    await provider.initialize(
      boqHeaderId: widget.boqHeaderId,
      boqHeaderCode: widget.boqHeaderCode,
      companyId: widget.companyId,
      context: context,
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      context.read<BoqHeaderLineItemsProvider>().handleSearch(value);
    });
    setState(() {});
  }

  void _clearSearch() {
    _searchController.clear();
    _searchDebounce?.cancel();
    setState(() {});
    context.read<BoqHeaderLineItemsProvider>().clearSearch();
  }

  void _openModelHistoryModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => const AuditHistoryModal(
        feature: HistoryFeature.boqItems,
      ),
    );
  }

  void _openHistoryByIdModal(BuildContext context, {required String id}) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => AuditHistoryByIdModal(
        feature: HistoryFeature.boqItems,
        id: id,
      ),
    );
  }

  Future<void> _openHeaderEditModal(BuildContext context) async {
    final provider = context.read<BoqHeaderLineItemsProvider>();
    final detail = provider.headerDetail;
    if (detail == null) return;

    final existingItem = BoqHeaderListItem(
      id: detail.id,
      code: detail.code,
      title: detail.title,
      version: detail.version,
      status: detail.status,
      statusDisplay: detail.statusDisplay,
      projectName: detail.project?.projectName ?? '',
      projectCode: detail.project?.projectCode ?? '',
      projectWorkName: detail.projectWork?.projectWorkName ?? '',
      projectWorkId: detail.projectWork?.projectWorkId ?? '',
      createdAt: detail.createdAt,
      updatedAt: detail.updatedAt,
    );

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => BoqFormModal(
        mode: BoqFormMode.edit,
        companies: const [],
        existingItem: existingItem,
        selectedCompanyId: widget.companyId,
        statuses: provider.headerStatuses,
        initialProjects: const [],
        fetchProjectsForCompany: (_) async => const [],
        fetchProjectWorksForProject: (_, __) async => const [],
        previewCode: ({required Map<String, dynamic> data}) async => null,
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateBoqHeader(data: result);
  }

  Future<void> _openLineItemFormModal(
    BuildContext context, {
    _LineItemFormMode mode = _LineItemFormMode.create,
    BoqLineItemListItem? existing,
  }) async {
    final provider = context.read<BoqHeaderLineItemsProvider>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => _BoqLineItemFormModal(
        mode: mode,
        boqHeaderId: widget.boqHeaderId,
        workBreakdowns: provider.workBreakdowns,
        units: provider.units,
        existingItem: existing,
        fetchDetail: (mode == _LineItemFormMode.view || mode == _LineItemFormMode.edit) &&
                existing != null
            ? () => provider.fetchLineItemById(existing.id)
            : null,
      ),
    );

    if (result == null || !context.mounted) return;

    if (mode == _LineItemFormMode.create) {
      await provider.createLineItem(data: result);
    } else if (mode == _LineItemFormMode.edit && existing != null) {
      await provider.updateLineItem(id: existing.id, data: result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BoqHeaderLineItemsProvider>();

    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          CustomSliverAppBar(
            floating: true,
            pinned: true,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
              onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
            ),
            title: 'BOQ Items',
            subtitle: "Header: ${widget.boqHeaderCode}",
            appBarBottomWidget: PreferredSize(
              preferredSize: const Size.fromHeight(kToolbarHeight + 6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: textFormField(
                  context: context,
                  controller: _searchController,
                  hint: 'Search items...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffix: _searchController.text.isNotEmpty
                      ? IconButton(
                    onPressed: _clearSearch,
                    icon: const Icon(Icons.close_rounded),
                  )
                      : null,
                  onChanged: (v) => _onSearchChanged(v ?? ''),
                  maxLines: 1,
                ),
              ),
            ),
            actions: [
              IconButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) {
                      return _buildHeaderDetailsDialog(provider);
                    }
                  );
                },
                icon: const Icon(Icons.info_outline_rounded),
              ),
            ],
          ),
        ],
        body: Builder(
          builder: (context) {
            final displayedItems = provider.items;
            return Scaffold(
              bottomNavigationBar: displayedItems.isNotEmpty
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
                isLoading: provider.listStatus == BoqLineItemsStatus.loading,
                jumpController: _jumpController,
              )
                  : null,
              floatingActionButton: provider.listStatus == BoqLineItemsStatus.loading
                  ? null
                  : displayedItems.isNotEmpty && provider.listStatus == BoqLineItemsStatus.loaded
                  ? provider.hasCreatePermission || provider.hasAuditViewModelPermission
                  ? ExpandableFab(
                distance: 112,
                children: [
                  if (provider.hasAuditViewModelPermission)
                    ActionButton(
                      onPressed: () => _openModelHistoryModal(context),
                      icon: Icons.history_rounded,
                      color: AppTheme.secondaryColor,
                      tooltip: 'View Items History',
                    ),
                  if (provider.hasCreatePermission)
                    ActionButton(
                      onPressed: () => _openLineItemFormModal(context),
                      icon: Icons.add_rounded,
                      color: AppTheme.primaryColor,
                      tooltip: 'Create BOQ Item',
                    ),
                ],
              )
                  : null
                  : provider.hasCreatePermission
                  ? FloatingActionButton(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                onPressed: () => _openLineItemFormModal(context),
                tooltip: 'Create BOQ Item',
                child: const Icon(Icons.add_rounded),
              )
                  : null,
              body: _buildItemsList(provider, displayedItems),
            );
          }
        ),
      ),
    );
  }

  Widget _buildHeaderDetailsDialog(BoqHeaderLineItemsProvider provider) {
    if (!provider.hasHeaderViewPermission &&
        provider.headerStatus != BoqLineItemsStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.boqManagement,
          PermissionAction.view,
        ),
      );
    }

    if (provider.headerStatus == BoqLineItemsStatus.loading ||
        provider.headerStatus == BoqLineItemsStatus.initial) {
      return const Dialog(child: Center(child: CircularProgressIndicator()));
    }

    if (provider.headerStatus == BoqLineItemsStatus.error) {
      return Dialog(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(provider.headerError ?? 'Failed to load BOQ header'),
          ),
        ),
      );
    }

    final detail = provider.headerDetail;
    if (detail == null) return const SizedBox.shrink();

    final statusColor = _boqStatusColor(detail.status);

    return Dialog(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'BOQ Header Details',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: detail.code,
                    color: AppTheme.secondaryColor.toMaterialColor.shade700,
                  ),
                  SolidColorChip(
                    label: detail.statusDisplay,
                    color: statusColor,
                    labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              
              TitleValueText(title: 'Title:', value: detail.title),
              
              TitleValueText(title: 'Version:', value: detail.version.toString()),
              
              const Divider(height: 16),
              
              if (detail.project != null) ...[
                TitleValueText(
                  title: 'Project:',
                  value: detail.project!.projectName,
                ),
                
                TitleValueText(title: 'Project Code:', value: detail.project!.projectCode),
                
                TitleValueText(title: 'Project Type:', value: detail.project!.projectType),
                
                if (detail.project!.projectValue != null && detail.project!.projectValue != 'None')...[
                  TitleValueText(title: 'Project Value:', value: detail.project!.projectValue!),
                ],
              ],
              
              if (detail.projectWork != null) ...[
                const SizedBox(height: 4),
                
                TitleValueText(
                  title: 'Project Work:',
                  value: detail.projectWork!.projectWorkName,
                ),
                
                TitleValueText(title: 'Work Code:', value: detail.projectWork!.projectWorkId),
                
                TitleValueText(title: 'Work Status:', value: detail.projectWork!.statusDisplay),
                
                if (detail.projectWork!.expectedDeliveryDate != null)...[
                  TitleValueText(
                    title: 'Due Date:',
                    value: DateFormat('dd MMM yyyy').format(
                      DateTime.parse(detail.projectWork!.expectedDeliveryDate!).toLocal(),
                    ),
                  ),
                ],
              ],
              
              const Divider(height: 16),
              
              TitleValueText(
                title: 'Created:',
                value: DateFormat('dd MMM yyyy, hh:mm a').format(
                  DateTime.parse(detail.createdAt).toLocal(),
                ),
              ),
              
              TitleValueText(
                title: 'Updated:',
                value: DateFormat('dd MMM yyyy, hh:mm a').format(
                  DateTime.parse(detail.updatedAt).toLocal(),
                ),
              ),
              
              if (provider.hasHeaderEditPermission) ...[
                const SizedBox(height: 16),
                
                ElevatedButton.icon(
                  onPressed: () => _openHeaderEditModal(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit BOQ Header'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ── Tab 1: BOQ Items ────────────────────────────────────────────────────────

  Widget _buildItemsList(BoqHeaderLineItemsProvider provider, List<BoqLineItemListItem> items,) {
    if (!provider.hasViewPermission && provider.listStatus != BoqLineItemsStatus.loading) {
      return NoPermissionDialog(
        requiredPermission: PermissionCheckRequest(
          PermissionFeature.boqItems,
          PermissionAction.view,
        ),
      );
    }

    if (provider.listStatus == BoqLineItemsStatus.loading ||
        provider.listStatus == BoqLineItemsStatus.initial) {
      return const AccountingConfigSkeletonLoader(itemCount: 6, itemHeight: 80);
    }

    if (provider.listStatus == BoqLineItemsStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(provider.listError ?? 'Failed to load BOQ items'),
        ),
      );
    }

    if (items.isEmpty) {
      final isFiltered = _searchController.text.isNotEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isFiltered ? Icons.search_off_rounded : Icons.list_alt_outlined,
                size: 60,
              ),
              const SizedBox(height: 12),
              Text(
                isFiltered ? 'No Results Found' : 'No BOQ Items Found',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isFiltered
                    ? 'Try adjusting your search.'
                    : 'No items added to this BOQ header yet.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (!isFiltered && provider.hasCreatePermission) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => _openLineItemFormModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Create BOQ Item'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsetsGeometry.only(bottom: 80),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return BoqLineItemTile(
            item: item,
            onView: provider.hasViewPermission
                ? () => _openLineItemFormModal(context, mode: _LineItemFormMode.view, existing: item)
                : null,
            onEdit: provider.hasEditPermission
                ? () => _openLineItemFormModal(context, mode: _LineItemFormMode.edit, existing: item)
                : null,
            onDelete: provider.hasDeletePermission
                ? () => showDialog(
                      context: context,
                      builder: (context) => DeleteDialog(
                        title: 'Delete BOQ Item',
                        subtitle: 'Are you sure you want to delete this BOQ item?',
                        content: Text(
                          '${item.workBreakdownName} (${item.workBreakdownCode})',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        isIrreversible: true,
                        onDelete: () {
                          context.read<BoqHeaderLineItemsProvider>().deleteLineItem(item.id);
                          if (!context.mounted) return;
                          Navigator.pop(context);
                        },
                      ),
                    )
                : null,
            onAuditHistory: provider.hasAuditViewPermission
                ? () => _openHistoryByIdModal(context, id: item.id.toString())
                : null,
          );
        },
      ),
    );
  }

  Color _boqStatusColor(String status) {
    return switch (status.toLowerCase()) {
      'approved' => Colors.green,
      'pending' => Colors.orange,
      'rejected' => AppTheme.dangerColor,
      'draft' => AppTheme.primaryColor,
      _ => Colors.blueGrey,
    };
  }
}

// ─── Line Item List Tile ───────────────────────────────────────────────────────

class BoqLineItemTile extends StatefulWidget {
  final BoqLineItemListItem item;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAuditHistory;

  const BoqLineItemTile({super.key, required this.item, this.onView, this.onEdit, this.onDelete, this.onAuditHistory});

  @override
  State<BoqLineItemTile> createState() => _BoqLineItemTileState();
}

class _BoqLineItemTileState extends State<BoqLineItemTile> {

  final _tileExpansibleController = ExpansibleController();

  @override
  void dispose() {
    _tileExpansibleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
        child: Expansible(
          headerBuilder: (context, animation) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      GenericChip(
                        label: widget.item.code,
                        color: AppTheme.secondaryColor.toMaterialColor.shade700,
                      ),

                      Text(
                        widget.item.description,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Row(
                  children: [
                    IconButton(
                      tooltip: _tileExpansibleController.isExpanded ? 'Collapse' : 'See details',
                      onPressed: () {
                       if ( _tileExpansibleController.isExpanded ) {
                         _tileExpansibleController.collapse();
                       } else {
                         _tileExpansibleController.expand();
                       }
                      },
                      icon: AnimatedRotation(
                        duration: const Duration(milliseconds: 200),
                        turns: _tileExpansibleController.isExpanded ? 0.5 : 0,
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: _tileExpansibleController.isExpanded ? Colors.blue : null,
                        ),
                      )
                    ),

                    if (widget.onView != null || widget.onEdit != null || widget.onDelete != null || widget.onAuditHistory != null)...[
                      PopupMenuButton(
                        padding: EdgeInsets.zero,
                        itemBuilder: (context) {
                          final menuItems = <PopupMenuEntry<dynamic>>[];

                          if (widget.onView != null) {
                            menuItems.add(PopupMenuItem(
                              onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                widget.onView!();
                              }),
                              child: const Text('View Details'),
                            ));
                          }

                          if (widget.onAuditHistory != null) {
                            menuItems.add(PopupMenuItem(
                              onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                widget.onAuditHistory!();
                              }),
                              child: const Text('View Audit History'),
                            ));
                          }

                          if (widget.onEdit != null) {
                            menuItems.add(PopupMenuItem(
                              onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                widget.onEdit!();
                              }),
                              child: const Text('Edit'),
                            ));
                          }

                          if (widget.onDelete != null) {
                            menuItems.add(PopupMenuItem(
                              onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!context.mounted) return;
                                widget.onDelete!();
                              }),
                              child: const Text('Delete'),
                            ));
                          }

                          return menuItems;
                        },
                      )
                    ],
                  ],
                ),

              ],
            );
          },
          bodyBuilder: (context, animation) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 12, bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
                    color: Colors.blueGrey.withAlpha(40),
                  ),
                  child: Column(
                    spacing: 2,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TitleValueText(
                        title: 'Work Type: ',
                        value: widget.item.workType.isNotEmpty ? widget.item.workType : 'N/A',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),

                      TitleValueText(
                        title: 'Work Breakdown: ',
                        value: "${widget.item.workBreakdownName} (${widget.item.workBreakdownCode})",
                        style: Theme.of(context).textTheme.bodySmall,
                      ),

                      Wrap(
                        spacing: 20,
                        runSpacing: 2,
                        children: [

                          TitleValueText(
                            title: 'Unit: ',
                            value: widget.item.unit.isNotEmpty ? widget.item.unit : 'N/A',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),

                          Text('|', style: Theme.of(context).textTheme.bodySmall,),

                          TitleValueText(
                            title: 'Quantity: ',
                            value: widget.item.quantity != null ? widget.item.quantity?.toStringAsFixed(2) : 'N/A',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),

                        ],
                      ),

                      Wrap(
                        spacing: 20,
                        runSpacing: 2,
                        children: [
                          TitleValueText(
                            title: 'Rate: ',
                            value: widget.item.rate != null ? widget.item.rate?.toStringAsFixed(2) : 'N/A',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),

                          Text('|', style: Theme.of(context).textTheme.bodySmall,),

                          TitleValueText(
                            title: 'Estimated Cost: ',
                            value: widget.item.estimatedCost != null ? widget.item.estimatedCost?.toStringAsFixed(2) : 'N/A',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
          expansibleBuilder: (context, header, body, animation) {
            return Column(
              children: [
                header,
                body,
              ],
            );
          },
          controller: _tileExpansibleController,
        ),

      ),
    );
  }
}

// ─── Line Item Form Modal ──────────────────────────────────────────────────────

enum _LineItemFormMode { create, edit, view }

class _BoqLineItemFormModal extends StatefulWidget {
  final _LineItemFormMode mode;
  final int boqHeaderId;
  final List<BoqWorkBreakdownUtils> workBreakdowns;
  final List<BoqLineItemUnit> units;
  final BoqLineItemListItem? existingItem;
  final Future<BoqLineItemDetail?> Function()? fetchDetail;

  const _BoqLineItemFormModal({
    required this.mode,
    required this.boqHeaderId,
    required this.workBreakdowns,
    required this.units,
    this.existingItem,
    this.fetchDetail,
  });

  @override
  State<_BoqLineItemFormModal> createState() => _BoqLineItemFormModalState();
}

class _BoqLineItemFormModalState extends State<_BoqLineItemFormModal> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _estimatedCostController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();

  BoqWorkBreakdownUtils? _selectedWorkBreakdown;
  BoqLineItemUnit? _selectedUnit;

  BoqLineItemDetail? _detail;
  bool _loadingDetail = false;

  bool get _isCreate => widget.mode == _LineItemFormMode.create;
  bool get _isEdit => widget.mode == _LineItemFormMode.edit;
  bool get _isView => widget.mode == _LineItemFormMode.view;

  @override
  void initState() {
    super.initState();
    if (_isEdit || _isView) {
      _loadingDetail = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (widget.fetchDetail == null) {
          if (mounted) setState(() => _loadingDetail = false);
          return;
        }
        final detail = await widget.fetchDetail!();
        if (!mounted) return;
        setState(() {
          _detail = detail;
          _loadingDetail = false;
          if (detail != null) {
            _descriptionController.text = detail.description ?? '';
            _quantityController.text = detail.quantity != null ? detail.quantity!.toStringAsFixed(2) : '';
            _rateController.text = detail.rate != null ? detail.rate!.toStringAsFixed(2) : '';
            _estimatedCostController.text = detail.estimatedCost != null ? detail.estimatedCost!.toStringAsFixed(2) : '';
            _referenceController.text = detail.referenceToClientBoq ?? '';

            if (detail.workBreakdown != null) {
              try {
                _selectedWorkBreakdown = widget.workBreakdowns.firstWhere(
                  (wb) => wb.code == detail.workBreakdown!.code,
                );
              } catch (_) {}
            }

            try {
              _selectedUnit = widget.units.firstWhere(
                    (u) => u.pk == detail.unit,
              );
            } catch (_) {}
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _quantityController.dispose();
    _rateController.dispose();
    _estimatedCostController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  void _updateEstimatedCost() {
    final qty = double.tryParse(_quantityController.text.trim()) ?? 0;
    final rate = double.tryParse(_rateController.text.trim()) ?? 0;
    _estimatedCostController.text = (qty * rate).toStringAsFixed(4);
  }

  bool get _canSubmit {
    if (_isCreate) {
      return _selectedWorkBreakdown != null &&
          _selectedUnit != null &&
          _descriptionController.text.trim().isNotEmpty &&
          _quantityController.text.trim().isNotEmpty &&
          _rateController.text.trim().isNotEmpty;
    }
    if (_isEdit) {
      return _descriptionController.text.trim().isNotEmpty &&
          _quantityController.text.trim().isNotEmpty &&
          _rateController.text.trim().isNotEmpty;
    }
    return false;
  }

  String _modalTitle() => switch (widget.mode) {
        _LineItemFormMode.create => 'Create BOQ Item',
        _LineItemFormMode.edit => 'Edit BOQ Item',
        _LineItemFormMode.view => 'BOQ Item Details',
      };

  IconData _modalIcon() => switch (widget.mode) {
        _LineItemFormMode.create => Icons.add_circle_outline,
        _LineItemFormMode.edit => Icons.edit_outlined,
        _LineItemFormMode.view => Icons.visibility_outlined,
      };

  @override
  Widget build(BuildContext context) {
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
              if (_loadingDetail) ...[
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ] else ...[
                SliverPadding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  sliver: SliverList.list(
                    children: [
                      // Work Breakdown
                      if (_isView && _detail != null) ...[
                        _readOnlyField(
                          label: 'Work Breakdown',
                          value: _detail!.workBreakdown != null
                              ? '${_detail!.workBreakdown!.name} (${_detail!.workBreakdown!.code})'
                              : 'N/A',
                        ),
                      ] else if (_isEdit) ...[
                        SearchFilterDropdown(
                          isDense: false,
                          enabled: false,
                          label: 'Work Breakdown',
                          icon: Icons.category_outlined,
                          defaultValue: _selectedWorkBreakdown != null
                              ? '${_selectedWorkBreakdown!.name} (${_selectedWorkBreakdown!.code})'
                              : (widget.existingItem?.workBreakdownName ?? 'N/A'),
                          selectedValue: null,
                          values: const [],
                          onChanged: (_) {},
                        ),
                      ] else ...[
                        SearchFilterDropdown(
                          isDense: false,
                          label: 'Work Breakdown',
                          isRequired: true,
                          icon: Icons.category_outlined,
                          defaultValue: _selectedWorkBreakdown != null
                              ? '${_selectedWorkBreakdown!.name} (${_selectedWorkBreakdown!.code})'
                              : 'Select Work Breakdown',
                          selectedValue: _selectedWorkBreakdown != null
                              ? '${_selectedWorkBreakdown!.name} (${_selectedWorkBreakdown!.code})'
                              : null,
                          values: widget.workBreakdowns
                              .map((wb) => '${wb.name} (${wb.code})')
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            try {
                              final match = widget.workBreakdowns.firstWhere(
                                (wb) => '${wb.name} (${wb.code})' == value,
                              );
                              setState(() => _selectedWorkBreakdown = match);
                            } catch (_) {}
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Unit
                      if (_isView && _detail != null) ...[
                        _readOnlyField(
                          label: 'Unit',
                          value: _selectedUnit != null
                              ? '${_selectedUnit!.name} (${_selectedUnit!.symbol})'
                              : 'N/A',
                        ),
                      ] else if (_isEdit) ...[
                        SearchFilterDropdown(
                          isDense: false,
                          enabled: false,
                          label: 'Unit',
                          icon: Icons.straighten_outlined,
                          defaultValue: _selectedUnit != null
                              ? '${_selectedUnit!.name} (${_selectedUnit!.symbol})'
                              : 'N/A',
                          selectedValue: null,
                          values: const [],
                          onChanged: (_) {},
                        ),
                      ] else ...[
                        SearchFilterDropdown(
                          isDense: false,
                          label: 'Unit',
                          isRequired: true,
                          icon: Icons.straighten_outlined,
                          defaultValue: _selectedUnit != null
                              ? '${_selectedUnit!.name} (${_selectedUnit!.symbol})'
                              : 'Select Unit',
                          selectedValue: _selectedUnit != null
                              ? '${_selectedUnit!.name} (${_selectedUnit!.symbol})'
                              : null,
                          values: widget.units
                              .map((u) => '${u.name} (${u.symbol})')
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            try {
                              final match = widget.units.firstWhere(
                                (u) => '${u.name} (${u.symbol})' == value,
                              );
                              setState(() => _selectedUnit = match);
                            } catch (_) {}
                          },
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Description
                      textFormField(
                        context: context,
                        controller: _descriptionController,
                        label: 'Description',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter description',
                        onChanged: (_) => setState(() {}),
                        validator: (value) {
                          if (!_isView && (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Quantity
                      textFormField(
                        context: context,
                        controller: _quantityController,
                        label: 'Quantity',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter quantity',
                        textInputType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) {
                          setState(() {});
                          _updateEstimatedCost();
                        },
                        validator: (value) {
                          if (!_isView && (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          if (!_isView && double.tryParse(value?.trim() ?? '') == null) {
                            return 'Must be a valid number';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Rate
                      textFormField(
                        context: context,
                        controller: _rateController,
                        label: 'Rate',
                        enabled: !_isView,
                        isRequired: !_isView,
                        hint: 'Enter rate',
                        textInputType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) {
                          setState(() {});
                          _updateEstimatedCost();
                        },
                        validator: (value) {
                          if (!_isView && (value == null || value.trim().isEmpty)) {
                            return 'This field is required';
                          }
                          if (!_isView && double.tryParse(value?.trim() ?? '') == null) {
                            return 'Must be a valid number';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Estimated Cost (read-only, auto-calculated)
                      textFormField(
                        context: context,
                        controller: _estimatedCostController,
                        label: 'Estimated Cost',
                        enabled: false,
                        hint: 'Auto-calculated',
                      ),

                      const SizedBox(height: 16),

                      // Reference to Client BOQ
                      textFormField(
                        context: context,
                        controller: _referenceController,
                        label: 'Reference to Client BOQ',
                        enabled: !_isView,
                        hint: 'Optional reference',
                        onChanged: (_) => setState(() {}),
                      ),

                      if (_isCreate) ...[
                        const SizedBox(height: 16),
                        const InfoCard(
                          info: 'Work breakdown and unit cannot be changed after creation.',
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_isView)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ElevatedButton.icon(
                          onPressed: !_canSubmit
                              ? null
                              : () {
                                  final ok = _formKey.currentState?.validate() ?? true;
                                  if (!ok) return;
                                  final payload = <String, dynamic>{
                                    if (_isCreate) 'boq_header': widget.boqHeaderId,
                                    if (_isCreate && _selectedWorkBreakdown != null)
                                      'work_breakdown': _selectedWorkBreakdown!.pk,
                                    if (_isCreate && _selectedUnit != null)
                                      'unit': _selectedUnit!.pk,
                                    'description': _descriptionController.text.trim(),
                                    'quantity': double.tryParse(_quantityController.text.trim()) ?? 0,
                                    'rate': double.tryParse(_rateController.text.trim()) ?? 0,
                                    'estimated_cost':
                                        double.tryParse(_estimatedCostController.text.trim()) ?? 0,
                                    if (_referenceController.text.trim().isNotEmpty)
                                      'reference_to_client_BOQ': _referenceController.text.trim(),
                                  };
                                  Navigator.pop(context, payload);
                                },
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_isCreate ? 'Create BOQ Item' : 'Save Changes'),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _readOnlyField({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(isDense: true, enabled: false),
          child: Text(value, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
