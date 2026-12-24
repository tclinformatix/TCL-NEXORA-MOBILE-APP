import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../theme/app_status_colors.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_pay_item_models.dart';
import '../../models/permission_models.dart';
import '../../providers/employeeProviders/employee_pay_item_details_provider.dart';
import '../../providers/employeeProviders/employee_pay_items_provider.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/cards/info_card.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/custom_sliver_app_bar.dart';
import '../../widgets/general/expandable_fab.dart';
import '../../widgets/general/no_permission.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import '../salary/utils/salary_type_utils.dart';
import 'modals/employee_pay_item_form_modal.dart';
import 'utils/employee_pay_item_utils.dart';
import 'utils/employee_widgets.dart';

/// One Employee Benefit or Employee Deduction, from `{pk}/details/`: who, which
/// type, what they are actually charged or paid and for how long. Edit, delete
/// and the audit history are the floating actions; a change refreshes the list
/// too ([L]), because the two providers share no state.
///
/// One screen for both features, driven by [config]; `EmployeeBenefitDetails
/// Screen` and `EmployeeDeductionDetailsScreen` only name the providers.
class EmployeePayItemDetailsScreen<
  P extends EmployeePayItemDetailsProvider,
  L extends EmployeePayItemsProvider
>
    extends StatefulWidget {
  final EmployeePayItemConfig config;
  final EmployeePayItemDetailsArgs args;

  const EmployeePayItemDetailsScreen({
    super.key,
    required this.config,
    required this.args,
  });

  @override
  State<EmployeePayItemDetailsScreen<P, L>> createState() =>
      _EmployeePayItemDetailsScreenState<P, L>();
}

class _EmployeePayItemDetailsScreenState<
  P extends EmployeePayItemDetailsProvider,
  L extends EmployeePayItemsProvider
