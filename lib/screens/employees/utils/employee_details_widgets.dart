import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../theme/app_status_colors.dart';
import '../../../modals/audit_history_by_id_modal.dart';
import '../../../modals/audit_history_modal.dart';
import '../../../models/employee/add_employee_models.dart';
import '../../../models/employee/employee_common_models.dart';
import '../../../models/employee/employee_details_models.dart';
import '../../../models/employee/employee_list_models.dart';
import '../../../providers/employeeProviders/employee_details_provider.dart';
import '../../../services/api_service.dart';
import '../../../services/download_manager.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/exit_date_utils.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../leaveManagement/utils/employee_leave_document_tile.dart';
import '../../profile_picture_preview_screen.dart';
import 'add_employee_fields.dart';
import 'employee_widgets.dart';

// The building blocks of the Employee Details page: the profile header, a card
// per record with its history menu, the record states (reading, refused,
// absent), a document row and a status change.

/// The step of the edit form that writes [subsection]'s record; null for the
/// emergency contacts, which are kept one by one.
AddEmployeeStep? employeeEditStepOf(EmployeeSubsection subsection) =>
    switch (subsection) {
      EmployeeSubsection.employment => AddEmployeeStep.basic,
      EmployeeSubsection.personal => AddEmployeeStep.personal,
      EmployeeSubsection.contact => AddEmployeeStep.contact,
      EmployeeSubsection.education => AddEmployeeStep.education,
      EmployeeSubsection.experience => AddEmployeeStep.experience,
      EmployeeSubsection.nationality => AddEmployeeStep.nationality,
      EmployeeSubsection.bank => AddEmployeeStep.bank,
      EmployeeSubsection.salary => AddEmployeeStep.salary,
      EmployeeSubsection.schedule => AddEmployeeStep.schedule,
      EmployeeSubsection.medical => AddEmployeeStep.medical,
      EmployeeSubsection.police => AddEmployeeStep.police,
      EmployeeSubsection.emergency => null,
    };

// ── Profile header ──────────────────────────────────────────────────────────

/// The employee at the top of the page: photo, name, ID and status, then
/// `designation · department · location` and the company with the joining date.
class EmployeeProfileHeader extends StatelessWidget {
  final EmployeeDetail employee;
  final Map<String, String>? statusLabels;

  /// Opens the photo's preview; the photo is only tappable when there is one.
  final VoidCallback? onViewPhoto;
  final bool isUploadingPhoto;

