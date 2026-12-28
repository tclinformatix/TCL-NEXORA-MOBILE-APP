import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../models/procurementManagement/purchase_order_analytics_models.dart';
import '../../../models/procurementManagement/purchase_order_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../providers/procurementManagementProviders/purchase_order_options.dart';
import '../../../repositories/procurementManagementRepositories/purchase_order_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/charts/app_charts.dart';
import '../../../widgets/dialogs/app_dialog.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/filters/debounced_search_controller.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/rich_text/rich_text_view.dart';
import '../utils/purchase_order_form_widgets.dart' show poPercent;
import '../utils/purchase_order_widgets.dart';
import '../utils/purchase_order_text.dart';

export 'purchase_order_form_modals.dart';

// ── Lines ───────────────────────────────────────────────────────────────────

/// Adds an item to a draft, or changes one.
class PurchaseOrderLineModal extends StatefulWidget {
  final PurchaseOrderRepository repository;
  final String companyId;
  final PurchaseOrderRecord record;

  /// Set when changing a line.
  final PoLine? line;
  final Future<bool> Function(PoLineInput line) onSave;

  const PurchaseOrderLineModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.record,
    this.line,
    required this.onSave,
  });

  @override
  State<PurchaseOrderLineModal> createState() => _PurchaseOrderLineModalState();
}

class _PurchaseOrderLineModalState extends State<PurchaseOrderLineModal> {
  late final PurchaseOrderOptions _options = PurchaseOrderOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _searches = PoLineSearches(_options);
  late final PoLineDraft _draft = widget.line == null
      // New lines start at the order's default rates, which is all those do.
      ? PoLineDraft(
          vat: poEditable(widget.record.defaultVatPercentage),
          // Nothing is withheld from a cash memo.
          ait: _employeePaid
              ? '0'
              : poEditable(widget.record.defaultAitPercentage),
          // Items off one shop's bill are typed together, so a new one starts
          // on the bill the last was on.
          challanId: _employeePaid
              ? (widget.record.lines.lastOrNull?.challanId ??
                    widget.record.shopBills.firstOrNull?.id)
              : null,
        )
      : PoLineDraft.fromLine(widget.line!);

  bool get _employeePaid => widget.record.isEmployeeSettled;

  bool get _isNew => widget.line == null;

  /// An item typed in on a direct purchase can be swapped; one that came from
  /// a requisition or a statement cannot.
  bool get _canChangeItem =>
      _isNew || (widget.record.isDirect && !widget.line!.isFromSource);

  @override
  void initState() {
    super.initState();
    if (_canChangeItem) {
      _options.items.load();
      _options.units.load();
    }
  }

  @override
  void dispose() {
    _options.dispose();
    _searches.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final problem = _draft.problem();
    if (problem != null) return Future.value(poRefuse(problem));
    if (_employeePaid && (_draft.challanId ?? '').isEmpty) {
      return Future.value(
        poRefuse('Choose the shop bill this item was bought on.'),
      );
    }
    return widget.onSave(_draft.input);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpFormSheet(
      icon: _isNew ? Icons.add_rounded : Icons.edit_rounded,
      title: _isNew ? 'Add Line Item' : 'Edit Line ${widget.line!.lineNo}',
      submitLabel: _isNew ? 'Add Item' : 'Save Changes',
      onSubmit: _submit,
      children: [
        PoLineFields(
          draft: _draft,
          options: _options,
          searches: _searches,
          canChangeItem: _canChangeItem,
          onChanged: () => setState(() {}),
          aitLocked: _employeePaid,
          shopBillByRef: false,
          shopBills: _employeePaid
              ? {
                  for (final bill in widget.record.shopBills)
                    bill.id: bill.label,
                }
              : null,
          defaultVat: widget.record.defaultVatPercentage,
          defaultAit: _employeePaid ? null : widget.record.defaultAitPercentage,
        ),
      ],
    ),
  );
}

/// Takes more of the source requisition's items into a draft.
class IncludePurchaseOrderLinesModal extends StatefulWidget {
  final PurchaseOrderRecord record;
  final Future<bool> Function(List<PoLineInput> lines) onSave;

  const IncludePurchaseOrderLinesModal({
    super.key,
    required this.record,
    required this.onSave,
  });

  @override
  State<IncludePurchaseOrderLinesModal> createState() =>
      _IncludePurchaseOrderLinesModalState();
}

