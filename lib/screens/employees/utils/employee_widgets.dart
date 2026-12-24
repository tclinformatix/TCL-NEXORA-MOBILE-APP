import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_list_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../../../utils/decode_size.dart';
import '../../../widgets/layout/master_detail_layout.dart';

// Building blocks of Employee List and the sheets it opens: the status colours,
// the avatar, the list card, the empty / message slivers and the delete
// confirmation.

/// The colour of an employment status; anything unknown is grey.
Color employeeStatusColor(String status) => switch (status) {
  'Active' => AppStatusColors.base(StatusTone.success),
  'Inactive' => AppStatusColors.base(StatusTone.neutral),
  'On Leave' => AppStatusColors.base(StatusTone.warning),
  'Resigned' => AppStatusColors.hue(AccentHue.cyan),
  'Terminated' => AppTheme.dangerColor,
  'Retired' => AppStatusColors.hue(AccentHue.purple),
  _ => AppStatusColors.base(StatusTone.neutral),
};

String employeeOrDash(String? value) =>
    value == null || value.trim().isEmpty ? '—' : value;

/// The chip every employee card and profile header shows for a status.
class EmployeeStatusChip extends StatelessWidget {
  final String status;
  final Map<String, String>? labels;

  const EmployeeStatusChip({super.key, required this.status, this.labels});

  @override
  Widget build(BuildContext context) {
    final label = labels?[status] ?? status;
    return SolidColorChip(
      label: label.isEmpty ? 'N/A' : label,
      color: employeeStatusColor(status),
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
    );
  }
}

/// A round photo, or the initials on a tinted disc when there is none (or it
/// cannot be loaded).
class EmployeeAvatar extends StatelessWidget {
  final String? photoUrl;
  final String initials;
  final double radius;

  const EmployeeAvatar({
    super.key,
    required this.photoUrl,
    required this.initials,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = radius * 2;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: theme.colorScheme.primaryContainer,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
    final url = photoUrl;
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: url == null
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: DecodeSize.coverWidth(context, size),
                width: size,
                height: size,
                fit: BoxFit.cover,
                placeholder: (_, _) => fallback,
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

/// `designation · department · location`, leaving out what the employee has
/// none of; a dash when there is nothing to show.
String employeePlacement(EmployeeListItem employee) {
  final parts = [
    employee.designationName,
    employee.departmentName,
    employee.workingLocationName,
  ].where((part) => part.trim().isNotEmpty);
  return parts.isEmpty ? '—' : parts.join(' · ');
}

/// List card for one employee. Between the photo and the menu: the ID and
/// status chips, the name, then `designation · department · location`; below,
/// the phone and joining date on a tinted panel. A tap opens the details page; the
/// menu holds whatever the user may do (attendance reports, history, delete)
/// and is absent when none is permitted.
class EmployeeListCard extends StatelessWidget {
  final EmployeeListItem employee;
  final Map<String, String>? statusLabels;
  final VoidCallback onTap;
  final VoidCallback? onAttendanceReports;
  final VoidCallback? onViewHistory;
  final VoidCallback? onDelete;

  /// Shown in the details pane beside the list.
  final bool selected;

  const EmployeeListCard({
    super.key,
    required this.employee,
    required this.onTap,
    this.selected = false,
    this.statusLabels,
    this.onAttendanceReports,
    this.onViewHistory,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasActions =
        onAttendanceReports != null ||
        onViewHistory != null ||
        onDelete != null;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Card(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          clipBehavior: Clip.antiAlias,
          shape: MasterDetailLayout.selectedCardShape(context, selected),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 0, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: EmployeeAvatar(
                        photoUrl: employee.photoUrl,
                        initials: employee.initials,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 10,
                          right: hasActions ? 4 : 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 2,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  GenericChip(
                                    label: employee.employeeId,
                                    color: AppTheme.secondaryColor,
                                    fontSize: textTheme.labelLarge?.fontSize,
                                  ),
                                  EmployeeStatusChip(
                                    status: employee.status,
                                    labels: statusLabels,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              employee.displayName,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              employeePlacement(employee),
                              style: textTheme.labelLarge,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (hasActions)
                      PopupMenuButton<void>(
                        padding: EdgeInsets.zero,
                        tooltip: 'More',
                        itemBuilder: (context) => [
                          if (onAttendanceReports != null)
                            PopupMenuItem(
                              onTap: onAttendanceReports,
                              child: const Text('Attendance Reports'),
                            ),
                          if (onViewHistory != null)
                            PopupMenuItem(
                              onTap: onViewHistory,
                              child: const Text('View History'),
                            ),
                          if (onDelete != null)
                            PopupMenuItem(
                              onTap: onDelete,
                              child: const Text(
                                'Delete Employee',
                                style: TextStyle(color: AppTheme.dangerColor),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: context.statusColors.fill(StatusTone.neutral),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 2,
                    children: [
                      TitleValueText(
                        title: 'Phone:',
                        value: employeeOrDash(employee.contactNumber),
                        style: textTheme.labelLarge,
                      ),
                      TitleValueText(
                        title: 'Joined:',
                        value: formatEmployeeDate(employee.joiningDate),
                        style: textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Slivers ─────────────────────────────────────────────────────────────────

/// A centred message filling the rest of the screen (load errors, prompts).
class EmployeeMessageSliver extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const EmployeeMessageSliver({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (onRetry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The empty list: "No Results Found" when [filtered], otherwise [title] and
/// [emptyMessage], with an optional [action] (add an employee).
class EmployeeEmptySliver extends StatelessWidget {
  final bool filtered;
  final String title;
  final String emptyMessage;
  final Widget? action;

  const EmployeeEmptySliver({
    super.key,
    required this.filtered,
    required this.title,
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
              filtered ? Icons.search_off_rounded : Icons.groups_2_outlined,
              size: 60,
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'No Results Found' : title,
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

// ── Confirmations ───────────────────────────────────────────────────────────

/// Asks before deleting, runs [onDelete] while the dialog stays up and closes it
/// with the outcome (a refusal is toasted by the provider). True when deleted.
Future<bool> confirmEmployeeDelete(
  BuildContext context, {
  required String title,
  required String message,
  required Future<bool> Function() onDelete,
}) async {
  var busy = false;
  final deleted = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => DeleteDialog(
      title: title,
      subtitle: message,
      isIrreversible: true,
      onDelete: () async {
        if (busy) return;
        busy = true;
        final ok = await onDelete();
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext, ok);
      },
    ),
  );
  return deleted == true;
}

/// Asks a yes/no question before something the user may regret (leaving a form
/// with unsaved changes, removing a record). True only on "yes".
Future<bool> confirmEmployeeAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = Icons.help_outline_rounded,
  IconData confirmIcon = Icons.check_rounded,
  Color color = AppTheme.dangerColor,
  bool isIrreversible = false,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => ActionConfirmationDialog(
      icon: icon,
      primaryColor: color,
      title: title,
      subtitle: message,
      isIrreversible: isIrreversible,
      confirmLabel: confirmLabel,
      confirmIcon: confirmIcon,
      onConfirm: () => Navigator.pop(dialogContext, true),
    ),
  );
  return confirmed == true;
}
