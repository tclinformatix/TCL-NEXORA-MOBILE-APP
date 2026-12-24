import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/requisitionManagement/requisition_models.dart';
import '../../../providers/requisitionManagementProviders/requisition_details_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/general/chips.dart';
import '../../procurementManagement/purchase_order_screen.dart';
import '../../procurementManagement/raised_requisition_screen.dart';
import '../utils/requisition_widgets.dart';
import 'requisition_details_common.dart';

/// The purchase orders raised against the requisition.
class RequisitionPurchaseOrdersTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const RequisitionPurchaseOrdersTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    return _LinkedTab<RequisitionPurchaseOrders>(
      section: provider.purchaseOrders,
      onRefresh: onRefresh,
      onRetry: provider.fetchPurchaseOrders,
      isEmpty: (data) => data.isEmpty,
      emptyIcon: Icons.receipt_long_outlined,
      emptyText:
          'No purchase order has been raised against this requisition yet.',
      builder: (data) => [
        if (data.orders.isNotEmpty) ...[
          _Heading(
            'Purchase Orders (${data.orders.length})',
            trailing: 'Ordered ${requisitionMoney(data.orderedValue)}',
          ),
          for (final order in data.orders)
            _DocumentCard(
              onTap:
                  provider.hasOpenPurchaseOrderPermission && order.id.isNotEmpty
                  ? () => openPurchaseOrder(order.id)
                  : null,
              number: order.poNo,
              status: order.status,
              statusDisplay: order.statusDisplay,
              counts: order.countsTowardsFulfilment,
              rows: [
                if (order.supplierName != null)
                  (Icons.storefront_outlined, order.supplierName!),
                if (order.expectedDeliveryDate != null)
                  (
                    Icons.local_shipping_outlined,
                    'Expected ${requisitionDate(order.expectedDeliveryDate)}',
                  ),
              ],
              footer: _items(order.itemCount),
              amount: [
                ?order.currencyCode,
                requisitionMoney(order.orderedValue),
              ].join(' '),
            ),
        ],
        if (data.raised.isNotEmpty) ...[
          const _Heading('Raised for Purchase'),
          for (final record in data.raised)
            _DocumentCard(
              onTap: provider.hasOpenRaisedPermission && record.id.isNotEmpty
                  ? () => openRaisedRequisition(record.id)
                  : null,
              number: _items(record.lineItemCount),
              status: record.status,
              statusDisplay: record.statusDisplay,
              rows: [
                (
                  Icons.event_rounded,
                  'Raised ${requisitionDateTime(record.createdAt)}',
                ),
              ],
            ),
        ],
        ..._progress('Procurement by Line', data.progress),
      ],
    );
  }
}

/// The material issues raised to fulfil the requisition.
class RequisitionMaterialIssuesTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const RequisitionMaterialIssuesTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    return _LinkedTab<RequisitionMaterialIssues>(
      section: provider.materialIssues,
      onRefresh: onRefresh,
      onRetry: provider.fetchMaterialIssues,
      isEmpty: (data) => data.isEmpty,
      emptyIcon: Icons.outbox_outlined,
      emptyText: 'No material has been issued against this requisition yet.',
      builder: (data) => [
        _Heading(
          'Material Issues (${data.issues.length})',
          trailing: 'Issued ${requisitionMoney(data.totalValue)}',
        ),
        for (final issue in data.issues)
          _DocumentCard(
            number: issue.issueNo,
            status: issue.status,
            statusDisplay: issue.statusDisplay,
            counts: issue.countsTowardsFulfilment,
            reversed: issue.isReversed,
            rows: [
              if (issue.warehouseName != null)
                (Icons.warehouse_outlined, issue.warehouseName!),
              if (issue.costCenterName != null)
                (Icons.account_balance_wallet_outlined, issue.costCenterName!),
              if (issue.purchaseOrderNo != null)
                (Icons.receipt_long_rounded, 'PO ${issue.purchaseOrderNo}'),
              if (issue.journalDocNo != null)
                (Icons.menu_book_outlined, 'Voucher ${issue.journalDocNo}'),
            ],
            footer: requisitionDate(issue.issueDate),
            amount: requisitionMoney(issue.value),
          ),
        ..._progress('Fulfilment by Line', data.progress),
      ],
    );
  }
}

/// The stock transfers delivering against the requisition.
class RequisitionStockTransfersTab extends StatelessWidget {
  final Future<void> Function() onRefresh;

