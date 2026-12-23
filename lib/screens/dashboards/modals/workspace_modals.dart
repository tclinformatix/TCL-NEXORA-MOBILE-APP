import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/dashboards/approval_center_models.dart';
import '../../../models/dashboards/workspace_models.dart';
import '../../../providers/dashboardProviders/approval_center_provider.dart';
import '../../../providers/dashboardProviders/workspace_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/cards/info_card.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/approvals_panel.dart';
import '../utils/workspace_format.dart';
import '../utils/workspace_widgets.dart';
import '../../../theme/app_status_colors.dart';

/// The frame of every sheet here: the shared header over a scroll view that is
/// only as tall as it needs to be, up to [maxHeightFactor] of the screen.
Future<T?> _showSheet<T>(
  BuildContext context, {
  required IconData icon,
  required String title,
  required List<Widget> Function(BuildContext context) slivers,
  double maxHeightFactor = 0.85,
}) {
  return showAppSheet<T>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    requestFocus: false,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetContext).height * maxHeightFactor,
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 8,
          ),
          child: CustomScrollView(
            shrinkWrap: true,
            slivers: [
              ModalHeaderSliverAppBar(
                icon: icon,
                title: title,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              ...slivers(sheetContext),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Who the signed-in employee is: the facts people quote about themselves.
/// Returns true when "My profile" was asked for.
Future<bool?> showIdentitySheet(
  BuildContext context,
  WorkspaceEmployee employee,
) {
  final shift = employee.shift;
  final facts = <(IconData, String, String?)>[
    (Icons.badge_rounded, 'Employee ID', employee.employeeId),
    (Icons.workspace_premium_rounded, 'Designation', employee.designation),
    (Icons.groups_rounded, 'Department', employee.department),
    (Icons.apartment_rounded, 'Company', employee.company),
    (Icons.location_on_rounded, 'Location', employee.location),
    (Icons.supervisor_account_rounded, 'Reports to', employee.lineManagerName),
    (
      Icons.schedule_rounded,
      'Shift',
      shift == null
          ? null
          : [
              shift.name,
              if (shift.startTime != null)
                '${shift.startTime} – ${shift.endTime}',
            ].join(' · '),
    ),
    (Icons.verified_user_rounded, 'Status', employee.employmentStatus),
    (
      Icons.event_available_rounded,
      'Joined',
      employee.joiningDate == null ? null : formatDay(employee.joiningDate),
    ),
    (Icons.timelapse_rounded, 'Tenure', tenureLabel(employee.tenureMonths)),
  ];
  return _showSheet<bool>(
    context,
    icon: Icons.person_rounded,
    title: employee.name,
    slivers: (sheetContext) => [
      SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        sliver: SliverList.list(
          children: [
            for (final (icon, label, value) in facts)
              if (value != null && value.isNotEmpty)
                InfoRow(icon: icon, label: label, value: value),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(sheetContext).pop(true),
              icon: const Icon(Icons.manage_accounts_rounded),
              label: const Text('Open my profile'),
            ),
          ],
        ),
      ),
    ],
  );
}

/// The whole Approval Center, for reaching it from any tab.
Future<void> showApprovalsSheet(BuildContext context) {
  return _showSheet<void>(
    context,
    icon: Icons.fact_check_rounded,
    title: 'Awaiting your approval',
    maxHeightFactor: 0.92,
    slivers: (_) => [
      const SliverPadding(
        padding: EdgeInsets.symmetric(vertical: 12),
        sliver: SliverToBoxAdapter(child: ApprovalsList()),
      ),
    ],
  );
}

/// Confirms an approval or rejection with a comment, and sends it. A refusal
/// stays on the dialog, beside the record it is about.
Future<void> showApprovalDecisionDialog(
  BuildContext context, {
  required ApprovalRow row,
  required bool approve,
}) {
  return showAppDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DecisionDialog(
      row: row,
      approve: approve,
      provider: context.read<ApprovalCenterProvider>(),
    ),
  );
}

class _DecisionDialog extends StatefulWidget {
  final ApprovalRow row;
  final bool approve;
  final ApprovalCenterProvider provider;

  const _DecisionDialog({
    required this.row,
    required this.approve,
    required this.provider,
  });

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _comments = TextEditingController();
  bool _sending = false;
  String? _error;

