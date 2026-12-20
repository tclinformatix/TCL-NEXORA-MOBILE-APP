import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/investmentManagement/investment_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../utils/date_formats.dart';

// Building blocks of the investment features (My Investment Requests and
// Employee Investment Management): the formatters, the status colours, the list
// card and the message slivers both of their screens use.

final NumberFormat _amountFormat = NumberFormat.currency(
  symbol: '৳',
  decimalDigits: 2,
);

/// "30 Sep 2026", or an em dash for no date.
String formatInvestmentDate(DateTime? date) =>
    date == null ? '—' : dateFormat('dd MMM yyyy').format(date);

/// "৳1,124,500.00"
String formatInvestmentAmount(double amount) => _amountFormat.format(amount);

Color investmentStatusColor(String status) => switch (status) {
  'Draft' => Colors.blueGrey,
  'Pending' => Colors.orange,
  'Approved' => Colors.teal,
  'Rejected' => AppTheme.dangerColor,
  'Cancelled' => Colors.grey,
  _ => Colors.grey,
};

/// List card for one investment declaration: type + status, the employee (HR
/// only), the fiscal year, amount and dates, and when it was declared.
///
/// Shared by My Investment Requests (every row is the signed-in employee, so the
/// defaults suffice) and Employee Investment Management, which sets
/// [showEmployee] to say whose declaration it is and [onViewHistory] to add a
/// "View History" popup menu.
class InvestmentListCard extends StatelessWidget {
  final InvestmentListItemModel investment;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final bool showEmployee;
  final VoidCallback? onViewHistory;

  const InvestmentListCard({
    super.key,
    required this.investment,
    required this.onTap,
    this.statusLabels,
    this.showEmployee = false,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions = onViewHistory != null;
    final employee = investment.employee;
    return InkWell(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 0, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: 10,
                        right: hasActions ? 4 : 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                GenericChip(
                                  label: investment.typeLabel.isEmpty
                                      ? 'Investment #${investment.id}'
                                      : investment.typeLabel,
                                  color: AppTheme.secondaryColor,
                                ),
                                SolidColorChip(
                                  label: investmentStatusLabel(
                                    investment.status,
                                    statusLabels,
                                  ),
                                  color: investmentStatusColor(
                                    investment.status,
                                  ),
                                  fontSize: textTheme.labelLarge?.fontSize,
                                ),
                              ],
                            ),
                          ),
                          if (showEmployee && employee.fullName.isNotEmpty)
                            Text(
                              employee.displayName,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (onViewHistory != null)
                    PopupMenuButton<void>(
                      padding: EdgeInsets.zero,
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          onTap: onViewHistory,
                          child: const Text('View History'),
                        ),
                      ],
                    ),
                ],
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: ShapeDecoration(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  color: Colors.blueGrey.withAlpha(40),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Fiscal Year:',
                          value: investment.fiscalYear.isEmpty
                              ? '—'
                              : investment.fiscalYear,
                          style: textTheme.labelLarge,
                        ),
                        TitleValueText(
                          title: 'Amount:',
                          value: formatInvestmentAmount(investment.amount),
                          style: textTheme.labelLarge,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 24,
                      runSpacing: 2,
                      children: [
                        TitleValueText(
                          title: 'Invested:',
                          value: formatInvestmentDate(
                            investment.investmentDate,
                          ),
                          style: textTheme.labelLarge,
                        ),
                        if (investment.maturityDate != null)
                          TitleValueText(
                            title: 'Matures:',
                            value: formatInvestmentDate(
                              investment.maturityDate,
                            ),
                            style: textTheme.labelLarge,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Declared ${formatInvestmentDate(investment.declarationDate)}',
                      style: textTheme.labelLarge,
                    ),
                  ),
                  if (investment.createdByHr)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GenericChip(
                        label: 'Added by HR',
                        color: Colors.orange,
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A centred message filling the rest of the screen (load errors, prompts).
class InvestmentMessageSliver extends StatelessWidget {
  final String message;

  const InvestmentMessageSliver({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

/// The empty list: "No Results Found" when [filtered], otherwise the feature's
/// own [emptyMessage], with an optional [action] (create).
class InvestmentEmptySliver extends StatelessWidget {
  final bool filtered;
  final String emptyMessage;
  final Widget? action;

  const InvestmentEmptySliver({
    super.key,
    required this.filtered,
    required this.emptyMessage,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              filtered ? Icons.search_off_rounded : Icons.trending_up_rounded,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : 'No Investment Declarations',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered ? 'Try adjusting your search or filters.' : emptyMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            if (action != null && !filtered) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
