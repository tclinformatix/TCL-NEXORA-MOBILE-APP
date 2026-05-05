import 'package:flutter/material.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/text_form_field.dart';
import 'package:provider/provider.dart';
import '../../modals/accounting/audit_history_by_id_modal.dart';
import '../../models/signatory_details_model.dart';
import '../../theme/app_theme.dart';
import '../general/chips.dart';

enum ActionType {approve, reject}
enum OverrideType {overrideApprove, overrideReject}
enum SignatoryTaskType {journalentry, boqbudgetingheader, boqbudgetingversion}

class SignatoryDetailsSection extends StatefulWidget {
  final SignatoryTaskType taskType;
  final String taskObjectId;
  final String title;
  final String auditHistoryTitle;
  final Map<int, List<SignatoryDetailModel>> signatories;
  final bool hasApprovePermission;
  final bool hasRejectPermission;
  final bool hasOverridePermission;
  final bool hasAuditViewPermission;

  const SignatoryDetailsSection({
    super.key,
    required this.taskType,
    required this.taskObjectId,
    required this.title,
    required this.auditHistoryTitle,
    required this.signatories,
    required this.hasApprovePermission,
    required this.hasRejectPermission,
    required this.hasOverridePermission,
    required this.hasAuditViewPermission,
  });

  @override
  State<SignatoryDetailsSection> createState() => _SignatoryDetailsSectionState();
}

