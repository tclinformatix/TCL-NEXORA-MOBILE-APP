import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/loan/loan_type_models.dart';
import '../../models/permission_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/loanProviders/loan_type_details_provider.dart';
import '../../providers/loanProviders/loan_type_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../salary/utils/salary_type_utils.dart';
import 'modals/loan_type_modals.dart';
import 'utils/loan_type_utils.dart';

/// One loan type, from `{pk}/details/`, with edit, delete and its audit history
/// as the floating actions.
class LoanTypeDetailsScreen extends StatefulWidget {
  final int loanTypeId;

  const LoanTypeDetailsScreen({super.key, required this.loanTypeId});

  @override
  State<LoanTypeDetailsScreen> createState() => _LoanTypeDetailsScreenState();
}

class _LoanTypeDetailsScreenState extends State<LoanTypeDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<LoanTypeDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.loanTypeId),
      provider.fetchChoices(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<LoanTypeProvider>().refreshList();
  }

  String _titleOf(LoanTypeDetailModel details) => details.loanCode.isEmpty
      ? details.loanName
      : '${details.loanName} (${details.loanCode})';

  Future<void> _openEdit(LoanTypeDetailModel details) async {
    final provider = context.read<LoanTypeDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LoanTypeFormModal(
        companies: const [],
        repaymentTypes: provider.repaymentTypes,
        limitTypes: provider.limitTypes,
        interestMethods: provider.interestMethods,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateLoanType(widget.loanTypeId, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(LoanTypeDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Loan Type',
        subtitle: 'Are you sure you want to delete this loan type?',
        content: Text(
          _titleOf(details),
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
              .read<LoanTypeDetailsProvider>()
              .deleteLoanType(widget.loanTypeId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(LoanTypeDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<LoanTypeDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.loanTypeId, force: true),
          title: 'Loan Type History',
          moduleHeaderWidget: Text(
            _titleOf(details),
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanTypeDetailsProvider>();
    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return _loadingShell();
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: AppBar(leading: _backButton()),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.loanTypes,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    return Scaffold(
      floatingActionButton: _buildFab(provider, details),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              provider.fetchDetails(widget.loanTypeId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Loan Type Details',
                subtitle: details?.loanName,
              ),
              ..._body(provider, details),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loadingShell() {
    return Scaffold(
      appBar: AppBar(leading: _backButton()),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _backButton() {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => AppRoutes.navigatorKey.currentState?.pop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }

  List<Widget> _body(
    LoanTypeDetailsProvider provider,
    LoanTypeDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) return [_message('No loan type details found')];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 12),
            _specificationsCard(provider, details),
            const SizedBox(height: 12),
            _repaymentCard(provider, details),
            const SizedBox(height: 12),
            _descriptionCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _informationCard(LoanTypeDetailModel details) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Loan Type Information',
      rows: [
        InfoRow(
          icon: Icons.account_balance_rounded,
          label: 'Loan Name',
          value: details.loanName,
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Loan Code',
          valueWidget: details.loanCode.isEmpty
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: details.loanCode,
                  color: AppTheme.secondaryColor,
                  fontSize: chipTextStyle?.fontSize,
                ),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: details.company?.label ?? '—',
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _specificationsCard(
    LoanTypeDetailsProvider provider,
    LoanTypeDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Loan Specifications',
      rows: [
        InfoRow(
          icon: Icons.calculate_outlined,
          label: 'Maximum Limit Type',
          value: loanTypeChoiceLabel(
            details.limitTypeDisplay,
            salaryTypeChoiceLabel(provider.limitTypes, details.limitType),
          ),
        ),
        InfoRow(
          icon: details.isPercentage
              ? Icons.percent_rounded
              : Icons.payments_outlined,
          label: 'Maximum Loan',
          value: loanTypeMaxLimitLabel(details),
        ),
        InfoRow(
          icon: Icons.layers_outlined,
          label: 'Multiple Loans',
          value: details.allowMultiple ? 'Multiple Allowed' : 'One at a Time',
        ),
      ],
    );
  }

  Widget _repaymentCard(
    LoanTypeDetailsProvider provider,
    LoanTypeDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.calendar_month_outlined,
      color: Colors.teal,
      title: 'Repayment & Interest',
      rows: [
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Interest Rate',
          value: loanTypeInterestLabel(details),
        ),
        InfoRow(
          icon: Icons.functions_rounded,
          label: 'Interest Method',
          value: loanTypeChoiceLabel(
            details.interestMethodDisplay,
            salaryTypeChoiceLabel(
              provider.interestMethods,
              details.interestMethod,
            ),
          ),
        ),
        InfoRow(
          icon: Icons.timelapse_rounded,
          label: 'Max Repayment Period',
          value: loanTypePeriodLabel(details.maxRepaymentPeriodMonths),
        ),
        InfoRow(
          icon: Icons.event_repeat_rounded,
          label: 'Repayment Type',
          value: loanTypeChoiceLabel(
            details.repaymentTypeDisplay,
            salaryTypeChoiceLabel(
              provider.repaymentTypes,
              details.repaymentType,
            ),
          ),
        ),
      ],
    );
  }

  Widget _descriptionCard(LoanTypeDetailModel details) {
    final theme = Theme.of(context);
    final isEmpty = details.description.isEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: Colors.blueGrey,
      title: 'Description',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isEmpty
                ? 'No description provided for this loan type.'
                : details.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(LoanTypeDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created',
          value: formatSalaryTypeDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatSalaryTypeDateTime(details.updatedAt),
        ),
      ],
    );
  }

  Widget? _buildFab(
    LoanTypeDetailsProvider provider,
    LoanTypeDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: () => _openHistory(details),
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'Audit History',
        ),
      if (provider.hasDeletePermission)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Loan Type',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Loan Type',
        ),
    ];
    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        backgroundColor: actions.first.color,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }

  Widget _message(String text) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
