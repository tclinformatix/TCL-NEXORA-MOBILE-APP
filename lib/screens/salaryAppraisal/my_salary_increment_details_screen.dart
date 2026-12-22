import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../models/salaryAppraisal/salary_increment_models.dart';
import '../../providers/salaryAppraisalProviders/my_salary_increments_provider.dart';
import '../../providers/salaryAppraisalProviders/salary_increment_details_providers.dart';
import '../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import 'modals/salary_increment_form_modal.dart';
import 'utils/salary_increment_details_view.dart';
import 'utils/salary_increment_utils.dart';

/// Details page for one of the signed-in employee's own salary increment
/// requests.
///
/// Update, submit and cancel are only available here (each gated on its
/// permission *and* the response's `can_*` flag). The Signatories icon follows
/// the approval chain read-only: the requester does not decide on their own
/// request. What is rendered lives in [SalaryIncrementDetailsView], shared with
/// Employee Salary Increment Management.
class MySalaryIncrementDetailsScreen extends StatefulWidget {
  final SalaryIncrementDetailsArgs args;

  const MySalaryIncrementDetailsScreen({super.key, required this.args});

  @override
  State<MySalaryIncrementDetailsScreen> createState() =>
      _MySalaryIncrementDetailsScreenState();
}

class _MySalaryIncrementDetailsScreenState
    extends State<MySalaryIncrementDetailsScreen> {
  int get _id => widget.args.requestId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<MySalaryIncrementDetailsProvider>().resetState();
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<MySalaryIncrementDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id, force: true);
  }

  /// The list screen's provider is independent of this one, so a change made
  /// here has to be pushed to it explicitly.
  Future<void> _refreshList(BuildContext context) {
    return context.read<MySalaryIncrementsProvider>().refreshAfterChange();
  }

  Future<void> _openEditModal(
    BuildContext context,
    SalaryIncrementDetailModel details,
  ) async {
    final provider = context.read<MySalaryIncrementDetailsProvider>();
    final repository = context.read<MySalaryIncrementRepository>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryIncrementFormModal(
        repository: repository,
        pickEmployee: false,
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
    final provider = context.read<MySalaryIncrementDetailsProvider>();
    final success = await provider.submitRequest(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  Future<void> _confirmCancel(BuildContext context) async {
    if (!await confirmSalaryIncrementCancel(context) || !context.mounted) {
      return;
    }
    final provider = context.read<MySalaryIncrementDetailsProvider>();
    final success = await provider.cancelRequest(_id);
    if (!context.mounted || !success) return;
    await _refreshList(context);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MySalaryIncrementDetailsProvider>();
    return SalaryIncrementDetailsView(
      provider: provider,
      requestId: _id,
      isHr: false,
      onEdit: _openEditModal,
      onSubmit: _confirmSubmit,
      onCancel: _confirmCancel,
    );
  }
}
