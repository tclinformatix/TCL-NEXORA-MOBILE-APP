import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/leaveManagement/leave_policy_models.dart';
import '../../models/permission_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/leaveManagementProviders/leave_policy_details_provider.dart';
import '../../providers/leaveManagementProviders/leave_policy_provider.dart';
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
import 'utils/leave_policy_approval_workflow.dart';
import 'modals/leave_policy_form_modal.dart';
import '../../utils/date_formats.dart';

class LeavePolicyDetailsScreen extends StatefulWidget {
  final int leavePolicyId;

  const LeavePolicyDetailsScreen({super.key, required this.leavePolicyId});

  @override
  State<LeavePolicyDetailsScreen> createState() =>
      _LeavePolicyDetailsScreenState();
}

class _LeavePolicyDetailsScreenState extends State<LeavePolicyDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<LeavePolicyDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(widget.leavePolicyId);
  }

  Future<void> _openEdit(LeavePolicyDetailModel details) async {
    final listProvider = context.read<LeavePolicyProvider>();
    final companies = List<LeavePolicyCompanyModel>.from(
      listProvider.companies,
    );
    if (!companies.any((company) => company.id == details.companyId)) {
      companies.insert(
        0,
        LeavePolicyCompanyModel(
          id: details.companyId,
          name: details.companyName,
        ),
      );
    }
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) =>
          LeavePolicyFormModal.edit(companies: companies, initialData: details),
    );
    if (result == null || !mounted) return;
    final success = await context
        .read<LeavePolicyDetailsProvider>()
        .updatePolicy(widget.leavePolicyId, result);
    if (!mounted || !success) return;
    await listProvider.fetchLeavePolicies(silent: true);
  }

  Future<void> _confirmDelete(LeavePolicyDetailModel details) async {
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Leave Policy',
        subtitle: 'Delete “${details.leaveType}”?',
        isIrreversible: true,
        onDelete: () async {
          Navigator.pop(dialogContext);
          final success = await context
              .read<LeavePolicyDetailsProvider>()
              .deletePolicy(widget.leavePolicyId);
          if (!mounted || !success) return;
          await context.read<LeavePolicyProvider>().fetchLeavePolicies(
            silent: true,
          );
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(LeavePolicyDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<LeavePolicyDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.leavePolicyId, force: true),
          title: 'Leave Policy History',
          moduleHeaderWidget: Text(
            provider.historyById?.moduleData?.leaveType ?? details.leaveType,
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
    final provider = context.watch<LeavePolicyDetailsProvider>();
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
                PermissionFeature.leavePolicy,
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
        onRefresh: () =>
            provider.fetchDetails(widget.leavePolicyId, force: true),
        child: CustomScrollView(
          slivers: [
            CustomSliverAppBar(
              floating: true,
              pinned: true,
              leading: _backButton(),
              title: 'Leave Policy Details',
              subtitle: details?.leaveType,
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
    LeavePolicyDetailsProvider provider,
    LeavePolicyDetailModel? details,
  ) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 5, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [_message(provider.detailsError ?? 'Failed to load details')];
    }
    if (details == null) return [_message('No leave policy details found')];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _overviewCard(details),
            const SizedBox(height: 12),
            _applicationRulesCard(details),
            if (details.includeEarnedLeave) ...[
              const SizedBox(height: 12),
              _earnedLeaveCard(details),
            ],
            if (details.termsAndConditions.isNotEmpty) ...[
              const SizedBox(height: 12),
              _termsCard(details),
            ],
            const SizedBox(height: 12),
            LeavePolicyApprovalWorkflow(
              lineManagerEnabled: details.isLineManagerFirstSignatory,
              departmentLeadEnabled: details.isDepartmentLeadFirstSignatory,
              skipLineManagerIfSignatory: details.skipLineManagerIfInSignatory,
              skipDepartmentLeadIfSignatory:
                  details.skipDepartmentLeadIfInSignatory,
            ),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _overviewCard(LeavePolicyDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.primaryColor,
      title: details.leaveType,
      subtitle: details.companyName,
      rows: [
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: details.isActive ? 'Active' : 'Inactive',
            color: details.isActive ? Colors.green : Colors.grey,
            fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
          ),
        ),
        InfoRow(
          icon: Icons.calendar_month_outlined,
          label: 'Days Per Year',
          value: details.leaveDaysPerYear.toString(),
        ),
        InfoRow(
          icon: Icons.forward_rounded,
          label: 'Carry Forward',
          value: '${details.maxCarryForwardPercentage}% of unused days',
        ),
        InfoRow(
          icon: Icons.payments_outlined,
          label: 'Paid Leave',
          valueWidget: _boolChip(details.isPaid),
        ),
        InfoRow(
          icon: Icons.star_outline_rounded,
          label: 'Special Leave',
          valueWidget: _boolChip(details.isSpecialLeave),
        ),
      ],
    );
  }

  Widget _applicationRulesCard(LeavePolicyDetailModel details) {
    return InfoCardDetailed(
      icon: Icons.tune_rounded,
      color: Colors.teal,
      title: 'Application Rules',
      rows: [
        InfoRow(
          icon: Icons.beach_access_outlined,
          label: 'Include Holidays & Weekends',
          valueWidget: _boolChip(details.includeHolidays),
        ),
        InfoRow(
          icon: Icons.attach_file_rounded,
          label: 'Allow Document Upload',
          valueWidget: _boolChip(details.allowDocumentUpload),
        ),
        InfoRow(
          icon: Icons.history_toggle_off_rounded,
          label: 'Allow Backdated Requests',
          valueWidget: _boolChip(details.allowPreviousDate),
        ),
        InfoRow(
          icon: Icons.savings_outlined,
          label: 'Earned Leave',
          valueWidget: _boolChip(details.includeEarnedLeave),
        ),
      ],
    );
  }

  Widget _earnedLeaveCard(LeavePolicyDetailModel details) {
    String value(Object? value) => value?.toString() ?? 'N/A';
    return InfoCardDetailed(
      icon: Icons.savings_outlined,
      color: Colors.green,
      title: 'Earned Leave & Encashment',
      rows: [
        InfoRow(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Eligibility (Months)',
          value: value(details.employeeEligibility),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Max Balance (Days)',
          value: value(details.maxEarnedLeaveBalance),
        ),
        InfoRow(
          icon: Icons.request_quote_outlined,
          label: 'Encashments / Year',
          value: value(details.encashmentRequestsPerYear),
        ),
        InfoRow(
          icon: Icons.percent_rounded,
          label: 'Encashment Policy',
          value: details.encashmentPolicy == null
              ? 'N/A'
              : '${details.encashmentPolicy!.toStringAsFixed(2)}%',
        ),
        InfoRow(
          icon: Icons.work_history_outlined,
          label: 'Work Days Required',
          value: value(details.numberOfDays),
        ),
        InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Leave Days Earned',
          value: value(details.leaveEarnedForNumberOfDays),
        ),
      ],
    );
  }

  Widget _termsCard(LeavePolicyDetailModel details) {
    final terms = details.termsAndConditions.split('\n');
    return InfoCardDetailed(
      icon: Icons.description_outlined,
      color: Colors.indigo,
      title: 'Terms & Conditions',
      rows: [
        for (int i = 0; i < terms.length; i++) ...[
          Padding(
            padding: EdgeInsets.only(bottom: i == terms.length - 1 ? 0 : 6),
            child: Text(
              terms[i],
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ],
    );
  }

  Widget _auditCard(LeavePolicyDetailModel details) {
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
    LeavePolicyDetailsProvider provider,
    LeavePolicyDetailModel? details,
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
          tooltip: 'Delete Leave Policy',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Leave Policy',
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