class _IncludePurchaseOrderLinesModalState
    extends State<IncludePurchaseOrderLinesModal> {
  late final _drafts = [
    for (final line in widget.record.excludedLines)
      PoLineDraft.fromSource(
        line,
        vat: widget.record.defaultVatPercentage,
        ait: widget.record.defaultAitPercentage,
      )..checked = false,
  ];

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<bool> _submit() {
    final chosen = _drafts.where((draft) => draft.checked).toList();
    if (chosen.isEmpty) {
      return Future.value(poRefuse('Select at least one line item.'));
    }
    for (final (index, draft) in chosen.indexed) {
      final problem = draft.problem(row: '${index + 1}');
      if (problem != null) return Future.value(poRefuse(problem));
    }
    return widget.onSave([for (final draft in chosen) draft.input]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = _drafts.where((draft) => draft.checked).length;
    return ErpFormSheet(
      icon: Icons.playlist_add_rounded,
      title: 'Include Requisition Lines',
      submitLabel: chosen == 0 ? 'Include' : 'Include Selected ($chosen)',
      onSubmit: _submit,
      children: [
        for (final draft in _drafts)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      draft.item?.label ?? '',
                      style: theme.textTheme.poTitle,
                    ),
                    value: draft.checked,
                    onChanged: (v) =>
                        setState(() => draft.checked = v ?? false),
                  ),
                  if (draft.checked) ...[
                    const SizedBox(height: 8),
                    PoLineFields(
                      draft: draft,
                      canChangeItem: false,
                      onChanged: () => setState(() {}),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Supplier ────────────────────────────────────────────────────────────────

/// Gives a supplier to an order a statement made without one.
class AssignSupplierModal extends StatefulWidget {
  final PurchaseOrderRepository repository;
  final String companyId;
  final Future<bool> Function(String supplierId) onSave;

  const AssignSupplierModal({
    super.key,
    required this.repository,
    required this.companyId,
    required this.onSave,
  });

  @override
  State<AssignSupplierModal> createState() => _AssignSupplierModalState();
}

class _AssignSupplierModalState extends State<AssignSupplierModal> {
  late final PurchaseOrderOptions _options = PurchaseOrderOptions(
    widget.repository,
    companyId: widget.companyId,
  );
  late final _search = DebouncedSearchController(
    (q) => _options.suppliers.search(q),
  );
  String? _supplierId;

  @override
  void initState() {
    super.initState();
    _options.suppliers.load();
  }

  @override
  void dispose() {
    _options.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final id = _supplierId;
    if (id == null) return Future.value(poRefuse('Please select a supplier'));
    return widget.onSave(id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _options,
    builder: (context, _) => ErpFormSheet(
      icon: Icons.storefront_outlined,
      title: 'Assign Supplier',
      submitLabel: 'Assign Supplier',
      onSubmit: _submit,
      children: [
        ErpPickerField(
          picker: _options.suppliers,
          search: _search,
          label: 'Supplier',
          hint: 'Select a supplier',
          icon: Icons.storefront_outlined,
          isRequired: true,
          selectedId: _supplierId,
          onChanged: (id) => setState(() => _supplierId = id),
        ),
      ],
    ),
  );
}

// ── Reading ─────────────────────────────────────────────────────────────────

/// A sheet with a title and something to read.
class _ReadSheet extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _ReadSheet({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 8),
      child: CustomScrollView(
        shrinkWrap: true,
        slivers: [
          ModalHeaderSliverAppBar(
            icon: icon,
            title: title,
            onClose: () => Navigator.pop(context),
          ),
          SliverList.list(children: [const SizedBox(height: 12), ...children]),
        ],
      ),
    ),
  );
}

/// The terms and conditions an order carries.
Future<void> showPurchaseOrderTerms(
  BuildContext context,
  PurchaseOrderRecord record,
) {
  final theme = Theme.of(context);
  return showErpSheet<void>(
    context,
    _ReadSheet(
      icon: Icons.gavel_rounded,
      title: 'Terms & Conditions',
      children: [
        Wrap(
          spacing: 8,
          children: [
            if (record.termsTitle.isNotEmpty)
              Chip(label: Text(record.termsTitle)),
            if (record.termsModified)
              const Chip(label: Text('Modified from template')),
          ],
        ),
        const SizedBox(height: 8),
        RichTextView(
          html: record.termsText,
          style: theme.textTheme.poBody,
          empty: Text(
            'No terms & conditions specified.',
            style: theme.textTheme.poBody,
          ),
        ),
      ],
    ),
  );
}

// ── Price intelligence ──────────────────────────────────────────────────────

/// What suppliers charged for [itemName] before, and how that moved. Earlier
/// committed purchases only; prices are in base currency.
Future<void> showPoPriceHistory(
  BuildContext context, {
  required Future<PoPriceHistory> Function() load,
  required String itemName,
  required double currentPrice,
}) => showErpSheet<void>(
  context,
  _PriceHistorySheet(
    load: load,
    itemName: itemName,
    currentPrice: currentPrice,
  ),
);

class _PriceHistorySheet extends StatefulWidget {
  final Future<PoPriceHistory> Function() load;
  final String itemName;
  final double currentPrice;

  const _PriceHistorySheet({
    required this.load,
    required this.itemName,
    required this.currentPrice,
  });

  @override
  State<_PriceHistorySheet> createState() => _PriceHistorySheetState();
}

class _PriceHistorySheetState extends State<_PriceHistorySheet> {
  PoPriceHistory? _history;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _error = null);
    try {
      final history = await widget.load();
      if (!mounted) return;
      setState(() => _history = history);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = erpErrorText(e, 'Failed to load price history.'));
    }
  }

  Widget _stat(
    BuildContext context,
    String label,
    String value,
    String sub, {
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.poSmall),
          Text(
            value,
            style: theme.textTheme.poTitle?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(sub, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = _history;
    final current = widget.currentPrice;
    final delta = history != null && history.best > 0 && current > 0
        ? current - history.best
        : null;
    return _ReadSheet(
      icon: Icons.insights_rounded,
      title: 'Price Intelligence — ${widget.itemName}',
      children: [
        if (_error != null)
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: _error!,
            onRetry: _fetch,
          )
        else if (history == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (!history.hasHistory)
          const ErpMessage(
            icon: Icons.inventory_2_outlined,
            text:
                'First purchase of this item. There is no earlier committed '
                'purchase to compare against; once this order is approved it '
                'becomes the baseline.',
          )
        else ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: width,
                    child: _stat(
                      context,
                      'Best price',
                      erpMoney(history.best),
                      'Lowest committed price',
                      color: Colors.green,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _stat(
                      context,
                      'Average price',
                      erpMoney(history.average),
                      'Across ${history.purchaseCount} purchase'
                          '${history.purchaseCount == 1 ? '' : 's'}',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _stat(
                      context,
                      'Highest price',
                      erpMoney(history.worst),
                      '${history.supplierCount} supplier'
                          '${history.supplierCount == 1 ? '' : 's'}',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _stat(
                      context,
                      'This order',
                      current > 0 ? erpMoney(current) : '—',
                      delta == null
                          ? 'Not comparable'
                          : delta > 0
                          ? '${erpMoney(delta)} above best'
                          : delta < 0
                          ? '${erpMoney(delta.abs())} below previous best'
                          : 'Matches best price',
                      color: delta == null || delta == 0
                          ? null
                          : delta > 0
                          ? Colors.orange.shade800
                          : Colors.green,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Text('Last price by supplier', style: theme.textTheme.poTitle),
          const SizedBox(height: 12),
          AppBarChart(
            data: [
              for (final supplier in history.bySupplier)
                ChartDataPoint(
                  name: supplier.supplierName,
                  value: supplier.lastPriceBase,
                  color: supplier.lastPriceBase == history.best
                      ? Colors.green
                      : Colors.blueGrey,
                ),
            ],
            fallbackColor: Colors.blueGrey,
            swapAxes: true,
            valueFormatter: (value) => erpMoney(value.toDouble()),
          ),
          const SizedBox(height: 24),
          Text('Price trend', style: theme.textTheme.poTitle),
          const SizedBox(height: 16),
          AppTrendChart(
            data: [
              for (final point in history.points)
                ChartDataPoint(
                  name: point.purchasedAt == null
                      ? point.poNo
                      : erpDate(point.purchasedAt),
                  value: point.unitPriceBase,
                ),
            ],
            fallbackColor: AppTheme.primaryColor,
            showDots: true,
            valueFormatter: (value) => erpMoney(value.toDouble()),
          ),
          const SizedBox(height: 24),
          Text('Purchase history', style: theme.textTheme.poTitle),
          const SizedBox(height: 8),
          for (final point in history.points.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                '${point.poNo} · ${point.supplierName}',
                style: theme.textTheme.poBody,
              ),
              subtitle: Text(
                '${erpDate(point.purchasedAt)} · '
                '${erpAmount(point.quantity)} ${point.uom} · '
                '${point.currencyCode} ${erpMoney(point.unitPrice)}',
              ),
              trailing: Text(
                erpMoney(point.unitPriceBase),
                style: theme.textTheme.poTitle?.copyWith(
                  color: point.unitPriceBase == history.best
                      ? Colors.green
                      : null,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Prices are normalised to base currency using each order\'s '
            'exchange rate. Only committed purchases (approved and beyond) '
            'are included.',
            style: theme.textTheme.poSmall,
          ),
        ],
      ],
    );
  }
}

// ── Line receipt ────────────────────────────────────────────────────────────

/// How one line's total is made up, and what it costs in stock once received.
Future<void> showPoLineReceipt(
  BuildContext context, {
  required PoLine line,
  required String currency,
  PoCostAllocation? allocation,
}) {
  final theme = Theme.of(context);
  final figures = line.figures;
  Widget row(
    String sign,
    String label,
    double value, {
    bool strong = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        SizedBox(width: 18, child: Text(sign)),
        Expanded(
          child: Text(
            label,
            style: strong
                ? theme.textTheme.poBody?.copyWith(fontWeight: FontWeight.w700)
                : theme.textTheme.poBody,
          ),
        ),
        Text(
          erpMoney(value),
          style: strong
              ? theme.textTheme.poBody?.copyWith(fontWeight: FontWeight.w700)
              : theme.textTheme.poBody,
        ),
      ],
    ),
  );
  final inCost = allocation?.adjustments.where(
    (a) => a.inItemCost && a.amount != 0,
  );
  final outOfCost = allocation?.adjustments.where(
    (a) => !a.inItemCost && a.amount != 0,
  );
  return showAppDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        line.itemName.isEmpty ? 'Line ${line.lineNo}' : line.itemName,
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Line total${currency.isEmpty ? '' : ' ($currency)'}',
              style: theme.textTheme.poTitle,
            ),
            const SizedBox(height: 4),
            row('', 'Gross (qty × price)', figures.gross),
            row('−', 'Discount', figures.discount),
            row('=', 'Taxable value', figures.taxable),
            row('+', 'VAT (${poPercent(line.vatPercentage)})', figures.vat),
            row('−', 'AIT (${poPercent(line.aitPercentage)})', figures.ait),
            row('=', 'Line total', figures.total, strong: true),
            if (allocation != null) ...[
              const Divider(height: 24),
              Text(
                'Cost of this line in stock',
                style: theme.textTheme.poTitle,
              ),
              const SizedBox(height: 4),
              row('', 'Gross less line discount', allocation.taxable),
              for (final adjustment in inCost ?? const <PoAdjustment>[])
                row(
                  adjustment.isDeduction ? '−' : '+',
                  '${adjustment.name} (share)',
                  adjustment.amount,
                ),
              row('=', 'Item cost', allocation.itemCost, strong: true),
              row(
                '÷',
                '${erpAmount(line.quantity)}${line.unit.isEmpty ? '' : ' ${line.unit}'} ordered',
                allocation.unitItemCost,
              ),
              const SizedBox(height: 6),
              Text(
                'PO adjustments marked part of item cost are shared across '
                'lines by discounted value. VAT and AIT are never part of '
                'cost. Third-party transport entered on a receipt is added at '
                'the receipt.',
                style: theme.textTheme.poSmall,
              ),
              if (outOfCost != null && outOfCost.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Not in stock cost: ${outOfCost.map((a) => '${a.name} ${erpMoney(a.amount)}').join(', ')} — booked on the supplier\'s bill.',
                    style: theme.textTheme.poSmall,
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// The order's status log: what was done to it, when and by whom.
Future<void> showPurchaseOrderStatusLog(
  BuildContext context, {
  required Future<PoStatusLog> Function() load,
  required String poNo,
}) => showErpSheet<void>(context, _StatusLogSheet(load: load, poNo: poNo));

class _StatusLogSheet extends StatefulWidget {
  final Future<PoStatusLog> Function() load;
  final String poNo;

  const _StatusLogSheet({required this.load, required this.poNo});

  @override
  State<_StatusLogSheet> createState() => _StatusLogSheetState();
}

class _StatusLogSheetState extends State<_StatusLogSheet> {
  PoStatusLog? _log;
  String? _error;
  DataUiStatus _status = DataUiStatus.loading;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => _status = DataUiStatus.loading);
    try {
      final log = await widget.load();
      if (!mounted) return;
      setState(() {
        _log = log;
        _status = DataUiStatus.loaded;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = erpErrorText(e, 'Failed to load status history.');
        _status = DataUiStatus.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final log = _log;
    return _ReadSheet(
      icon: Icons.timeline_rounded,
      title: 'Status History',
      children: [
        if (_status == DataUiStatus.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_status == DataUiStatus.error)
          ErpMessage(
            icon: Icons.error_outline_rounded,
            text: _error ?? 'Failed to load status history.',
            onRetry: _fetch,
          )
        else if (log != null) ...[
          Text(
            '${log.poNo.isEmpty ? widget.poNo : log.poNo} · '
            '${log.currentStatus}',
            style: theme.textTheme.poTitle,
          ),
          const SizedBox(height: 8),
          if (log.entries.isEmpty)
            const ErpMessage(
              icon: Icons.info_outline_rounded,
              text: 'No status transition transactions logged.',
            )
          else
            for (final entry in log.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  entry.transaction.isEmpty ? '—' : entry.transaction,
                ),
                subtitle: Text(
                  [
                    if (entry.description.isNotEmpty) entry.description,
                    '${erpDateTime(entry.performedAt)}'
                        '${entry.performedBy.isEmpty ? '' : ' · ${entry.performedBy}'}',
                  ].join('\n'),
                ),
              ),
        ],
      ],
    );
  }
}
