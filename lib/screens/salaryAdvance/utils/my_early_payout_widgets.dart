import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/my_early_payout_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart';
import 'salary_advance_utils.dart';
import '../../../utils/date_formats.dart';

// Building blocks of the My Early Payouts feature: the date-time formatter, the
// list card and the two message slivers both of its screens use.

/// "08 Sep 2026, 03:16 PM", or an em dash for no date.
String formatEarlyPayoutDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

/// "November 2026 • payout test 4" — whichever of the two is known.
Widget earlyPayoutRunDisplay({
  required String payPeriodName,
  required String payrollRunName,
  required int payrollRunId,
  required TextStyle? textStyle,
}) {
  final parts = [
    payPeriodName,
    payrollRunName,
  ].where((part) => part.isNotEmpty).toList();
  return Wrap(
    spacing: 24,
    runSpacing: 2,
    children: parts.isNotEmpty ? [
      if (payPeriodName.isNotEmpty)...[
        TitleValueText(
          title: 'Period:',
          value: payPeriodName,
          style: textStyle,
        ),
      ],

      if (payrollRunName.isNotEmpty)...[
        TitleValueText(
          title: 'Run:',
          value: payrollRunName,
          style: textStyle,
        ),
      ],
    ] : [
      Text(
        'Run #$payrollRunId',
        style: textStyle,
      ),
    ],
  );
}

/// The few words under a status that payroll, not the request, put there.
const String earlyPayoutViaPayroll = 'via payroll';
const String earlyPayoutViaEmergencyRecord = 'via emergency record';

/// [earlyPayoutViaEmergencyRecord] when an emergency record's payment closed
/// the request, else [earlyPayoutViaPayroll].
String earlyPayoutClosedVia(int? emergencyRecordId) => emergencyRecordId == null
    ? earlyPayoutViaPayroll
    : earlyPayoutViaEmergencyRecord;

/// Why a request closed by itself: its salary was paid in full outside it. A
/// request cancelled that way is not a refusal, so it reads as neutral.
///
/// When an emergency record's payment closed it, the notice names that record
/// and, given [onOpenEmergencyRecord], offers to open it.
class EarlyPayoutAutoClosedNotice extends StatelessWidget {
  final MyEarlyPayoutDetailModel details;
  final void Function(int recordId)? onOpenEmergencyRecord;

  const EarlyPayoutAutoClosedNotice({
    super.key,
    required this.details,
    this.onOpenEmergencyRecord,
  });

  @override
  Widget build(BuildContext context) {
    final from = details.autoClosedFrom;
    if (from == null) return const SizedBox.shrink();
    final emergencyId = details.closedByEmergencyRecord;

    final paid = details.status == 'PAID';
    final previous = switch (from) {
      'DRAFT' => 'a draft',
      'PENDING' => 'awaiting approval',
      'APPROVED' => 'approved',
      _ => from.toLowerCase(),
    };
    final run = details.payrollRunName.isEmpty
        ? 'this payroll run'
        : details.payrollRunName;
    final at = details.autoClosedAt;
    final when = at == null
        ? ''
        : ' on ${dateFormat('dd MMM yyyy').format(at.toLocal())}';
    final outcome = paid
        ? 'It is marked paid; no further payout is needed.'
        : 'There is nothing left to collect, so it was cancelled.';

    if (emergencyId != null) {
      final record = 'emergency record #$emergencyId';
      final open = onOpenEmergencyRecord;
      final textTheme = Theme.of(context).textTheme;
      return OutlinedInfoCard(
        isExpanded: true,
        icon: paid ? Icons.check_circle_rounded : Icons.info_outline_rounded,
        color: paid ? Colors.green : Colors.blueGrey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              paid ? 'Paid from $record' : 'Closed: salary paid from $record',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'The salary for $run was paid in full$when from $record, while '
              'this request was $previous. That one payment (and its one '
              'voucher) settled both. $outcome If that payroll payment is '
              'reversed, the request reopens as it was.',
              style: textTheme.bodySmall,
            ),
            if (open != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => open(emergencyId),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text('Open emergency record #$emergencyId'),
                ),
              ),
          ],
        ),
      );
    }

    return OutlinedInfoCard(
      isExpanded: true,
      icon: paid ? Icons.check_circle_rounded : Icons.info_outline_rounded,
      color: paid ? Colors.green : Colors.blueGrey,
      title: paid
          ? 'Paid through payroll disbursement'
          : 'Closed: salary already paid through payroll',
      message:
          'The salary for $run was paid in full$when outside this request, '
          'while the request was $previous. $outcome '
          'If that payroll payment is reversed, the request reopens as it was.',
    );
  }
}

