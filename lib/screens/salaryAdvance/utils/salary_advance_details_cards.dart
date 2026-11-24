import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import 'salary_advance_utils.dart';

/// The read-only cards of a salary advance's Details tab: the advance, who it is
/// for, how it is recovered, the reason and remarks, and who created it.
///
/// Shared by the management details page and the employee's own (My Advance).
/// An employee reading their own advance is told who it is for by the page
/// title, and the audit trail is the management side's, so they turn
/// [showEmployee] and [showAudit] off.
class SalaryAdvanceDetailsCards extends StatelessWidget {
  final SalaryAdvanceDetailModel details;
  final bool showEmployee;
  final bool showAudit;

  const SalaryAdvanceDetailsCards({
    super.key,
    required this.details,
    this.showEmployee = true,
    this.showAudit = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _advanceCard(context, details),
        if (showEmployee) _employeeCard(details),
        _recoveryCard(context, details),
        _textCard(
          context,
          icon: Icons.help_outline_rounded,
          color: Colors.deepOrange,
          title: 'Reason for Advance',
          text: details.reason,
          emptyText: 'No reason provided.',
        ),
        _textCard(
          context,
          icon: Icons.notes_rounded,
          color: Colors.teal,
          title: 'Remarks',
          text: details.remarks,
          emptyText: 'No remarks provided.',
        ),
        if (showAudit) _auditCard(details),
      ],
    );
  }

  Widget _advanceCard(BuildContext context, SalaryAdvanceDetailModel details) {
    final color = salaryAdvanceStatusColor(details.status);
    final source = details.emergencySource;
    return InfoCardDetailed(
      icon: Icons.request_quote_outlined,
      color: color,
      title: 'Advance Details',
      subtitle: 'Advance #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: salaryAdvanceStatusLabel(details.status),
            color: color,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Advance Amount',
          value: formatAmount(details.advanceAmount),
        ),
        // Paid in parts: what has gone out, and (while part-paid) what is left.
        if (_showsDisbursed(details))
          InfoRow(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Disbursed Amount',
            value: disbursedSummary(details),
          ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Advance Date',
          value: formatDate(details.advanceDate),
        ),
        if (details.purposeDisplay.isNotEmpty)
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Purpose',
            value: details.purposeDisplay,
          ),
        if (details.approvedByName != null)
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Approved By',
            value:
                '${details.approvedByName}'
                '${details.approvedAt == null ? '' : ' • ${formatDateTime(details.approvedAt)}'}',
          ),
        if (source != null)
          InfoRow(
            icon: Icons.move_to_inbox_outlined,
            label: 'Raised For',
            value:
                'Emergency request #${source.id} (${source.payPeriodName}, ${formatAmount(source.amount)})',
          ),
      ],
    );
  }

  static bool _showsDisbursed(SalaryAdvanceDetailModel details) =>
      details.hasDisbursement ||
      details.status == 'APPROVED' ||
      details.status == 'DISBURSED';

  /// `1,000.00`, or `1,000.00 (500.00 left to disburse)` while some is owed.
  static String disbursedSummary(SalaryAdvanceDetailModel details) {
    final left = double.tryParse(details.outstandingToDisburse) ?? 0;
    final paid = formatAmount(details.disbursedTotal);
    return left > 0
        ? '$paid (${formatAmount(details.outstandingToDisburse)} left to disburse)'
        : paid;
  }

  Widget _employeeCard(SalaryAdvanceDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      subtitle: details.displayName.isEmpty ? null : details.displayName,
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: _orDash(
            employee.employeeId.isEmpty
                ? details.employeeId
                : employee.employeeId,
          ),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Company',
          value: _orDash(employee.companyName),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Department',
          value: _orDash(employee.department),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: _orDash(employee.designation),
        ),
      ],
    );
  }

  Widget _recoveryCard(BuildContext context, SalaryAdvanceDetailModel details) {
    // A converted advance was paid as salary: it is settled, not recovered.
    final progress = details.isConverted ? 1.0 : details.recoveredFraction;
    final cleared = (double.tryParse(details.remainingBalance) ?? 0) <= 0;
    final singlePeriod = isSinglePeriodAdvance(details.recoveryInstallments);
    return InfoCardDetailed(
      icon: Icons.event_repeat_rounded,
      color: Colors.blue,
      title: 'Recovery Information',
      rows: [
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Recovery Start Period',
          value: _orDash(details.recoveryPeriodName),
        ),
        // An advance is repaid in full from one salary, so "installments"
        // only describes the ones raised before that rule.
        InfoRow(
          icon: Icons.numbers_rounded,
          label: 'Recovery Plan',
          value: singlePeriod
              ? 'Repaid in full from one salary'
              : recoveryPlanLabel(details.recoveryInstallments),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: singlePeriod ? 'Recovered From Salary' : 'Installment Amount',
          value: formatAmount(details.installmentAmount),
        ),
        InfoRow(
          icon: Icons.playlist_add_check_rounded,
          label: singlePeriod ? 'Recovery Status' : 'Recovered Installments',
          value: details.isConverted
              ? 'Paid as salary'
                    '${details.convertedAmount > 0 ? ' (${formatAmount(details.convertedAmount.toString())})' : ''}'
                    ' — nothing to recover'
              : singlePeriod
              ? (cleared ? 'Recovered' : 'Awaiting payroll')
              : '${details.recoveredInstallments} / ${details.recoveryInstallments}',
        ),
        InfoRow(
          icon: Icons.download_done_rounded,
          label: 'Total Recovered',
          value: formatAmount(details.totalRecovered),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Remaining Balance',
          value: formatAmount(details.remainingBalance),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recovery progress',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    '${(progress * 100).toStringAsFixed(1)}%',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: progress,
                minHeight: 8,
                color:
                    cleared ||
                        details.isConverted ||
                        details.status == 'RECOVERED'
                    ? Colors.green
                    : AppTheme.primaryColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _textCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    required String emptyText,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final hasText = text.isNotEmpty;
    return InfoCardDetailed(
      icon: icon,
      color: color,
      title: title,
      rows: [
        SizedBox(
          width: double.infinity,
          child: Text(
            hasText ? text : emptyText,
            style: hasText
                ? textTheme.bodySmall
                : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(SalaryAdvanceDetailModel details) {
    String actor(SalaryAdvanceActor? who) => who == null || who.fullName.isEmpty
        ? '—'
        : '${who.fullName}${who.employeeId.isEmpty ? '' : ' (${who.employeeId})'}';
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Created By',
          value: actor(details.createdBy),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created',
          value: formatDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Updated By',
          value: actor(details.updatedBy),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatDateTime(details.updatedAt),
        ),
      ],
    );
  }
}

String _orDash(String value) => value.isEmpty ? '—' : value;
