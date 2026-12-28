import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/leaveManagement/leave_balance_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/leave_balance_details_provider.dart';
import '../../providers/leaveManagementProviders/leave_balance_provider.dart';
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
import 'modals/leave_balance_modals.dart';
import '../../utils/date_formats.dart';
import '../../utils/number_text.dart';

String _formatBalanceValue(double value) => trimTrailingZeros(value);

class LeaveBalanceDetailsScreen extends StatefulWidget {
  final int leaveBalanceId;

  const LeaveBalanceDetailsScreen({super.key, required this.leaveBalanceId});

  @override
  State<LeaveBalanceDetailsScreen> createState() =>
      _LeaveBalanceDetailsScreenState();
}

class _LeaveBalanceDetailsScreenState extends State<LeaveBalanceDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<LeaveBalanceDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.leaveBalanceId);
  }

  Future<void> _refresh() async {
    final provider = context.read<LeaveBalanceDetailsProvider>();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.leaveBalanceId, force: true);
  }

  Future<void> _openEdit(LeaveBalanceDetailModel details) async {
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => LeaveBalanceUpdateModal(details: details),
    );
    if (result == null || !mounted) return;
    final success = await context
        .read<LeaveBalanceDetailsProvider>()
        .updateBalance(widget.leaveBalanceId, result);
    if (!mounted || !success) return;
    await context.read<LeaveBalanceProvider>().fetchLeaveBalances(silent: true);
  }

  // Future<void> _confirmCarryForward(LeaveBalanceDetailModel details) async {
  //   await showDialog<void>(
  //     context: context,
  //     builder: (dialogContext) => ActionConfirmationDialog(
  //       icon: Icons.forward_rounded,
  //       primaryColor: Colors.deepOrange,
  //       title: 'Carry Forward Leave Balance',
  //       subtitle:
  //           'Carry ${details.employee.fullName}’s unused '
  //           '${details.leavePolicy.leaveType} balance from ${details.year} '
  //           'to ${details.year + 1}?',
  //       isIrreversible: false,
  //       confirmLabel: 'Carry Forward',
  //       confirmIcon: Icons.forward_rounded,
  //       onConfirm: () async {
  //         Navigator.pop(dialogContext);
  //         final success = await context
  //             .read<LeaveBalanceDetailsProvider>()
  //             .carryForward(widget.leaveBalanceId);
  //         if (!mounted || !success) return;
  //         await context.read<LeaveBalanceProvider>().fetchLeaveBalances(
  //           force: true,
  //         );
  //       },
  //     ),
  //   );
  // }

  void _openHistory(LeaveBalanceDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<LeaveBalanceDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.leaveBalanceId, force: true),
          title: 'Leave Balance History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.employeeName ??
                details.employee.fullName,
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
    final provider = context.watch<LeaveBalanceDetailsProvider>();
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
                PermissionFeature.leaveBalance,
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
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: _backButton(),
              title: 'Leave Balance Details',
              subtitle: details == null
                  ? null
                  : '${details.employee.fullName} · ${details.year}',
            ),
            ..._body(provider, details),
          ],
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
    LeaveBalanceDetailsProvider provider,
    LeaveBalanceDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 150),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) return [_message('No leave balance details found')];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _balanceCard(details),
            const SizedBox(height: 12),
            _employeeCard(details),
            const SizedBox(height: 12),
            _policyCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _balanceCard(LeaveBalanceDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.account_balance_wallet_outlined,
      color: AppTheme.primaryColor,
      title: 'Balance Summary',
      subtitle: details.year.toString(),
      rows: [
        InfoRow(
          icon: Icons.check_circle_outline_rounded,
          label: 'Available Balance',
          valueWidget: SolidColorChip(
            label: _formatBalanceValue(details.availableBalance),
            color: details.availableBalance > 0 ? Colors.green : Colors.grey,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Leave Balance',
          value: _formatBalanceValue(details.leaveBalance),
        ),
        InfoRow(
          icon: Icons.event_busy_outlined,
          label: 'Total Used Days',
          value: _formatBalanceValue(details.totalUsedDays),
        ),
        InfoRow(
          icon: Icons.forward_rounded,
          label: 'Carry Forward Balance',
          value: _formatBalanceValue(details.carryForwardBalance),
        ),
      ],
    );
  }

  Widget _employeeCard(LeaveBalanceDetailModel details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
      color: Colors.indigo,
      title: employee.fullName,
      subtitle: employee.employeeId,
      rows: [
        InfoRow(
          icon: Icons.work_outline_rounded,
          label: 'Designation',
          value: employee.designation.isEmpty ? 'N/A' : employee.designation,
        ),
        InfoRow(
          icon: Icons.account_tree_outlined,
          label: 'Department',
          value: employee.department.isEmpty ? 'N/A' : employee.department,
        ),
      ],
    );
  }

  Widget _policyCard(LeaveBalanceDetailModel details) {
    final policy = details.leavePolicy;
    return InfoCardDetailed(
      icon: Icons.event_note_outlined,
      color: Colors.teal,
      title: policy.leaveType,
      rows: [
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: GenericChip(
            label: policy.isActive ? 'Active' : 'Inactive',
            color: policy.isActive ? Colors.green : Colors.grey,
          ),
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Days Per Year',
          value: _formatBalanceValue(policy.leaveDaysPerYear),
        ),
        InfoRow(
          icon: Icons.forward_rounded,
          label: 'Carry Forward',
          value: '${policy.maxCarryForwardPercentage}% of unused days',
        ),
        InfoRow(
          icon: Icons.savings_outlined,
          label: 'Earned Leave',
          valueWidget: _boolChip(policy.includeEarnedLeave),
        ),
        InfoRow(
          icon: Icons.star_outline_rounded,
          label: 'Special Leave',
          valueWidget: _boolChip(policy.isSpecialLeave),
        ),
      ],
    );
  }

  Widget _auditCard(LeaveBalanceDetailModel details) {
    String formatted(DateTime? date) => date == null
        ? 'N/A'
        : dateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());
    return InfoCardDetailed(
      icon: Icons.history_rounded,
      color: Colors.blueGrey,
      title: 'Audit',
      rows: [
        InfoRow(
          icon: Icons.add_circle_outline_rounded,
          label: 'Created At',
          value: formatted(details.createdAt),
        ),
        InfoRow(
          icon: Icons.update_rounded,
          label: 'Updated At',
          value: formatted(details.updatedAt),
        ),
      ],
    );
  }

  Widget _boolChip(bool value) {
    return GenericChip(
      label: value ? 'Yes' : 'No',
      color: value ? Colors.green : Colors.grey,
    );
  }

  Widget? _buildFab(
    LeaveBalanceDetailsProvider provider,
    LeaveBalanceDetailModel? details,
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
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () async {
            await showAppDialog<void>(
              context: context,
              builder: (dialogContext) => ActionConfirmationDialog(
                icon: Icons.forward_rounded,
                primaryColor: Colors.deepOrange,
                title: 'Carry Forward Leave Balance',
                subtitle:
                    'Carry ${details.employee.fullName}’s unused '
                    '${details.leavePolicy.leaveType} balance from ${details.year} '
                    'to ${details.year + 1}?',
                isIrreversible: false,
                confirmLabel: 'Carry Forward',
                confirmIcon: Icons.forward_rounded,
                onConfirm: () async {
                  Navigator.pop(dialogContext);
                  final success = await provider.carryForward(
                    widget.leaveBalanceId,
                  );
                  if (!context.mounted || !success) return;
                  await provider.fetchDetails(
                    widget.leaveBalanceId,
                    force: true,
                  );
                },
              ),
            );
          },
          icon: Icons.forward_rounded,
          color: Colors.deepOrange,
          tooltip: 'Carry Forward',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Leave Balance',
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
