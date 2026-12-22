import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../models/salary/salary_allowance_type_models.dart';
import '../../models/salary/salary_deduction_type_models.dart';
import '../../models/salary/salary_structure_models.dart';
import '../../providers/salaryProviders/salary_structure_details_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/common_primitives.dart';
import '../../widgets/dialogs/confirmation_dialogs.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/loaders/skeleton/generic_skeleton_loaders.dart';
import 'modals/salary_structure_action_modals.dart';
import 'utils/salary_type_utils.dart';

/// The "Components & Structure Adjustments" tab: the allowance and deduction
/// types a structure is made of. A user who may update the structure adds types
/// (a picker sheet) and removes them one at a time; the backend replaces a whole
/// list on update, so the provider sends the new one.
class SalaryStructureComponentsTab extends StatelessWidget {
  final int structureId;

  const SalaryStructureComponentsTab({super.key, required this.structureId});

  Future<void> _add(
    BuildContext context,
    SalaryStructureDetailsProvider provider,
    SalaryStructureDetailModel details, {
    required bool allowances,
  }) async {
    final companyId = details.company?.id;
    if (companyId == null) return;
    final ids = await showAppSheet<List<int>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => SalaryStructureAddComponentsModal(
        companyId: companyId,
        structureName: details.structureName,
        allowances: allowances,
        excludedIds: allowances ? provider.allowanceIds : provider.deductionIds,
      ),
    );
    if (ids == null || ids.isEmpty || !context.mounted) return;
    if (allowances) {
      await provider.addAllowances(structureId, ids);
    } else {
      await provider.addDeductions(structureId, ids);
    }
  }

  Future<void> _remove(
    BuildContext context,
    SalaryStructureDetailsProvider provider,
    SalaryStructureDetailModel details, {
    required bool allowance,
    required int typeId,
    required String name,
  }) async {
    final noun = allowance ? 'allowance' : 'deduction';
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => ActionConfirmationDialog(
        icon: Icons.remove_circle_outline_rounded,
        primaryColor: AppTheme.dangerColor,
        title: 'Remove ${noun[0].toUpperCase()}${noun.substring(1)}',
        subtitle:
            'Remove this $noun from "${details.structureName}"? The $noun '
            'type itself is not deleted.',
        content: Text(
          name,
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        isContentBoxed: true,
        isIrreversible: false,
        confirmLabel: 'Remove',
        confirmIcon: Icons.remove_circle_outline_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (allowance) {
      await provider.removeAllowance(structureId, typeId);
    } else {
      await provider.removeDeduction(structureId, typeId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalaryStructureDetailsProvider>();
    final details = provider.details;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: RefreshIndicator(
        onRefresh: () => provider.fetchDetails(structureId, force: true),
        child: CustomScrollView(
          slivers: [
            if (provider.detailsStatus == DataUiStatus.initial ||
                provider.detailsStatus == DataUiStatus.loading)
              const SliverFillRemaining(
                child: GenericSkeletonLoader(itemCount: 3, itemHeight: 110),
              )
            else if (provider.detailsStatus == DataUiStatus.error)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.detailsError ?? 'Failed to load the components',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (details != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                sliver: SliverList.list(
                  children: [
                    _ComponentsCard(
                      icon: Icons.add_circle_outline_rounded,
                      icon2: Icons.account_balance_wallet_outlined,
                      color: Colors.green,
                      title: 'Configured Allowances',
                      noun: 'Allowance',
                      emptyText: 'No allowances in this structure.',
                      canEdit:
                          provider.hasUpdatePermission &&
                          details.company != null,
                      adding: provider.addingComponents,
                      busy: provider.componentsBusy,
                      onAdd: () =>
                          _add(context, provider, details, allowances: true),
                      rows: [
                        for (final type in details.allowances)
                          _ComponentRow(
                            key: ValueKey('allowance-${type.id}'),
                            name: type.allowanceName,
                            code: type.allowanceCode,
                            isActive: type.isActive,
                            tags: _allowanceTags(type),
                            removing:
                                provider.busyComponent ==
                                'allowance-${type.id}',
                            onRemove:
                                provider.hasUpdatePermission &&
                                    !provider.componentsBusy
                                ? () => _remove(
                                    context,
                                    provider,
                                    details,
                                    allowance: true,
                                    typeId: type.id,
                                    name: type.allowanceName,
                                  )
                                : null,
                            canRemove: provider.hasUpdatePermission,
                            color: Colors.green,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _ComponentsCard(
                      icon: Icons.remove_circle_outline_rounded,
                      icon2: Icons.cut_rounded,
                      color: Colors.orange,
                      title: 'Configured Deductions',
                      noun: 'Deduction',
                      emptyText: 'No deductions in this structure.',
                      canEdit:
                          provider.hasUpdatePermission &&
                          details.company != null,
                      adding: provider.addingComponents,
                      busy: provider.componentsBusy,
                      onAdd: () =>
                          _add(context, provider, details, allowances: false),
                      rows: [
                        for (final type in details.deductions)
                          _ComponentRow(
                            key: ValueKey('deduction-${type.id}'),
                            name: type.deductionName,
                            code: type.deductionCode,
                            isActive: type.isActive,
                            tags: _deductionTags(type),
                            removing:
                                provider.busyComponent ==
                                'deduction-${type.id}',
                            onRemove:
                                provider.hasUpdatePermission &&
                                    !provider.componentsBusy
                                ? () => _remove(
                                    context,
                                    provider,
                                    details,
                                    allowance: false,
                                    typeId: type.id,
                                    name: type.deductionName,
                                  )
                                : null,
                            canRemove: provider.hasUpdatePermission,
                            color: Colors.orange,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static List<String> _allowanceTags(SalaryAllowanceTypeModel type) => [
    formatSalaryTypeDefault(
      type.defaultAmount,
      isPercentage: type.isPercentage,
    ),
    if (type.isPercentage) 'of base salary' else 'fixed',
    type.isTaxable ? 'Taxable' : 'Non-taxable',
    if (type.isMandatory) 'Mandatory',
  ];

  static List<String> _deductionTags(SalaryDeductionTypeModel type) => [
    formatSalaryTypeDefault(
      type.defaultAmount,
      isPercentage: type.isPercentage,
    ),
    if (type.isPercentage) 'of gross salary' else 'fixed',
    if (type.categoryDisplay.isNotEmpty) type.categoryDisplay,
    if (type.maxDeductionAmount != null)
      'Cap ${formatSalaryTypeAmount(type.maxDeductionAmount!)}',
    if (type.isMandatory) 'Mandatory',
  ];
}

/// One of the tab's two sections: a header with the count and the Add action,
/// then its rows (or an empty note).
class _ComponentsCard extends StatelessWidget {
  final IconData icon;
  final IconData icon2;
  final Color color;
  final String title;
  final String noun;
  final String emptyText;
  final bool canEdit;
  final bool adding;
  final bool busy;
  final VoidCallback onAdd;
  final List<Widget> rows;

  const _ComponentsCard({
    required this.icon,
    required this.icon2,
    required this.color,
    required this.title,
    required this.noun,
    required this.emptyText,
    required this.canEdit,
    required this.adding,
    required this.busy,
    required this.onAdd,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: ShapeDecoration(
                    color: color.withAlpha(40),
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      GenericChip(
                        label: '${rows.length}',
                        color: color,
                        fontSize: theme.textTheme.labelLarge?.fontSize,
                      ),
                    ],
                  ),
                ),
                if (canEdit)
                  IconButton.filledTonal(
                    visualDensity: VisualDensity.compact,
                    onPressed: busy ? null : onAdd,
                    icon: adding
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.add_rounded,
                            size: Theme.of(context).textTheme.titleSmall?.fontSize,
                          ),
                    tooltip: 'Add ${noun}s',
                  ),
              ],
            ),
            const Divider(height: 20),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Column(
                    children: [
                      Icon(icon2),
                      const SizedBox(height: 8),
                      Text(emptyText, style: theme.textTheme.bodySmall),
                      if (canEdit)...[
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: busy ? null : onAdd,
                          icon: adding
                              ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                              : Icon(
                            Icons.add_rounded,
                            size: Theme.of(context).textTheme.titleSmall?.fontSize,
                          ),
                          label: Text('Add ${noun}s'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                rows[i],
              ],
          ],
        ),
      ),
    );
  }
}

class _ComponentRow extends StatelessWidget {
  final String name;
  final String code;
  final bool isActive;
  final List<String> tags;
  final bool removing;
  final bool canRemove;
  final VoidCallback? onRemove;
  final Color color;

  const _ComponentRow({
    super.key,
    required this.name,
    required this.code,
    required this.isActive,
    required this.tags,
    required this.removing,
    required this.canRemove,
    required this.onRemove,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chipSize = theme.textTheme.labelLarge?.fontSize;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.blueGrey.withAlpha(80))
        )
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      name,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (code.isNotEmpty)
                      GenericChip(label: code, color: color, fontSize: chipSize),
                    if (!isActive)
                      GenericChip(
                        label: 'Inactive',
                        color: Colors.grey,
                        fontSize: chipSize,
                      ),
                  ],
                ),
                Text(tags.join(' • '), style: theme.textTheme.labelLarge),
              ],
            ),
          ),
          if (canRemove)
            removing
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Remove from structure',
                    onPressed: onRemove,
                    color: AppTheme.dangerColor,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
        ],
      ),
    );
  }
}
