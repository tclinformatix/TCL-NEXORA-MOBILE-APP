import 'package:material_ui/material_ui.dart';

import '../../../models/messFooding/mess_fooding_entry_models.dart';
import '../../../models/messFooding/mess_fooding_header_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'mess_fooding_utils.dart';

/// The header's money in four lines. "Collectable" and "collected" are different
/// numbers: the first is what the sheet charges the employees, the second what
/// payroll could actually withhold (and what the accrual voucher credits). The
/// gap is money still owed, so the collected line turns to a warning while there
/// is one rather than reading as "all of it came in".
class MessFoodingSummaryCard extends StatelessWidget {
  final MessFoodingTotals totals;

  const MessFoodingSummaryCard({super.key, required this.totals});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outstanding = totals.outstanding > 0;
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Financial Summary',
      rows: [
        InfoRow(
          icon: Icons.wallet_outlined,
          label: 'Total Disbursed',
          value: formatMessFoodingAmount(totals.credited),
        ),
        InfoRow(
          icon: Icons.card_giftcard_rounded,
          label: 'Collectable From Payroll',
          value: formatMessFoodingAmount(totals.debited),
        ),
        InfoRow(
          icon: Icons.check_circle_outline_rounded,
          iconColor: outstanding ? Colors.orange : null,
          label: 'Collected By Payroll',
          valueWidget: Text(
            formatMessFoodingAmount(totals.collectedByPayroll),
            textAlign: TextAlign.end,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: outstanding ? Colors.orange : null,
            ),
          ),
        ),
        InfoRow(
          icon: Icons.savings_outlined,
          label: 'Net Balance',
          value: formatMessFoodingAmount(totals.netBalance),
        ),
      ],
    );
  }
}

/// What payroll withheld against the header, run by run, and where it went in
/// the ledger. Not an error and not an empty state to apologise for: a header
/// is normally charged long before the payroll run that collects it is
/// approved.
class MessFoodingPayrollCollectionsCard extends StatelessWidget {
  final List<MessFoodingPayrollCollectionModel> collections;

  const MessFoodingPayrollCollectionsCard({
    super.key,
    required this.collections,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = collections.fold<double>(0, (sum, c) => sum + c.amount);
    final shortfall = collections.fold<double>(
      0,
      (sum, c) => sum + c.shortfall,
    );

    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: Colors.green,
      title: 'Collected by Payroll',
      subtitle: collections.isEmpty ? null : formatMessFoodingAmount(total),
      rows: [
        if (collections.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No payroll run has collected against this header yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.textTheme.labelLarge?.color,
              ),
            ),
          )
        else ...[
          for (final collection in collections)
            _CollectionRunTile(collection: collection),
          if (shortfall > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Colors.orange,
                  ),
                  Expanded(
                    child: Text(
                      '${formatMessFoodingAmount(shortfall)} of what was '
                      'charged could not be withheld from salaries and is '
                      'carried forward as an outstanding deduction.',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _CollectionRunTile extends StatelessWidget {
  final MessFoodingPayrollCollectionModel collection;

  const _CollectionRunTile({required this.collection});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    final name = collection.payrollRunName.isEmpty
        ? 'Run #${collection.payrollRunId}'
        : collection.payrollRunName;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: ShapeDecoration(
        color: Colors.blueGrey.withAlpha(40),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            name,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          if (collection.payPeriod.isNotEmpty)
            Text(collection.payPeriod, style: theme.textTheme.labelLarge),
          Wrap(
            spacing: 24,
            runSpacing: 2,
            children: [
              TitleValueText(
                title: 'Employees:',
                value: '${collection.employeeCount}',
                style: theme.textTheme.labelLarge,
              ),
              TitleValueText(
                title: 'Charged:',
                value: formatMessFoodingAmount(collection.debitedAmount),
                style: theme.textTheme.labelLarge,
              ),
              TitleValueText(
                title: 'Collected:',
                value: formatMessFoodingAmount(collection.amount),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (collection.shortfall > 0)
                GenericChip(
                  label:
                      '${formatMessFoodingAmount(collection.shortfall)} short',
                  color: Colors.orange,
                  fontSize: chipSize,
                ),
              if (collection.hasVoucher)
                GenericChip(
                  label: [
                    if (collection.voucherNo != null &&
                        collection.voucherNo!.isNotEmpty)
                      collection.voucherNo!,
                    if (collection.voucherStatus != null &&
                        collection.voucherStatus!.isNotEmpty)
                      collection.voucherStatus!,
                  ].join(' · '),
                  color: messFoodingVoucherStatusColor(
                    collection.voucherStatus,
                  ),
                  fontSize: chipSize,
                )
              else
                // No voucher yet is a real state — the salary was withheld and
                // the accrual has not posted — so it is said, not left blank.
                GenericChip(
                  label: 'Not posted yet',
                  color: Colors.grey,
                  fontSize: chipSize,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A header's status as a solid chip.
class MessFoodingStatusChip extends StatelessWidget {
  final String status;
  final double? fontSize;

  const MessFoodingStatusChip({super.key, required this.status, this.fontSize});

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: status.isEmpty ? '—' : status,
      color: messFoodingStatusColor(status),
      fontSize: fontSize,
    );
  }
}
