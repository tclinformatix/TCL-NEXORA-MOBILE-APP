import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/salary/bonus_record_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/salaryProviders/bonus_record_details_provider.dart';
import '../../providers/salaryProviders/bonus_record_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/details_app_bar_actions.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/bonus_record_decision_modals.dart';
import 'modals/bonus_record_form_modal.dart';
import 'utils/bonus_utils.dart';
import 'utils/salary_type_utils.dart';

/// What the details route is opened with. The detail response carries no company
/// id (only names), and the edit form needs one to scope its lookups, so the list
/// hands over the company it was open on.
class BonusRecordDetailsArgs {
  final int id;
  final int companyId;

  const BonusRecordDetailsArgs({required this.id, required this.companyId});
}

/// One bonus record, from `{pk}/details/`.
///
/// Approve, reject and mark-as-paid are buttons at the top of the page, shown
/// from the record's own `can_*` flags; edit, delete and the audit history are
/// the floating actions. A decision or edit refreshes the list too, because the
/// two providers share no state.
class BonusRecordDetailsScreen extends StatefulWidget {
  final BonusRecordDetailsArgs args;

  const BonusRecordDetailsScreen({super.key, required this.args});

  @override
  State<BonusRecordDetailsScreen> createState() =>
      _BonusRecordDetailsScreenState();
}

