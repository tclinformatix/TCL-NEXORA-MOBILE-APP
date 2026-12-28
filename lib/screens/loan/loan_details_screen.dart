import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/loan/loan_details_models.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart'
    show SalaryAdvanceDisbursementModel;
import '../../providers/loanProviders/loan_details_provider.dart';
import '../../providers/loanProviders/loan_management_provider.dart';
import '../../repositories/loanRepositories/loan_management_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import '../salaryAdvance/modals/salary_advance_disburse_modal.dart';
import '../salaryAdvance/utils/salary_advance_payment_section.dart';
import '../salaryAdvance/utils/disbursement_void_flow.dart';
import '../salaryAdvance/utils/salary_advance_details_tabs.dart';
import '../salaryAdvance/utils/salary_advance_utils.dart' show formatAmount;
import 'modals/loan_form_modal.dart';
import 'utils/loan_details_cards.dart';
import 'utils/loan_details_tabs.dart';
import 'utils/loan_utils.dart';

/// Details page for one loan (Loan Management).
///
/// It reads four endpoints that load together and fail independently: the loan
/// itself (`detail/`) for the Details tab, the borrower's repayment schedule and
/// other loans (`employee-statistics`) for the Repayment and History tabs, the
/// disbursements for the Disbursements tab and — offered only when the loan has
/// one — the amortization table (`installment-schedule/`). Update, submit,
/// delete, disburse, void and the two PDFs are only available here, each gated
/// on its permission and — where the response carries one — its `can_*` flag.
/// Signatories are an app-bar action once the loan has approval layers.
///
/// The provider is scoped to this route (not registered app-wide like the
/// list's) so the History tab can push another loan's page on top of this one
/// without the two sharing state; that also means a modal opened from here
/// can't `context.read` it — it is handed the instance instead.
class LoanDetailsScreen extends StatelessWidget {
  final LoanDetailsArgs args;

  const LoanDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LoanDetailsProvider(
        repository: context.read<LoanManagementRepository>(),
      ),
      child: _LoanDetailsView(loanId: args.loanId, companyId: args.companyId),
    );
  }
}

class _LoanDetailsView extends StatefulWidget {
  final int loanId;
  final int? companyId;

  const _LoanDetailsView({required this.loanId, required this.companyId});

  @override
  State<_LoanDetailsView> createState() => _LoanDetailsViewState();
}

