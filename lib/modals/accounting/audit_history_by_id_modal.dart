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
import '../../utils/common_primitives.dart';
import '../../widgets/general/chips.dart';
import '../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../widgets/general/timeline_entry.dart';
import 'audit_history_modal.dart';

class AuditHistoryByIdModal extends StatefulWidget {

  final VoidCallback fetchAuditHistory;
  final String title;
  final Widget moduleHeaderWidget;
  final AuditHistoryByIdResponse<dynamic>? data;
  final DataUiStatus status;
  final String? error;

  const AuditHistoryByIdModal({
    super.key,

    required this.fetchAuditHistory,
    required this.title,
    required this.moduleHeaderWidget,
    required this.data,
    required this.status,
    this.error,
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
      widget.fetchAuditHistory();
    });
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
    final status = widget.status;
    final error = widget.error;
    final data = widget.data;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsGeometry.symmetric(horizontal: 16, vertical: 8),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.history_rounded,
              titleWidget: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(widget.title),
                  if (widget.data?.totalChanges != null) ...[
                    _pill(
                      context,
                      label: '${widget.data?.totalChanges} Total Changes',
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
                          widget.moduleHeaderWidget,
                          // _resolveHeader(moduleData),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: widget.fetchAuditHistory,
                      tooltip: 'Refresh',
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
            ),
            SliverFillRemaining(
              child: status == DataUiStatus.loading
                  ? const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CircularProgressIndicator(),
                ),
              )
                  : status == DataUiStatus.error
                  ? Center(child: Text(error ?? 'Failed to load history'))
                  : status == DataUiStatus.empty || data?.history == null
                  ? const Center(child: Text('No history found'))
                  : _timeline(context, data!.history),
            ),
          ],
        ),
      ),
    );
  }
}
