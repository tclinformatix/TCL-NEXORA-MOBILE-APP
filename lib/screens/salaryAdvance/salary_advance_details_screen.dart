import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/payroll/payroll_disbursement_models.dart'
    show PayrollDisbursementRecord;
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_details_provider.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/outlined_cards.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/salary_advance_disburse_modal.dart';
import 'modals/salary_advance_form_modal.dart';
import 'utils/disbursement_void_flow.dart';
import 'utils/salary_advance_details_cards.dart';
import 'utils/salary_advance_payment_section.dart';
import 'utils/salary_advance_details_tabs.dart';
import 'utils/salary_advance_utils.dart';
import '../payroll/modals/payroll_single_pay_modal.dart';

/// Details page for one salary advance.
///
/// It reads three endpoints that load together and fail independently: the
/// advance itself (`fetch-advance`) for the Details tab, the employee
/// statistics for the Recovery Schedule and History tabs, and the
/// disbursements for the Disbursements tab. Update, submit, delete, disburse,
/// void and the two PDFs are only available here, each gated on its permission
/// and — where the response carries one — its `can_*` flag. The Signatories
/// tab appears once the advance has approval layers; approve / reject /
/// override are offered per approver from the response's own `can_*` flags.
///
/// The provider is scoped to this route (not registered app-wide like the
/// list's) so the History tab can push another advance's page on top of this
/// one without the two sharing state; that also means a modal opened from
/// here can't `context.read` it — it's handed the instance instead.
class SalaryAdvanceDetailsScreen extends StatelessWidget {
  final SalaryAdvanceDetailsArgs args;

  const SalaryAdvanceDetailsScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryAdvanceDetailsProvider(
        repository: context.read<SalaryAdvanceManagementRepository>(),
      ),
      child: _SalaryAdvanceDetailsView(
        advanceId: args.advanceId,
        companyId: args.companyId,
      ),
    );
  }
}

class _SalaryAdvanceDetailsView extends StatefulWidget {
  final int advanceId;
  final int? companyId;

  const _SalaryAdvanceDetailsView({
    required this.advanceId,
    required this.companyId,
  });

  @override
  State<_SalaryAdvanceDetailsView> createState() =>
      _SalaryAdvanceDetailsViewState();
}