class _BonusRecordDetailsScreenState extends State<BonusRecordDetailsScreen> {
  int get _id => widget.args.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<BonusRecordDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<BonusRecordProvider>().refreshList();
  }

  Future<void> _openEdit(BonusRecordDetailModel details) async {
    final provider = context.read<BonusRecordDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => BonusRecordFormModal(
        companyId: widget.args.companyId,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateBonusRecord(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(BonusRecordDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Bonus Record',
        subtitle: 'Are you sure you want to delete this bonus record?',
        content: Text(
          details.title,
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
              .read<BonusRecordDetailsProvider>()
              .deleteBonusRecord(_id);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(BonusRecordDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<BonusRecordDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () => provider.fetchHistoryById(_id, force: true),
          title: 'Bonus Record History',
          moduleHeaderWidget: Text(
            details.title,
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

  String _summary(BonusRecordDetailModel details) =>
      '${formatBonusAmount(details.bonusAmount)} for '
      '${details.employee?.fullName ?? 'this employee'}';

  Future<void> _decide(
    BonusRecordDetailModel details, {
    required bool approve,
  }) async {
    final remarks = await askBonusDecisionRemarks(
      context,
      approve: approve,
      summary: approve
          ? 'Approve the bonus of ${_summary(details)}?'
          : 'Reject the bonus of ${_summary(details)}?',
    );
    if (remarks == null || !mounted) return;
    final provider = context.read<BonusRecordDetailsProvider>();
    final success = approve
        ? await provider.approve(_id, remarks: remarks)
        : await provider.reject(_id, remarks: remarks);
    // Refused or not, the record has probably moved on; the list should follow.
    if (!mounted) return;
    if (success) await _refreshList();
  }

  Future<void> _markAsPaid(BonusRecordDetailModel details) async {
    var busy = false;
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.account_balance_wallet_outlined,
        primaryColor: Colors.green,
        title: 'Mark Bonus as Paid',
        subtitle: 'Mark the bonus of ${_summary(details)} as paid?',
        isIrreversible: true,
        confirmLabel: 'Mark as Paid',
        confirmIcon: Icons.check_rounded,
        onConfirm: () {
          if (busy) return;
          busy = true;
          Navigator.pop(dialogContext, true);
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    final success = await context.read<BonusRecordDetailsProvider>().markAsPaid(
      _id,
    );
    if (!mounted) return;
    if (success) await _refreshList();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BonusRecordDetailsProvider>();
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
                PermissionFeature.bonusRecords,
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
          onRefresh: () => provider.fetchDetails(_id, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Bonus Record Details',
                subtitle: details?.title,
                actions: _appBarActions(provider, details),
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
    BonusRecordDetailsProvider provider,
    BonusRecordDetailModel? details,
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
    if (details == null) return [_message('No bonus record details found')];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 12),
            _amountCard(details),
            const SizedBox(height: 12),
            _employeeCard(details),
            const SizedBox(height: 12),
            _bonusCard(details),
            const SizedBox(height: 12),
            _periodCard(details),
            const SizedBox(height: 12),
            _approvalCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  /// Approve, reject and mark as paid, each only when the record says the caller
  /// may (so at most two at a time). They are disabled while one is in flight.
  List<Widget> _appBarActions(
    BonusRecordDetailsProvider provider,
    BonusRecordDetailModel? details,
  ) {
    if (details == null || provider.detailsStatus != DataUiStatus.loaded) {
      return const [];
    }
    final busy = provider.actionInFlight;
    return buildDetailsAppBarActions(
      actions: [
        if (details.canApprove)
          DetailsBarAction(
            label: 'Approve',
            icon: Icons.check_circle_outline_rounded,
            color: Colors.green,
            onPressed: busy ? null : () => _decide(details, approve: true),
          ),
        if (details.canReject)
          DetailsBarAction(
            label: 'Reject',
            icon: Icons.cancel_outlined,
            color: AppTheme.dangerColor,
            onPressed: busy ? null : () => _decide(details, approve: false),
          ),
        if (details.canMarkAsPaid)
          DetailsBarAction(
            label: 'Mark as Paid',
            icon: Icons.account_balance_wallet_outlined,
            color: Colors.green,
            onPressed: busy ? null : () => _markAsPaid(details),
          ),
      ],
    );
  }

  Widget _informationCard(BonusRecordDetailModel details) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Bonus Record Information',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Employee',
          value: employee?.fullName ?? '—',
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Employee ID',
          valueWidget: employee == null || employee.employeeId.isEmpty
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: employee.employeeId,
                  color: AppTheme.primaryColor,
                  fontSize: chipTextStyle?.fontSize,
                ),
        ),
        InfoRow(
          icon: Icons.card_giftcard_rounded,
          label: 'Bonus Type',
          value: details.bonusType?.bonusName ?? '—',
        ),
        InfoRow(
          icon: Icons.flag_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: bonusStatusLabel(details.status, details.statusDisplay),
            color: bonusStatusColor(details.status),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _amountCard(BonusRecordDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: Colors.green,
      title: 'Bonus Amount',
      rows: [
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Awarded Amount',
          value: formatBonusAmount(details.bonusAmount),
        ),
        InfoRow(
          icon: Icons.calculate_outlined,
          label: 'Calculated Amount',
          value: formatBonusAmount(details.calculatedAmount),
        ),
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Bonus Date',
          value: formatBonusDate(details.bonusDate),
        ),
      ],
    );
  }

  Widget _employeeCard(BonusRecordDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.person_outline_rounded,
      color: AppTheme.primaryColor,
      title: 'Employee Profile',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Company',
          value: employee?.companyName ?? '—',
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Department',
          value: employee?.department ?? '—',
        ),
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: employee?.designation ?? '—',
        ),
      ],
    );
  }

  Widget _bonusCard(BonusRecordDetailModel details) {
    final type = details.bonusType;
    return InfoCardDetailed(
      icon: Icons.card_giftcard_rounded,
      color: AppTheme.secondaryColor,
      title: 'Bonus Details',
      rows: [
        InfoRow(
          icon: Icons.label_outline_rounded,
          label: 'Bonus Type',
          value: type?.bonusName ?? '—',
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Bonus Code',
          value: (type?.bonusCode.isEmpty ?? true) ? '—' : type!.bonusCode,
        ),
        InfoRow(
          icon: Icons.calculate_outlined,
          label: 'Calculation',
          value: type == null
              ? '—'
              : bonusTypeValueLabel(
                  calculationType: type.calculationType,
                  defaultAmount: type.defaultAmount,
                  percentage: type.percentage,
                ),
        ),
        InfoRow(
          icon: Icons.request_quote_outlined,
          label: 'Tax Treatment',
          value: type == null
              ? '—'
              : (type.isTaxable ? 'Taxable' : 'Non-Taxable'),
        ),
      ],
    );
  }

  Widget _periodCard(BonusRecordDetailModel details) {
    final period = details.payPeriod;
    return InfoCardDetailed(
      icon: Icons.calendar_month_outlined,
      color: Colors.teal,
      title: 'Pay Period',
      rows: [
        InfoRow(
          icon: Icons.label_outline_rounded,
          label: 'Period',
          value: period?.periodName ?? '—',
        ),
        InfoRow(
          icon: Icons.play_arrow_rounded,
          label: 'Starts',
          value: formatBonusDate(period?.startDate),
        ),
        InfoRow(
          icon: Icons.stop_rounded,
          label: 'Ends',
          value: formatBonusDate(period?.endDate),
        ),
      ],
    );
  }

  Widget _approvalCard(BonusRecordDetailModel details) {
    final theme = Theme.of(context);
    final approver = details.approvedBy;
    return InfoCardDetailed(
      icon: Icons.history_toggle_off_rounded,
      color: Colors.blueGrey,
      title: 'Approval',
      rows: [
        InfoRow(
          icon: Icons.verified_user_outlined,
          label: details.status == 'REJECTED' ? 'Rejected By' : 'Decided By',
          value: approver?.fullName.isNotEmpty == true
              ? approver!.fullName
              : 'Pending',
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Decided At',
          value: details.approvedAt == null
              ? 'Not decided yet'
              : formatSalaryTypeDateTime(details.approvedAt),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            details.remarks.isEmpty
                ? 'No remarks recorded.'
                : 'Remarks: ${details.remarks}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: details.remarks.isEmpty
                  ? theme.textTheme.labelLarge?.color
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(BonusRecordDetailModel details) {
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
    BonusRecordDetailsProvider provider,
    BonusRecordDetailModel? details,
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
      if (provider.hasDeletePermission && details.canDelete)
        ActionButton(
          onPressed: () => _confirmDelete(details),
          icon: Icons.delete_rounded,
          color: AppTheme.dangerColor,
          tooltip: 'Delete Bonus Record',
        ),
      if (provider.hasUpdatePermission && details.canEdit)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Bonus Record',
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
