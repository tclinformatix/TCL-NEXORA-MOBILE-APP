import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../modals/audit_history_by_id_modal.dart';
import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../providers/requisitionManagementProviders/requisition_details_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/selection_mode_widgets.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../modals/requisition_action_modals.dart';
import '../../procurementManagement/raised_requisition_screen.dart';
import '../modals/requisition_line_form_modal.dart';
import '../requisition_item_history_screen.dart';
import '../utils/requisition_line_card.dart';
import '../utils/requisition_widgets.dart';
import 'requisition_details_common.dart';

/// The requisition's line items: searched, edited, and ticked to put on today's
/// summary or raise for a purchase order.
class RequisitionLinesTab extends StatefulWidget {
  final Future<void> Function() onRefresh;

  const RequisitionLinesTab({super.key, required this.onRefresh});

  @override
  State<RequisitionLinesTab> createState() => _RequisitionLinesTabState();
}

class _RequisitionLinesTabState extends State<RequisitionLinesTab> {
  late final TextEditingController _search;

  RequisitionDetailsProvider get _provider =>
      context.read<RequisitionDetailsProvider>();

  @override
  void initState() {
    super.initState();
    // The query outlives this tab, which is rebuilt each time it is opened.
    _search = TextEditingController(text: _provider.lineQuery);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<bool> _apply(Future<bool> Function() action) =>
      applyToRequisition(context, action);

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openLineForm(
    RequisitionDetail details, [
    RequisitionLine? line,
  ]) {
    final provider = _provider;
    return showRequisitionSheet<void>(
      context,
      RequisitionLineFormModal(
        repository: provider.repository,
        companyId: details.companyId,
        projectCode: details.projectCode,
        line: line,
        onSave: (data) =>
            _apply(() => provider.saveLine(data, lineId: line?.id)),
      ),
    );
  }

  Future<void> _deleteLine(RequisitionLine line) async {
    final provider = _provider;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => DeleteDialog(
        title: 'Remove Line Item',
        subtitle: 'Remove ${line.itemName} from this requisition?',
        isIrreversible: true,
        onDelete: () => Navigator.pop(context, true),
      ),
    );
    if (confirmed == true && mounted) {
      await _apply(() => provider.deleteLine(line.id));
    }
  }

  Future<void> _adjustQuantities() async {
    final provider = _provider;
    final request = await showRequisitionSheet<QuantityAdjustmentRequest>(
      context,
      AdjustQuantitiesModal(lines: provider.lines),
    );
    if (request == null || !mounted) return;
    await _apply(
      () => provider.adjustQuantities(request.quantities, request.reason),
    );
  }

  Future<void> _addToSummary() async {
    final provider = _provider;
    final headerType = await showRequisitionSheet<String>(
      context,
      AddToSummaryModal(
        lines: provider.selectedForSummary,
        fetchHeaderTypes: provider.repository.fetchSummaryHeaderTypes,
      ),
    );
    if (headerType == null || !mounted) return;
    await _apply(() => provider.addSelectedToSummary(headerType));
  }

  Future<void> _raiseForPo(RequisitionDetail details) async {
    final provider = _provider;
    final remarks = await showRaiseForPoDialog(
      context,
      subtitle:
          'Raise ${provider.selectedCount} item(s) of '
          '${details.requisitionNo} for a purchase order.',
    );
    if (remarks == null || !mounted) return;
    final raised = await _apply(() => provider.raiseSelectedForPo(remarks));
    // The web goes on to the raised requisition, which is where the next
    // step (an RFQ or a purchase order) is taken.
    final raisedId = provider.lastRaisedId;
    if (raised && raisedId != null && provider.hasOpenRaisedPermission) {
      await openRaisedRequisition(raisedId);
    }
  }

