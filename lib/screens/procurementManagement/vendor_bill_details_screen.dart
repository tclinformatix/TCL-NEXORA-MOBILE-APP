import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/permission_models.dart';
import '../../models/procurementManagement/vendor_bill_models.dart';
import '../../providers/procurementManagementProviders/vendor_bill_details_provider.dart';
import '../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/api_endpoints.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/erp/erp_record_page.dart';
import '../../widgets/erp/erp_tabbed_record_page.dart';
import '../../widgets/erp/erp_widgets.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/vendor_bill_modals.dart';
import 'purchase_order_screen.dart';
import 'utils/procurement_links.dart';
import 'utils/vendor_bill_widgets.dart';
import 'vendor_adjustment_screen.dart';

/// One vendor bill: its overview and amounts, the lines with their taxes and
/// charges, and what has been paid against it.
class VendorBillDetailsScreen extends StatelessWidget {
  final String id;

  const VendorBillDetailsScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => VendorBillDetailsProvider(
      repository: context.read<VendorBillRepository>(),
      id: id,
    ),
    child: const _DetailsPage(),
  );
}

class _DetailsPage extends StatefulWidget {
  const _DetailsPage();

  @override
  State<_DetailsPage> createState() => _DetailsPageState();
}

class _DetailsPageState extends State<_DetailsPage> {
  late final VendorBillDetailsProvider _provider = context
      .read<VendorBillDetailsProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    await _provider.checkPermissions(context);
    if (!mounted || !_provider.canView) return;
    await _provider.load();
  }

  void _back() => AppRoutes.navigatorKey.currentState?.pop();

  // ── Actions ───────────────────────────────────────────────────────────────

  void _openSignatories(VendorBillRecord record) => showSignatoryModal(
    context,
    SignatoryDetailsSection.erp(
      taskType: SignatoryTaskType.vendorbill,
      taskObjectId: record.id,
      title: 'Vendor Bill Signatories',
      signatories: record.signatoryDetails,
      history: record.signatoryHistory,
      refreshData: _provider.refreshAfterDecision,
    ),
  );

  Future<void> _edit(VendorBillRecord record) => showEditVendorBill(
    context,
    billId: record.id,
    record: record,
    onSave: _provider.update,
  );

  /// Asks the server for the match, then shows it: a card at the end of the
  /// overview would be below the fold, with nothing to say it had arrived.
  Future<void> _runMatch() async {
    await _provider.runMatch();
    final match = _provider.match;
    if (match == null || !mounted) return;
    await showErpSheet<void>(
      context,
      ErpFormSheet(
        icon: Icons.fact_check_outlined,
        title: 'Three-way Match Result',
        submitLabel: 'Close',
        showSubmit: false,
        onSubmit: () async => true,
        children: _matchRows(match),
      ),
    );
  }

  Future<void> _submit(VendorBillRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Submit Vendor Bill',
      subtitle:
          'Submit this bill for approval? This starts the signatory approval '
          'chain and locks the bill from edits.',
      confirmLabel: 'Submit for Approval',
      icon: Icons.send_rounded,
      color: AppTheme.primaryColor,
    );
    if (confirmed && mounted) await _provider.submit();
  }

  Future<void> _reason(VendorBillRecord record, BillReasonKind kind) =>
      showErpSheet<void>(
        context,
        BillReasonModal(
          kind: kind,
          billNo: record.billNo,
          onSave: (reason, date) => switch (kind) {
            BillReasonKind.reject => _provider.reject(reason),
            BillReasonKind.reverse => _provider.reverse(
              date: date,
              reason: reason,
            ),
            BillReasonKind.hold => _provider.setPaymentHold(
              hold: true,
              reason: reason,
            ),
          },
        ),
      );

  Future<void> _release(VendorBillRecord record) async {
    final confirmed = await confirmErpAction(
      context,
      title: 'Release Payment Hold',
      subtitle: 'Let oldest-first payments pay ${record.billNo} again?',
      confirmLabel: 'Release Hold',
      icon: Icons.play_circle_outline_rounded,
      color: Colors.green,
    );
    if (confirmed && mounted) await _provider.setPaymentHold(hold: false);
  }

  void _history(VendorBillRecord record) => showErpHistory(
    context,
    repository: _provider.repository,
    endpoint: ApiEndpoints.vendorBillHistoryById(record.id),
    title: 'Vendor Bill History',
    name: record.billNo,
  );

  void _openPurchaseOrder(VendorBillRecord record) =>
      openPurchaseOrder(record.purchaseOrderId, companyId: record.companyId);

  void _openAdjustment(VendorBillRecord record, VendorBillEvent event) =>
      openVendorAdjustment(event.documentId, companyId: record.companyId);

  // ── Build ─────────────────────────────────────────────────────────────────

  List<Widget> _appBarActions(VendorBillRecord record) =>
      buildDetailsAppBarActions(
        // Whether the viewer may decide is the server's call, never a
        // permission's.
        signatories: record.signatoryDetails.isEmpty
            ? null
            : DetailsBarAction(
                label: 'Signatories',
                icon: Icons.groups_rounded,
                onPressed: () => _openSignatories(record),
              ),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VendorBillDetailsProvider>();
    final record = provider.record;

    return ErpTabbedRecordPage(
      fallbackTitle: 'Vendor Bill',
      title: record?.billNo,
      subtitle: record?.supplierName,
      permissionStatus: provider.permissionStatus,
      canView: provider.canView,
      viewPermission: PermissionCheckRequest(
        PermissionFeature.vendorBill,
        PermissionAction.view,
      ),
      status: provider.status,
      error: provider.error,
      onRetry: provider.load,
      onRefresh: _refresh,
      onBack: _back,
      appBarActions: record == null ? const [] : _appBarActions(record),
      tabCount: 3,
      tabs: () => [
        ErpRecordTab(
          key: 'overview',
          title: 'Overview',
          icon: Icons.dashboard_outlined,
          sliver: erpCardsSliver(_overview(provider, record!)),
          fab: _overviewFab(provider, record),
        ),
        ErpRecordTab(
          key: 'lines',
          title: 'Lines',
          icon: Icons.list_alt_rounded,
          sliver: _lines(record),
        ),
        ErpRecordTab(
          key: 'settlement',
          title: 'Settlement',
          icon: Icons.account_balance_wallet_outlined,
          sliver: _settlement(record),
          fab: erpFab([
            if (provider.canHold && !record.paymentHold)
              ActionButton(
                icon: Icons.pause_circle_outline_rounded,
                color: AppTheme.dangerColor,
                tooltip: 'Hold Payment',
                onPressed: () => _reason(record, BillReasonKind.hold),
              ),
            if (provider.canHold && record.paymentHold)
              ActionButton(
                icon: Icons.play_circle_outline_rounded,
                color: Colors.green,
                tooltip: 'Release Payment Hold',
                onPressed: () => _release(record),
              ),
          ]),
        ),
      ],
    );
  }

  Widget? _overviewFab(
    VendorBillDetailsProvider provider,
    VendorBillRecord record,
  ) => erpFab([
    if (provider.canViewHistory)
      ActionButton(
        icon: Icons.history_rounded,
        color: AppTheme.secondaryColor,
        tooltip: 'Audit History',
        onPressed: () => _history(record),
      ),
    ActionButton(
      icon: Icons.fact_check_outlined,
      color: Colors.indigo,
      tooltip: 'Run Match',
      onPressed: provider.isMatching ? null : _runMatch,
    ),
    if (provider.canEdit)
      ActionButton(
        icon: Icons.edit_outlined,
        color: Colors.orange,
        tooltip: 'Edit Draft Bill',
        onPressed: () => _edit(record),
      ),
    if (provider.canSubmit)
      ActionButton(
        icon: Icons.send_rounded,
        color: Colors.teal,
        tooltip: 'Submit for Approval',
        onPressed: () => _submit(record),
      ),
    if (provider.canReject)
      ActionButton(
        icon: Icons.block_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Reject Bill',
        onPressed: () => _reason(record, BillReasonKind.reject),
      ),
    if (provider.canReverse)
      ActionButton(
        icon: Icons.undo_rounded,
        color: AppTheme.dangerColor,
        tooltip: 'Reverse Bill',
        onPressed: () => _reason(record, BillReasonKind.reverse),
      ),
  ]);

  // ── Overview ──────────────────────────────────────────────────────────────

  List<Widget> _overview(
    VendorBillDetailsProvider provider,
    VendorBillRecord record,
  ) => [
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.receipt_long_outlined,
      color: AppTheme.secondaryColor,
      title: 'Bill Details',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: erpChipValue(
            vendorBillLabel(record.statusLabel, record.status),
            vendorBillStatusColor(record.status),
          ),
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Bill No',
          value: erpOrDash(record.billNo),
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Type',
          value: erpOrDash(
            vendorBillLabel(record.billTypeLabel, record.billType),
          ),
        ),
        InfoRow(
          icon: Icons.storefront_outlined,
          label: 'Supplier',
          value: erpOrDash(record.supplierName),
        ),
        InfoRow(
          icon: Icons.shopping_cart_outlined,
          label: 'Purchase Order',
          value: erpOrDash(record.poNo),
        ),
        if (provider.canOpenPurchaseOrder)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openPurchaseOrder(record),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Purchase Order'),
            ),
          ),
        if (record.matchStatus.isNotEmpty)
          InfoRow(
            icon: Icons.fact_check_outlined,
            label: '3-Way Match',
            valueWidget: erpChipValue(
              vendorBillLabel(record.matchStatusLabel, record.matchStatus),
              vendorBillMatchColor(record.matchStatus),
            ),
          ),
        InfoRow(
          icon: Icons.numbers_rounded,
          label: 'Supplier Invoice No',
          value: erpOrDash(record.invoiceNo),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Invoice Date',
          value: erpDate(record.invoiceDate),
        ),
        if (record.invoiceReceivedDate != null)
          InfoRow(
            icon: Icons.move_to_inbox_outlined,
            label: 'Invoice Received',
            value: erpDate(record.invoiceReceivedDate),
          ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Payment Status',
          value: erpOrDash(
            vendorBillLabel(record.paymentStatusLabel, record.paymentStatus),
          ),
        ),
        InfoRow(
          icon: Icons.menu_book_outlined,
          label: 'Accounting Voucher',
          value: record.journalEntryId.isEmpty && record.journalDocNo.isEmpty
              ? 'Raised when the bill is approved'
              : [
                  record.journalDocNo,
                  if (record.journalStatus.isNotEmpty) record.journalStatus,
                ].where((part) => part.isNotEmpty).join(' · '),
        ),
        if (provider.canOpenVoucher)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => openVoucher(record.journalEntryId),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Open Voucher'),
            ),
          ),
        InfoRow(
          icon: Icons.currency_exchange_rounded,
          label: 'Exchange Rate',
          value: billEditable(record.exchangeRate, digits: 6),
        ),
      ],
    ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.calculate_outlined,
      color: Colors.teal,
      title: 'Amounts',
      rows: [
        _amount('Gross', record.gross),
        _amount('Discount', record.discount),
        _amount('VAT', record.vat),
        _amount('AIT', record.ait),
        _amount('PO Charges Added', record.addedByAdjustments),
        _amount('PO Deductions', record.deductedByAdjustments),
        _amount('Unplanned Charges (PPV)', record.otherCharges),
        _amount('Price Variance', record.priceVariance),
        _amount('Total Payable', record.totalPayable),
        _amount('Paid', record.settled),
        _amount('Supplier Credits (Debit Notes)', record.credited),
        _amount('Advances Adjusted', record.advanceAdjusted),
        _amount('Still Owed', record.openAmount),
      ],
    ),
    ErpTextCard(
      title: 'Remarks',
      icon: Icons.notes_rounded,
      text: record.remarks,
    ),
    if (record.rejectionReason.isNotEmpty)
      ErpTextCard(
        title: 'Rejection Reason',
        icon: Icons.report_gmailerrorred_outlined,
        text: record.rejectionReason,
      ),
    InfoCardDetailed(
      margin: erpCardMargin,
      icon: Icons.history_edu_outlined,
      color: Colors.indigo,
      title: 'Record',
      rows: [
        InfoRow(
          icon: Icons.schedule_rounded,
          label: 'Created At',
          value: erpDateTime(record.createdAt),
        ),
        if (record.lastUpdatedAt != null)
          InfoRow(
            icon: Icons.update_rounded,
            label: 'Last Updated',
            value: erpDateTime(record.lastUpdatedAt),
          ),
        if (record.rejectedAt != null)
          InfoRow(
            icon: Icons.block_rounded,
            label: 'Rejected At',
            value: erpDateTime(record.rejectedAt),
          ),
      ],
    ),
  ];

  InfoRow _amount(String label, double value, {double padding = 8}) => InfoRow(
    icon: Icons.paid_outlined,
    label: label,
    value: erpMoney(value),
    verticalPadding: padding,
  );

  /// The match, row by row: the sheet that shows it has the title.
  List<Widget> _matchRows(VendorBillMatchResult match) {
    final split = match.breakdown;
    return [
      InfoRow(
        verticalPadding: 4,
        icon: Icons.flag_outlined,
        label: 'Result',
        valueWidget: erpChipValue(
          vendorBillLabel(
            vendorBillMatchStatuses[match.matchStatus] ?? '',
            match.matchStatus,
          ),
          vendorBillMatchColor(match.matchStatus),
        ),
      ),
      if (match.tolerancePercentage != null)
        InfoRow(
          verticalPadding: 4,
          icon: Icons.percent_rounded,
          label: 'Tolerance',
          value: '${erpAmount(match.tolerancePercentage!)} %',
        ),
      _amount('PO Value', match.poValue, padding: 4),
      _amount('Received Value', match.receivedValue, padding: 4),
      _amount('Invoice Value', match.invoiceValue, padding: 4),
      _amount('Price Variance (total)', match.priceVariance, padding: 4),
      if (split != null) ...[
        _amount('Variance: Unit Price', split.unitPrice, padding: 4),
        _amount('Variance: Discount', split.discount, padding: 4),
        _amount(
          'Variance: Charges / Deductions',
          split.adjustments,
          padding: 4,
        ),
        _amount('Variance: Unplanned Charges', split.otherCharges, padding: 4),
        _amount('FX & Rounding (base)', split.fxAndRounding, padding: 4),
        _amount('PPV To Post (base)', split.ppvBase, padding: 4),
      ],
      if (match.poExpectedPayable != null) ...[
        _amount('Payable Per PO Terms', match.poExpectedPayable!, padding: 4),
        _amount('Invoice vs PO Terms', match.differenceFromPo, padding: 4),
      ],
      InfoRow(
        verticalPadding: 4,
        icon: Icons.check_circle_outline_rounded,
        label: 'Matched / Variance / Exception',
        value:
            '${match.matchedLines} / ${match.varianceLines} / '
            '${match.exceptionLines} of ${match.totalLines}',
      ),
    ];
  }

  // ── Lines ─────────────────────────────────────────────────────────────────

  Widget _lines(VendorBillRecord record) {
    if (record.lines.isEmpty) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.list_alt_rounded,
          text: 'This bill has no line items.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          for (final line in record.lines) _lineCard(record, line),
          if (record.adjustments.isNotEmpty) _adjustmentsCard(record),
          if (record.taxLines.isNotEmpty) _taxCard(record),
        ],
      ),
    );
  }

  Widget _lineCard(VendorBillRecord record, VendorBillLine line) => ErpCard(
    tag: '#${line.lineNo}',
    tagColor: Colors.teal,
    title: line.itemName.isEmpty ? '—' : line.itemName,
    subtitle: [
      if (line.grnNo.isNotEmpty) 'GRN ${line.grnNo}',
      if (!line.isGoods && line.chargeTypeLabel.isNotEmpty)
        line.chargeTypeLabel,
    ].join(' · '),
    status: line.matchStatus.isEmpty
        ? null
        : (
            label: vendorBillLabel(line.matchStatusLabel, line.matchStatus),
            color: vendorBillMatchColor(line.matchStatus),
          ),
    details: [
      CardDetail('Billed Qty', erpAmount(line.billedQuantity)),
      CardDetail(
        'Invoice Price',
        line.priceDiffers
            ? '${erpAmount(line.invoiceUnitPrice)} (PO ${erpAmount(line.poUnitPrice)})'
            : erpAmount(line.invoiceUnitPrice),
        maxLines: 2,
      ),
      CardDetail('Gross', erpMoney(line.gross)),
      CardDetail('Discount', erpMoney(line.discount)),
      for (final a in record.adjustments)
        if (line.adjustmentShares[a.id] != null)
          CardDetail(
            '${a.isDeduction ? '−' : '+'} ${a.name}',
            erpMoney(line.adjustmentShares[a.id]!),
          ),
      CardDetail('+ VAT', erpMoney(line.vatAmount)),
      CardDetail('− AIT', erpMoney(line.aitAmount)),
      CardDetail('Net Payable', erpMoney(line.netAmount ?? line.lineTotal)),
    ],
  );

  Widget _adjustmentsCard(VendorBillRecord record) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.tune_rounded,
    color: Colors.orange,
    title: 'PO Charges & Deductions',
    rows: [
      for (final a in record.adjustments)
        InfoRow(
          icon: a.isDeduction ? Icons.remove_rounded : Icons.add_rounded,
          label: a.name,
          value:
              '${erpMoney(a.amount)}'
              '${a.overridden ? ' (PO ${erpMoney(a.expectedAmount)})' : ''}'
              '\n${a.inItemCost ? 'In item cost: clears GR-IR' : 'Not in item cost: PO charges account'}',
        ),
    ],
  );

  Widget _taxCard(VendorBillRecord record) => InfoCardDetailed(
    margin: erpCardMargin,
    icon: Icons.account_balance_outlined,
    color: Colors.indigo,
    title: 'Tax Breakdown',
    rows: [
      for (final tax in record.taxLines)
        InfoRow(
          icon: Icons.percent_rounded,
          label:
              '${tax.taxType.isEmpty ? '—' : tax.taxType}'
              '${tax.isWithholding ? ' (withheld)' : ''}',
          value:
              '${erpOrDash(tax.code)} · ${erpAmount(tax.rate)} % of '
              '${erpMoney(tax.base)}\n${erpMoney(tax.amount)}',
        ),
      InfoRow(
        icon: Icons.summarize_outlined,
        label: 'VAT Added / AIT Withheld',
        value:
            '${erpMoney(record.totalVat)} / ${erpMoney(record.totalWithheld)}',
      ),
    ],
  );

  // ── Settlement ────────────────────────────────────────────────────────────

  static const _kinds = {
    'BILL': ('Bill', Colors.blueGrey),
    'PAYMENT': ('Payment', Colors.green),
    'ADJUSTMENT': ('Advance adjusted', Colors.blue),
    'DEBIT_NOTE': ('Debit note', Colors.indigo),
    'REVERSAL': ('Reversed', Colors.red),
  };

  Widget _settlement(VendorBillRecord record) {
    if (!record.isPosted && record.events.length <= 1) {
      return erpCentredSliver(
        const ErpMessage(
          icon: Icons.account_balance_wallet_outlined,
          text: 'Payments and settlements appear here once the bill is posted.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.only(top: 6, bottom: 88),
      sliver: SliverList.list(
        children: [
          if (record.paymentHold)
            InfoCardDetailed(
              margin: erpCardMargin,
              icon: Icons.pause_circle_outline_rounded,
              color: AppTheme.dangerColor,
              title: 'On Payment Hold',
              rows: [
                InfoRow(
                  icon: Icons.notes_rounded,
                  label: 'Reason',
                  value: record.holdReason.isEmpty
                      ? 'No reason given'
                      : record.holdReason,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Oldest-first payments skip this bill.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          for (final event in record.events)
            ErpCard(
              tag: _kinds[event.kind]?.$1 ?? event.kind,
              tagColor: _kinds[event.kind]?.$2 ?? Colors.blueGrey,
              title: event.document.isEmpty ? '—' : event.document,
              subtitle: event.description.isEmpty ? null : event.description,
              onTap: event.isAdjustment && _provider.canOpenAdjustment
                  ? () => _openAdjustment(record, event)
                  : null,
              details: [
                CardDetail('Date', erpDate(event.date)),
                CardDetail(
                  'Amount',
                  event.amount < 0
                      ? '− ${erpMoney(-event.amount)}'
                      : erpMoney(event.amount),
                ),
                CardDetail('Balance Owed', erpMoney(event.balance)),
              ],
            ),
          if (record.pending.isNotEmpty)
            InfoCardDetailed(
              margin: erpCardMargin,
              icon: Icons.hourglass_empty_rounded,
              color: Colors.orange,
              title: 'Awaiting Posting',
              rows: [
                for (final p in record.pending)
                  InfoRow(
                    icon: Icons.pending_outlined,
                    label:
                        '${p.kind == 'PAYMENT' ? 'Payment' : 'Adjustment'} '
                        '${p.document}',
                    value: '${erpMoney(p.amount)} · ${p.status}',
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