>
    extends State<EmployeePayItemDetailsScreen<P, L>> {
  int get _id => widget.args.id;
  EmployeePayItemConfig get _config => widget.config;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final provider = context.read<P>();
    provider.resetState();
    await provider.checkPermissions(context: context, forceRefresh: true);
    if (!mounted || !provider.hasViewPermission) return;
    await provider.fetchDetails(_id);
  }

  /// The list provider doesn't share state with this one, so refresh it
  /// explicitly after a change or the list would be stale on going back.
  Future<void> _refreshList() {
    return context.read<L>().refreshList();
  }

  Future<void> _openEdit(EmployeePayItemDetail details) async {
    final provider = context.read<P>();
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => EmployeePayItemFormModal(
        config: _config,
        repository: provider.repository,
        companyId: widget.args.companyId,
        initial: details,
      ),
    );
    if (result == null || !mounted) return;
    final success = await provider.updateItem(_id, result);
    if (!mounted || !success) return;
    await _refreshList();
  }

  Future<void> _confirmDelete(EmployeePayItemDetail details) async {
    final provider = context.read<P>();
    final deleted = await confirmEmployeeDelete(
      context,
      title: 'Delete ${_config.modelName}',
      message: 'Are you sure you want to delete ${details.title}?',
      onDelete: () => provider.deleteItem(_id),
    );
    if (!deleted || !mounted) return;
    await _refreshList();
    AppRoutes.navigatorKey.currentState?.pop();
  }

  void _openHistory(EmployeePayItemDetail details) {
    showAppSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => Consumer<P>(
        builder: (context, provider, _) => AuditHistoryByIdModal(
          fetchAuditHistory: () =>
              provider.fetchHistoryById('$_id', force: true),
          title: '${_config.modelName} History',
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<P>();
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
                _config.feature,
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
                title: '${_config.singular} Details',
                subtitle: details?.title,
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

  List<Widget> _body(P provider, EmployeePayItemDetail? details) {
    if (provider.detailsStatus == DataUiStatus.initial ||
        provider.detailsStatus == DataUiStatus.loading) {
      return const [
        SliverFillRemaining(
          child: GenericSkeletonLoader(itemCount: 4, itemHeight: 145),
        ),
      ];
    }
    if (provider.detailsStatus == DataUiStatus.error) {
      return [
        EmployeeMessageSliver(
          message: provider.detailsError ?? 'Failed to load details',
          onRetry: () => provider.fetchDetails(_id, force: true),
        ),
      ];
    }
    if (details == null) {
      return [
        EmployeeMessageSliver(
          message: 'No ${_config.modelName.toLowerCase()} found',
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        sliver: SliverList.list(
          children: [
            _informationCard(details),
            const SizedBox(height: 12),
            _employeeCard(details),
            const SizedBox(height: 12),
            _specificationCard(details),
            const SizedBox(height: 12),
            _periodCard(details),
            const SizedBox(height: 12),
            _remarksCard(details),
            const SizedBox(height: 12),
            _auditCard(details),
          ],
        ),
      ),
    ];
  }

  Widget _informationCard(EmployeePayItemDetail details) {
    final chipFontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final type = details.type;
    return InfoCardDetailed(
      icon: Icons.info_outline_rounded,
      color: AppTheme.secondaryColor,
      title: '${_config.modelName} Information',
      rows: [
        InfoRow(
          icon: Icons.person_outline_rounded,
          label: 'Employee',
          value: details.employeeName,
        ),
        InfoRow(
          icon: Icons.tag_rounded,
          label: 'Employee ID',
          valueWidget: details.employeeId.isEmpty
              ? Text(
                  '—',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: details.employeeId,
                  color: AppTheme.primaryColor,
                  fontSize: chipFontSize,
                ),
        ),
        InfoRow(
          icon: _config.typeIcon,
          label: _config.typeLabel,
          value: type?.name.isNotEmpty == true ? type!.name : '—',
        ),
        InfoRow(
          icon: Icons.qr_code_2_rounded,
          label: 'Code',
          valueWidget: type == null || type.code.isEmpty
              ? Text(
                  '—',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                )
              : GenericChip(
                  label: type.code,
                  color: AppStatusColors.base(StatusTone.neutral),
                  fontSize: chipFontSize,
                ),
        ),
        InfoRow(
          icon: Icons.toggle_on_outlined,
          label: 'Status',
          valueWidget: SolidColorChip(
            label: salaryTypeStatusLabel(details.isActive),
            color: salaryTypeStatusColor(details.isActive),
            fontSize: chipFontSize,
          ),
        ),
      ],
    );
  }

  Widget _employeeCard(EmployeePayItemDetail details) {
    final employee = details.employee;
    return InfoCardDetailed(
      icon: Icons.badge_outlined,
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

  /// What the employee gets or is charged, and how it compares with the type's
  /// own figures.
  Widget _specificationCard(EmployeePayItemDetail details) {
    final chipFontSize = Theme.of(context).textTheme.labelLarge?.fontSize;
    final type = details.type;
    final isPercentage = employeePayItemIsPercentage(
      type?.calculationType ?? '',
    );
    final defaultAmount = type?.defaultAmount;

    String effective() {
      final amount = details.amount;
      if (amount == null) return '—';
      // Without an amount of its own the record takes the type's default,
      // which for a percentage type is a rate.
      return !details.hasOverrideAmount && isPercentage
          ? formatSalaryTypePercentage(amount)
          : formatSalaryTypeAmount(amount);
    }

    return InfoCardDetailed(
      icon: _config.isDeduction
          ? Icons.remove_circle_outline_rounded
          : Icons.payments_outlined,
      color: context.statusColors.readableGraphic(
        _config.isDeduction
            ? AppStatusColors.base(StatusTone.warning)
            : AppStatusColors.base(StatusTone.success),
      ),
      title: '${_config.singular} Specifications',
      rows: [
        InfoRow(
          icon: Icons.calculate_outlined,
          label: 'Calculation Type',
          value: employeePayItemCalculationLabel(type?.calculationType ?? ''),
        ),
        InfoRow(
          icon: Icons.account_balance_wallet_outlined,
          label: 'Assigned Amount',
          value: effective(),
        ),
        InfoRow(
          icon: Icons.edit_note_rounded,
          label: 'Override Amount',
          value: details.hasOverrideAmount
              ? formatSalaryTypeAmount(details.overrideAmount!)
              : 'Not overridden',
        ),
        InfoRow(
          icon: Icons.layers_outlined,
          label: 'Type Default',
          value: defaultAmount == null
              ? '—'
              : formatSalaryTypeDefault(
                  defaultAmount,
                  isPercentage: isPercentage,
                ),
        ),
        if (_config.isDeduction) ...[
          InfoRow(
            icon: Icons.vertical_align_top_rounded,
            label: 'Max Deduction Limit',
            value: details.maxAmount != null && details.maxAmount! > 0
                ? formatSalaryTypeAmount(details.maxAmount!)
                : 'No limit',
          ),
          if (details.hasOverrideMax)
            InfoRow(
              icon: Icons.edit_note_rounded,
              label: 'Override Max Limit',
              value: formatSalaryTypeAmount(details.overrideMaxAmount!),
            ),
          InfoRow(
            icon: Icons.category_outlined,
            label: 'Category',
            valueWidget: SolidColorChip(
              label: employeePayItemCategoryLabel(type?.category),
              color: employeePayItemCategoryColor(type?.category),
              fontSize: chipFontSize,
            ),
          ),
        ] else if (type?.isTaxable != null)
          InfoRow(
            icon: Icons.receipt_long_outlined,
            label: 'Taxable Status',
            valueWidget: SolidColorChip(
              label: type!.isTaxable! ? 'Taxable' : 'Tax Exempt',
              color: type.isTaxable!
                  ? AppStatusColors.base(StatusTone.warning)
                  : AppStatusColors.base(StatusTone.success),
              fontSize: chipFontSize,
            ),
          ),
        InfoRow(
          icon: Icons.verified_outlined,
          label: _config.isDeduction
              ? 'Mandatory Deduction'
              : 'Mandatory Benefit',
          valueWidget: SolidColorChip(
            label: (type?.isMandatory ?? false)
                ? 'Mandatory'
                : (_config.isDeduction ? 'Optional / Voluntary' : 'Optional'),
            color: (type?.isMandatory ?? false)
                ? AppTheme.primaryColor
                : AppStatusColors.base(StatusTone.neutral),
            fontSize: chipFontSize,
          ),
        ),
      ],
    );
  }

  Widget _periodCard(EmployeePayItemDetail details) {
    return InfoCardDetailed(
      icon: Icons.date_range_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.hue(AccentHue.teal),
      ),
      title: 'Validity & Timeline',
      rows: [
        InfoRow(
          icon: Icons.play_arrow_rounded,
          label: 'Effective From',
          value: formatEmployeeDate(details.effectiveFrom),
        ),
        InfoRow(
          icon: Icons.stop_rounded,
          label: 'Effective To',
          value: details.effectiveTo == null
              ? 'Present / Open-ended'
              : formatEmployeeDate(details.effectiveTo),
        ),
      ],
    );
  }

  Widget _remarksCard(EmployeePayItemDetail details) {
    final theme = Theme.of(context);
    final isEmpty = details.remarks.isEmpty;
    return InfoCardDetailed(
      icon: Icons.notes_rounded,
      color: context.statusColors.readableGraphic(
        AppStatusColors.base(StatusTone.neutral),
      ),
      title: 'Remarks',
      rows: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isEmpty ? 'No remarks provided.' : details.remarks,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isEmpty ? theme.textTheme.labelLarge?.color : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(EmployeePayItemDetail details) {
    return InfoCardDetailed(
      icon: Icons.event_note_rounded,
      color: AppTheme.secondaryColor,
      title: 'Audit Information',
      rows: [
        InfoRow(
          icon: Icons.event_outlined,
          label: 'Created At',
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

  Widget? _buildFab(P provider, EmployeePayItemDetail? details) {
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
          tooltip: 'Delete ${_config.singular}',
        ),
      if (provider.hasUpdatePermission)
        ActionButton(
          onPressed: () => _openEdit(details),
          icon: Icons.edit_rounded,
          color: AppTheme.primaryColor,
          tooltip: 'Edit ${_config.singular}',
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
}
