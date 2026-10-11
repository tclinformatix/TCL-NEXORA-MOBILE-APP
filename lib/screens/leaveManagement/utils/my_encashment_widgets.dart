import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/screens/attendance/widgets/analytics_kpi_tile.dart';
import 'package:nexora/widgets/general/bullet_list.dart';

import '../../../models/leaveManagement/my_encashment_request_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/kpi_grid.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import 'employee_leave_management_utils.dart';
import 'my_leave_balance_widgets.dart';

// Building blocks of the My Encashment Requests feature: formatters, the status
// colour, the year summary card (also the policy/balance panel of the create
// form) and the list card. Feature-owned; the KPI tile is borrowed from the
// Leave Balance dashboard, which it deliberately matches.

const _balanceColor = Color(0xFF4A9BFF);
const _usableColor = Color(0xFF22C55E);
const _rateColor = Color(0xFFF5B301);
const _requestsColor = Color(0xFF9035E3);

final _amountFormat = NumberFormat('#,##0.00');

/// "৳4,000.00"
String formatEncashmentAmount(double amount) =>
    '৳${_amountFormat.format(amount)}';

Color encashmentStatusColor(String status) {
  return switch (status.toLowerCase()) {
    'draft' => Colors.blue.shade600,
    _ => employeeLeaveStatusColor(status),
  };
}

/// Green "Eligible" / amber "Policy Ineligible" pill.
class EncashmentEligibilityChip extends StatelessWidget {
  final bool canEncash;

  const EncashmentEligibilityChip({super.key, required this.canEncash});

  @override
  Widget build(BuildContext context) {
    return OutlinedChip(
      label: canEncash ? 'Eligible' : 'Policy Ineligible',
      color: canEncash ? Colors.green : Colors.orange,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// The "Encashment Conditions" warning listing why encashing isn't possible.
class EncashmentReasonsCard extends StatelessWidget {
  final List<String> reasons;

  const EncashmentReasonsCard({super.key, required this.reasons});

  @override
  Widget build(BuildContext context) {
    const color = Colors.orange;
    return OutlinedInfoCard(
      icon: Icons.report_gmailerrorred_rounded,
      color: color,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'Encashment Conditions:',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
          BulletList(items: reasons, color: color),
        ],
      ),
    );
  }
}

/// "Earned Leave Encashment Summary (2026)": policy line, eligibility pill, the
/// four headline figures, a link to an in-progress request and — when the
/// employee can't encash — the reasons why.
class EncashmentSummaryCard extends StatelessWidget {
  final MyEncashableModel encashable;
  final VoidCallback? onViewOpenRequest;

  const EncashmentSummaryCard({
    super.key,
    required this.encashable,
    this.onViewOpenRequest,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final percentage = encashable.encashmentPercentage;
    final rate = percentage == percentage.truncateToDouble()
        ? percentage.toInt().toString()
        : percentage.toStringAsFixed(2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 24,
            runSpacing: 6,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${encashable.leaveType} Encashment Summary '
                    '(${encashable.year})',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Policy: ${encashable.leaveType} • '
                    'Encashable Rate: $rate%',
                    style: textTheme.labelMedium,
                  ),
                ],
              ),
              EncashmentEligibilityChip(canEncash: encashable.canEncash),
            ],
          ),
        ),

        KpiGrid(
          tiles: [
            AnalyticsKpiTile(
              icon: Icons.beach_access_outlined,
              label: 'Usable Earned Balance',
              value: formatLeaveDaysLabel(encashable.usableBalance),
              color: _balanceColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.payments_outlined,
              label: 'Max Encashable',
              value: formatLeaveDaysLabel(encashable.maxEncashableDays),
              color: _usableColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.sell_outlined,
              label: 'Daily Valuation Rate',
              value: formatEncashmentAmount(encashable.salaryPerDay),
              color: _rateColor,
            ),
            AnalyticsKpiTile(
              icon: Icons.pending_actions_rounded,
              label: 'Requests Remaining',
              value:
                  '${encashable.requestsRemaining} / '
                  '${encashable.requestsAllowedPerYear}',
              color: _requestsColor,
            ),
          ],
        ),
        if (encashable.openRequestId != null)
          OutlinedInfoCard(
            icon: Icons.timelapse_rounded,
            color: Colors.cyan,
            isExpanded: true,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text.rich(
                  TextSpan(
                    text: 'You have an open encashment request in progress: ',
                    style: textTheme.labelLarge?.copyWith(color: Colors.cyan),
                    children: [
                      TextSpan(
                        text: 'Request #${encashable.openRequestId}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                if (onViewOpenRequest != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onViewOpenRequest,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      iconAlignment: IconAlignment.end,
                      label: const Text('View Request'),
                    ),
                  ),
              ],
            ),
          ),
        if (encashable.reasons.isNotEmpty)
          EncashmentReasonsCard(reasons: encashable.reasons),
      ],
    );
  }
}

