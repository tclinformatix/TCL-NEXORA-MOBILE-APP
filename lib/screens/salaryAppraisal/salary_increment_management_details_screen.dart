import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../providers/salaryAppraisalProviders/salary_increment_details_providers.dart';
import '../../providers/salaryAppraisalProviders/salary_increment_management_provider.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/salary_increment_form_modal.dart';
import 'utils/salary_increment_details_view.dart';
import 'utils/salary_increment_utils.dart';

/// Details page for one employee's salary increment request, as HR sees it.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag), alongside the per-record audit
/// history (`audit-view`). The Signatories icon appears once the request has
/// been submitted; an approver may decide from it when the backend says they
/// can. What is rendered lives in [SalaryIncrementDetailsView], shared with My
/// Salary Increment Requests.
class SalaryIncrementManagementDetailsScreen extends StatefulWidget {
  final SalaryIncrementDetailsArgs args;

  const SalaryIncrementManagementDetailsScreen({super.key, required this.args});

  @override
  State<SalaryIncrementManagementDetailsScreen> createState() =>
      _SalaryIncrementManagementDetailsScreenState();
}

class _SalaryIncrementManagementDetailsScreenState
    extends State<SalaryIncrementManagementDetailsScreen> {
  int get _id => widget.args.requestId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<SalaryIncrementManagementDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryIncrementManagementDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly.
  Future<void> _refreshList(BuildContext context) {
    return context
        .read<SalaryIncrementManagementProvider>()
        .refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    SalaryIncrementDetailModel details,
  ) async {
    final provider = context.read<SalaryIncrementManagementDetailsProvider>();
    final repository = context.read<SalaryIncrementManagementRepository>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryIncrementFormModal(
        repository: repository,
        pickEmployee: true,
        defaultCompanyId: widget.args.companyId,
        initial: details,
      ),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateRequest(_id, result);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmSubmit(BuildContext context) async {
    if (!await confirmSalaryIncrementSubmit(context) || !context.mounted) {
      return;
    }
    final provider = context.read<SalaryIncrementManagementDetailsProvider>();
    final success = await provider.submitRequest(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    if (!await confirmSalaryIncrementCancel(context) || !context.mounted) {
      return;
    }
    final provider = context.read<SalaryIncrementManagementDetailsProvider>();
    final success = await provider.cancelRequest(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SalaryIncrementManagementDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => current.fetchHistoryById(_id, force: true),
          title: 'Salary Increment Request History',
          moduleHeaderWidget: Text(
            current.details?.employee?.displayName ??
                'Salary Increment Request',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          data: current.historyById,
          status: current.historyStatus,
          error: current.historyError,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryIncrementManagementDetailsProvider>();
    return SalaryIncrementDetailsView(
      provider: provider,
      requestId: _id,
      isHr: true,
      onEdit: _openEditModal,
      onSubmit: _confirmSubmit,
      onCancel: _confirmCancel,
      extraFabActions: [
        if (provider.hasAuditViewPermission)
          ActionButton(
            onPressed: () => _openHistory(context),
            icon: Icons.history_rounded,
            color: AppTheme.secondaryColor,
            tooltip: 'View Audit History',
          ),
      ],
    );
  }
}