  const EmployeeProfileHeader({
    super.key,
    required this.employee,
    this.statusLabels,
    this.onViewPhoto,
    this.isUploadingPhoto = false,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final placement = [
      employee.designationName,
      employee.departmentName,
      employee.workingLocationName,
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    final exit = employee.exitDate;
    final exitLabel = employeeExitDateLabel(employee.status);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                _photo(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                        placement.isEmpty ? '—' : placement,
                        style: textTheme.labelLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
                  _fact(
                    context,
                    'Company:',
                    employeeOrDash(employee.companyName),
                  ),
                  _fact(
                    context,
                    'Joined:',
                    formatEmployeeDate(employee.joiningDate),
                  ),
                  if (exit != null && exitLabel != null) ...[
                    _fact(context, '$exitLabel:', formatEmployeeDate(exit)),
                    _fact(
                      context,
                      'Last Working Day:',
                      formatEmployeeDate(lastWorkingDayForExitDate(exit)),
                    ),
                  ],
                  if (employee.contactNumber != null)
                    _fact(context, 'Phone:', employee.contactNumber!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photo() {
    const radius = 34.0;
    final url = employee.photoUrl;
    Widget avatar = EmployeeAvatar(
      photoUrl: url,
      initials: employee.initials,
      radius: radius,
    );
    final view = onViewPhoto;
    if (url != null && view != null) {
      avatar = Semantics(
        button: true,
        label: 'View profile picture',
        child: GestureDetector(
          onTap: view,
          child: Hero(
            tag: employeePictureHeroTag(employee.employeeId),
            flightShuttleBuilder: (_, animation, _, _, _) =>
                profilePictureFlight(
                  animation,
                  CachedNetworkImageProvider(url),
                ),
            child: avatar,
          ),
        ),
      );
    }
    if (!isUploadingPhoto) return avatar;
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0.4, child: avatar),
        const SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ],
    );
  }

  Widget _fact(BuildContext context, String title, String value) {
    final style = Theme.of(context).textTheme.labelLarge;
    return RichText(
      text: TextSpan(
        style: style,
        children: [
          TextSpan(
            text: title,
            style: style?.copyWith(color: style.color?.withAlpha(180)),
          ),
          TextSpan(
            text: ' $value',
            style: style?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// ── History ─────────────────────────────────────────────────────────────────

enum _HistoryKind { record, model }

/// The history icon of a record's heading: a menu with its own history and the
/// audit history of every record of its kind, each only for those who may read
/// it. Nothing is drawn when neither is allowed.
class EmployeeHistoryMenu extends StatelessWidget {
  final EmployeeSubsection subsection;

  /// What the record's history is keyed by: the employee's id, or (emergency
  /// contact, work schedule) the record's own. Null while there is no record.
  final String? recordId;

  /// What the history sheet names the record (the employee's name).
  final String holder;

  const EmployeeHistoryMenu({
    super.key,
    required this.subsection,
    required this.recordId,
    required this.holder,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeDetailsProvider>();
    final canRecord = provider.hasAuditViewPermission && recordId != null;
    final canModel = provider.hasAuditViewModelPermission;
    if (!canRecord && !canModel) return const SizedBox.shrink();

    return PopupMenuButton<_HistoryKind>(
      tooltip: '${subsection.label} history',
      padding: EdgeInsets.zero,
      iconSize: 20,
      icon: const Icon(Icons.history_rounded),
      position: PopupMenuPosition.under,
      onSelected: (kind) => switch (kind) {
        _HistoryKind.record => _openRecordHistory(context),
        _HistoryKind.model => _openModelHistory(context),
      },
      itemBuilder: (context) => [
        if (canRecord)
          const PopupMenuItem(
            value: _HistoryKind.record,
            child: EmployeeMenuRow(
              icon: Icons.history_rounded,
              label: 'History',
            ),
          ),
        if (canModel)
          const PopupMenuItem(
            value: _HistoryKind.model,
            child: EmployeeMenuRow(
              icon: Icons.manage_search_rounded,
              label: 'Audit History',
            ),
          ),
      ],
    );
  }

  void _openRecordHistory(BuildContext context) {
    final id = recordId;
    if (id == null) return;
    showEmployeeRecordHistory(
      context,
      subsection: subsection,
      recordId: id,
      holder: holder,
    );
  }

  void _openModelHistory(BuildContext context) =>
      showEmployeeModelHistory(context, subsection);
}

/// The history of one record (`{record}/history/`), in a sheet.
void showEmployeeRecordHistory(
  BuildContext context, {
  required EmployeeSubsection subsection,
  required String recordId,
  required String holder,
}) {
  showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => Consumer<EmployeeDetailsProvider>(
      builder: (context, provider, _) => AuditHistoryByIdModal(
        fetchAuditHistory: () =>
            provider.fetchSectionHistory(subsection, recordId),
        title: subsection.historyTitle,
        moduleHeaderWidget: Text(
          holder,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        data: provider.historyById,
        status: provider.historyStatus,
        error: provider.historyError,
      ),
    ),
  );
}

/// The audit history of every record of [subsection]'s kind, in a sheet.
void showEmployeeModelHistory(
  BuildContext context,
  EmployeeSubsection subsection,
) {
  showAppSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (_) => AuditHistoryModal(
      baseEndpoint: subsection.modelHistoryEndpoint,
      fallbackModelName: subsection.modelName,
      backend: BackendSource.hrm,
    ),
  );
}

/// An icon and a label, the content of a menu entry.
class EmployeeMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const EmployeeMenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        Icon(icon, size: 20, color: color),
        Flexible(
          child: Text(label, style: TextStyle(color: color)),
        ),
      ],
    );
  }
}

// ── Cards ───────────────────────────────────────────────────────────────────

/// One record of the employee: its heading, with the history menu (and an edit
/// button for those who may update) among the trailing widgets, then [child].
class EmployeeSubsectionCard extends StatelessWidget {
  final EmployeeSubsection subsection;
  final String? recordId;
  final String holder;
  final bool canEdit;
  final VoidCallback? onEdit;

  /// Shown before the history menu (an add button, say).
  final List<Widget> actions;
  final String? caption;
  final Widget child;

  const EmployeeSubsectionCard({
    super.key,
    required this.subsection,
    required this.recordId,
    required this.holder,
    required this.child,
    this.canEdit = false,
    this.onEdit,
    this.actions = const [],
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            EmployeeSectionHeading(
              title: subsection.label,
              icon: subsection.icon,
              caption: caption,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...actions,
                  if (canEdit && onEdit != null)
                    IconButton(
                      tooltip: 'Edit ${subsection.label}',
                      visualDensity: VisualDensity.compact,
                      iconSize: 20,
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  EmployeeHistoryMenu(
                    subsection: subsection,
                    recordId: recordId,
                    holder: holder,
                  ),
                ],
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// A label with its value, one under the other, for a record's fields.
class EmployeeFactRow extends StatelessWidget {
  final String label;
  final String? value;
  final Widget? valueWidget;

  const EmployeeFactRow({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                color: textTheme.labelLarge?.color?.withAlpha(180),
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child:
                valueWidget ??
                Text(
                  employeeOrDash(value),
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

/// The facts of a record as one column of [EmployeeFactRow]s.
class EmployeeFacts extends StatelessWidget {
  final List<Widget> children;

  const EmployeeFacts({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          children[i],
        ],
      ],
    );
  }
}

// ── Record states ───────────────────────────────────────────────────────────

/// What a record's card shows while it is read, when it was refused, when the
/// employee has none, and (otherwise) [builder]'s answer.
class EmployeeRecordBody<T extends Object> extends StatelessWidget {
  final EmployeeRecordState<T> state;
  final EmployeeSubsection subsection;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  /// The sentence for a record the employee does not have.
  final String missingText;

  /// Files the record (opens the edit form on it); null when the user may not.
  final VoidCallback? onAdd;

  const EmployeeRecordBody({
    super.key,
    required this.state,
    required this.subsection,
    required this.builder,
    required this.onRetry,
    required this.missingText,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final data = state.data;
    if (state.isReady && data != null) return builder(data);
    if (state.isLoading || state.status == DataUiStatus.initial) {
      return const SkeletonLoaderCard(height: 110);
    }
    if (state.hasFailed) {
      return Row(
        spacing: 8,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.dangerColor,
            size: 20,
          ),
          Expanded(
            child: Text(
              state.error ?? 'Failed to load ${subsection.label}',
              style: textTheme.labelLarge,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          missingText,
          style: textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
        ),
        if (onAdd != null)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text('Add ${subsection.label}'),
          ),
      ],
    );
  }
}

// ── Documents ───────────────────────────────────────────────────────────────

/// A document of the employee, opened in the phone's own viewer.
class EmployeeDocumentRow extends StatefulWidget {
  final String label;
  final EmployeeDocument? document;

  const EmployeeDocumentRow({
    super.key,
    required this.label,
    required this.document,
  });

  @override
  State<EmployeeDocumentRow> createState() => _EmployeeDocumentRowState();
}

class _EmployeeDocumentRowState extends State<EmployeeDocumentRow> {
  bool _opening = false;

  Future<void> _open() async {
    final document = widget.document;
    if (document == null) return;
    setState(() => _opening = true);
    try {
      await context.read<DownloadManager>().openRemoteFile(
        url: document.url,
        fileName: document.name,
      );
    } catch (_) {
      CustomToast.showToast('Unable to open document', type: ToastType.error);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final document = widget.document;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(widget.label, style: textTheme.labelLarge),
          if (document == null)
            Text(
              'No document attached.',
              style: textTheme.labelLarge?.copyWith(
                fontStyle: FontStyle.italic,
              ),
            )
          else
            EmployeeLeaveDocumentTile(
              fileName: document.name,
              extension: document.extension,
              networkImageUrl: document.url,
              onView: _open,
              isOpening: _opening,
            ),
        ],
      ),
    );
  }
}

// ── Status changes ──────────────────────────────────────────────────────────

/// One employment status change: from → to, the date it took effect and who
/// made it.
class EmployeeStatusChangeTile extends StatelessWidget {
  final EmployeeStatusChange change;
  final Map<String, String>? statusLabels;

  const EmployeeStatusChangeTile({
    super.key,
    required this.change,
    this.statusLabels,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final when = change.changedAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (change.oldStatus != null) ...[
                EmployeeStatusChip(
                  status: change.oldStatus!,
                  labels: statusLabels,
                ),
                const Icon(Icons.arrow_forward_rounded, size: 16),
              ],
              EmployeeStatusChip(
                status: change.newStatus,
                labels: statusLabels,
              ),
              if (change.newStatusDate != null)
                Text(
                  'effective ${formatEmployeeDate(change.newStatusDate)}',
                  style: textTheme.labelLarge,
                ),
            ],
          ),
          Text(
            [
              if (change.changedBy.isNotEmpty) 'By ${change.changedBy}',
              if (when != null) formatEmployeeDate(when),
            ].join(' · '),
            style: textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