class _SignatoryDetailsSectionState extends State<SignatoryDetailsSection> {
  final TextEditingController _commentsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<SignatoryDetailsProvider>();
      provider.resetSignatoryDetailsStateAndData();
    });
  }

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  void openActionConfirmDialog(String signatoryLayerId, ActionType actionType) {
    final provider = context.read<SignatoryDetailsProvider>();
    showDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: actionType == ActionType.approve ? Icons.check_circle_outline_rounded : Icons.close_rounded,
        primaryColor: actionType == ActionType.approve ? Colors.green : AppTheme.dangerColor,
        title: actionType == ActionType.approve ? 'Approve' : 'Reject',
        subtitle: 'Are you sure you want to ${actionType == ActionType.approve ? "approve" : "reject"} this signatory entry?',
        content: textFormField(context: context, controller: _commentsController, hint: "Write comment (optional)"),
        isIrreversible: true,
        onConfirm: () {
          if (actionType == ActionType.approve) {
            return provider.signatoryApprove(signatoryLayerId, _commentsController.text);
          } else {
            return provider.signatoryReject(signatoryLayerId, _commentsController.text);
          }
        },
        onCancel: () => _commentsController.clear(),
      ),
    );
  }

  void openOverrideConfirmDialog(OverrideType overrideType) {
    final provider = context.read<SignatoryDetailsProvider>();
    showDialog(
      context: context,
      builder: (context) => ActionConfirmationDialog(
        icon: overrideType == OverrideType.overrideApprove ? Icons.check_circle_outline_rounded : Icons.close_rounded,
        primaryColor: overrideType == OverrideType.overrideApprove ? Colors.green : AppTheme.dangerColor,
        title: overrideType == OverrideType.overrideApprove ? 'Approve' : 'Reject',
        subtitle: 'Are you sure you want to override ${overrideType == OverrideType.overrideApprove ? "approve" : "reject"} this voucher entry?',
        content: textFormField(context: context, controller: _commentsController, hint: "Write comment (optional)"),
        isIrreversible: true,
        onConfirm: () {
          if (overrideType == OverrideType.overrideApprove) {
            return provider.signatoryOverrideApprove(widget.taskType.name, widget.taskObjectId, _commentsController.text);
          } else {
            return provider.signatoryOverrideReject(widget.taskType.name, widget.taskObjectId, _commentsController.text);
          }
        },
        onCancel: () => _commentsController.clear(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryDetailsProvider>();
    final isActionsLoading = provider.signatoryActionStatus == DataUiStatus.loading;
    final layers = widget.signatories.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            ),
            Text('${layers.length}/${layers.length} layers', style: Theme.of(context).textTheme.labelLarge),
          ],
        ),

        const SizedBox(height: 8),

        if (layers.isEmpty)...[
          _noSignatoriesView(),
        ]
        else...[
          ...layers.map((layerNo) {
            final entries = widget.signatories[layerNo] ?? const [];
            final layerStatus = entries.isEmpty ? '' : entries.first.status;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: ShapeDecoration(
                        shape: const RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
                        ),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127)
                            : AppTheme.primaryColor.withAlpha(30)
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Layer $layerNo  ·  ${entries.length} approvers', style: Theme.of(context).textTheme.titleSmall),
                        ),
                        if (layerStatus.isNotEmpty) _statusChip(layerStatus),
                      ],
                    ),
                  ),

                  ...entries.map((signatoryDetailsEntry) {
                    final approver = signatoryDetailsEntry.sequenceApproverInformation;
                    final signatoryDetailsEntryStatus = signatoryDetailsEntry.status;
                    return Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
                          titleAlignment: ListTileTitleAlignment.titleHeight,
                          shape: Border(top: BorderSide(color: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(127))),
                          leading: _statusAvatar(signatoryDetailsEntryStatus),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(approver.fullName, style: Theme.of(context).textTheme.bodyMedium),
                              Text('ID: ${approver.id}', style: Theme.of(context).textTheme.labelLarge),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (approver.comments.isNotEmpty)...[
                                Text(
                                    'Comment: ${approver.comments}',
                                    style: Theme.of(context).textTheme.labelLarge
                                ),
                              ],

                              Wrap(
                                spacing: 8,
                                children: [
                                  if (signatoryDetailsEntry.canOverride.canOverride && widget.hasOverridePermission)...[
                                    if (layerStatus.toLowerCase() == "rejected" && widget.hasApprovePermission)...[
                                      _signatoryActionButton(
                                          label: "Override Approve",
                                          onPressed: () => openOverrideConfirmDialog(OverrideType.overrideApprove),
                                          isLoading: isActionsLoading
                                      ),
                                    ]
                                    else if (layerStatus.toLowerCase() == "approved" && widget.hasRejectPermission)...[
                                      _signatoryActionButton(
                                          label: "Override Reject",
                                          onPressed: () => openOverrideConfirmDialog(OverrideType.overrideReject),
                                          isLoading: isActionsLoading
                                      ),
                                    ]
                                    else if (widget.hasApprovePermission && widget.hasRejectPermission)...[
                                        _signatoryActionButton(
                                            label: "Override Approve",
                                            onPressed: () => openOverrideConfirmDialog(OverrideType.overrideApprove),
                                            isLoading: isActionsLoading
                                        ),
                                        _signatoryActionButton(
                                            label: "Override Reject",
                                            onPressed: () => openOverrideConfirmDialog(OverrideType.overrideReject),
                                            isLoading: isActionsLoading
                                        ),
                                      ],
                                  ]
                                  else if (signatoryDetailsEntry.canApprove.canAction && (widget.hasApprovePermission || widget.hasRejectPermission))...[
                                    if (layerStatus.toLowerCase() == "rejected" && widget.hasApprovePermission)...[
                                      _signatoryActionButton(
                                          label: "Approve",
                                          onPressed: () => openActionConfirmDialog(signatoryDetailsEntry.pk.toString(), ActionType.approve),
                                          isLoading: isActionsLoading
                                      ),
                                    ]
                                    else if (layerStatus.toLowerCase() == "approved" && widget.hasRejectPermission)...[
                                      _signatoryActionButton(
                                          label: "Reject",
                                          onPressed: () => openActionConfirmDialog(signatoryDetailsEntry.pk.toString(), ActionType.reject),
                                          isLoading: isActionsLoading
                                      ),
                                    ]
                                    else if (widget.hasApprovePermission && widget.hasRejectPermission)...[
                                        _signatoryActionButton(
                                            label: "Approve",
                                            onPressed: () => openActionConfirmDialog(signatoryDetailsEntry.pk.toString(), ActionType.approve),
                                            isLoading: isActionsLoading
                                        ),
                                        _signatoryActionButton(
                                            label: "Reject",
                                            onPressed: () => openActionConfirmDialog(signatoryDetailsEntry.pk.toString(), ActionType.reject),
                                            isLoading: isActionsLoading
                                        ),
                                      ],
                                  ],
                                ],
                              ),
                            ],
                          ),
                          trailing: widget.hasAuditViewPermission
                              ? IconButton(
                            tooltip: 'Approver audit history',
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                useSafeArea: true,
                                isScrollControlled: true,
                                builder: (context) => Consumer<SignatoryDetailsProvider>(
                                    builder: (context, provider, _) {
                                      return AuditHistoryByIdModal(
                                        fetchAuditHistory: () => provider.fetchSignatoryEntryHistoryById(signatoryLayerEntryPk: signatoryDetailsEntry.pk.toString()),
                                        title: widget.auditHistoryTitle,
                                        moduleHeaderWidget: _signatoryApprovalAuditHistoryHeader(layerNo, approver.fullName, provider.signatoryEntryAuditHistoryById?.moduleData),
                                        data: provider.signatoryEntryAuditHistoryById,
                                        status: provider.signatoryEntryAuditHistoryStatus,
                                        error: provider.signatoryEntryAuditHistoryError,
                                      );
                                    }
                                ),
                              );
                            },
                            icon: const Icon(Icons.history_rounded),
                          ) : null,
                        ),
                      ],
                    );
                  }),
                  if (entries.isNotEmpty) ...[
                    const Divider(height: 1, thickness: 2,),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Text(entries.first.actionAt, style: Theme.of(context).textTheme.labelLarge),
                    ),
                  ]
                ],
              ),
            );
          }),
        ],

      ],
    );
  }
  
  Widget _noSignatoriesView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'No Signatories Found',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Map<String, dynamic> statusColorAndIcons(String? status) {
    switch (status?.toLowerCase()) {
      case 'approved':
        return {
          'color': Colors.green,
          'icon': Icons.check_rounded,
        };

      case 'rejected':
        return {
          'color': AppTheme.dangerColor,
          'icon': Icons.close_rounded,
        };

      case 'pending':
        return {
          'color': Colors.orange,
          'icon': Icons.hourglass_top_rounded,
        };

      default:
        return {
          'color': Colors.grey,
          'icon': Icons.hourglass_top_rounded,
        };
    }
  }

  Widget _signatoryApprovalAuditHistoryHeader(int layerNo, String approverName, SignatoryApprovalHistoryByIdResponse? response) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              " $approverName",
            ),

            GenericChip(
              label: 'Layer $layerNo',
              color: Colors.grey
            ),
          ],
        ),

        response == null ? const SizedBox.shrink() : GenericChip(
          label: response.status ?? 'N/A',
          color: statusColorAndIcons(response.status)['color']
        ),
      ],
    );
  }

  Widget _statusChip(String status) {
    return GenericChip(
      label: status,
      color: statusColorAndIcons(status)['color'],
    );
  }

  Widget _statusAvatar(String status) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: BoxBorder.all(color: statusColorAndIcons(status)['color'], width: 2)
      ),
      child: Icon(
        statusColorAndIcons(status)['icon'],
        color: statusColorAndIcons(status)['color'],
        size: 20,
      ),
    );
  }

  Widget _signatoryActionButton({required String label, required VoidCallback onPressed, required bool isLoading}) {
    Color bg = Colors.grey;
    if (label.toLowerCase().contains('approve')) bg = Colors.green;
    if (label.toLowerCase().contains('reject')) bg = AppTheme.dangerColor;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Colors.white
          ),
        )
      ),
    );
  }
}
