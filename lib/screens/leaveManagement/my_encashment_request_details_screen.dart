import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/leaveManagement/my_encashment_request_models.dart';
import '../../providers/leaveManagementProviders/my_encashment_request_details_provider.dart';
import '../../providers/leaveManagementProviders/my_encashment_requests_provider.dart';
import 'modals/my_encashment_request_form_modal.dart';
import 'utils/encashment_request_details_view.dart';

/// Details page for one of the signed-in employee's encashment requests.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories tab appears
/// once the request has been submitted and the backend returns approval layers;
/// the requester only watches it, so no approve / reject / override is offered.
/// What is rendered lives in [EncashmentRequestDetailsView], shared with
/// Employee Encashment Management.
class MyEncashmentRequestDetailsScreen extends StatefulWidget {
  final int requestId;

  const MyEncashmentRequestDetailsScreen({super.key, required this.requestId});

  @override
  State<MyEncashmentRequestDetailsScreen> createState() =>
      _MyEncashmentRequestDetailsScreenState();
}

class _MyEncashmentRequestDetailsScreenState
    extends State<MyEncashmentRequestDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<MyEncashmentRequestDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.requestId, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly (keeping the page and summary
  /// the user was on in sync).
  Future<void> _refreshList(BuildContext context) {
    return context.read<MyEncashmentRequestsProvider>().refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    MyEncashmentDetailModel details,
  ) async {
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final result = await showAppSheet<MyEncashmentFormResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => MyEncashmentRequestFormModal.edit(
        initialDetails: details,
        loadEncashable: () => provider.fetchEncashableForEdit(details),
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
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final success = await provider.submitRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    if (!await confirmEncashmentCancel(context) || !context.mounted) return;
    final provider = context.read<MyEncashmentRequestDetailsProvider>();
    final success = await provider.cancelRequest(widget.requestId);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MyEncashmentRequestDetailsProvider>();
    return EncashmentRequestDetailsView(
      provider: provider,
      requestId: widget.requestId,
      isOwnDetails: true,
      onEdit: _openEditModal,
      onSubmit: _confirmSubmit,
      onCancel: _confirmCancel,
    );
  }
}