  bool get _commentRequired =>
      !widget.approve && (widget.row.actions?.commentRequiredOnReject ?? true);

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final comments = _comments.text.trim();
    if (_commentRequired && comments.isEmpty) {
      setState(() => _error = 'A reason is required to reject this.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await widget.provider.decide(
      widget.row,
      approve: widget.approve,
      comments: comments,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _sending = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
    CustomToast.showToast(
      widget.approve ? 'Approved' : 'Rejected',
      type: ToastType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.approve
        ? context.statusColors.text(StatusTone.success)
        : AppTheme.dangerColor;
    final verb = widget.approve ? 'Approve' : 'Reject';
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        icon: Icon(
          widget.approve ? Icons.check_circle_rounded : Icons.cancel_rounded,
          color: color,
          size: 40,
        ),
        title: Text('$verb this request?', style: theme.textTheme.titleSmall),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                widget.row.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                widget.approve
                    ? 'This passes it to the next approver, or completes it '
                          'if you are the last.'
                    : 'This sends it back to whoever raised it.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge,
              ),
              CustomTextFormField(
                controller: _comments,
                label: _commentRequired ? 'Reason *' : 'Comment (optional)',
                maxLines: 3,
              ),
              if (_error != null)
                NoticeBanner(
                  icon: Icons.error_outline_rounded,
                  color: AppTheme.dangerColor,
                  message: _error!,
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
            ),
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(verb),
          ),
        ],
      ),
    );
  }
}

/// The pay periods the caller has a statement for, each downloadable.
Future<void> showPayslipsSheet(BuildContext context) {
  final provider = context.read<WorkspaceProvider>();
  provider.loadPayslips();
  return _showSheet<void>(
    context,
    icon: Icons.receipt_long_rounded,
    title: 'My payslips',
    slivers: (_) => [
      ListenableBuilder(
        listenable: Listenable.merge([provider, provider.payslips]),
        builder: (context, _) {
          final slice = provider.payslips;
          final rows = slice.data;
          if (rows == null) {
            return SliverToBoxAdapter(
              child: slice.error != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: SectionError(
                        message: slice.error!,
                        onRetry: provider.loadPayslips,
                      ),
                    )
                  : const SkeletonBlock(height: 160, margin: EdgeInsets.all(8)),
            );
          }
          if (rows.isEmpty) {
            return const SliverPadding(
              padding: EdgeInsets.symmetric(vertical: 16),
              sliver: SliverToBoxAdapter(
                child: EmptyNote(
                  icon: Icons.receipt_long_rounded,
                  message: 'No statements yet.',
                ),
              ),
            );
          }
          return SliverList.separated(
            itemCount: rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final row = rows[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(row.periodName),
                subtitle: Text(
                  [
                    formatMoney(row.netSalary),
                    row.isPaid
                        ? 'Paid ${formatDay(row.paymentDate)}'
                        : 'Unpaid',
                  ].join(' · '),
                ),
                trailing: IconButton(
                  tooltip: 'Download ${row.periodName}',
                  onPressed: provider.isDownloading
                      ? null
                      : () => provider.downloadPayslip(row.payPeriodId),
                  icon: const Icon(Icons.download_rounded),
                ),
              );
            },
          );
        },
      ),
    ],
  );
}

/// Which fixed period of the attendance report to download; all four end on the
/// end of the range on show.
Future<void> showAttendanceReportSheet(BuildContext context) async {
  final provider = context.read<WorkspaceProvider>();
  const periods = {
    'daily': ('This day', Icons.today_rounded),
    'weekly': ('This week', Icons.view_week_rounded),
    'monthly': ('This month', Icons.calendar_view_month_rounded),
    'yearly': ('This year', Icons.calendar_today_rounded),
  };
  final period = await _showSheet<String>(
    context,
    icon: Icons.picture_as_pdf_rounded,
    title: 'Attendance report (PDF)',
    slivers: (sheetContext) => [
      SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        sliver: SliverList.list(
          children: [
            Text(
              'Ending ${formatDay(provider.rangeDates.to)}',
              style: Theme.of(sheetContext).textTheme.labelLarge,
            ),
            for (final entry in periods.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(entry.value.$2),
                title: Text(entry.value.$1),
                trailing: const Icon(Icons.download_rounded),
                onTap: () => Navigator.of(sheetContext).pop(entry.key),
              ),
          ],
        ),
      ),
    ],
  );
  if (period != null) await provider.downloadAttendanceReport(period);
}
