import 'package:material_ui/material_ui.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/working_location_transfer_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../widgets/layout/master_detail_layout.dart';
import 'employee_widgets.dart';
import '../../../utils/date_formats.dart';

// Building blocks of the two working location transfer features: the status
// colours and chip, the list card and the details cards their screens share.

/// "30 Sep 2026, 02:15 PM", or an em dash for no moment.
String formatTransferDateTime(DateTime? date) => date == null
    ? '—'
    : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());

/// The colour of a transfer status (the keys are capitalised); anything unknown
/// is grey.
Color transferStatusColor(String status) => switch (status) {
  workingLocationTransferDraft => AppStatusColors.base(StatusTone.neutral),
  workingLocationTransferPending => AppStatusColors.base(StatusTone.warning),
  workingLocationTransferApproved => AppStatusColors.base(StatusTone.success),
  workingLocationTransferRejected => AppTheme.dangerColor,
  workingLocationTransferCancelled => AppStatusColors.base(StatusTone.neutral),
  _ => AppStatusColors.base(StatusTone.neutral),
};

/// The status chip every transfer card and details header shows. [display] is the
/// label the row itself carries (`status_display`); the utils [labels] and then
/// the built-in names stand in when it is missing.
class TransferStatusChip extends StatelessWidget {
  final String status;
  final String? display;
  final Map<String, String>? labels;