class _SalaryAdvanceDetailsViewState extends State<_SalaryAdvanceDetailsView> {
  int get _id => widget.advanceId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<SalaryAdvanceDetailsProvider>();
      provider.resetState();
      provider.setCompanyId(widget.companyId);
      await _refresh();
    });
  }

  Future<void> _refresh() async {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    // Not awaited: the template list only decides whether a picker is shown.
    unawaited(provider.fetchApplicationTemplates(_id));
    await provider.loadAll(_id);
  }

  /// A change here can alter what the list shows (status, amount, a deletion),
  /// and the two providers share no state — so say so explicitly.
  Future<void> _refreshList() async {
    final list = context.read<SalaryAdvanceManagementProvider>();
    await list.fetchSalaryAdvances(silent: true);
  }

  void _goBack() => AppRoutes.navigatorKey.currentState?.pop();

  void _openVoucher(String journalEntryId) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.accountingVoucherDetails,
      arguments: journalEntryId,
    );
  }

  void _openAdvance(int id) {
    AppRoutes.navigatorKey.currentState?.pushNamed(
      AppRoutes.salaryAdvanceManagementDetails,
      arguments: SalaryAdvanceDetailsArgs(
        advanceId: id,
        companyId: context.read<SalaryAdvanceDetailsProvider>().companyId,
      ),
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _openEditModal(SalaryAdvanceDetailModel details) async {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      // Not known until the statistics have loaded (or the page was opened with one).
      await _refresh();
      return;
    }
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAdvanceFormModal(
        defaultCompanyId: companyId,
        initialDetails: details,
      ),
    );
    if (result == null || !mounted) return;
    if (await provider.updateAdvance(_id, result) && mounted) {
      await _refreshList();
    }
  }

  Future<void> _confirmSubmit() async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.send_rounded,
        primaryColor: Colors.teal,
        title: 'Submit Salary Advance',
        subtitle:
            'Submit this salary advance for approval? You will not be able to edit it afterwards.',
        isIrreversible: true,
        confirmLabel: 'Submit',
        confirmIcon: Icons.send_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    if (await provider.submitAdvance(_id) && mounted) await _refreshList();
  }

  Future<void> _confirmDelete(SalaryAdvanceDetailModel details) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Advance',
        subtitle: 'Are you sure you want to delete this salary advance?',
        content: Text(
          '${details.displayName} — ${formatAmount(details.advanceAmount)}',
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
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    final list = context.read<SalaryAdvanceManagementProvider>();
    if (!await provider.deleteAdvance(_id) || !mounted) return;
    _goBack();
    await list.fetchSalaryAdvances(silent: true);
  }

  /// Pays what is left of the advance as part of its period's approved salary.
  /// The payment goes through payroll's own mark-as-paid with the company's
  /// disbursement settings (like paying an emergency record from payroll).
  /// The pay window for the conversion: the server fixes what is paid (the
  /// advance's remainder, up to what the salary still owes), the user says
  /// when and how.
  Future<void> _openConvertModal(SalaryAdvanceDetailModel details) async {
    final conversion = details.conversion;
    if (conversion == null || !conversion.available) return;
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out this advance\'s company. Pull down to refresh and try again.',
        type: ToastType.warning,
      );
      return;
    }
    final paid = await showAppSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollSinglePayModal(
        title: 'Convert to Salary Payment',
        companyId: companyId,
        record: PayrollDisbursementRecord(
          id: 0,
          employeeId: details.employeeId,
          employeeFullName: details.displayName,
          netSalary: conversion.netSalary,
          amountPaid: conversion.amountPaid,
          outstanding: conversion.amount,
        ),
        periodLabel: [
          conversion.period,
          conversion.runName,
        ].where((part) => part.isNotEmpty).join(' · '),
        onSubmit: (payment) =>
            provider.convertToSalaryPayment(_id, payment: payment),
      ),
    );
    if (paid == true && mounted) await _refreshList();
  }

  Future<void> _openDisburseModal(SalaryAdvanceDetailModel details) async {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    final companyId = provider.companyId;
    if (companyId == null) {
      CustomToast.showToast(
        'Could not work out this advance\'s company. Pull down to refresh and try again.',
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
        companyId: companyId,
        employeeName: details.displayName,
        employeeId: details.employeeId,
        outstanding:
            provider.disbursements?.outstandingToDisburse ??
            details.advanceAmount,
        initialMethod: SalaryAdvancePaymentMethod.cash,
        recoveryNote:
            'Payroll recovers what has been disbursed so far, from the recovery period on',
        pickers: provider,
        onSubmit: (payload) => provider.disburseAdvance(_id, payload),
      ),
    );
    if (mounted) await _refreshList();
  }

  Future<void> _voidDisbursement(SalaryAdvanceDisbursementModel row) async {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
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
    final provider = context.read<SalaryAdvanceDetailsProvider>();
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
          title: 'Salary Advance History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.name ??
                provider.details?.displayName ??
                'Salary Advance',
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
    final provider = context.watch<SalaryAdvanceDetailsProvider>();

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
                PermissionFeature.salaryAdvanceManagement,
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

    final canDisburse =
        details != null &&
        details.canMarkAsPaid &&
        provider.hasDisbursePermission;
    final disburseReady = canDisburse && provider.disbursementsReady;
    // The period's payroll is approved: the advance is paid as part of that
    // salary instead of being disbursed (the server hides Disburse then).
    final canConvert =
        details != null && details.canConvert && provider.hasDisbursePermission;

    return DefaultTabController(
      length: 4,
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
              title: details == null
                  ? 'Salary Advance Details'
                  : 'Salary Advance #${details.id}',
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
                  if (canConvert)
                    DetailsBarAction(
                      label: 'Convert to Salary Payment',
                      icon: Icons.swap_horiz_rounded,
                      onPressed: () => _openConvertModal(details),
                    ),
                  if (details != null) _pdfAction(provider),
                ],
              ),
              appBarBottomWidget: const PreferredSize(
                preferredSize: Size.fromHeight(kToolbarHeight - 14),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    TabHeader(
                      title: 'Details',
                      icon: Icons.info_outline_rounded,
                    ),
                    TabHeader(
                      title: 'Recovery',
                      icon: Icons.event_repeat_rounded,
                    ),
                    TabHeader(
                      title: 'Disbursements',
                      icon: Icons.payments_outlined,
                    ),
                    TabHeader(title: 'History', icon: Icons.history_rounded),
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
                  advanceId: _id,
                  onEdit: _openEditModal,
                  onSubmit: _confirmSubmit,
                  onDelete: _confirmDelete,
                  onHistory: _openHistory,
                ),
                SalaryAdvanceScheduleTab(
                  status: provider.statsStatus,
                  error: provider.statsError,
                  advance: provider.stats?.currentAdvance,
                  onRefresh: () => provider.fetchStats(_id, force: true),
                  onOpenVoucher: _openVoucher,
                ),
                SalaryAdvanceDisbursementsTab(
                  status: provider.disbursementsStatus,
                  error: provider.disbursementsError,
                  data: provider.disbursements,
                  approvedAmountFallback: details?.advanceAmount ?? '0',
                  canVoid: provider.hasDisbursePermission,
                  onDisburse: disburseReady
                      ? () => _openDisburseModal(details)
                      : null,
                  onRefresh: () =>
                      provider.fetchDisbursements(_id, force: true),
                  onVoid: _voidDisbursement,
                  onOpenVoucher: _openVoucher,
                ),
                SalaryAdvanceHistoryTab(
                  status: provider.statsStatus,
                  error: provider.statsError,
                  stats: provider.stats,
                  onRefresh: () => provider.fetchStats(_id, force: true),
                  onOpenAdvance: _openAdvance,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Application (any user who can view the advance) and Advance Statement
  /// (`export`). The application asks which template when the company hasn't
  /// enforced its default and more than one is active.
  DetailsBarAction _pdfAction(SalaryAdvanceDetailsProvider provider) {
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
            label: 'Download Advance Statement',
            icon: Icons.receipt_long_outlined,
            onSelected: () => provider.downloadStatement(_id),
          ),
      ],
    );
  }

  void _openSignatories(HrmSignatoryDetails signatories) {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    showSignatoryModal(
      context,
      SignatoryDetailsSection.hrm(
        details: signatories,
        title: 'Salary Advance Signatories',
        history: provider.details?.signatoryHistory,
        // A decision can approve or reject the advance, which the list shows.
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
  final SalaryAdvanceDetailsProvider provider;
  final int advanceId;
  final Future<void> Function(SalaryAdvanceDetailModel details) onEdit;
  final Future<void> Function() onSubmit;
  final Future<void> Function(SalaryAdvanceDetailModel details) onDelete;
  final VoidCallback onHistory;

  const _DetailsTab({
    required this.provider,
    required this.advanceId,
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
        onRefresh: () => provider.fetchDetails(advanceId, force: true),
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
                      provider.detailsError ??
                          'Failed to load salary advance details',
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      if (details.canConvert)
                        _conversionBanner(details.conversion!),
                      SalaryAdvanceDetailsCards(details: details),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Why Disburse is gone and Convert is offered instead.
  Widget _conversionBanner(SalaryAdvanceConversion conversion) {
    return OutlinedInfoCard(
      icon: Icons.info_outline_rounded,
      isExpanded: true,
      message:
          'The ${conversion.period} payroll (${conversion.runName}) was '
          'approved before this advance was paid out, so it can no longer be '
          'disbursed and recovered from that salary. It is paid as part of the '
          'salary instead: ${formatAmount(conversion.amount.toString())}'
          '${conversion.isCapped ? ' of the ${formatAmount(conversion.undisbursed.toString())} left, as that is all the salary still owes.' : '.'}',
    );
  }

  Widget? _buildFab(SalaryAdvanceDetailModel? details) {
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
          tooltip: 'Delete Salary Advance',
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
          tooltip: 'Edit Salary Advance',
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