/// List card for one early payout: number + status, the payroll run it draws
/// from, the requested amount, the reason and the creation time.
///
/// Shared by My Early Payouts (every row is the signed-in employee, so the
/// defaults suffice) and Employee Early Payouts, which sets [showEmployee] to say
/// whose request it is and [onViewHistory] to add a "View History" popup menu.
class MyEarlyPayoutListCard extends StatelessWidget {
  final MyEarlyPayoutListItemModel request;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final bool showEmployee;
  final VoidCallback? onViewHistory;

  const MyEarlyPayoutListCard({
    super.key,
    required this.request,
    required this.onTap,
    this.statusLabels,
    this.showEmployee = false,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions = onViewHistory != null;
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
                      padding: EdgeInsets.only(top: 10, right: hasActions ? 4 : 10),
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
                                  label: 'Request #${request.id}',
                                  color: AppTheme.secondaryColor,
                                ),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    SolidColorChip(
                                      label: earlyPayoutStatusLabel(
                                        request.status,
                                        statusLabels,
                                      ),
                                      color: salaryAdvanceStatusColor(
                                        request.status,
                                      ),
                                      fontSize: textTheme.labelLarge?.fontSize,
                                    ),
                                    if (request.autoClosedFrom != null)
                                      Text(
                                        earlyPayoutClosedVia(
                                          request.closedByEmergencyRecord,
                                        ),
                                        style: textTheme.labelMedium,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          if (showEmployee && request.employeeName.isNotEmpty)...[
                            Text(
                              request.employeeId.isEmpty
                                  ? request.employeeName
                                  : '${request.employeeName} (${request.employeeId})',
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (hasActions)...[
                    if (onViewHistory != null)...[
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
                  ],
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
                    earlyPayoutRunDisplay(
                      payPeriodName: request.payPeriodName,
                      payrollRunName: request.payrollRunName,
                      payrollRunId: request.payrollRunId,
                      textStyle: textTheme.labelLarge,
                    ),

                    TitleValueText(
                      title: 'Requested Amount:',
                      value: formatPayrollAmount(request.amount),
                      style: textTheme.labelLarge,
                    ),

                    if (request.reason.isNotEmpty)...[
                      TitleValueText(
                        title: 'Reason:',
                        value: request.reason,
                        style: textTheme.labelLarge,
                        maxLines: 2,
                        textOverflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

              Text(
                'Created ${formatEarlyPayoutDateTime(request.createdAt)}',
                style: textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A centred message filling the rest of the screen (load errors, prompts).
class EarlyPayoutMessageSliver extends StatelessWidget {
  final String message;

  const EarlyPayoutMessageSliver({super.key, required this.message});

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
/// own empty state, with an optional [action] (create).
class EarlyPayoutEmptySliver extends StatelessWidget {
  final bool filtered;
  final Widget? action;

  const EarlyPayoutEmptySliver({
    super.key,
    required this.filtered,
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
              filtered ? Icons.search_off_rounded : Icons.payments_outlined,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : 'No Early Payouts',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'Try adjusting your search or filters.'
                  : 'You have not requested any early payouts yet.',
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
