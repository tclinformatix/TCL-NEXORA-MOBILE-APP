import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../modals/audit_history_by_id_modal.dart';
import '../../models/permission_models.dart';
import '../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_details_provider.dart';
import '../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../repositories/salaryAdvanceRepositories/salary_advance_management_repository.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/forms/custom_text_form_field.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/general/show_toast_message.dart';
import '../../widgets/general/text_item_display_widgets.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../../widgets/sections/signatory_details_section.dart';
import 'modals/salary_advance_disburse_modal.dart';
import 'modals/salary_advance_form_modal.dart';
import 'utils/salary_advance_details_tabs.dart';
import 'utils/salary_advance_utils.dart';

/// Details page for one salary advance.
///
/// It reads three endpoints that load together and fail independently: the
/// advance itself (`fetch-advance`) for the Details tab, the employee
/// statistics for the Recovery Schedule and History tabs, and the
/// disbursements for the Disbursements tab. Update, submit, delete, disburse,
/// void and the two PDFs are only available here, each gated on its permission
/// and — where the response carries one — its `can_*` flag. The Signatories
/// tab appears once the advance has approval layers; it is view-only.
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
    provider.fetchApplicationTemplates(_id);
    await provider.loadAll(_id);
  }

  /// A change here can alter what the list shows (status, amount, a deletion),
  /// and the two providers share no state — so say so explicitly.
  Future<void> _refreshList() async {
    final list = context.read<SalaryAdvanceManagementProvider>();
    await list.fetchSalaryAdvances(page: list.currentPage);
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
    final result = await showModalBottomSheet<Map<String, dynamic>>(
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
    final confirmed = await showDialog<bool>(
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
    final confirmed = await showDialog<bool>(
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
    await list.fetchSalaryAdvances(page: list.currentPage);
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
    await showModalBottomSheet<void>(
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
        pickers: provider,
        onSubmit: (payload) => provider.disburseAdvance(_id, payload),
      ),
    );
    if (mounted) await _refreshList();
  }

  Future<void> _voidDisbursement(SalaryAdvanceDisbursementModel row) async {
    final reason = await _askVoidReason(row);
    if (reason == null || !mounted) return;

    final provider = context.read<SalaryAdvanceDetailsProvider>();
    var attempt = await provider.voidDisbursement(_id, row.id, reason: reason);

    // Paid in a bulk batch: the voucher can only come off whole, so the backend
    // refused and changed nothing. Say which others go with it and ask again.
    if (attempt.status == SalaryAdvanceVoidStatus.needsSiblingConfirmation) {
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => ActionConfirmationDialog(
          icon: Icons.warning_amber_rounded,
          primaryColor: AppTheme.dangerColor,
          title: 'Void Every Disbursement On This Voucher?',
          subtitle: attempt.message,
          isIrreversible: true,
          confirmLabel: 'Void All',
          confirmIcon: Icons.undo_rounded,
          onConfirm: () => Navigator.pop(dialogContext, true),
        ),
      );
      if (confirmed != true || !mounted) return;
      attempt = await provider.voidDisbursement(
        _id,
        row.id,
        reason: reason,
        voidSiblings: true,
      );
    }

    if (attempt.status != SalaryAdvanceVoidStatus.success || !mounted) return;
    final notes = attempt.result?.needsAttention ?? const <String>[];
    if (notes.isNotEmpty) await _showNeedsAttention(notes);
    if (mounted) await _refreshList();
  }

  /// The reason (possibly empty) once the user confirms, or null if they back
  /// out. It goes on the reversing voucher.
  Future<String?> _askVoidReason(SalaryAdvanceDisbursementModel row) async {
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.undo_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Void Disbursement',
        subtitle:
            '${formatAmount(row.disbursedAmount)} paid ${formatDate(row.disbursementDate)}. Voiding reverses the ledger voucher, stops any cheque written for it and reverses the bank transaction. It is refused once payroll has recovered anything against it.',
        content: _VoidReasonField(onChanged: (value) => reason = value),
        isIrreversible: true,
        confirmLabel: 'Void',
        confirmIcon: Icons.undo_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    return confirmed == true ? reason.trim() : null;
  }

  /// What the void could not do for itself — e.g. a cheque already presented at
  /// the bank. The void succeeded; these are for a person to follow up, so they
  /// are a dialog to read, not a toast that disappears.
  Future<void> _showNeedsAttention(List<String> notes) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        icon: const Icon(Icons.warning_amber_rounded, size: 48),
        iconColor: Colors.orange,
        title: const Text('Needs Attention'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              'The disbursement was voided, but someone still has to act on:',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            for (final note in notes)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  const Icon(Icons.circle, size: 6),
                  Expanded(
                    child: Text(
                      note,
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _openHistory() {
    final provider = context.read<SalaryAdvanceDetailsProvider>();
    showModalBottomSheet<void>(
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

    return DefaultTabController(
      length: hasSignatories ? 5 : 4,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: IconButton(
                onPressed: _goBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: details == null
                  ? 'Salary Advance Details'
                  : 'Salary Advance #${details.id}',
              subtitle: details == null
                  ? null
                  : '${details.displayName} (${details.employeeId})',
              actions: [
                if (canDisburse)
                  IconButton(
                    tooltip: disburseReady
                        ? 'Disburse'
                        : (provider.disbursementsError != null
                              ? '${provider.disbursementsError} Pull down to refresh and try again.'
                              : 'Loading disbursements…'),
                    onPressed: disburseReady
                        ? () => _openDisburseModal(details)
                        : null,
                    icon: const Icon(Icons.payments_outlined),
                  ),
                if (details != null) _buildPdfMenu(provider),
              ],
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
                      title: 'Recovery',
                      icon: Icons.event_repeat_rounded,
                    ),
                    const TabHeader(
                      title: 'Disbursements',
                      icon: Icons.payments_outlined,
                    ),
                    const TabHeader(
                      title: 'History',
                      icon: Icons.history_rounded,
                    ),
                    if (hasSignatories)
                      const TabHeader(
                        title: 'Signatories',
                        icon: Icons.groups_rounded,
                      ),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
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
                onRefresh: () => provider.fetchDisbursements(_id, force: true),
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
              if (hasSignatories && details != null && signatories != null)
                SignatoryDetailsSection(
                  taskType: SignatoryTaskType.salaryAdvance,
                  taskObjectId: signatories.taskObjectId.isEmpty
                      ? details.id.toString()
                      : signatories.taskObjectId,
                  title: 'Salary Advance Signatories',
                  auditHistoryTitle: 'Signatory Audit History',
                  signatories: signatories.layers,
                  hasApprovePermission: false,
                  hasRejectPermission: false,
                  hasOverridePermission: false,
                  hasAuditViewPermission: false,
                  backend: BackendSource.hrm,
                  // Refetches the details only: re-running the permission check
                  // would flip the page to its spinner and reset the tab.
                  refreshData: () => provider.fetchDetails(_id, force: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Application (any user who can view the advance) and Advance Statement
  /// (`export`). The application asks which template when the company hasn't
  /// enforced its default and more than one is active.
  Widget _buildPdfMenu(SalaryAdvanceDetailsProvider provider) {
    if (provider.downloadStatus == DataUiStatus.loading) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final templates = provider.applicationTemplates;
    final choose = templates?.canChoose == true;

    return PopupMenuButton<Object>(
      tooltip: 'Download',
      icon: const Icon(Icons.picture_as_pdf_rounded),
      onSelected: (value) {
        if (value == _statementAction) {
          provider.downloadStatement(_id);
        } else {
          provider.downloadApplication(
            _id,
            templateId: value is int ? value : null,
          );
        }
      },
      itemBuilder: (context) => [
        if (choose)
          for (final template in templates!.templates)
            PopupMenuItem<Object>(
              value: template.id,
              child: Row(
                spacing: 8,
                children: [
                  Icon(
                    template.isDefault
                        ? Icons.star_rounded
                        : Icons.description_outlined,
                    size: 18,
                    color: template.isDefault ? Colors.amber : null,
                  ),
                  Flexible(child: Text('Application — ${template.name}')),
                ],
              ),
            )
        else
          const PopupMenuItem<Object>(
            value: _applicationAction,
            child: Text('Download Application'),
          ),
        if (provider.hasExportPermission)
          const PopupMenuItem<Object>(
            value: _statementAction,
            child: Text('Download Advance Statement'),
          ),
      ],
    );
  }

  static const _applicationAction = 'application';
  static const _statementAction = 'statement';

  AppBar _backBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: _goBack,
      ),
    );
  }
}

/// The reason box of the void dialog. A widget of its own so the controller
/// lives and dies with the dialog (a controller disposed by the caller right
/// after `showDialog` returns is still in use by the closing animation).
class _VoidReasonField extends StatefulWidget {
  final ValueChanged<String> onChanged;

  const _VoidReasonField({required this.onChanged});

  @override
  State<_VoidReasonField> createState() => _VoidReasonFieldState();
}

class _VoidReasonFieldState extends State<_VoidReasonField> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.onChanged(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomTextFormField(
      controller: _controller,
      label: 'Reason',
      hint: 'Why is this being voided? It goes on the reversing voucher.',
      minLines: 2,
      maxLines: 4,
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
                sliver: SliverList.list(
                  children: [
                    _advanceCard(context, details),
                    const SizedBox(height: 12),
                    _employeeCard(details),
                    const SizedBox(height: 12),
                    _recoveryCard(context, details),
                    const SizedBox(height: 12),
                    _textCard(
                      context,
                      icon: Icons.help_outline_rounded,
                      color: Colors.deepOrange,
                      title: 'Reason for Advance',
                      text: details.reason,
                      emptyText: 'No reason provided.',
                    ),
                    const SizedBox(height: 12),
                    _textCard(
                      context,
                      icon: Icons.notes_rounded,
                      color: Colors.teal,
                      title: 'Remarks',
                      text: details.remarks,
                      emptyText: 'No remarks provided.',
                    ),
                    const SizedBox(height: 12),
                    _auditCard(details),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _advanceCard(BuildContext context, SalaryAdvanceDetailModel details) {
    final color = salaryAdvanceStatusColor(details.status);
    final source = details.emergencySource;
    return InfoCardDetailed(
      icon: Icons.request_quote_outlined,
      color: color,
      title: 'Advance Details',
      subtitle: 'Advance #${details.id}',
      rows: [
        InfoRow(
          icon: Icons.flag_outlined,
          iconColor: color,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: salaryAdvanceStatusLabel(details.status),
            color: color,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Advance Amount',
          value: formatAmount(details.advanceAmount),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Advance Date',
          value: formatDate(details.advanceDate),
        ),
        if (details.purposeDisplay.isNotEmpty)
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Purpose',
            value: details.purposeDisplay,
          ),
        if (details.approvedByName != null)
          InfoRow(
            icon: Icons.verified_outlined,
            label: 'Approved By',
            value:
                '${details.approvedByName}'
                '${details.approvedAt == null ? '' : ' • ${formatDateTime(details.approvedAt)}'}',
          ),
        if (source != null)
          InfoRow(
            icon: Icons.move_to_inbox_outlined,
            label: 'Imported From',
            value:
                'Emergency advance #${source.id} (${source.payPeriodName}, ${formatAmount(source.amount)})',
          ),
      ],
    );
  }

  Widget _employeeCard(SalaryAdvanceDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Employee',
      subtitle: details.displayName.isEmpty ? null : details.displayName,
      rows: [
        InfoRow(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: _orDash(
            employee.employeeId.isEmpty
                ? details.employeeId
                : employee.employeeId,
          ),
        ),
        InfoRow(
          icon: Icons.business_rounded,
          label: 'Company',
          value: _orDash(employee.companyName),
        ),
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Department',
          value: _orDash(employee.department),
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: _orDash(employee.designation),
        ),
      ],
    );
  }

  Widget _recoveryCard(BuildContext context, SalaryAdvanceDetailModel details) {
    final progress = details.recoveredFraction;
    final cleared = (double.tryParse(details.remainingBalance) ?? 0) <= 0;
    return InfoCardDetailed(
      icon: Icons.event_repeat_rounded,
      color: Colors.blue,
      title: 'Recovery Information',
      rows: [
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Recovery Start Period',
          value: _orDash(details.recoveryPeriodName),
        ),
        InfoRow(
          icon: Icons.numbers_rounded,
          label: 'Total Installments',
          value: details.recoveryInstallments.toString(),
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Installment Amount',
          value: formatAmount(details.installmentAmount),
        ),
        InfoRow(
          icon: Icons.playlist_add_check_rounded,
          label: 'Recovered Installments',
          value:
              '${details.recoveredInstallments} / ${details.recoveryInstallments}',
        ),
        InfoRow(
          icon: Icons.download_done_rounded,
          label: 'Total Recovered',
          value: formatAmount(details.totalRecovered),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Remaining Balance',
          value: formatAmount(details.remainingBalance),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recovery progress',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    '${(progress * 100).toStringAsFixed(1)}%',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(6),
                value: progress,
                minHeight: 8,
                color: cleared || details.status == 'RECOVERED'
                    ? Colors.green
                    : AppTheme.primaryColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _textCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    required String emptyText,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final hasText = text.isNotEmpty;
    return InfoCardDetailed(
      icon: icon,
      color: color,
      title: title,
      rows: [
        SizedBox(
          width: double.infinity,
          child: Text(
            hasText ? text : emptyText,
            style: hasText
                ? textTheme.bodySmall
                : textTheme.labelLarge?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(SalaryAdvanceDetailModel details) {
    String actor(SalaryAdvanceActor? who) => who == null || who.fullName.isEmpty
        ? '—'
        : '${who.fullName}${who.employeeId.isEmpty ? '' : ' (${who.employeeId})'}';
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.person_add_alt_1_outlined,
          label: 'Created By',
          value: actor(details.createdBy),
        ),
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created',
          value: formatDateTime(details.createdAt),
        ),
        InfoRow(
          icon: Icons.manage_accounts_outlined,
          label: 'Updated By',
          value: actor(details.updatedBy),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Last Updated',
          value: formatDateTime(details.updatedAt),
        ),
      ],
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
    return ExpandableFab(distance: 140, children: actions);
  }
}

String _orDash(String value) => value.isEmpty ? '—' : value;
