import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import '../../providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import '../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/salary_appraisal_record_modals.dart';
import 'utils/salary_appraisal_record_details_view.dart';

/// Details page for one appraisal HR raised.
///
/// Edit, submit and delete are only available here (each gated on its permission
/// *and* the response's `can_*` flag — only a draft can be edited or submitted),
/// alongside the per-record audit history (`audit-view`) and, once submitted, the
/// signatory chain. What is rendered lives
/// in [SalaryAppraisalRecordDetailsView], shared with Automated Salary
/// Appraisals.
class HrSalaryAppraisalDetailsScreen extends StatefulWidget {
  final int recordId;

  const HrSalaryAppraisalDetailsScreen({super.key, required this.recordId});

  @override
  State<HrSalaryAppraisalDetailsScreen> createState() =>
      _HrSalaryAppraisalDetailsScreenState();
}

class _HrSalaryAppraisalDetailsScreenState
    extends State<HrSalaryAppraisalDetailsScreen> {
  int get _id => widget.recordId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<HrSalaryAppraisalDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<HrSalaryAppraisalDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly.
  Future<void> _refreshList(BuildContext context) {
    return context.read<HrSalaryAppraisalProvider>().refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    SalaryAppraisalDetail details,
  ) async {
    final provider = context.read<HrSalaryAppraisalDetailsProvider>();
    final repository = context.read<HrSalaryAppraisalRepository>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          SalaryAppraisalFormModal(repository: repository, initial: details),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateRecord(_id, result);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmSubmit(BuildContext context) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.send_rounded,
        primaryColor: Colors.teal,
        title: 'Submit for Approval',
        subtitle:
            'Submit this promotion/appraisal for approval? You will not be able '
            'to edit or delete it afterwards.',
        isIrreversible: true,
        confirmLabel: 'Submit',
        confirmIcon: Icons.send_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final success = await context
        .read<HrSalaryAppraisalDetailsProvider>()
        .submitRecord(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SalaryAppraisalDetail details,
  ) async {
    var busy = false;
    // Only an appraisal from before the approval step can be waiting to apply.
    final scheduled = details.workflowStatus == hrSalaryAppraisalScheduled
        ? ' A scheduled change to the salary will not happen.'
        : '';
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Employee Promotion and Appraisal',
        subtitle:
            'Are you sure you want to delete this employee promotion and '
            'appraisal?$scheduled',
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
              .read<HrSalaryAppraisalDetailsProvider>()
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
    final provider = context.watch<HrSalaryAppraisalDetailsProvider>();
    final details = provider.details;
    return SalaryAppraisalRecordDetailsView(
      provider: provider,
      recordId: _id,
      automated: false,
      onSignatoryChange: () async {
        if (mounted) await _refreshList(this.context);
      },
      fabActions: details == null
          ? const []
          : [
              if (provider.hasAuditViewPermission)
                ActionButton(
                  onPressed: () =>
                      showSalaryAppraisalRecordHistory<
                        HrSalaryAppraisalDetailsProvider
                      >(
                        context,
                        recordId: _id,
                        title: 'Employee Promotion and Appraisal',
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
              if (provider.hasUpdatePermission && details.canEdit)
                ActionButton(
                  onPressed: () => _openEditModal(context, details),
                  icon: Icons.edit_rounded,
                  color: AppTheme.primaryColor,
                  tooltip: 'Edit Appraisal',
                ),
              if (provider.hasSubmitPermission && details.canSubmit)
                ActionButton(
                  onPressed: () => _confirmSubmit(context),
                  icon: Icons.send_rounded,
                  color: Colors.teal,
                  tooltip: 'Submit for Approval',
                ),
            ],
    );
  }
}
