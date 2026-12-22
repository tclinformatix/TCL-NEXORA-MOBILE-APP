import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/permission_models.dart';
import '../../models/salary/salary_deduction_type_models.dart';
import '../../models/salary/salary_type_common_models.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../providers/salaryProviders/salary_deduction_type_details_provider.dart';
import '../../providers/salaryProviders/salary_deduction_type_provider.dart';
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
import 'modals/salary_deduction_type_modals.dart';
import 'utils/salary_type_utils.dart';

/// One deduction type, from `{pk}/details/`, with edit, delete and its audit
/// history as the floating actions.
class SalaryDeductionTypeDetailsScreen extends StatefulWidget {
  final int deductionTypeId;

  const SalaryDeductionTypeDetailsScreen({
    super.key,
    required this.deductionTypeId,
  });

  @override
  State<SalaryDeductionTypeDetailsScreen> createState() =>
      _SalaryDeductionTypeDetailsScreenState();
}

class _SalaryDeductionTypeDetailsScreenState
    extends State<SalaryDeductionTypeDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<SalaryDeductionTypeDetailsProvider>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await Future.wait([
      provider.fetchDetails(widget.deductionTypeId),
      provider.fetchChoices(),
    ]);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<SalaryDeductionTypeProvider>().refreshList();
  }

  Future<void> _openEdit(SalaryDeductionTypeDetailModel details) async {
    final provider = context.read<SalaryDeductionTypeDetailsProvider>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryDeductionTypeFormModal(
        companies: const [],
        calculationTypes: provider.calculationTypes,
        categories: provider.categories,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateDeductionType(
      widget.deductionTypeId,
      result,
    );
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(SalaryDeductionTypeDetailModel details) async {
    var busy = false;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => DeleteDialog(
        title: 'Delete Salary Deduction Type',
        subtitle: 'Are you sure you want to delete this deduction type?',
        content: Text(
          details.deductionCode.isEmpty
              ? details.deductionName
              : '${details.deductionName} (${details.deductionCode})',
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
              .read<SalaryDeductionTypeDetailsProvider>()
              .deleteDeductionType(widget.deductionTypeId);
          if (!mounted || !success) return;
          await _refreshList();
          AppRoutes.navigatorKey.currentState?.pop();
        },
      ),
    );
  }

  void _openHistory(SalaryDeductionTypeDetailModel details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<SalaryDeductionTypeDetailsProvider>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById(widget.deductionTypeId, force: true),
          title: 'Salary Deduction Type History',
          moduleHeaderWidget: Text(
            details.deductionCode.isEmpty
                ? details.deductionName
                : '${details.deductionName} (${details.deductionCode})',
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
    final provider = context.watch<SalaryDeductionTypeDetailsProvider>();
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
                PermissionFeature.salaryDeductionType,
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
              provider.fetchDetails(widget.deductionTypeId, force: true),
          child: CustomScrollView(
            slivers: [
              CustomSliverAppBar(
                floating: true,
                pinned: true,
                leading: _backButton(),
                title: 'Salary Deduction Type Details',
                subtitle: details?.deductionName,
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
    SalaryDeductionTypeDetailsProvider provider,
    SalaryDeductionTypeDetailModel? details,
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
      return [_message('No salary deduction type details found')];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 16),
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
    SalaryDeductionTypeDetailsProvider provider,
    SalaryDeductionTypeDetailModel details,
  ) {
    final cap = details.maxDeductionAmount;
    return InfoCardDetailed(
      icon: Icons.payments_outlined,
      color: AppTheme.primaryColor,
      title: 'Deduction Specifications',
      rows: [
        InfoRow(
          icon: Icons.category_outlined,
          label: 'Category',
          value: details.categoryDisplay.isNotEmpty
              ? details.categoryDisplay
              : salaryTypeChoiceLabel(provider.categories, details.category),
        ),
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
          icon: Icons.vertical_align_top_rounded,
          label: 'Max Deduction Cap',
          value: cap == null ? '—' : formatSalaryTypeAmount(cap),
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

  Widget _informationCard(SalaryDeductionTypeDetailModel details) {
    final chipTextStyle = Theme.of(context).textTheme.labelLarge;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: 'Deduction Information',
      rows: [
        InfoRow(
          icon: Icons.apartment_rounded,
          label: 'Deduction Name',
          value: details.deductionName,
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Deduction Code',
          valueWidget: details.deductionCode.isEmpty
              ? Text(
                  '—',
                  style: chipTextStyle?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: details.deductionCode,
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
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipTextStyle?.fontSize,
          ),
        ),
      ],
    );
  }

  Widget _descriptionCard(SalaryDeductionTypeDetailModel details) {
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

  Widget _auditCard(SalaryDeductionTypeDetailModel details) {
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
    SalaryDeductionTypeDetailsProvider provider,
    SalaryDeductionTypeDetailModel? details,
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
          tooltip: 'Delete Salary Deduction Type',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit Salary Deduction Type',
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
