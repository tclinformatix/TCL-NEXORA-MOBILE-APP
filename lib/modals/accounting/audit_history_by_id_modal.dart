import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexora/models/accounting_config_history_models.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_details_provider.dart';
import 'package:nexora/providers/accounting/accounting_voucher_type_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_items_from_header_provider.dart';
import 'package:nexora/providers/projectManagementProviders/budget_management_provider.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/widgets/general/action_log_widgets.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../../models/audit_history_models.dart';
import '../../models/voucher_history_by_id_response.dart';
import '../../providers/accounting/accounting_voucher_management_provider.dart';
import '../../repositories/accountingRepositories/accounting_voucher_repository.dart';
import '../../providers/projectManagementProviders/project_types_provider.dart';
import '../../providers/projectManagementProviders/project_works_provider.dart';
import '../../providers/projectManagementProviders/projects_provider.dart';
import '../../providers/projectManagementProviders/boq_header_line_items_provider.dart';
import '../../providers/projectManagementProviders/boq_management_provider.dart';
import '../../repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import '../../repositories/projectManagementRepositories/boq_management_and_items_repository.dart';
import '../../repositories/projectManagementRepositories/budget_repository.dart';
import '../../repositories/projectManagementRepositories/project_types_and_works_repository.dart';
import '../../screens/accounting/voucher_management.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/timeline_entry.dart';
import 'audit_history_modal.dart';

class AuditHistoryByIdModal extends StatefulWidget {
  // final AccountingHistoryByIdType? historyType;
  final String id;
  final HistoryFeature feature;

  const AuditHistoryByIdModal({
    super.key,
    // required this.historyType,
    required this.id,
    this.feature = HistoryFeature.accountingConfig,
  });

  @override
  State<AuditHistoryByIdModal> createState() => _AuditHistoryByIdModalState();
}

class _AuditHistoryByIdModalState extends State<AuditHistoryByIdModal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.feature == HistoryFeature.accountingConfig) {