  void _openLineHistory(RequisitionLine line) {
    final provider = _provider;
    showRequisitionSheet<void>(
      context,
      ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchLineHistory(line.id),
          title: 'Line Item History',
          moduleHeaderWidget: requisitionHistoryHeader(context, line.itemName),
          data: provider.lineHistory,
          status: provider.lineHistoryStatus,
          error: provider.lineHistoryError,
        ),
      ),
    );
  }

  void _openItemHistory(RequisitionDetail details, RequisitionLine line) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RequisitionItemHistoryScreen(
            itemId: line.itemId,
            itemName: line.itemName,
            projectCode: details.projectCode,
          ),
        ),
      );

  void _longPress(RequisitionDetailsProvider provider, RequisitionLine line) {
    if (provider.isLineSelectable(line)) {
      provider.enterSelectionMode(line.id);
    } else if (provider.canAddLinesToSummary && !line.canAddToSummary) {
      CustomToast.showToast(
        "This item is already on today's summary",
        type: ToastType.warning,
      );
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    final details = provider.details!;
    final selecting = provider.isSelectionMode;

    return Scaffold(
      floatingActionButton: provider.isBusy
          ? null
          : selecting
          ? _bulkBar(provider, details)
          : _fab(provider, details),
      body: Column(
        children: [
          if (provider.lines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: CustomTextFormField(
                controller: _search,
                hint: 'Search items, SKU, remarks...',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                maxLines: 1,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear item search',
                        onPressed: () {
                          _search.clear();
                          provider.searchLines('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                onChanged: (v) => provider.searchLines(v ?? ''),
              ),
            ),
          if (selecting)
            SelectionModeBar(
              selectedCount: provider.selectedCount,
              selectableCount: provider.visibleSelectableCount,
              allSelected: provider.allVisibleSelected,
              onToggleSelectAll: provider.toggleSelectAllLines,
              onCancel: provider.exitSelectionMode,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: _list(provider, details),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(RequisitionDetailsProvider provider, RequisitionDetail details) {
    if (provider.linesStatus == DataUiStatus.error) {
      return requisitionMessageView(
        RequisitionMessage(
          icon: Icons.error_outline_rounded,
          text: provider.linesError ?? 'Failed to load line items',
          onRetry: provider.fetchLines,
        ),
      );
    }
    if (provider.linesStatus == DataUiStatus.initial ||
        provider.linesStatus == DataUiStatus.loading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (provider.lines.isEmpty) {
      return requisitionMessageView(
        RequisitionMessage(
          icon: Icons.playlist_add_rounded,
          text: details.isDraft
              ? 'No items yet. Add at least one before submitting.'
              : 'This requisition has no items.',
        ),
      );
    }

    final lines = provider.visibleLines;
    if (lines.isEmpty) {
      return requisitionMessageView(
        RequisitionMessage(
          icon: Icons.search_off_rounded,
          text: 'No items match "${_search.text.trim()}".',
        ),
      );
    }

    final theme = Theme.of(context);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: lines.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${provider.lines.length} '
                  'item${provider.lines.length == 1 ? '' : 's'}',
                  style: theme.cardDetail,
                ),
                Text(
                  'Total ${requisitionMoney(details.totalAmount)}',
                  style: theme.cardTitle,
                ),
              ],
            ),
          );
        }
        return _line(provider, details, lines[index - 1]);
      },
    );
  }

  Widget _line(
    RequisitionDetailsProvider provider,
    RequisitionDetail details,
    RequisitionLine line,
  ) {
    final selecting = provider.isSelectionMode;
    // While ticking, a card is only a thing to tick.
    VoidCallback? unlessSelecting(bool allowed, VoidCallback action) =>
        allowed && !selecting ? action : null;

    return SelectableListItem(
      key: ValueKey(line.id),
      isSelectionMode: selecting,
      isSelected: provider.isSelected(line.id),
      isSelectable: provider.isLineSelectable(line),
      onLongPress: selecting || !provider.canSelectLines
          ? null
          : () => _longPress(provider, line),
      onToggleSelected: () => provider.toggleLine(line),
      onRangeSelect: () => provider.selectRangeTo(
        provider.visibleLines,
        line,
        idOf: (l) => l.id,
        isSelectable: provider.isLineSelectable,
      ),
      // While selecting, the row takes the tap: it knows the modifier keys.
      child: IgnorePointer(
        ignoring: selecting,
        child: RequisitionLineCard(
          line: line,
          margin: const EdgeInsets.symmetric(vertical: 4),
          inSummary: provider.canAddLinesToSummary && !line.canAddToSummary,
          onTap: selecting ? () => provider.toggleLine(line) : null,
          onEdit: unlessSelecting(
            details.canEdit && provider.hasUpdatePermission,
            () => _openLineForm(details, line),
          ),
          onDelete: unlessSelecting(
            details.canEdit && provider.hasDeletePermission,
            () => _deleteLine(line),
          ),
          onHistory: unlessSelecting(
            provider.hasAuditViewPermission,
            () => _openLineHistory(line),
          ),
          onItemHistory: unlessSelecting(
            line.itemId.isNotEmpty,
            () => _openItemHistory(details, line),
          ),
        ),
      ),
    );
  }

  Widget? _fab(
    RequisitionDetailsProvider provider,
    RequisitionDetail details,
  ) => requisitionFab([
    // The server re-reads commitments only while the requisition is a draft.
    if (details.isDraft && provider.lines.isNotEmpty)
      (
        icon: Icons.sync_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Refresh Budget Figures',
        onPressed: () => _apply(provider.refreshBudget),
      ),
    if (details.canAdjustQuantities && provider.lines.isNotEmpty)
      (
        icon: Icons.tune_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Adjust Quantities',
        onPressed: _adjustQuantities,
      ),
    if (provider.canSelectLines)
      (
        icon: Icons.checklist_rounded,
        color: Colors.indigo,
        tooltip: 'Select Items',
        onPressed: provider.enterSelectionMode,
      ),
    if (details.canEdit && provider.hasCreatePermission)
      (
        icon: Icons.playlist_add_rounded,
        color: AppTheme.primaryColor,
        tooltip: 'Add Line Item',
        onPressed: () => _openLineForm(details),
      ),
  ]);

  Widget _bulkBar(
    RequisitionDetailsProvider provider,
    RequisitionDetail details,
  ) {
    final forSummary = provider.selectedForSummary.length;
    Widget button({
      required IconData icon,
      required String label,
      required Color color,
      required VoidCallback? onPressed,
    }) => ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
    );

    return BulkActionBar(
      actions: [
        if (provider.canAddLinesToSummary)
          button(
            icon: Icons.playlist_add_check_rounded,
            label: 'Add to Summary ($forSummary)',
            color: AppTheme.secondaryColor,
            onPressed: forSummary == 0 ? null : _addToSummary,
          ),
        if (provider.canRaiseLines)
          button(
            icon: Icons.shopping_cart_checkout_rounded,
            label: 'Raise for PO (${provider.selectedCount})',
            color: Colors.green,
            onPressed: provider.hasSelection
                ? () => _raiseForPo(details)
                : null,
          ),
      ],
    );
  }
}
