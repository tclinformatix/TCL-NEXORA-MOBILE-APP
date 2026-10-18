import 'package:material_ui/material_ui.dart';

import '../../../models/loan/loan_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';
import 'loan_utils.dart';

/// The read-only cards of a loan's Details tab: the loan, who it is for, how it
/// is repaid, what it is for, the remarks and who created it.
///
/// Shared by the Loan Management details page and the employee's own (My Loan).
/// A borrower reading their own loan is told who it is for by the page title,
/// and the audit trail is the management side's, so they turn [showEmployee]
/// and [showAudit] off.
class LoanDetailsCards extends StatelessWidget {
  final LoanDetailModel details;
  final bool showEmployee;
  final bool showAudit;

  const LoanDetailsCards({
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
        _loanCard(context),
        if (showEmployee) _employeeCard(),
        _repaymentCard(context),
        if (details.purposeDisplay.isNotEmpty ||
            details.purpose.isNotEmpty ||
            details.reason.isNotEmpty)
          _purposeCard(context),
        _textCard(
          context,
          icon: Icons.notes_rounded,
          color: Colors.teal,
          title: 'Remarks',
          text: details.remarks,
          emptyText: 'No remarks provided.',
        ),
        if (showAudit) _auditCard(),
      ],
    );
  }

  Widget _loanCard(BuildContext context) {
    final color = loanStatusColor(details.status);
    return InfoCardDetailed(
      icon: Icons.request_quote_outlined,
      color: color,
      title: 'Loan Details',
      subtitle: 'Loan #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: loanStatusLabel(details.status),
            color: color,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Loan Type',
          value: _orDash(details.loanTypeName),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Loan Amount',
          value: formatAmount(details.loanAmount),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Loan Date',
          value: formatDate(details.loanDate),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Interest Rate',
          value: formatPercent(details.interestRate),
        ),
        if (details.approvedByName != null)
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Approved By',
            value:
                '${details.approvedByName}'
                '${details.approvedAt == null ? '' : ' • ${formatDateTime(details.approvedAt)}'}',
          ),
      ],
    );
  }

  Widget _employeeCard() {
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

  Widget _repaymentCard(BuildContext context) {
    final progress = details.repaidFraction;
    final cleared = (double.tryParse(details.remainingBalance) ?? 0) <= 0;
    return InfoCardDetailed(
      icon: Icons.event_repeat_rounded,
      color: Colors.blue,
      title: 'Repayment Terms',
      rows: [
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Repayment Start Date',
          value: formatDate(details.repaymentStartDate),
        ),
        InfoRow(
          icon: Icons.numbers_rounded,
          label: 'Total Installments',
          value: details.totalInstallments.toString(),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Installment Amount',
          value: formatAmount(details.installmentAmount),
        ),
        InfoRow(
          icon: Icons.download_done_rounded,
          label: 'Total Repaid',
          value: formatAmount(details.totalPaid),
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
                    'Repayment progress',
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
                color: cleared ? Colors.green : AppTheme.primaryColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// What the loan is for. An approver judging a request needs the applicant's
  /// own words, not just the figures.
  Widget _purposeCard(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final purpose = details.purposeDisplay.isNotEmpty
        ? details.purposeDisplay
        : details.purpose;
    return InfoCardDetailed(
      icon: Icons.help_outline_rounded,
      color: Colors.deepOrange,
      title: 'Purpose & Reason',
      rows: [
        if (purpose.isNotEmpty)
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Purpose',
            value: purpose,
          ),
        if (details.reason.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: Text(details.reason, style: textTheme.bodySmall),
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

  Widget _auditCard() {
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