  const TransferStatusChip({
    super.key,
    required this.status,
    this.display,
    this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return SolidColorChip(
      label: display != null && display!.isNotEmpty
          ? display!
          : workingLocationTransferStatusLabel(status, labels),
      color: transferStatusColor(status),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// `"From → To"` for a transfer's two locations (either may be missing).
String transferRouteLabel(
  WorkingLocationTransferLocation? from,
  WorkingLocationTransferLocation? to,
) => '${from?.name ?? '—'} → ${to?.name ?? '—'}';

/// List card for one transfer: the route and status, the employee (HR only), the
/// transfer date, when it was requested and whether it has been applied.
///
/// Shared by My Working Location Transfer Requests (every row is the signed-in
/// employee, so the defaults suffice) and Employee Working Location Transfer
/// Management, which sets [showEmployee] to say whose transfer it is and
/// [onViewHistory] to add a "View History" popup menu.
class WorkingLocationTransferListCard extends StatelessWidget {
  final WorkingLocationTransferListItem transfer;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final bool showEmployee;
  final VoidCallback? onViewHistory;

  const WorkingLocationTransferListCard({
    super.key,
    required this.transfer,
    required this.onTap,
    this.statusLabels,
    this.showEmployee = false,
    this.onViewHistory,
    this.selected = false,
  });

  /// Open in the details pane beside the list.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final employee = transfer.employee;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Card(
          shape: MasterDetailLayout.selectedCardShape(context, selected),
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
                          right: onViewHistory != null ? 4 : 10,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 2,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  GenericChip(
                                    label: 'Transfer #${transfer.id}',
                                    color: AppTheme.secondaryColor,
                                  ),
                                  TransferStatusChip(
                                    status: transfer.status,
                                    display: transfer.statusDisplay,
                                    labels: statusLabels,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            if (showEmployee &&
                                employee.fullName.isNotEmpty) ...[
                              Text(
                                employee.displayName,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],

                            if (showEmployee &&
                                (employee.department.isNotEmpty ||
                                    employee.designation.isNotEmpty)) ...[
                              Text(
                                [
                                  employee.designation,
                                  employee.department,
                                ].where((part) => part.isNotEmpty).join(' • '),
                                style: textTheme.labelLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    color: context.statusColors.fill(StatusTone.neutral),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Builder(
                        builder: (context) {
                          final from = transfer.currentLocation?.name ?? '—';
                          final to = transfer.transferredLocation?.name ?? '—';
                          final totalLength = from.length + to.length;
                          final fromFlex =
                              ((1 / (to.length / totalLength).clamp(0.4, 0.6)) *
                                      10)
                                  .floor();
                          final toFlex =
                              ((1 /
                                          (from.length / totalLength).clamp(
                                            0.4,
                                            0.6,
                                          )) *
                                      10)
                                  .floor();

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: fromFlex,
                                child: Container(
                                  padding: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      right: from.length > to.length
                                          ? BorderSide(
                                              color: Theme.of(
                                                context,
                                              ).dividerColor,
                                            )
                                          : BorderSide.none,
                                    ),
                                  ),
                                  child: LabelValueText(
                                    label: "From",
                                    value: from,
                                    fontSize: textTheme.labelLarge?.fontSize,
                                    spacing: 2,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: toFlex,
                                child: Container(
                                  padding: const EdgeInsets.only(left: 8),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: to.length > from.length
                                          ? BorderSide(
                                              color: Theme.of(
                                                context,
                                              ).dividerColor,
                                            )
                                          : BorderSide.none,
                                    ),
                                  ),
                                  child: LabelValueText(
                                    label: "To",
                                    value: to,
                                    fontSize: textTheme.labelLarge?.fontSize,
                                    spacing: 2,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),

                Wrap(
                  spacing: 24,
                  runSpacing: 2,
                  children: [
                    TitleValueText(
                      title: 'Transfer On:',
                      value: formatEmployeeDate(transfer.transferDate),
                      style: textTheme.labelLarge,
                    ),
                    TitleValueText(
                      title: 'Requested:',
                      value: formatEmployeeDate(transfer.createdAt?.toLocal()),
                      style: textTheme.labelLarge,
                    ),
                  ],
                ),

                if (transfer.transferApplied || transfer.filedByHr) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Wrap(
                        spacing: 8,
                        children: [
                          if (transfer.transferApplied)
                            GenericChip(
                              label: 'Applied',
                              color: AppStatusColors.hue(AccentHue.teal),
                              labelStyle: textTheme.labelMedium?.copyWith(
                                color: context.statusColors.readable(
                                  AppStatusColors.hue(AccentHue.teal),
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          if (transfer.filedByHr)
                            GenericChip(
                              label: 'Filed by HR',
                              color: AppStatusColors.base(StatusTone.warning),
                              labelStyle: textTheme.labelMedium?.copyWith(
                                color: context.statusColors.text(
                                  StatusTone.warning,
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Details cards ───────────────────────────────────────────────────────────

/// "Name (ID)" employee card of the HR details page.
Widget transferEmployeeCard(WorkingLocationTransferEmployee employee) {
  return InfoCardDetailed(
    icon: Icons.person_outline_rounded,
    color: AppTheme.secondaryColor,
    title: 'Employee',
    subtitle: employee.fullName.isEmpty ? null : employee.fullName,
    rows: [
      InfoRow(
        icon: Icons.badge_outlined,
        label: 'Employee ID',
        value: employeeOrDash(employee.employeeId),
      ),
      InfoRow(
        icon: Icons.verified_user_outlined,
        label: 'Employee Status',
        value: employeeOrDash(employee.status),
      ),
      InfoRow(
        icon: Icons.apartment_rounded,
        label: 'Department',
        value: employeeOrDash(employee.department),
      ),
      InfoRow(
        icon: Icons.work_outline_rounded,
        label: 'Designation',
        value: employeeOrDash(employee.designation),
      ),
    ],
  );
}

/// The reason text, or an italic note when there is none.
Widget transferReasonCard(BuildContext context, String reason) {
  final textTheme = Theme.of(context).textTheme;
  final hasText = reason.trim().isNotEmpty;
  return InfoCardDetailed(
    icon: Icons.notes_rounded,
    color: context.statusColors.readableGraphic(
      AppStatusColors.hue(AccentHue.teal),
    ),
    title: 'Reason & Justification',
    rows: [
      SizedBox(
        width: double.infinity,
        child: Text(
          hasText ? reason : 'No specific reason statement provided.',
          style: hasText
              ? textTheme.bodySmall
              : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
        ),
      ),
    ],
  );
}
