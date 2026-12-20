import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/employee_encashment_details_provider.dart';
import '../../providers/leaveManagementProviders/employee_encashment_management_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/general/expandable_fab.dart';
import 'modals/employee_encashment_form_modal.dart';
import 'utils/encashment_request_details_view.dart';

/// Details page for one employee's encashment request, as HR sees it.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag), alongside the per-record audit
/// history (`audit-view`). The Signatories tab appears once the request has been
/// submitted and the backend returns approval layers; HR only watches it. What is
/// rendered lives in [EncashmentRequestDetailsView], shared with My Encashment
/// Requests.
class EmployeeEncashmentDetailsScreen extends StatefulWidget {
  final int requestId;

  const EmployeeEncashmentDetailsScreen({super.key, required this.requestId});

  @override
  State<EmployeeEncashmentDetailsScreen> createState() =>
      _EmployeeEncashmentDetailsScreenState();
}

class _EmployeeEncashmentDetailsScreenState
    extends State<EmployeeEncashmentDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<EmployeeEncashmentDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<EmployeeEncashmentDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.requestId, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly.
  Future<void> _refreshList(BuildContext context) {
    return context
        .read<EmployeeEncashmentManagementProvider>()
        .refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    MyEncashmentDetailModel details,
  ) async {
    final provider = context.read<EmployeeEncashmentDetailsProvider>();
    final result = await showAppSheet<EmployeeEncashmentFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeeEncashmentFormModal.edit(
        initialDetails: details,
        loadEncashableForEdit: () => provider.fetchEncashableForEdit(details),
      ),
    );
    if (result == null || !context.mounted) return;
    final success = await provider.updateRequest(
      widget.requestId,
      numberOfDays: result.numberOfDays,
      employeeComments: result.employeeComments,
    );
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmSubmit(BuildContext context) async {
    if (!await confirmEncashmentSubmit(context) || !context.mounted) return;
    final provider = context.read<EmployeeEncashmentDetailsProvider>();
    final success = await provider.submitRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    if (!await confirmEncashmentCancel(context) || !context.mounted) return;
    final provider = context.read<EmployeeEncashmentDetailsProvider>();
    final success = await provider.cancelRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  void _openHistory(BuildContext context) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<EmployeeEncashmentDetailsProvider>(
        builder: (context, current, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              current.fetchHistoryById(widget.requestId, force: true),
          title: 'Encashment Request History',
          moduleHeaderWidget: Text(
            current.details?.employee.fullName ?? 'Encashment Request',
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
    final provider = context.watch<EmployeeEncashmentDetailsProvider>();
    return EncashmentRequestDetailsView(
      provider: provider,
      requestId: widget.requestId,
      isOwnDetails: false,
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
