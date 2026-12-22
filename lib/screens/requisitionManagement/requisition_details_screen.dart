import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_details_provider.dart';
import 'package:nexora/providers/requisitionManagementProviders/requisition_list_provider.dart';
import 'package:nexora/screens/requisitionManagement/requisition_list_screen.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/color_resolver.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:nexora/widgets/general/custom_sliver_app_bar.dart';
import 'package:nexora/widgets/general/details_app_bar_actions.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:nexora/widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'package:nexora/widgets/sections/signatory_details_section.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/requisitionManagement/requisition_list_models.dart';
import '../../routes/app_routes.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/general/show_toast_message.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../utils/color_utils.dart';
import '../../widgets/filters/searchable_dropdown.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../utils/date_formats.dart';

class RequisitionDetailsScreen extends StatefulWidget {
  final String requisitionId;
  const RequisitionDetailsScreen({super.key, required this.requisitionId});

  @override
  State<RequisitionDetailsScreen> createState() =>
      _RequisitionDetailsScreenState();
}

class _RequisitionDetailsScreenState extends State<RequisitionDetailsScreen> {
  final TextEditingController _lineItemsSearchController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
    });
  }

  @override
  void dispose() {
    _lineItemsSearchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final provider = context.read<RequisitionDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context);
    if (!mounted) return;
    await Future.wait([
      provider.fetchRequisitionById(widget.requisitionId),
      provider.fetchLineItems(widget.requisitionId),
    ]);
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'N/A';
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return 'N/A';
    return dateFormat('MMM dd, yyyy').format(dt.toLocal());
  }

  void _openAuditHistoryModal(BuildContext context) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<RequisitionDetailsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () =>
                provider.fetchAuditHistory(widget.requisitionId),
            title: 'Requisition History',
            moduleHeaderWidget: _historyHeader(
              context,
              provider.historyData?.moduleData,
            ),
            data: provider.historyData,
            status: provider.historyStatus,
            error: provider.historyError,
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

  void _openEditModal(
    BuildContext context,
    RequisitionDetailModel details,
  ) async {
    final provider = context.read<RequisitionDetailsProvider>();
    final listProvider = context.read<RequisitionListProvider>();

    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => RequisitionFormModal(
        isEdit: true,
        initialData: details,
        fetchUtils: ({String? projectCode}) => listProvider.fetchUtilsForModal(
          companyId: details.companyId,
          projectCode: projectCode,
        ),
      ),
    );

    if (result == null || !context.mounted) return;
    await provider.updateRequisition(details.id, result);
    if (!context.mounted) return;
    if (provider.actionStatus == DataUiStatus.loaded) {
      CustomToast.showToast(
        'Requisition updated successfully',
        type: ToastType.success,
      );
      unawaited(_refresh());
    } else if (provider.actionStatus == DataUiStatus.error) {
      CustomToast.showToast(
        provider.actionError ?? 'Failed to update requisition',
        type: ToastType.error,
      );
    }
  }

  void _openLineItemModal(
    BuildContext context, {
    RequisitionLineItemModel? item,
  }) async {
    final details = context
        .read<RequisitionDetailsProvider>()
        .requisitionDetails;
    if (details == null) return;

    await showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => RequisitionLineItemModal(
        requisitionId: details.id,
        companyId: details.companyId,
        projectCode: details.projectCode,
        initialItem: item,
      ),
    );
    unawaited(_refresh());
  }

  Future<void> _deleteRequisition(
    BuildContext dialogContext,
    RequisitionDetailModel details,
  ) async {
    Navigator.pop(dialogContext);
    final provider = context.read<RequisitionDetailsProvider>();
    await provider.deleteRequisition(details.id);
    if (!mounted || provider.actionStatus != DataUiStatus.loaded) return;
    await context.read<RequisitionListProvider>().fetchRequisitions(
      silent: true,
    );
    if (!mounted) return;
    AppRoutes.navigatorKey.currentState?.pop();
  }

  Future<void> _submitRequisition(
    BuildContext dialogContext,
    RequisitionDetailModel details,
  ) async {
    Navigator.pop(dialogContext);
    final provider = context.read<RequisitionDetailsProvider>();
    await provider.submitRequisition(details.id);
    if (!mounted || provider.actionStatus != DataUiStatus.loaded) return;
    await _refresh();
  }

  void _openExportOptionsModal(BuildContext context) {
    final provider = context.read<RequisitionDetailsProvider>();
    final details = provider.requisitionDetails;
    if (details == null) return;

    Widget exportButton({
      required String title,
      required IconData icon,
      required Function()? onPressed,
    }) {
      return Container(
        decoration: ShapeDecoration(
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          color: Colors.blueGrey.withAlpha(60),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(icon, size: 32),
                const SizedBox(height: 8),
                Text(title, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
    }

    showAppSheet(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (modalContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export Requisition',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Row(
                spacing: 12,
                children: [
                  if (provider.hasExportPermission) ...[
                    Expanded(
                      child: exportButton(
                        title: 'PDF',
                        icon: Icons.picture_as_pdf_rounded,
                        onPressed: () {
                          Navigator.pop(modalContext);
                          _exportRequisitionPdf(details);
                        },
                      ),
                    ),
                  ],

                  if (provider.hasExcelExportPermission) ...[
                    Expanded(
                      child: exportButton(
                        title: 'Excel',
                        icon: Icons.table_chart_rounded,
                        onPressed: () {
                          Navigator.pop(modalContext);
                          _exportRequisitionExcel(details);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportRequisitionPdf(RequisitionDetailModel details) async {
    final result = await context
        .read<RequisitionDetailsProvider>()
        .exportRequisitionPdf(
          requisitionId: details.id,
          requisitionNumber: details.requisitionNumber,
        );
    if (result != null) {
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    }
  }

  Future<void> _exportRequisitionExcel(RequisitionDetailModel details) async {
    final result = await context
        .read<RequisitionDetailsProvider>()
        .exportRequisitionExcel(
          requisitionId: details.id,
          requisitionNumber: details.requisitionNumber,
        );
    if (result != null) {
      CustomToast.showToast(
        'Exported: ${result.fileName}',
        type: ToastType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    final details = provider.requisitionDetails;
    final hasSignatories =
        details != null && details.signatoryDetails.isNotEmpty;

    return PopScope(
      child: Scaffold(
        body: DefaultTabController(
          length: 2,
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: () {
                    AppRoutes.navigatorKey.currentState?.pop();
                  },
                ),
                title: 'Requisition Details',
                subtitle: details?.requisitionNumber,
                appBarBottomWidget: const PreferredSize(
                  preferredSize: Size.fromHeight(kToolbarHeight - 14),
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      TabHeader(
                        title: "Requisition Details",
                        icon: Icons.info_outline_rounded,
                      ),
                      TabHeader(title: "Line Items", icon: Icons.list_rounded),
                    ],
                  ),
                ),
                actions: buildDetailsAppBarActions(
                  signatories: hasSignatories
                      ? DetailsBarAction(
                          label: 'Signatories',
                          icon: Icons.groups_rounded,
                          onPressed: () => showSignatoryModal(
                            context,
                            _signatoriesSection(provider, details),
                          ),
                        )
                      : null,
                  actions: [
                    if (provider.hasExportPermission ||
                        provider.hasExcelExportPermission)
                      DetailsBarAction(
                        label: 'Export',
                        icon: Icons.file_download_rounded,
                        onPressed: () => _openExportOptionsModal(context),
                      ),
                    if (provider.hasSubmitPermission &&
                        details?.canSubmit == true)
                      DetailsBarAction(
                        label: 'Submit Requisition',
                        icon: Icons.send_rounded,
                        color: Colors.green,
                        onPressed: () => showAppDialog(
                          context: context,
                          builder: (context) => ActionConfirmationDialog(
                            icon: Icons.check_circle_outline_rounded,
                            primaryColor: Colors.green,
                            title: 'Submit Requisition',
                            subtitle:
                                'Are you sure you want to submit this requisition?',
                            content: Text(
                              details?.requisitionNumber ?? 'N/A',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            isContentBoxed: true,
                            isIrreversible: true,
                            onConfirm: details == null
                                ? null
                                : () => _submitRequisition(context, details),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            body: TabBarView(
              children: [
                _buildDetailsTab(provider),
                _buildLineItemsTab(provider),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsTab(RequisitionDetailsProvider provider) {
    if (provider.detailsStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 5, itemHeight: 100);
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return Center(
        child: Text(provider.detailsError ?? 'Failed to load details'),
      );
    }
    final details = provider.requisitionDetails;
    if (details == null) return const Center(child: Text('No details found'));

    final currencyFormat = NumberFormat.decimalPatternDigits(decimalDigits: 2);

    return Scaffold(
      floatingActionButton: ExpandableFab(
        children: [
          if (provider.hasAuditViewPermission) ...[
            ActionButton(
              onPressed: () => _openAuditHistoryModal(context),
              icon: Icons.history_rounded,
              color: AppTheme.secondaryColor,
              tooltip: 'Audit History',
            ),
          ],

          if (provider.hasDeletePermission && details.canDelete) ...[
            ActionButton(
              tooltip: 'Delete Requisition',
              icon: Icons.delete_rounded,
              color: AppTheme.dangerColor,
              onPressed: () => showAppDialog(
                context: context,
                builder: (context) => DeleteDialog(
                  title: 'Delete Requisition',
                  subtitle: 'Are you sure you want to delete this requisition?',
                  content: Text(
                    details.requisitionNumber,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  isIrreversible: true,
                  onDelete: () => _deleteRequisition(context, details),
                ),
              ),
            ),
          ],

          if (provider.hasEditPermission && details.canEdit) ...[
            ActionButton(
              onPressed: () => _openEditModal(context, details),
              icon: Icons.edit_rounded,
              color: AppTheme.primaryColor,
              tooltip: 'Edit Requisition',
            ),
          ],
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: CustomScrollView(
          slivers: [
            SliverList.list(
              children: [
                _buildInfoCard(context, [
                  _infoRow('Requisition No:', details.requisitionNumber),
                  _infoRowWidget(
                    'Status:',
                    SolidColorChip(
                      label: details.statusDisplay,
                      fontSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      color: ColorResolver.requisitionStatusColor(
                        details.requisitionStatus,
                      ),
                    ),
                  ),
                  _infoRowWidget(
                    'Priority:',
                    SolidColorChip(
                      label: details.priorityDisplay,
                      fontSize: Theme.of(
                        context,
                      ).textTheme.labelLarge?.fontSize,
                      color: ColorResolver.requisitionPriorityColor(
                        details.priority,
                      ),
                    ),
                  ),
                  _infoRow(
                    'Total Amount:',
                    '৳ ${currencyFormat.format(double.tryParse(details.totalAmount) ?? 0)}',
                  ),
                  _infoRow(
                    'Number of Items:',
                    details.lineItemCount.toString(),
                  ),
                  _infoRow('Total Quantity:', details.totalQuantity.toString()),
                ]),
                const SizedBox(height: 12),
                _buildInfoCard(context, [
                  _infoRow(
                    'Project:',
                    '${details.projectName} (${details.projectCode})',
                  ),
                  _infoRow('Cost Center:', details.costCenterName ?? 'N/A'),
                  _infoRow(
                    'From Store:',
                    '${details.fromStoreName} (${details.fromStoreCode})',
                  ),
                  _infoRow(
                    'To Store:',
                    '${details.toStoreName} (${details.toStoreCode})',
                  ),
                ]),
                const SizedBox(height: 12),
                _buildInfoCard(context, [
                  _infoRow(
                    'Requested By:',
                    "${details.requestedByName} (${details.requestedById})",
                  ),
                  _infoRow('Required By:', _formatDate(details.requiredByDate)),
                  _infoRow(
                    'Expected Delivery:',
                    _formatDate(details.expectedDeliveryDate),
                  ),
                ]),
                const SizedBox(height: 12),
                _buildInfoCard(context, [
                  _infoRow(
                    'Created By:',
                    "${details.createdByName} (${details.createdById})",
                  ),
                  if (details.submittedByName != null) ...[
                    _infoRow(
                      'Submitted By:',
                      "${details.submittedByName} (${details.submittedBy ?? 'N/A'})",
                    ),
                  ],

                  if (details.lastUpdatedByName != null) ...[
                    _infoRow(
                      'Last Updated By:',
                      "${details.lastUpdatedByName} (${details.lastUpdatedBy ?? 'N/A'})",
                    ),
                  ],
                ]),
                const SizedBox(height: 12),
                _buildInfoCard(context, [
                  _infoRow('Description:', details.description ?? 'N/A'),
                  _infoRow('Remarks:', details.remarks ?? 'N/A'),
                ]),
                const SizedBox(height: 80), // Space for FAB
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, List<Widget> children) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: children,
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return TitleValueText(
      title: label,
      value: value,
      style: Theme.of(context).textTheme.labelLarge,
    );
  }

  Widget _infoRowWidget(String label, Widget widget) {
    return TitleValueText(
      title: label,
      widgetValue: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: widget,
      ),
      style: Theme.of(context).textTheme.labelLarge,
    );
  }

  Widget _buildLineItemsTab(RequisitionDetailsProvider provider) {
    if (provider.linesStatus == DataUiStatus.loading) {
      return const GenericSkeletonLoader(itemCount: 5, itemHeight: 80);
    }
    if (provider.linesStatus == DataUiStatus.error) {
      return Center(
        child: Text(provider.linesError ?? 'Failed to load line items'),
      );
    }
    final lineItemsData = provider.lineItemsData;
    if (lineItemsData == null || lineItemsData.lineItems.isEmpty) {
      return const Center(child: Text('No line items found'));
    }

    final details = provider.requisitionDetails;
    final filteredItems = lineItemsData.lineItems.where((item) {
      final query = _lineItemsSearchController.text.toLowerCase();
      return item.itemName.toLowerCase().contains(query) ||
          item.itemSku.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      floatingActionButton:
          provider.hasEditPermission && (details?.canEdit ?? false)
          ? FloatingActionButton(
              onPressed: () => _openLineItemModal(context),
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: SliverToBoxAdapter(
              child: CustomTextFormField(
                controller: _lineItemsSearchController,
                hint: 'Search line items...',
                prefixIcon: const Icon(Icons.search_rounded),
                onChanged: (v) => setState(() {}),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: filteredItems.length,
            itemBuilder: (context, index) {
              final item = filteredItems[index];
              return RequisitionLineItemCard(
                hasEditPermission: provider.hasEditPermission,
                hasDeletePermission: provider.hasDeletePermission,
                hasAuditViewPermission: provider.hasAuditViewPermission,
                // openEditModal: () => _openEditModal(context, details!),
                openDeleteModal: () => _openDeleteModal(context, item),
                openAuditHistoryModal: () =>
                    _openLineAuditHistoryModal(context, item.id),
                item: item,
              );
            },
          ),
        ],
      ),
    );
  }

  _openDeleteModal(BuildContext context, RequisitionLineItemModel item) async {
    final provider = context.read<RequisitionDetailsProvider>();

    await showAppDialog(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Remove Line Item',
        subtitle:
            'Are you sure you want to remove this line item from the requisition?',
        content: Text(
          item.itemName,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () {
          provider.deleteLineItem(item.id, item.requisitionId);
          if (context.mounted) Navigator.pop(context);
        },
      ),
    );
  }

  _openLineAuditHistoryModal(BuildContext context, String lineId) {
    showAppSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) => Consumer<RequisitionDetailsProvider>(
        builder: (context, provider, _) {
          return AuditHistoryByIdModal(
            fetchAuditHistory: () => provider.fetchLineAuditHistory(lineId),
            title: 'Requisition History',
            moduleHeaderWidget: _lineHistoryHeader(
              context,
              provider.lineHistoryData?.moduleData,
            ),
            data: provider.lineHistoryData,
            status: provider.lineHistoryStatus,
            error: provider.lineHistoryError,
          );
        },
      ),
    );
  }

  Widget _lineHistoryHeader(
    BuildContext context,
    RequisitionLineHistoryByIdData? data,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (data != null) ...[
          GenericChip(label: data.requisitionNo, color: Colors.grey),
          Text(
            data.itemName,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
        ],
      ],
    );
  }

  SignatoryDetailsSection _signatoriesSection(
    RequisitionDetailsProvider provider,
    RequisitionDetailModel details,
  ) {
    return SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.requisition,
      taskObjectId: details.id,
      title: 'Requisition Signatories',
      signatories: details.signatoryDetails,
      history: details.signatoryHistory,
      refreshData: _refresh,
    );
  }
}

class RequisitionLineItemCard extends StatefulWidget {
  final bool hasEditPermission;
  final bool hasDeletePermission;
  final bool hasAuditViewPermission;
  final VoidCallback? openEditModal;
  final VoidCallback? openDeleteModal;
  final VoidCallback? openAuditHistoryModal;
  final RequisitionLineItemModel item;

  const RequisitionLineItemCard({
    super.key,
    required this.hasEditPermission,
    required this.hasDeletePermission,
    required this.hasAuditViewPermission,
    this.openEditModal,
    this.openDeleteModal,
    this.openAuditHistoryModal,
    required this.item,
  });

  @override
  State<RequisitionLineItemCard> createState() =>
      _RequisitionLineItemCardState();
}

class _RequisitionLineItemCardState extends State<RequisitionLineItemCard> {
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final canEdit = widget.hasEditPermission && widget.openEditModal != null;
    final canDelete =
        widget.hasDeletePermission && widget.openDeleteModal != null;
    final canViewAudit =
        widget.hasAuditViewPermission && widget.openAuditHistoryModal != null;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
        child: Column(
          spacing: 4,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            GenericChip(
                              label: item.itemTypeDisplay,
                              color: Colors.grey,
                            ),
                            Text(
                              item.itemName,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium?.color,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${item.itemSubCategory} - ${item.itemCategory}",
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ),

                if (canEdit || canDelete || canViewAudit) ...[
                  PopupMenuButton(
                    padding: EdgeInsets.zero,
                    itemBuilder: (context) => [
                      if (canEdit) ...[
                        PopupMenuItem(
                          onTap: widget.openEditModal,
                          child: const Text('Edit'),
                        ),
                      ],
                      if (canDelete) ...[
                        PopupMenuItem(
                          onTap: widget.openDeleteModal,
                          child: const Text('Delete'),
                        ),
                      ],
                      if (canViewAudit) ...[
                        PopupMenuItem(
                          onTap: widget.openAuditHistoryModal,
                          child: const Text('Audit History'),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(8),
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                color: Colors.blueGrey.withAlpha(30),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Wrap(
                    spacing: 24,
                    runSpacing: 4,
                    children: [
                      TitleValueText(
                        title: 'Req. Qty:',
                        value: item.requisitionQuantity,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Unit:',
                        value: '${item.unitName} (${item.unitSymbol})',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Unit Price:',
                        value: item.unitPrice,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Total:',
                        value: item.lineTotal,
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
    );
  }
}

class RequisitionLineItemModal extends StatefulWidget {
  final String requisitionId;
  final String companyId;
  final String projectCode;
  final RequisitionLineItemModel? initialItem;

  const RequisitionLineItemModal({
    super.key,
    required this.requisitionId,
    required this.companyId,
    required this.projectCode,
    this.initialItem,
  });

  @override
  State<RequisitionLineItemModal> createState() =>
      _RequisitionLineItemModalState();
}

class _RequisitionLineItemModalState extends State<RequisitionLineItemModal> {
  final _formKey = GlobalKey<FormState>();

  final _quantityController = TextEditingController();
  final _unitPriceController = TextEditingController();
  final _remarksController = TextEditingController();
  final _specificationController = TextEditingController();

  final _projectWorkSearchController = TextEditingController();
  final _boqHeaderSearchController = TextEditingController();
  final _boqLineSearchController = TextEditingController();
  final _itemSearchController = TextEditingController();

  String? _selectedProjectWorkId;
  String? _selectedBoqHeaderId;
  String? _selectedBoqLineId;
  String? _selectedItemId;
  String? _selectedItemType;

  RequisitionInfoUtils? _utils;
  bool _loadingUtils = false;

  @override
  void dispose() {
    for (final controller in [
      _quantityController,
      _unitPriceController,
      _remarksController,
      _specificationController,
      _projectWorkSearchController,
      _boqHeaderSearchController,
      _boqLineSearchController,
      _itemSearchController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialItem != null) {
      final item = widget.initialItem!;
      _quantityController.text = item.requisitionQuantity;
      _unitPriceController.text = item.unitPrice;
      _remarksController.text = item.requisitionRemarks;
      _specificationController.text = item.specification;
      _selectedProjectWorkId = item.projectWork;
      _selectedItemId = item.itemId;
      _selectedItemType = item.requisitionItemType;
    }
    _loadUtils();
  }

  Future<void> _loadUtils() async {
    setState(() => _loadingUtils = true);
    try {
      final listProvider = context.read<RequisitionListProvider>();
      _utils = await listProvider.fetchUtilsForModal(
        companyId: widget.companyId,
        projectCode: widget.projectCode,
      );
      if (mounted && widget.initialItem != null) {
        await _onProjectWorkChanged(_selectedProjectWorkId);
      }
    } finally {
      if (mounted) setState(() => _loadingUtils = false);
    }
  }

  Future<void> _onProjectWorkChanged(String? val) async {
    setState(() {
      _selectedProjectWorkId = val;
      _selectedBoqHeaderId = null;
      _selectedBoqLineId = null;
      _selectedItemId = null;
    });
    if (val != null) {
      await context.read<RequisitionDetailsProvider>().fetchBoqHeaders(
        projectWorkId: val,
        companyId: widget.companyId,
      );
    }
  }

  Future<void> _onBoqHeaderChanged(String? val) async {
    setState(() {
      _selectedBoqHeaderId = val;
      _selectedBoqLineId = null;
      _selectedItemId = null;
    });
    if (val != null) {
      await context.read<RequisitionDetailsProvider>().fetchBoqLineItems(
        boqHeaderId: val,
        companyId: widget.companyId,
      );
    }
  }

  Future<void> _onBoqLineChanged(String? val) async {
    setState(() {
      _selectedBoqLineId = val;
      _selectedItemId = null;
    });
    if (val != null && _selectedItemType != null) {
      await context.read<RequisitionDetailsProvider>().fetchItemsByType(
        itemType: _selectedItemType!,
        projectCode: widget.projectCode,
        boqHeaderLineItem: val,
        companyId: widget.companyId,
      );
    }
  }

  void _onItemTypeChanged(String? val) {
    setState(() {
      _selectedItemType = val;
      _selectedItemId = null;
    });
    if (_selectedBoqLineId != null && val != null) {
      context.read<RequisitionDetailsProvider>().fetchItemsByType(
        itemType: val,
        projectCode: widget.projectCode,
        boqHeaderLineItem: _selectedBoqLineId!,
        companyId: widget.companyId,
      );
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedItemId == null) {
      CustomToast.showToast('Please select an item', type: ToastType.warning);
      return;
    }

    final payload = {
      'requisition_item_type': _selectedItemType,
      'project_work': _selectedProjectWorkId,
      'item': _selectedItemId,
      'requisition_quantity': _quantityController.text,
      'unit_price': _unitPriceController.text,
      'requisition_remarks': _remarksController.text,
      'specification': _specificationController.text,
      'boq_header': _selectedBoqHeaderId,
      'boq_header_line_item': _selectedBoqLineId,
    };

    final provider = context.read<RequisitionDetailsProvider>();
    if (widget.initialItem != null) {
      await provider.updateLineItem(
        widget.initialItem!.id,
        widget.requisitionId,
        payload,
      );
    } else {
      await provider.addLineItem(widget.requisitionId, payload);
    }

    if (mounted && provider.actionStatus == DataUiStatus.loaded) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    final projectWorks = _utils?.projectWorks ?? [];
    final boqHeaders = provider.boqHeaders;
    final boqLines = provider.boqLineItems;
    final items = provider.itemsByType;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              ModalHeaderSliverAppBar(
                icon: widget.initialItem != null
                    ? Icons.edit_note_rounded
                    : Icons.add_circle_outline_rounded,
                title: widget.initialItem != null
                    ? 'Edit Line Item'
                    : 'Add Line Item',
                onClose: () => Navigator.pop(context),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                sliver: SliverList.list(
                  children: [
                    SearchableDropdown(
                      label: 'Project Work',
                      isRequired: true,
                      isLoading: _loadingUtils,
                      values: projectWorks.map((e) => e.name).toList(),
                      defaultValue: 'Select Project Work',
                      selectedValue: projectWorks
                          .where((e) => e.id == _selectedProjectWorkId)
                          .map((e) => e.name)
                          .firstOrNull,
                      searchController: _projectWorkSearchController,
                      onChanged: (val) {
                        final match = projectWorks
                            .where((e) => e.name == val)
                            .firstOrNull;
                        _onProjectWorkChanged(match?.id);
                      },
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      label: 'BOQ Header',
                      enabled: _selectedProjectWorkId != null,
                      isLoading:
                          provider.boqHeadersStatus == DataUiStatus.loading,
                      values: boqHeaders
                          .map((e) => e['title'].toString())
                          .toList(),
                      defaultValue: 'Select BOQ Header',
                      selectedValue: boqHeaders
                          .where(
                            (e) => e['id'].toString() == _selectedBoqHeaderId,
                          )
                          .map((e) => e['title'].toString())
                          .firstOrNull,
                      searchController: _boqHeaderSearchController,
                      onChanged: (val) {
                        final match = boqHeaders
                            .where((e) => e['title'] == val)
                            .firstOrNull;
                        _onBoqHeaderChanged(match?['id']?.toString());
                      },
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      label: 'BOQ Line Item',
                      enabled: _selectedBoqHeaderId != null,
                      isLoading:
                          provider.boqLineItemsStatus == DataUiStatus.loading,
                      values: boqLines
                          .map((e) => e['item_name'].toString())
                          .toList(),
                      defaultValue: 'Select BOQ Line Item',
                      selectedValue: boqLines
                          .where(
                            (e) => e['id'].toString() == _selectedBoqLineId,
                          )
                          .map((e) => e['item_name'].toString())
                          .firstOrNull,
                      searchController: _boqLineSearchController,
                      onChanged: (val) {
                        final match = boqLines
                            .where((e) => e['item_name'] == val)
                            .firstOrNull;
                        _onBoqLineChanged(match?['id']?.toString());
                      },
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      label: 'Item Type',
                      isRequired: true,
                      values: const ['Stock', 'Consumable', 'Service', 'Tool'],
                      defaultValue: 'Select Item Type',
                      selectedValue: _selectedItemType,
                      onChanged: _onItemTypeChanged,
                    ),
                    const SizedBox(height: 16),
                    SearchableDropdown(
                      label: 'Item',
                      isRequired: true,
                      enabled:
                          _selectedBoqLineId != null &&
                          _selectedItemType != null,
                      isLoading:
                          provider.itemsByTypeStatus == DataUiStatus.loading,
                      values: items
                          .map((e) => '${e['name']} (${e['sku']})')
                          .toList(),
                      defaultValue: 'Select Item',
                      selectedValue: items
                          .where((e) => e['id'].toString() == _selectedItemId)
                          .map((e) => '${e['name']} (${e['sku']})')
                          .firstOrNull,
                      searchController: _itemSearchController,
                      onChanged: (val) {
                        final match = items
                            .where((e) => '${e['name']} (${e['sku']})' == val)
                            .firstOrNull;
                        setState(
                          () => _selectedItemId = match?['id']?.toString(),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextFormField(
                            controller: _quantityController,
                            label: 'Quantity',
                            isRequired: true,
                            textInputType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: CustomTextFormField(
                            controller: _unitPriceController,
                            label: 'Unit Price',
                            isRequired: true,
                            textInputType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _specificationController,
                      label: 'Specification',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    CustomTextFormField(
                      controller: _remarksController,
                      label: 'Remarks',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: provider.actionStatus == DataUiStatus.loading
                          ? null
                          : _save,
                      icon: provider.actionStatus == DataUiStatus.loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              widget.initialItem != null
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.save_rounded,
                            ),
                      label: Text(
                        widget.initialItem != null ? 'Update Item' : 'Add Item',
                      ),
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