/// List card for one encashment request: number + status, days and amount, and
/// the creation time.
///
/// Shared by My Encashment Requests (every row is the signed-in employee, so
/// the defaults suffice) and Employee Encashment Management, which sets
/// [showEmployee] to say whose request it is and [onViewHistory] to add a "View
/// History" popup menu.
class MyEncashmentListCard extends StatelessWidget {
  final MyEncashmentListItemModel request;
  final VoidCallback onTap;
  final bool showEmployee;
  final VoidCallback? onViewHistory;

  const MyEncashmentListCard({
    super.key,
    required this.request,
    required this.onTap,
    this.showEmployee = false,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final employee = request.employee;
    final employeeDetails = [
      employee.employeeId,
      employee.designation,
      employee.department,
    ].where((part) => part.isNotEmpty).join('  •  ');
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 10, right: 10),
                          width: double.infinity,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              GenericChip(
                                label: 'Request #${request.id}',
                                color: AppTheme.secondaryColor,
                              ),
                              SolidColorChip(
                                label: request.statusDisplay,
                                color: encashmentStatusColor(request.status),
                                fontSize: textTheme.labelLarge?.fontSize,
                              ),
                            ],
                          ),
                        ),

                        if (showEmployee)...[
                          if (employee.fullName.isNotEmpty)
                            Text(
                              employee.fullName,
                              style: textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          if (employeeDetails.isNotEmpty)
                            IconLeadingRow(
                              icon: Icons.badge_outlined,
                              iconAlignment: CrossAxisAlignment.start,
                              iconSize: textTheme.labelLarge?.fontSize,
                              textChild: employeeDetails,
                              textStyle: textTheme.labelLarge,
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (onViewHistory != null)
                    PopupMenuButton<void>(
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                    Text(
                      'Earned Leave Encashment  •  '
                      '${formatLeaveDaysLabel(request.numberOfDaysRequested)}',
                      style: textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TitleValueText(
                      title: 'Amount Encashed:',
                      value: formatEncashmentAmount(
                        request.totalAmountEncashed,
                      ),
                      style: textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Created ${formatEmployeeLeaveDateTime(request.createdAt)}',
                    style: textTheme.labelMedium,
                  ),
                  if (request.createdByHr)
                    const GenericChip(
                      label: 'Created by HR',
                      color: Colors.teal,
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
class EncashmentMessageSliver extends StatelessWidget {
  final String message;

  const EncashmentMessageSliver({super.key, required this.message});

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

/// The empty list: "No Results Found" when [filtered], otherwise the
/// feature's own [emptyMessage], with an optional [action] (e.g. create).
class EncashmentEmptySliver extends StatelessWidget {
  final bool filtered;
  final String emptyMessage;
  final String filteredMessage;
  final Widget? action;

  const EncashmentEmptySliver({
    super.key,
    required this.filtered,
    required this.emptyMessage,
    this.filteredMessage = 'Try adjusting your filters.',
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
              filtered
                  ? Icons.search_off_rounded
                  : Icons.account_balance_wallet_outlined,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : 'No Encashment Requests',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filtered ? filteredMessage : emptyMessage,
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

/// The Status and Year filter fields both encashment lists end their filter
/// drawer with.
List<Widget> encashmentStatusYearFilters({
  required double width,
  required Map<String, String> statuses,
  required String? selectedStatus,
  required ValueChanged<String?> onStatusChanged,
  required List<int> years,
  required int? selectedYear,
  required ValueChanged<int?> onYearChanged,
}) {
  return [
    EntityFilterDropdown<MapEntry<String, String>>(
      isDense: true,
      label: 'Status',
      icon: Icons.flag_outlined,
      width: width,
      defaultValue: 'All Statuses',
      items: statuses.entries.toList(),
      displayText: (entry) => entry.value,
      idOf: (entry) => entry.key,
      selectedId: selectedStatus,
      onChanged: (id) => onStatusChanged(id as String?),
    ),
    EntityFilterDropdown<int>(
      isDense: true,
      label: 'Year',
      icon: Icons.calendar_month_outlined,
      width: width,
      defaultValue: 'All Years',
      items: years,
      displayText: (year) => year.toString(),
      idOf: (year) => year,
      selectedId: selectedYear,
      onChanged: (id) => onYearChanged(id as int?),
    ),
  ];
}