  const RequisitionStockTransfersTab({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequisitionDetailsProvider>();
    return _LinkedTab<RequisitionStockTransfers>(
      section: provider.stockTransfers,
      onRefresh: onRefresh,
      onRetry: provider.fetchStockTransfers,
      isEmpty: (data) => data.isEmpty,
      emptyIcon: Icons.local_shipping_outlined,
      emptyText: 'No stock has been transferred against this requisition yet.',
      builder: (data) => [
        _Heading('Stock Transfers (${data.transfers.length})'),
        for (final transfer in data.transfers)
          _DocumentCard(
            number: transfer.transferNo,
            status: transfer.status,
            statusDisplay: transfer.statusDisplay,
            counts: transfer.countsTowardsFulfilment,
            reversed: transfer.isReversed,
            rows: [
              (
                Icons.swap_horiz_rounded,
                '${transfer.sourceName ?? '—'} → '
                    '${transfer.destinationName ?? '—'}',
              ),
            ],
            footer: requisitionDate(transfer.transferDate),
            amount: 'Qty ${requisitionQuantity(transfer.quantity)}',
          ),
        ..._progress('Fulfilment by Line', data.progress),
      ],
    );
  }
}

String _items(int count) => '$count item${count == 1 ? '' : 's'}';

List<Widget> _progress(String title, List<RequisitionLineProgress> lines) => [
  if (lines.isNotEmpty) _Heading(title),
  for (final line in lines) _ProgressCard(line),
];

/// Loading, failure and empty states around one linked list.
class _LinkedTab<T> extends StatelessWidget {
  final RequisitionSection<T> section;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onRetry;
  final bool Function(T data) isEmpty;
  final IconData emptyIcon;
  final String emptyText;
  final List<Widget> Function(T data) builder;

  const _LinkedTab({
    required this.section,
    required this.onRefresh,
    required this.onRetry,
    required this.isEmpty,
    required this.emptyIcon,
    required this.emptyText,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    final data = section.data;
    final Widget content;
    if (section.status == DataUiStatus.error) {
      content = requisitionMessageView(
        RequisitionMessage(
          icon: Icons.error_outline_rounded,
          text: section.error ?? 'Something went wrong',
          onRetry: onRetry,
        ),
      );
    } else if (data == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    } else if (isEmpty(data)) {
      content = requisitionMessageView(
        RequisitionMessage(icon: emptyIcon, text: emptyText),
      );
    } else {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: builder(data),
      );
    }

    return RefreshIndicator(onRefresh: onRefresh, child: content);
  }
}

class _Heading extends StatelessWidget {
  final String title;
  final String? trailing;

  const _Heading(this.title, {this.trailing});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(title, style: theme.cardTitle)),
          if (trailing != null) Text(trailing!, style: theme.cardDetail),
        ],
      ),
    );
  }
}

/// One order, issue or transfer.
class _DocumentCard extends StatelessWidget {
  final String number;
  final String status;
  final String statusDisplay;

  /// False while it isn't yet part of the fulfilled quantities.
  final bool counts;
  final bool reversed;
  final List<(IconData, String)> rows;
  final String? footer;
  final String? amount;

  /// Opens the document's own page; the card is not tappable without it.
  final VoidCallback? onTap;

  const _DocumentCard({
    this.onTap,
    required this.number,
    required this.status,
    required this.statusDisplay,
    this.counts = true,
    this.reversed = false,
    required this.rows,
    this.footer,
    this.amount,
  });

  static Color _statusColor(String status) => switch (status.toUpperCase()) {
    'DRAFT' => Colors.grey,
    'REJECTED' || 'CANCELLED' => AppTheme.dangerColor,
    'APPROVED' || 'COMPLETED' || 'RECEIVED' || 'CLOSED' => Colors.green,
    final s when s.contains('PENDING') || s.contains('PARTIAL') =>
      Colors.orange,
    _ => AppTheme.primaryColor,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(number, style: theme.cardTitle),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  GenericChip(
                    label: statusDisplay,
                    color: _statusColor(status),
                  ),
                  if (reversed)
                    const GenericChip(label: 'Reversed', color: AppTheme.dangerColor)
                  else if (!counts)
                    const OutlinedChip(
                      label: 'Not Counted Yet',
                      color: Colors.blueGrey,
                    ),
                ],
              ),
              for (final (icon, text) in rows)
                RequisitionCardRow(icon: icon, text: text),
              if (footer != null || amount != null)
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(footer ?? '', style: theme.cardDetail),
                    ),
                    if (amount != null) Text(amount!, style: theme.cardTitle),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far one line has been ordered, received, issued or transferred.
class _ProgressCard extends StatelessWidget {
  final RequisitionLineProgress line;

  const _ProgressCard(this.line);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final requested = line.requestedQuantity;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text('${line.lineNo}. ${line.itemName}', style: theme.cardTitle),
            for (final stage in line.stages) ...[
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      '${stage.label} ${requisitionQuantity(stage.quantity)} '
                      'of ${requisitionQuantity(requested)}',
                      style: theme.cardDetail,
                    ),
                  ),
                  Text(stage.statusDisplay, style: theme.cardDetail),
                ],
              ),
              LinearProgressIndicator(
                value: requested > 0
                    ? (stage.quantity / requested).clamp(0, 1).toDouble()
                    : 0,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4),
                color: stage.quantity >= requested && requested > 0
                    ? Colors.green
                    : Colors.orange,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
