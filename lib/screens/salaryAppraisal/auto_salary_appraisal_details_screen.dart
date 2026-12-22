import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/salary_appraisal_record_modals.dart';
import 'utils/salary_appraisal_record_details_view.dart';

/// Details page for one appraisal the yearly policy created.
///
/// HR decides here: approve (after optionally adjusting the percentage and the
/// placement; it is applied at once) or reject, while the appraisal is pending,
/// and delete one that has not been applied. Each is gated on its permission
/// *and* the response's `can_*` flag, alongside the per-record audit history
/// (`audit-view`). What is rendered lives in [SalaryAppraisalRecordDetailsView],
/// shared with Employee Promotion and Appraisals.
class AutoSalaryAppraisalDetailsScreen extends StatefulWidget {
  final int recordId;

  const AutoSalaryAppraisalDetailsScreen({super.key, required this.recordId});

  @override
  State<AutoSalaryAppraisalDetailsScreen> createState() =>
      _AutoSalaryAppraisalDetailsScreenState();
}

class _AutoSalaryAppraisalDetailsScreenState
    extends State<AutoSalaryAppraisalDetailsScreen> {
  int get _id => widget.recordId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<AutoSalaryAppraisalDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<AutoSalaryAppraisalDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly.
  Future<void> _refreshList(BuildContext context) {
    return context.read<AutoSalaryAppraisalProvider>().refreshAfterChange();
  }

  Future<void> _openApproveModal(
    BuildContext context,
    SalaryAppraisalDetail details,
  ) async {
    final provider = context.read<AutoSalaryAppraisalDetailsProvider>();
    final repository = context.read<AutoSalaryAppraisalRepository>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          SalaryAppraisalApproveModal(repository: repository, record: details),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.approveRecord(_id, result);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmReject(
    BuildContext context,
    SalaryAppraisalDetail details,
  ) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.cancel_outlined,
        primaryColor: AppTheme.dangerColor,
        title: 'Reject Salary Appraisal',
        subtitle:
            'Are you sure you want to reject the automated salary appraisal '
            'for ${details.employee?.displayName ?? 'this employee'}?',
        isIrreversible: true,
        confirmLabel: 'Reject',
        confirmIcon: Icons.cancel_outlined,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final success = await context
        .read<AutoSalaryAppraisalDetailsProvider>()
        .rejectRecord(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SalaryAppraisalDetail details,
  ) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Appraisal',
        subtitle: 'Are you sure you want to delete this salary appraisal?',
        content: Text(
          details.employee == null
              ? 'Appraisal #${details.id}'
              : '${details.employee!.displayName} (${details.employee!.employeeId})',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () async {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext);
          final success = await context
              .read<AutoSalaryAppraisalDetailsProvider>()
              .deleteRecord(_id);
          if (!mounted || !success) return;
          await _refreshList(this.context);
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AutoSalaryAppraisalDetailsProvider>();
    final details = provider.details;
    return SalaryAppraisalRecordDetailsView(
      provider: provider,
      recordId: _id,
      automated: true,
      fabActions: details == null
          ? const []
          : [
              if (provider.hasAuditViewPermission)
                ActionButton(
                  onPressed: () =>
                      showSalaryAppraisalRecordHistory<
                        AutoSalaryAppraisalDetailsProvider
                      >(
                        context,
                        recordId: _id,
                        title: 'Automated Salary Appraisal',
                      ),
                  icon: Icons.history_rounded,
                  color: AppTheme.secondaryColor,
                  tooltip: 'View Audit History',
                ),
              if (provider.hasDeletePermission && details.canDelete)
                ActionButton(
                  onPressed: () => _confirmDelete(context, details),
                  icon: Icons.delete_rounded,
                  color: AppTheme.dangerColor,
                  tooltip: 'Delete Appraisal',
                ),
              if (provider.hasRejectPermission && details.canReject)
                ActionButton(
                  onPressed: () => _confirmReject(context, details),
                  icon: Icons.cancel_outlined,
                  color: Colors.deepOrange,
                  tooltip: 'Reject Appraisal',
                ),
              if (provider.hasApprovePermission && details.canApprove)
                ActionButton(
                  onPressed: () => _openApproveModal(context, details),
                  icon: Icons.check_circle_outline_rounded,
                  color: Colors.green,
                  tooltip: 'Approve Appraisal',
                ),
            ],
    );
  }
}
