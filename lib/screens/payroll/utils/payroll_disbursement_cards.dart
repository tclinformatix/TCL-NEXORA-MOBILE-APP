import 'package:material_ui/material_ui.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'payroll_disbursement_utils.dart';
import 'payroll_disbursement_widgets.dart';
import '../../salaryAdvance/utils/salary_advance_details_tabs.dart'
    show SalaryAdvanceVoucherLink;

const _cardShape = RoundedSuperellipseBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
);

TextStyle? _bold(BuildContext context, {Color? color}) => Theme.of(
  context,
).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold, color: color);

/// One run in the disbursement queue: the run and its pay period, who it
/// covers, how far the money has gone and what is still to pay.
class PayrollRunCard extends StatelessWidget {
  final PayrollDisbursementRun run;
  final VoidCallback onTap;

  const PayrollRunCard({super.key, required this.run, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final locations = run.locationSummary;

    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          run.runName,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.textTheme.bodyMedium?.color,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          [
                            run.payPeriodName,
                            if (run.approvedAt != null)
                              'approved ${payrollDate(run.approvedAt)}',
                          ].join(' · '),
                          style: labelStyle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SolidColorChip(
                    label: '${run.recordCount} people',
                    color: AppTheme.secondaryColor,
                    labelStyle: labelStyle?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (locations.isNotEmpty)
                Row(
                  spacing: 6,
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: labelStyle?.fontSize,
                      color: labelStyle?.color,
                    ),
                    Expanded(
                      child: Text(
                        locations,
                        style: labelStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              PayrollProgressSummary(
                compact: true,
                netTotal: run.netTotal,
                paidTotal: run.paidTotal,
                heldAmount: run.heldAmount,
                partialCount: run.partialCount,
                heldCount: run.heldCount,
              ),
              Row(
                children: [
                  Text('Still to pay', style: labelStyle),
                  const Spacer(),
                  Text(
                    payrollMoney(run.outstandingTotal),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  Text('  of ${payrollMoney(run.netTotal)}', style: labelStyle),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A salary's payment state as a pill: Unpaid, Part paid, Paid or On hold.
class PayrollSalaryStateChip extends StatelessWidget {
  final PayrollDisbursementRecord record;

  const PayrollSalaryStateChip({super.key, required this.record});

  @override
  Widget build(BuildContext context) {
    final state = payrollSalaryState(record);
    return SolidColorChip(
      label: payrollSalaryStateLabel(state),
      color: payrollSalaryStateColor(state),
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// One employee's salary in a run. [showOwed] is the To Pay view (net, paid,
/// owed); the Paid view drops "owed" and shows the payment date instead.
///
/// The horizontal inset belongs to the `SelectableListItem` around it.
class PayrollRecordCard extends StatelessWidget {
  final PayrollDisbursementRecord record;
  final bool showOwed;
  final bool showPaymentDate;

  /// An emergency request is open for this salary; paying it settles it.
  final bool hasEmergencyRequest;

  /// The vouchers the salary was paid against (the Paid tab).
  final bool showVouchers;

  /// Opens a voucher in Accounting, by its journal entry id.
  final ValueChanged<String>? onOpenVoucher;

  const PayrollRecordCard({
    super.key,
    required this.record,
    this.showOwed = true,
    this.showPaymentDate = false,
    this.hasEmergencyRequest = false,
    this.showVouchers = false,
    this.onOpenVoucher,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final method = record.methodValue;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                GenericChip(
                  label: record.employeeId,
                  color: AppTheme.secondaryColor,
                  fontSize: labelStyle?.fontSize,
                ),
                PayrollSalaryStateChip(record: record),
                if (hasEmergencyRequest)
                  GenericChip(
                    label: 'Emergency request',
                    color: Colors.orange,
                    fontSize: labelStyle?.fontSize,
                  ),
              ],
            ),
            Text(
              record.employeeFullName,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (record.designation.isNotEmpty || record.locationName.isNotEmpty)
              Text(
                [
                  record.designation,
                  record.locationName,
                ].where((s) => s.isNotEmpty).join(' · '),
                style: labelStyle,
              ),
            Wrap(
              spacing: 24,
              runSpacing: 2,
              children: [
                TitleValueText(
                  title: 'Net:',
                  value: payrollMoney(record.netSalary),
                  style: labelStyle,
                ),
                TitleValueText(
                  title: 'Paid:',
                  value: payrollMoney(record.amountPaid),
                  style: labelStyle,
                  valueStyle: record.amountPaid > 0
                      ? _bold(context, color: Colors.green)
                      : null,
                ),
                if (showOwed)
                  TitleValueText(
                    title: 'Owed:',
                    value: payrollMoney(record.outstanding),
                    style: labelStyle,
                    valueStyle: _bold(context, color: AppTheme.primaryColor),
                  ),
                if (method.isNotEmpty)
                  TitleValueText(
                    title: 'Paid by:',
                    value: payrollMethodLabel(method),
                    style: labelStyle,
                  ),
                if (showPaymentDate)
                  TitleValueText(
                    title: 'Payment date:',
                    value: payrollDate(record.lastPaymentDate),
                    style: labelStyle,
                  ),
              ],
            ),
            if (showVouchers)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text('Voucher:', style: labelStyle),
                  Expanded(
                    child: record.vouchers.isEmpty
                        ? Text('—', style: labelStyle)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 4,
                            children: [
                              for (final voucher in record.vouchers)
                                SalaryAdvanceVoucherLink(
                                  voucher: voucher,
                                  onOpen: onOpenVoucher,
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            if (record.hasBankAccount)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Icon(
                    Icons.account_balance_outlined,
                    size: labelStyle?.fontSize,
                    color: labelStyle?.color,
                  ),
                  Expanded(
                    child: Text(
                      [
                        record.bankName,
                        record.accountNumber,
                        record.branchName,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      style: labelStyle,
                    ),
                  ),
                ],
              ),
            if (record.onHold && record.hold != null)
              Text(
                'Held: ${record.hold!.categoryDisplay}'
                '${record.hold!.reason.isEmpty ? '' : ' — ${record.hold!.reason}'}',
                style: labelStyle?.copyWith(color: AppTheme.dangerColor),
              ),
          ],
        ),
      ),
    );
  }
}

/// The foot of the Paid list: what was disbursed to the people on this page,
/// as the web totals under its Paid column. Page-scoped, so it says so.
class PayrollPaidTotalCard extends StatelessWidget {
  final List<PayrollDisbursementRecord> records;

  /// Whether the server has more than [records]: the total is then not final.
  final bool hasMore;

  const PayrollPaidTotalCard({
    super.key,
    required this.records,
    this.hasMore = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = records.length;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'Disbursed Amount',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    hasMore
                        ? 'Total of the $count loaded so far'
                        : 'Total of the $count paid',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            Text(
              payrollMoney(payrollPaidTotal(records)),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One payment against a record: an employee's share of a batch. A reversed
/// payment is struck through, not hidden.
class PayrollPaymentCard extends StatelessWidget {
  final PayrollDisbursementPayment payment;

  const PayrollPaymentCard({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final reversed = payment.isReversed;
    final strike = reversed ? TextDecoration.lineThrough : null;

    final Color partColor = reversed
        ? Colors.grey
        : payment.isFinal
        ? Colors.green
        : Colors.orange;
    final partLabel = reversed
        ? 'Reversed'
        : payment.isFinal
        ? 'Final'
        : 'Part';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GenericChip(
                        label: payment.employeeId,
                        color: AppTheme.secondaryColor,
                        fontSize: labelStyle?.fontSize,
                      ),
                      SolidColorChip(
                        label: partLabel,
                        color: partColor,
                        labelStyle: labelStyle?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  payrollMoney(payment.amount),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    decoration: strike,
                    color: reversed ? Colors.grey : AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            Text(
              payment.employeeFullName,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                decoration: strike,
              ),
            ),
            Wrap(
              spacing: 24,
              runSpacing: 2,
              children: [
                TitleValueText(
                  title: 'Date:',
                  value: payrollDate(payment.paymentDate),
                  style: labelStyle,
                ),
                TitleValueText(
                  title: 'Method:',
                  value: payrollMethodLabel(payment.paymentMethod),
                  style: labelStyle,
                ),
                if (payment.adviceReference.isNotEmpty)
                  TitleValueText(
                    title: 'Advice:',
                    value: payment.adviceReference,
                    style: labelStyle,
                  ),
                if (payment.voucher != null &&
                    payment.voucher!.voucherNo.isNotEmpty)
                  TitleValueText(
                    title: 'Voucher:',
                    value: payment.voucher!.voucherNo,
                    style: labelStyle,
                  ),
                if (payment.paidByName.isNotEmpty)
                  TitleValueText(
                    title: 'By:',
                    value: payment.paidByName,
                    style: labelStyle,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A salary hold: why it was placed and by whom, and — once released — who
/// released it and the note they left, so "why was this person paid late?"
/// is answered without opening the audit log.
///
/// The horizontal inset belongs to the `SelectableListItem` around it.
class PayrollHoldCard extends StatelessWidget {
  final PayrollSalaryHold hold;

  /// The register spans runs, so it names the run; a run's own tab does not.
  final bool showRun;

  const PayrollHoldCard({super.key, required this.hold, this.showRun = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final active = hold.isActive;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: _cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GenericChip(
                        label: hold.employeeId,
                        color: AppTheme.secondaryColor,
                        fontSize: labelStyle?.fontSize,
                      ),
                      SolidColorChip(
                        label: active ? 'On hold' : 'Released',
                        color: active ? AppTheme.dangerColor : Colors.green,
                        labelStyle: labelStyle?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hold.outstanding != null)
                  Text(
                    payrollMoney(hold.outstanding!),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            if (hold.employeeFullName.isNotEmpty)
              Text(
                hold.employeeFullName,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (showRun && hold.runName.isNotEmpty)
              Text(
                [
                  hold.runName,
                  hold.payPeriodName,
                ].where((s) => s.isNotEmpty).join(' · '),
                style: labelStyle,
              ),
            OutlinedChip(
              label: hold.categoryDisplay.isEmpty
                  ? hold.category
                  : hold.categoryDisplay,
              color: AppTheme.dangerColor,
              fontSize: labelStyle?.fontSize,
            ),
            if (hold.reason.isNotEmpty) Text(hold.reason),
            Text(
              'Held ${payrollDate(hold.heldAt)}'
              '${hold.heldByName.isEmpty ? '' : ' by ${hold.heldByName}'}',
              style: labelStyle,
            ),
            if (!active) ...[
              Text(
                'Released ${payrollDate(hold.releasedAt)}'
                '${hold.releasedByName.isEmpty ? '' : ' by ${hold.releasedByName}'}',
                style: labelStyle?.copyWith(color: Colors.green),
              ),
              if (hold.releaseNote.isNotEmpty)
                Text(hold.releaseNote, style: labelStyle),
            ],
          ],
        ),
      ),
    );
  }
}

/// A salary advice letter raised against the run. [onDisburse] is offered on
/// an issued letter to someone who may pay.
class PayrollAdviceCard extends StatelessWidget {
  final PayrollBankAdvice advice;
  final VoidCallback? onTap;
  final VoidCallback? onDisburse;

  const PayrollAdviceCard({
    super.key,
    required this.advice,
    this.onTap,
    this.onDisburse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      advice.referenceNo,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  SolidColorChip(
                    label: advice.statusDisplay.isEmpty
                        ? advice.status
                        : advice.statusDisplay,
                    color: payrollAdviceStatusColor(advice.status),
                    labelStyle: labelStyle?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 24,
                runSpacing: 2,
                children: [
                  TitleValueText(
                    title: 'Date:',
                    value: payrollDate(advice.adviceDate),
                    style: labelStyle,
                  ),
                  TitleValueText(
                    title: 'People:',
                    value: '${advice.employeeCount}',
                    style: labelStyle,
                  ),
                  TitleValueText(
                    title: 'Total:',
                    value: payrollMoney(advice.totalAmount),
                    style: labelStyle,
                    valueStyle: _bold(context),
                  ),
                ],
              ),
              if (advice.bankName.isNotEmpty)
                Text(
                  [
                    advice.bankName,
                    advice.branchName,
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: labelStyle,
                ),
              if (advice.locationNames.isNotEmpty)
                Text(advice.locationNames, style: labelStyle),
              if (onDisburse != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: onDisburse,
                    icon: const Icon(Icons.payments_outlined),
                    label: Text('Disburse ${advice.referenceNo}'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
