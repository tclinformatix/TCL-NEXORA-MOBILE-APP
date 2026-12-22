import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/salary/salary_allowance_type_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/salaryProviders/salary_allowance_type_details_provider.dart';
import '../../providers/salaryProviders/salary_allowance_type_provider.dart';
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
import 'modals/salary_allowance_type_modals.dart';
import 'utils/salary_type_utils.dart';

/// One allowance type, from `{pk}/details/`, with edit, delete and its audit
/// history as the floating actions.
class SalaryAllowanceTypeDetailsScreen extends StatefulWidget {
  final int allowanceTypeId;

  const SalaryAllowanceTypeDetailsScreen({
    super.key,
    required this.allowanceTypeId,
  });

  @override
  State<SalaryAllowanceTypeDetailsScreen> createState() =>
      _SalaryAllowanceTypeDetailsScreenState();
}

class _SalaryAllowanceTypeDetailsScreenState
    extends State<SalaryAllowanceTypeDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<SalaryAllowanceTypeDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.allowanceTypeId),
      provider.fetchCalculationTypes(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<SalaryAllowanceTypeProvider>().refreshList();
  }

  Future<void> _openEdit(SalaryAllowanceTypeDetailModel details) async {
    final provider = context.read<SalaryAllowanceTypeDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryAllowanceTypeFormModal(
        companies: const [],
        calculationTypes: provider.calculationTypes,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateAllowanceType(
      widget.allowanceTypeId,
      result,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(SalaryAllowanceTypeDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Allowance Type',
        subtitle: 'Are you sure you want to delete this allowance type?',
        content: Text(
          details.allowanceCode.isEmpty
              ? details.allowanceName
              : '${details.allowanceName} (${details.allowanceCode})',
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
              .read<SalaryAllowanceTypeDetailsProvider>()
              .deleteAllowanceType(widget.allowanceTypeId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(SalaryAllowanceTypeDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SalaryAllowanceTypeDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.allowanceTypeId, force: true),
          title: 'Salary Allowance Type History',
          moduleHeaderWidget: Text(
            details.allowanceCode.isEmpty
                ? details.allowanceName
                : '${details.allowanceName} (${details.allowanceCode})',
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
    final provider = context.watch<SalaryAllowanceTypeDetailsProvider>();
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
                PermissionFeature.salaryAllowanceType,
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
              provider.fetchDetails(widget.allowanceTypeId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Salary Allowance Type Details',
                subtitle: details?.allowanceName,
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
    SalaryAllowanceTypeDetailsProvider provider,
    SalaryAllowanceTypeDetailModel? details,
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
    if (details == null) {
      return [_message('No salary allowance type details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 12),
            _specificationsCard(provider, details),
            const SizedBox(height: 12),
            _descriptionCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _specificationsCard(
    SalaryAllowanceTypeDetailsProvider provider,
    SalaryAllowanceTypeDetailModel details,
  ) {
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: AppTheme.primaryColor,
      title: 'Allowance Specifications',
      rows: [
        InfoRow(
          icon: Icons.calculate_outlined,
          label: 'Calculation Type',
          value: salaryTypeCalculationLabel(
            calculationType: details.calculationType,
            display: details.calculationTypeDisplay,
            choices: provider.calculationTypes,
          ),
        ),
        InfoRow(
          icon: details.isPercentage
              ? Icons.percent_rounded
              : Icons.payments_outlined,
          label: details.isPercentage ? 'Percentage' : 'Default Amount',
          value: formatSalaryTypeDefault(
            details.defaultAmount,
            isPercentage: details.isPercentage,
          ),
        ),
        InfoRow(
          icon: Icons.request_quote_outlined,
          label: 'Taxable',
          value: details.isTaxable ? 'Subject to Tax' : 'Non-Taxable',
        ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: 'Mandatory',
          value: details.isMandatory
              ? 'Mandatory for All'
              : 'Optional / Discretionary',
        ),
      ],
    );
  }

  Widget _informationCard(SalaryAllowanceTypeDetailModel details) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Allowance Information',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Allowance Name',
          value: details.allowanceName,
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Allowance Code',
          valueWidget: details.allowanceCode.isEmpty
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: details.allowanceCode,
                  color: AppTheme.primaryColor,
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
          value: salaryTypeStatusLabel(details.isActive),
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _descriptionCard(SalaryAllowanceTypeDetailModel details) {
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
            isEmpty ? 'No description provided.' : details.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(SalaryAllowanceTypeDetailModel details) {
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
    SalaryAllowanceTypeDetailsProvider provider,
    SalaryAllowanceTypeDetailModel? details,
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
          tooltip: 'Delete Salary Allowance Type',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Salary Allowance Type',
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