        context.read<AccountingConfigurationProvider>().fetchHistoryById(
              // widget.historyType!,
              id: widget.id, force: true
            );
      }
      if (widget.feature == HistoryFeature.voucherType) {
        context.read<AccountingVoucherTypeProvider>().fetchVoucherTypeHistoryById(voucherTypeUuid: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.voucherManagement) {
        context.read<AccountingVoucherManagementProvider>().fetchVoucherHistoryById(voucherUuid: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.voucherDetailsSignatoryEntry) {
        context.read<AccountingVoucherDetailsProvider>().fetchSignatoryEntryHistoryById(signatoryLayerEntryPk: widget.id);
      }
      if (widget.feature == HistoryFeature.projectType) {
        context.read<ProjectTypesProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.project) {
        context.read<ProjectsProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.projectWork) {
        context.read<ProjectWorksProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.boqManagement) {
        context.read<BoqManagementProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.boqItems) {
        context.read<BoqHeaderLineItemsProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.budgetManagement) {
        context.read<BudgetManagementProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.budgetItems) {
        context.read<BudgetItemsProvider>().fetchHistoryById(id: widget.id, force: true);
      }
      if (widget.feature == HistoryFeature.budgetItemsFromHeader) {
        context.read<BudgetItemsFromHeaderProvider>().fetchHistoryById(id: widget.id, force: true);
      }
    });
  }

  String _titleForType() {
    if (widget.feature == HistoryFeature.projectType) {
      return 'Project Type History';
    }
    if (widget.feature == HistoryFeature.project) {
      return 'Project History';
    }
    if (widget.feature == HistoryFeature.projectWork) {
      return 'Project Work History';
    }
    if (widget.feature == HistoryFeature.boqManagement) {
      return 'BOQ Header History';
    }
    if (widget.feature == HistoryFeature.boqItems) {
      return 'BOQ Item History';
    }
    if (widget.feature == HistoryFeature.budgetManagement) {
      return 'Budget Header History';
    }
    if (widget.feature == HistoryFeature.budgetItems || widget.feature == HistoryFeature.budgetItemsFromHeader) {
      return 'Budget Item History';
    }
    if (widget.feature == HistoryFeature.voucherType) {
      return 'Voucher Type History';
    }
    if (widget.feature == HistoryFeature.voucherManagement) {
      return 'Voucher History';
    }
    final tabIndex = context.read<AccountingConfigurationProvider>().tabIndex;
    return switch (tabIndex) {
      1 => 'Currency History',
      2 => 'FX Rate History',
      3 => 'Fiscal Year History',
      4 => 'Fiscal Period History',
      _ => 'History',
    };
  }

  Widget _resolveHeader(dynamic response) {
    if(response == null) {
      return const SizedBox.shrink();
    }

    if (widget.feature == HistoryFeature.projectType) {
      return _projectTypeHeader(response as ProjectTypeHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.project) {
      return _projectHeader(response as ProjectHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.projectWork) {
      return _projectWorkHeader(response as ProjectWorkHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.boqManagement) {
      return _boqHeaderHistoryHeader(response as BoqHeaderHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.boqItems) {
      return _boqLineItemHistoryHeader(response as BoqLineItemHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.budgetManagement) {
      return _budgetHeaderHistoryHeader(response as BudgetHeaderHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.budgetItems || widget.feature == HistoryFeature.budgetItemsFromHeader) {
      return _budgetLineHistoryHeader(response as BudgetLineHistoryByIdData);
    }
    if (widget.feature == HistoryFeature.voucherType) {
      return _voucherTypeHeader(response as VoucherTypeHistoryByIdResponse);
    }
    if (widget.feature == HistoryFeature.voucherManagement) {
      return _voucherHeader(response as VoucherHistoryByIdResponse);
    }
    if (widget.feature == HistoryFeature.voucherDetailsSignatoryEntry) {
      return _signatoryApprovalHeader(response as SignatoryApprovalHistoryByIdResponse);
    }
    final tabIndex = context.read<AccountingConfigurationProvider>().tabIndex;
    return switch (tabIndex) {
      1 => _currencyHeader(response as CurrencyHistoryByIdResponse),
      2 => _fxRateHeader(response as FxRateHistoryByIdResponse),
      3 => _fiscalYearHeader(response as FiscalYearHistoryByIdResponse),
      4 => _fiscalPeriodHeader(response as FiscalPeriodHistoryByIdResponse),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _signatoryApprovalHeader(SignatoryApprovalHistoryByIdResponse response) {
    final s = response.status?.toLowerCase();
    Color bg = Colors.grey;
    if (s!.contains('approved')) bg = Colors.green;
    if (s.contains('rejected')) bg = Colors.red;
    if (s.contains('pending')) bg = Colors.orange;
    return GenericChip(
      label: response.status!,
      color: bg
    );
  }

  Widget _projectTypeHeader(ProjectTypeHistoryByIdData response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          response.typeName,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          response.companyName,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _projectWorkHeader(ProjectWorkHistoryByIdData response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              response.projectWorkName,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response.projectWorkId.isNotEmpty)
              GenericChip(label: response.projectWorkId, color: AppTheme.primaryColor),
          ],
        ),
        if (response.projectName.isNotEmpty)
          Text(
            '${response.projectName} (${response.projectCode})',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _boqHeaderHistoryHeader(BoqHeaderHistoryByIdData response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              response.title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response.code.isNotEmpty)
              GenericChip(label: response.code, color: AppTheme.primaryColor),
          ],
        ),
        Text(
          '${response.projectName} (${response.projectCode}) · ${response.projectWorkName}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _boqLineItemHistoryHeader(BoqLineItemHistoryByIdData response) {
    return Column(
      spacing: 2,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            TitleValueText(
              title: 'Header:',
              value: response.boqHeaderTitle,
            ),

            GenericChip(
              label: 'Version ${response.boqHeaderVersion}',
              color: Colors.blue
            ),
          ],
        ),

        if (response.description != null)
          Text(
            response.description!,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _budgetHeaderHistoryHeader(BudgetHeaderHistoryByIdData response) {
    Color _statusColor(String status) {
      return switch (status.toLowerCase()) {
        'approved' => Colors.green,
        'submitted' => Colors.orange,
        'rejected' => AppTheme.dangerColor,
        'draft' => AppTheme.primaryColor,
        'deleted' => Colors.grey,
        _ => Colors.blueGrey,
      };
    }

    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: response.title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            children: [
              WidgetSpan(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GenericChip(
                      label: response.status,
                      color: _statusColor(response.status)
                  ),
                ),
              )
            ]
          ),
        ),
        TitleValueText(
          title: 'BOQ header: ',
          value: response.boqHeaderCode,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        )
      ],
    );
  }

  Widget _budgetLineHistoryHeader(BudgetLineHistoryByIdData response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TitleValueText(
              title: 'Budget Header:',
              value: response.budgetHeaderTitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            GenericChip(label: 'Version ${response.budgetHeaderVersion}', color: Colors.blue),
          ],
        ),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            TitleValueText(title: 'BOQ Item:', value: response.boqItem),
            TitleValueText(title: 'Unit:', value: response.unit),
          ],
        ),
      ],
    );
  }

  Widget _projectHeader(ProjectHistoryByIdData response) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              response.projectName,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (response.projectCode.isNotEmpty)
              GenericChip(label: response.projectCode, color: AppTheme.primaryColor),
          ],
        ),
        if (response.companyName.isNotEmpty)
          Text(
            response.companyName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _voucherTypeHeader(VoucherTypeHistoryByIdResponse response) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          response.name,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        GenericChip(label: response.code, color: AppTheme.primaryColor),
        Text(
          response.companyName,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _voucherHeader(VoucherHistoryByIdResponse response) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            GenericChip(
              label: "# ${response.voucherNumber}",
              labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold
              ),
              color: Colors.blueGrey,
            ),
            SolidColorChip(
                label: response.status,
                labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold
                ),
                color: VoucherManagement.statusColors[response.status.toLowerCase()] ?? AppTheme.primaryColor
            ),
          ],
        ),
        Text(response.voucherName)
      ],
    );
  }

  Widget _currencyHeader(CurrencyHistoryByIdResponse response) {
    final code = response.code ?? 'N/A';
    final name = response.name ?? 'N/A';
    final symbol = response.symbol ?? 'N/A';

    return Row(
      children: [
        CurrencyCodeChip(code: code),
        const SizedBox(width: 12),
        Text("$name ($symbol)"),
      ],
    );
  }

  Widget _fxRateHeader(FxRateHistoryByIdResponse response) {
    final fromCurrency = response.fromCurrency ?? 'N/A';
    final toCurrency = response.toCurrency ?? 'N/A';
    final rate = response.rate ?? 0.0;
    return RichText(
      text: TextSpan(
        text: fromCurrency,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        children: [
          TextSpan(
            text: ' to ',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          TextSpan(
            text: toCurrency,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          TextSpan(
            text: ' (Rate: $rate)',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _fiscalYearHeader(FiscalYearHistoryByIdResponse response) {
    final startDate = response.startDate;
    final endDate = response.endDate;
    return RichText(
      text: TextSpan(
        text: startDate != null ? DateFormat('dd MMM yyyy').format(startDate) : 'N/A',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        children: [
          const WidgetSpan(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.arrow_right_alt_rounded),
            ),
            alignment: PlaceholderAlignment.middle,
          ),
          TextSpan(
            text: endDate != null ? DateFormat('dd MMM yyyy').format(endDate) : 'N/A',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            )
          )
        ],
      ),
    );
  }

  Widget _fiscalPeriodHeader(FiscalPeriodHistoryByIdResponse response) {
    final startDate = response.startDate;
    final endDate = response.endDate;
    return RichText(
      text: TextSpan(
        text: startDate != null ? DateFormat('dd MMM yyyy').format(startDate) : 'N/A',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.bold,
        ),
        children: [
          const WidgetSpan(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.arrow_right_alt_rounded),
            ),
            alignment: PlaceholderAlignment.middle,
          ),
          TextSpan(
            text: endDate != null ? DateFormat('dd MMM yyyy').format(endDate) : 'N/A',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            )
          )
        ],
      ),
    );
  }

  Widget _pill(BuildContext context, {required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: ShapeDecoration(
        color: color.withAlpha(40),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).brightness == Brightness.dark ? color.toMaterialColor.shade300 : color,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _changeItem(BuildContext context, AuditHistoryChange c) {
    final labelStyle = Theme.of(context).textTheme.labelLarge;
    final valueStyle = Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    final fieldName = c.fieldName ?? c.field ?? 'N/A';
    final oldValue = c.oldValue != null && c.oldValue?.isNotEmpty == true ? c.oldValue! : 'N/A';
    final newValue = c.newValue != null && c.newValue?.isNotEmpty == true ? c.newValue! : 'N/A';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleValueText(
            title: 'Field: ',
            value: fieldName,
            style: labelStyle,
            valueStyle: valueStyle,
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'Old Value: ',
            value: oldValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: AppTheme.dangerColor),
          ),
          const SizedBox(width: 10),
          TitleValueText(
            title: 'New Value: ',
            value: newValue,
            style: labelStyle,
            valueStyle: valueStyle?.copyWith(color: Colors.green),
          ),
        ],
      ),
    );
  }

  Widget _changesTable(BuildContext context, List<AuditHistoryChange> changes) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: ShapeDecoration(
        color: Colors.grey.withAlpha(Theme.of(context).brightness == Brightness.dark ? 30 : 60),
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: changes.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('No field-level changes', style: Theme.of(context).textTheme.bodySmall),
            )
          : ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: changes.length,
              itemBuilder: (context, index) {
                return _changeItem(context, changes[index]);
              },
              separatorBuilder: (context, index) => const Divider(height: 16),
            ),
    );
  }

  Widget _timeline(BuildContext context, List<AuditHistoryByIdEntry> entries) {
    if (entries.isEmpty) {
      return const Center(child: Text('No history found'));
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final isLast = i == entries.length - 1;

        final actionString = (e.actionType ?? e.action ?? 'Action').toString();
        final actionType = resolveActionType(actionString);
        final accent = resolveActionColor(actionType);

        final timeLabel = e.timestamp != null ? DateFormat('dd MMM yyyy, h:mm:ss a').format(e.timestamp!) : null;

        return TimelineEntry(
          nodeSize: 22,
          connectorThickness: 3,
          isLastEntry: isLast,
          color: Colors.blueGrey,
          expandedColor: accent,
          backgroundColor: Theme.of(context).bottomSheetTheme.modalBackgroundColor,
          title: Row(
            children: [
              ActionBadge(type: actionType),
              if (timeLabel != null) ...[
                const SizedBox(width: 6),
                Text(timeLabel, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
          subtitle: e.performedBy != null
              ? RichText(
                  text: TextSpan(
                    text: 'Performed by: ',
                    style: Theme.of(context).textTheme.bodySmall,
                    children: [
                      TextSpan(
                        text: e.performedBy,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                )
              : null,
          titleTrailing: CountBadge(type: CountType.field, count: e.changesCount ?? e.changesMade.length),
          body: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((e.summary ?? '').isNotEmpty) ...[
                  Text(e.summary!, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                ] else if ((e.description ?? '').isNotEmpty) ...[
                  Text(e.description!, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                ],
                _changesTable(context, e.changesMade),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: widget.feature == HistoryFeature.accountingConfig
            ? Consumer<AccountingConfigurationProvider>(
                builder: (context, provider, _) {

                  final status = provider.historyByIdStatus();
                  final error = provider.historyByIdError();
                  final data = provider.historyById();

                  return _buildBody(
                    context,
                    status: status,
                    error: error,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    message: data?.message,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.voucherType
            ? Consumer<AccountingVoucherTypeProvider>(
                builder: (context, provider, _) {
                  final data = provider.voucherTypeHistoryById;
                  final status = switch (provider.voucherTypeHistoryByIdStatus) {
                    AccountingVoucherTypeStatus.loading => AccountingConfigurationStatus.loading,
                    AccountingVoucherTypeStatus.error => AccountingConfigurationStatus.error,
                    AccountingVoucherTypeStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.voucherTypeHistoryByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchVoucherTypeHistoryById(voucherTypeUuid: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.voucherManagement
            ? Consumer<AccountingVoucherManagementProvider>(
                builder: (context, provider, _) {
                  final data = provider.voucherHistoryById;
                  final status = switch (provider.voucherHistoryByIdStatus) {
                    AccountingVoucherTypeStatus.loading => AccountingConfigurationStatus.loading,
                    AccountingVoucherTypeStatus.error => AccountingConfigurationStatus.error,
                    AccountingVoucherTypeStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.voucherHistoryByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchVoucherHistoryById(voucherUuid: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.projectType
            ? Consumer<ProjectTypesProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    ProjectTypesStatus.loading => AccountingConfigurationStatus.loading,
                    ProjectTypesStatus.error => AccountingConfigurationStatus.error,
                    ProjectTypesStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.project
            ? Consumer<ProjectsProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    ProjectsStatus.loading => AccountingConfigurationStatus.loading,
                    ProjectsStatus.error => AccountingConfigurationStatus.error,
                    ProjectsStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.projectWork
            ? Consumer<ProjectWorksProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    ProjectWorksStatus.loading => AccountingConfigurationStatus.loading,
                    ProjectWorksStatus.error => AccountingConfigurationStatus.error,
                    ProjectWorksStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.voucherDetailsSignatoryEntry
            ? Consumer<AccountingVoucherDetailsProvider>(
                builder: (context, provider, _) {
                  final data = provider.signatoryEntryAuditHistoryById;
                  final status = switch (provider.signatoryEntryAuditHistoryStatus) {
                    AccountingVoucherTypeStatus.loading => AccountingConfigurationStatus.loading,
                    AccountingVoucherTypeStatus.error => AccountingConfigurationStatus.error,
                    AccountingVoucherTypeStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.signatoryEntryAuditHistoryError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchSignatoryEntryHistoryById(signatoryLayerEntryPk: widget.id);
                    },
                  );
                }
              )
            : widget.feature == HistoryFeature.boqManagement
            ? Consumer<BoqManagementProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    BoqManagementStatus.loading => AccountingConfigurationStatus.loading,
                    BoqManagementStatus.error => AccountingConfigurationStatus.error,
                    BoqManagementStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.boqItems
            ? Consumer<BoqHeaderLineItemsProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    BoqLineItemsStatus.loading => AccountingConfigurationStatus.loading,
                    BoqLineItemsStatus.error => AccountingConfigurationStatus.error,
                    BoqLineItemsStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };

                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.budgetManagement
            ? Consumer<BudgetManagementProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    BudgetManagementStatus
                        .loading => AccountingConfigurationStatus.loading,
                    BudgetManagementStatus
                        .error => AccountingConfigurationStatus.error,
                    BudgetManagementStatus
                        .empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };
                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.budgetItems
            ? Consumer<BudgetItemsProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    BudgetItemsStatus.loading => AccountingConfigurationStatus.loading,
                    BudgetItemsStatus.error => AccountingConfigurationStatus.error,
                    BudgetItemsStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };
                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : widget.feature == HistoryFeature.budgetItemsFromHeader
            ? Consumer<BudgetItemsFromHeaderProvider>(
                builder: (context, provider, _) {
                  final data = provider.historyById;
                  final status = switch (provider.historyByIdStatus) {
                    BudgetItemsFromHeaderStatus.loading => AccountingConfigurationStatus.loading,
                    BudgetItemsFromHeaderStatus.error => AccountingConfigurationStatus.error,
                    BudgetItemsFromHeaderStatus.empty => AccountingConfigurationStatus.empty,
                    _ => AccountingConfigurationStatus.loaded,
                  };
                  return _buildBody(
                    context,
                    status: status,
                    error: provider.historyByIdError,
                    totalChanges: data?.totalChanges,
                    moduleData: data?.moduleData,
                    history: data?.history ?? const [],
                    onRefresh: () {
                      provider.fetchHistoryById(id: widget.id, force: true);
                    },
                  );
                },
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required AccountingConfigurationStatus status,
    required String? error,
    required int? totalChanges,
    required dynamic moduleData,
    String? message,
    required List<AuditHistoryByIdEntry> history,
    required VoidCallback onRefresh,
  }) {
    return CustomScrollView(
      slivers: [
        ModalHeaderSliverAppBar(
          icon: Icons.history_rounded,
          titleWidget: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_titleForType()),
              if (totalChanges != null) ...[
                _pill(
                  context,
                  label: '$totalChanges Total Changes',
                  color: AppTheme.secondaryColor,
                ),
              ],
            ],
          ),
          onClose: () {
            Navigator.pop(context);
          },
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _resolveHeader(moduleData),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          child: status == AccountingConfigurationStatus.loading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : status == AccountingConfigurationStatus.error
                  ? Center(child: Text(error ?? 'Failed to load history'))
                  : status == AccountingConfigurationStatus.empty
                      ? Center(child: Text(message ?? 'No history found'))
                      : _timeline(context, history),
        ),
      ],
    );
  }
}