class _LoanDetailsViewState extends State<_LoanDetailsView> {
  int get _id => widget.loanId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<LoanDetailsProvider>();
      provider.resetState();
      provider.setCompanyId(widget.companyId);
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<LoanDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    // Not awaited: the template list only decides whether a picker is shown.
    unawaited(provider.fetchApplicationTemplates(_id));
    await provider.loadAll(_id);
  }

  /// A change here can alter what the list shows (status, amount, a deletion),
  /// and the two providers share no state — so say so explicitly.
  Future<void> _refreshList() async {
    await context.read<LoanManagementProvider>().fetchLoans(silent: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  void _openVoucher(String journalEntryId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.accountingVoucherDetails,
      arguments: journalEntryId,
    );
  }

  void _openLoan(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.loanManagementDetails,
      arguments: LoanDetailsArgs(
        loanId: id,
        companyId: context.read<LoanDetailsProvider>().companyId,
      ),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEditModal(LoanDetailModel details) async {
    final provider = context.read<LoanDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      await _refresh();
      return;
    }
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          LoanFormModal(defaultCompanyId: companyId, initialDetails: details),
    );
    if (result == null || !mounted) return;
    if (await provider.updateLoan(_id, result) && mounted) {
      await _refreshList();
    }
  }

  Future<void> _confirmSubmit() async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.send_rounded,
        primaryColor: Colors.teal,
        title: 'Submit Loan Request',
        subtitle:
            'Submit this loan request for approval? You will not be able to edit it afterwards.',
        isIrreversible: true,
        confirmLabel: 'Submit',
        confirmIcon: Icons.send_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<LoanDetailsProvider>();
    if (await provider.submitLoan(_id) && mounted) await _refreshList();
  }

  Future<void> _confirmDelete(LoanDetailModel details) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Loan Request',
        subtitle: 'Are you sure you want to delete this loan request?',
        content: Text(
          '${details.displayName} — ${formatAmount(details.loanAmount)}',
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isIrreversible: true,
        onDelete: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !mounted) return;
    // Read up front: leaving the page disposes this State.
    final provider = context.read<LoanDetailsProvider>();
    final list = context.read<LoanManagementProvider>();
    if (!await provider.deleteLoan(_id) || !mounted) return;
    _goBack();
    await list.fetchLoans(silent: true);
  }

  Future<void> _openDisburseModal(LoanDetailModel details) async {
    final provider = context.read<LoanDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out this loan\'s company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    await showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAdvanceDisburseModal(
        title: 'Disburse Loan',
        initialMethod: SalaryAdvancePaymentMethod.cash,
        companyId: companyId,
        employeeName: details.displayName,
        employeeId: details.employeeId,
        outstanding:
            provider.disbursements?.outstandingToDisburse ?? details.loanAmount,
        pickers: provider,
        onSubmit: (payload) => provider.disburseLoan(_id, payload),
      ),
    );
    if (mounted) await _refreshList();
  }

  Future<void> _voidDisbursement(SalaryAdvanceDisbursementModel row) async {
    final provider = context.read<LoanDetailsProvider>();
    final voided = await runDisbursementVoidFlow(
      context,
      row: row,
      attempt: ({required reason, required voidSiblings}) =>
          provider.voidDisbursement(
            _id,
            row.id,
            reason: reason,
            voidSiblings: voidSiblings,
          ),
    );
    if (voided && mounted) await _refreshList();
  }

  void _openHistory() {
    final provider = context.read<LoanDetailsProvider>();
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      // This route's provider isn't above the sheet, so listen to the instance.
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (context, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Loan History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.name ??
                provider.details?.displayName ??
                'Loan',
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

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanDetailsProvider>();

    if (provider.permissionStatus == DataUiStatus.initial ||
        provider.permissionStatus == DataUiStatus.loading) {
      return Scaffold(
        appBar: _backBar(),
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!provider.hasViewPermission) {
      return Scaffold(
        appBar: _backBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                PermissionFeature.loanManagement,
                PermissionAction.view,
              ),
            ),
          ),
        ),
      );
    }

    final details = provider.details;
    final signatories = details?.signatoryDetails;
    final hasSignatories = signatories?.layers.isNotEmpty == true;
    // The amortization tab exists only for a loan that has a schedule.
    final hasAmortization = provider.amortization?.hasSchedule == true;

    // Offered for an approved (or part-paid) loan with money left to pay out.
    // Shown disabled, with the reason, while the amount left is unknown — a
    // button that silently vanishes on a failed read reads as "this feature
    // does not exist".
    final canDisburse =
        details != null &&
        details.isDisbursableStatus &&
        provider.hasDisbursePermission &&
        !provider.nothingLeftToDisburse;
    final disburseReady = canDisburse && provider.disbursementsReady;

    return DefaultTabController(
      length: hasAmortization ? 5 : 4,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                tooltip: 'Back',
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: details == null ? 'Loan Details' : 'Loan #${details.id}',
              subtitle: details == null
                  ? null
                  : '${details.displayName} (${details.employeeId})',
              actions: buildDetailsAppBarActions(
                signatories: hasSignatories && signatories != null
                    ? DetailsBarAction(
                        label: 'Signatories',
                        icon: Icons.groups_rounded,
                        onPressed: () => _openSignatories(signatories),
                      )
                    : null,
                actions: [
                  if (canDisburse)
                    DetailsBarAction(
                      label: disburseReady
                          ? 'Disburse'
                          : (provider.disbursementsError != null
                                ? '${provider.disbursementsError} Pull down to refresh and try again.'
                                : 'Loading disbursements…'),
                      icon: Icons.payments_outlined,
                      onPressed: disburseReady
                          ? () => _openDisburseModal(details)
                          : null,
                    ),
                  if (details != null) _pdfAction(provider),
                ],
              ),
              appBarBottomWidget: PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const TabHeader(
                      title: 'Details',
                      icon: Icons.info_outline_rounded,
                    ),
                    const TabHeader(
                      title: 'Repayment',
                      icon: Icons.event_repeat_rounded,
                    ),
                    if (hasAmortization)
                      const TabHeader(
                        title: 'Amortization',
                        icon: Icons.stacked_bar_chart_rounded,
                      ),
                    const TabHeader(
                      title: 'Disbursements',
                      icon: Icons.payments_outlined,
                    ),
                    const TabHeader(
                      title: 'History',
                      icon: Icons.history_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ],
          body: SafeArea(
            top: false,
            child: TabBarView(
              children: [
                _DetailsTab(
                  provider: provider,
                  loanId: _id,
                  onEdit: _openEditModal,
                  onSubmit: _confirmSubmit,
                  onDelete: _confirmDelete,
                  onHistory: _openHistory,
                ),
                LoanRepaymentScheduleTab(
                  status: provider.statsStatus,
                  error: provider.statsError,
                  loan: provider.stats?.currentLoan,
                  onRefresh: () => provider.fetchStats(_id, force: true),
                  onOpenVoucher: _openVoucher,
                ),
                if (hasAmortization)
                  LoanAmortizationTab(
                    status: provider.amortizationStatus,
                    amortization: provider.amortization,
                    onRefresh: () =>
                        provider.fetchAmortization(_id, force: true),
                  ),
                SalaryAdvanceDisbursementsTab(
                  noun: 'loan',
                  status: provider.disbursementsStatus,
                  error: provider.disbursementsError,
                  data: provider.disbursements,
                  approvedAmountFallback: details?.loanAmount ?? '0',
                  canVoid: provider.hasDisbursePermission,
                  onDisburse: disburseReady
                      ? () => _openDisburseModal(details)
                      : null,
                  onRefresh: () =>
                      provider.fetchDisbursements(_id, force: true),
                  onVoid: _voidDisbursement,
                  onOpenVoucher: _openVoucher,
                ),
                LoanHistoryTab(
                  status: provider.statsStatus,
                  error: provider.statsError,
                  stats: provider.stats,
                  onRefresh: () => provider.fetchStats(_id, force: true),
                  onOpenLoan: _openLoan,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Application (any user who can view the loan) and Loan Statement
  /// (`export`). The application asks which template when the company hasn't
  /// enforced its default and more than one is active.
  DetailsBarAction _pdfAction(LoanDetailsProvider provider) {
    final templates = provider.applicationTemplates;
    final choose = templates?.canChoose == true;

    return DetailsBarAction(
      label: 'Download',
      icon: Icons.picture_as_pdf_rounded,
      loading: provider.downloadStatus == DataUiStatus.loading,
      menu: [
        if (choose)
          for (final template in templates!.templates)
            DetailsBarMenuEntry(
              label: 'Application — ${template.name}',
              icon: template.isDefault
                  ? Icons.star_rounded
                  : Icons.description_outlined,
              onSelected: () =>
                  provider.downloadApplication(_id, templateId: template.id),
            )
        else
          DetailsBarMenuEntry(
            label: 'Download Application',
            icon: Icons.description_outlined,
            onSelected: () => provider.downloadApplication(_id),
          ),
        if (provider.hasExportPermission)
          DetailsBarMenuEntry(
            label: 'Download Loan Statement',
            icon: Icons.receipt_long_outlined,
            onSelected: () => provider.downloadStatement(_id),
          ),
      ],
    );
  }

  void _openSignatories(HrmSignatoryDetails signatories) {
    final provider = context.read<LoanDetailsProvider>();
    showSignatoryModal(
      context,
      SignatoryDetailsSection.hrm(
        details: signatories,
        title: 'Loan Signatories',
        history: provider.details?.signatoryHistory,
        // A decision can approve or reject the loan, which the list shows.
        // Refetches the details only: re-running the permission check would
        // flip the page to its spinner and reset the tab.
        refreshData: () async {
          await provider.fetchDetails(_id, force: true);
          if (mounted) await _refreshList();
        },
      ),
    );
  }

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

// ── Details tab ──────────────────────────────────────────────────────────────

class _DetailsTab extends StatelessWidget {
  final LoanDetailsProvider provider;
  final int loanId;
  final Future<void> Function(LoanDetailModel details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function(LoanDetailModel details) onDelete;
  final VoidCallback onHistory;

  const _DetailsTab({
    required this.provider,
    required this.loanId,
    required this.onEdit,
    required this.onSubmit,
    required this.onDelete,
    required this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    final details = provider.details;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      floatingActionButton: _buildFab(details),
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(loanId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 170),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      provider.detailsError ?? 'Failed to load loan details',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (details == null)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('No details available')),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                sliver: SliverToBoxAdapter(
                  child: LoanDetailsCards(details: details),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(LoanDetailModel? details) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return null;
    }
    final actions = <ActionButton>[
      if (provider.hasAuditViewPermission)
        ActionButton(
          onPressed: onHistory,
          icon: Icons.history_rounded,
          color: AppTheme.secondaryColor,
          tooltip: 'View Audit History',
        ),
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: () => onDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Loan Request',
        ),
      if (provider.hasSubmitPermission && details.canSubmit)
        ActionButton(
          onPressed: onSubmit,
          icon: Icons.send_rounded,
          color: Colors.teal,
          tooltip: 'Submit for Approval',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => onEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Loan Request',
        ),
    ];

    if (actions.isEmpty) return null;
    if (actions.length == 1) {
      return FloatingActionButton(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        backgroundColor: actions.first.color,
        onPressed: actions.first.onPressed,
        tooltip: actions.first.tooltip,
        child: Icon(actions.first.icon),
      );
    }
    return ExpandableFab(children: actions);
  }
}
