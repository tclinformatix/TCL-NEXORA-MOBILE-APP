import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';
import 'package:provider/provider.dart';
import '../../modals/audit_history_by_id_modal.dart';
import '../../models/signatory_details_model.dart';
import '../../theme/app_theme.dart';
import '../general/chips.dart';

enum ActionType { approve, reject }

enum OverrideType { overrideApprove, overrideReject }

enum SignatoryTaskType {
  journalentry,
  boqbudgetingheader,
  boqbudgetingversion,
  requisition,
  attendanceRegularizationRequest,
  leaveEncashment,
  payrollPaymentCollection,
  employeeInvestment,
  salaryAdvance,
}

extension SignatoryTaskTypeApiName on SignatoryTaskType {
  String get apiName => switch (this) {
    SignatoryTaskType.attendanceRegularizationRequest =>
      'attendance_regularization_request',
    SignatoryTaskType.leaveEncashment => 'leave_encashment',
    SignatoryTaskType.payrollPaymentCollection => 'payroll_payment_collection',
    SignatoryTaskType.employeeInvestment => 'employee_investment',
    SignatoryTaskType.salaryAdvance => 'salary_advance',
    _ => name,
  };
}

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
  final BackendSource backend;
  final VoidCallback refreshData;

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
    this.backend = BackendSource.erp,
    required this.refreshData,
  });

  @override
  State<SignatoryDetailsSection> createState() =>
      _SignatoryDetailsSectionState();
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
      builder: (context) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();

        return ActionConfirmationDialog(
          formKey: formKey,
          icon: actionType == ActionType.approve
              ? Icons.check_circle_outline_rounded
              : Icons.close_rounded,
          primaryColor: actionType == ActionType.approve
              ? Colors.green
              : AppTheme.dangerColor,
          title: actionType == ActionType.approve ? 'Approve' : 'Reject',
          subtitle:
              'Are you sure you want to ${actionType == ActionType.approve ? "approve" : "reject"} this signatory entry?',
          content: CustomTextFormField(
            controller: _commentsController,
            hint: actionType == ActionType.approve
                ? "Write comment (optional)"
                : "Comment is required *",
            validator: (value) {
              if (actionType == ActionType.approve) {
                return null;
              } else if (value == null || value.isEmpty) {
                return 'Please enter a comment';
              }
              return null;
            },
          ),
          isIrreversible: true,
          onConfirm: () async {
            final bool success;
            if (actionType == ActionType.approve) {
              success = await provider.signatoryApprove(
                signatoryLayerId,
                _commentsController.text,
                backend: widget.backend,
              );
            } else {
              success = await provider.signatoryReject(
                signatoryLayerId,
                _commentsController.text,
                backend: widget.backend,
              );
            }
            if (!success || !context.mounted) return;
            await Future<void>.sync(widget.refreshData);
            _commentsController.clear();
            if (!context.mounted) return;
            Navigator.pop(context);
          },
          onCancel: () => _commentsController.clear(),
        );
      },
    );
  }

  void openOverrideConfirmDialog(OverrideType overrideType) {
    final provider = context.read<SignatoryDetailsProvider>();
    showDialog(
      context: context,
      builder: (context) {
        final GlobalKey<FormState> formKey = GlobalKey<FormState>();

        return ActionConfirmationDialog(
          formKey: formKey,
          icon: overrideType == OverrideType.overrideApprove
              ? Icons.check_circle_outline_rounded
              : Icons.close_rounded,
          primaryColor: overrideType == OverrideType.overrideApprove
              ? Colors.green
              : AppTheme.dangerColor,
          title: overrideType == OverrideType.overrideApprove
              ? 'Approve'
              : 'Reject',
          subtitle:
              'Are you sure you want to override ${overrideType == OverrideType.overrideApprove ? "approve" : "reject"} this signatory entry?',
          content: CustomTextFormField(
            controller: _commentsController,
            hint: overrideType == OverrideType.overrideApprove
                ? "Write comment (optional)"
                : "Comment is required *",
            validator: (value) {
              if (overrideType == OverrideType.overrideApprove) {
                return null;
              } else if (value == null || value.isEmpty) {
                return 'Please enter a comment';
              }
              return null;
            },
          ),
          isIrreversible: true,
          onConfirm: () async {
            final bool success;
            if (overrideType == OverrideType.overrideApprove) {
              success = await provider.signatoryOverrideApprove(
                widget.taskType.apiName,
                widget.taskObjectId,
                _commentsController.text,
                backend: widget.backend,
              );
            } else {
              success = await provider.signatoryOverrideReject(
                widget.taskType.apiName,
                widget.taskObjectId,
                _commentsController.text,
                backend: widget.backend,
              );
            }
            if (!success || !context.mounted) return;
            await Future<void>.sync(widget.refreshData);
            _commentsController.clear();
            if (!context.mounted) return;
            Navigator.pop(context);
          },
          onCancel: () => _commentsController.clear(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SignatoryDetailsProvider>();
    final isActionsLoading =
        provider.signatoryActionStatus == DataUiStatus.loading;
    final layers = widget.signatories.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            Text(
              '${layers.length}/${layers.length} layers',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),

        const SizedBox(height: 8),

        if (layers.isEmpty) ...[
          _noSignatoriesView(),
        ] else ...[
          ...layers.map((layerNo) {
            final entries = widget.signatories[layerNo] ?? const [];
            final layerStatus = entries.isEmpty
                ? ''
                : entries.first.layerFinalStatus;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      shape: const RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(12),
                          topRight: Radius.circular(12),
                        ),
                      ),
                      color: statusColorAndIcons(
                        layerStatus,
                      )['color'].withAlpha(40),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Layer $layerNo  ·  ${entries.length} approvers',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (layerStatus.isNotEmpty) _statusChip(layerStatus),
                      ],
                    ),
                  ),

                  ...entries.map((signatoryDetailsEntry) {
                    final approver =
                        signatoryDetailsEntry.sequenceApproverInformation;
                    final signatoryDetailsEntryStatus = approver.layerStatus;
                    return Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(
                            12,
                            0,
                            0,
                            0,
                          ),
                          titleAlignment: ListTileTitleAlignment.titleHeight,
                          shape: Border(
                            top: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withAlpha(127),
                            ),
                          ),
                          leading: _statusAvatar(signatoryDetailsEntryStatus),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                approver.fullName,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                'ID: ${approver.id}',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (approver.comments.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.blueGrey.withAlpha(30),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: IconLeadingRow(
                                    icon:
                                        signatoryDetailsEntryStatus ==
                                            'Rejected'
                                        ? Icons.info_outline_rounded
                                        : Icons.comment,
                                    child: Text(
                                      approver.comments,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium,
                                    ),
                                  ),
                                ),
                              ],

                              Wrap(
                                spacing: 8,
                                children: [
                                  if (widget.hasApprovePermission &&
                                      signatoryDetailsEntry.canApprove) ...[
                                    _signatoryActionButton(
                                      label: "Approve",
                                      onPressed: () => openActionConfirmDialog(
                                        signatoryDetailsEntry.pk.toString(),
                                        ActionType.approve,
                                      ),
                                      isLoading: isActionsLoading,
                                    ),
                                  ],

                                  if (widget.hasRejectPermission &&
                                      signatoryDetailsEntry.canReject) ...[
                                    _signatoryActionButton(
                                      label: "Reject",
                                      onPressed: () => openActionConfirmDialog(
                                        signatoryDetailsEntry.pk.toString(),
                                        ActionType.reject,
                                      ),
                                      isLoading: isActionsLoading,
                                    ),
                                  ],

                                  if (widget.hasOverridePermission &&
                                      signatoryDetailsEntry
                                          .canOverrideApprove) ...[
                                    _signatoryActionButton(
                                      label: "Override Approve",
                                      onPressed: () =>
                                          openOverrideConfirmDialog(
                                            OverrideType.overrideApprove,
                                          ),
                                      isLoading: isActionsLoading,
                                    ),
                                  ],

                                  if (widget.hasOverridePermission &&
                                      signatoryDetailsEntry
                                          .canOverrideReject) ...[
                                    _signatoryActionButton(
                                      label: "Override Reject",
                                      onPressed: () =>
                                          openOverrideConfirmDialog(
                                            OverrideType.overrideReject,
                                          ),
                                      isLoading: isActionsLoading,
                                    ),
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
                                      requestFocus: false,
                                      builder: (context) => Consumer<SignatoryDetailsProvider>(
                                        builder: (context, provider, _) {
                                          return AuditHistoryByIdModal(
                                            fetchAuditHistory: () => provider
                                                .fetchSignatoryEntryHistoryById(
                                                  signatoryLayerEntryPk:
                                                      signatoryDetailsEntry.pk
                                                          .toString(),
                                                  backend: widget.backend,
                                                ),
                                            title: widget.auditHistoryTitle,
                                            moduleHeaderWidget:
                                                _signatoryApprovalAuditHistoryHeader(
                                                  layerNo,
                                                  approver.fullName,
                                                  provider
                                                      .signatoryEntryAuditHistoryById
                                                      ?.moduleData,
                                                ),
                                            data: provider
                                                .signatoryEntryAuditHistoryById,
                                            status: provider
                                                .signatoryEntryAuditHistoryStatus,
                                            error: provider
                                                .signatoryEntryAuditHistoryError,
                                          );
                                        },
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.history_rounded),
                                )
                              : null,
                        ),
                      ],
                    );
                  }),
                  if (entries.isNotEmpty) ...[
                    const Divider(height: 1, thickness: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        entries.first.actionAt,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ],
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
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Map<String, dynamic> statusColorAndIcons(String? status) {
    switch (status?.toLowerCase()) {
      case 'approved':
        return {'color': Colors.green, 'icon': Icons.check_rounded};

      case 'rejected':
        return {'color': AppTheme.dangerColor, 'icon': Icons.close_rounded};

      case 'pending':
        return {'color': Colors.orange, 'icon': Icons.hourglass_top_rounded};

      default:
        return {'color': Colors.grey, 'icon': Icons.hourglass_top_rounded};
    }
  }

  Widget _signatoryApprovalAuditHistoryHeader(
    int layerNo,
    String approverName,
    SignatoryApprovalHistoryByIdResponse? response,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(" $approverName"),

            GenericChip(label: 'Layer $layerNo', color: Colors.grey),
          ],
        ),

        response == null
            ? const SizedBox.shrink()
            : GenericChip(
                label: response.status ?? 'N/A',
                color: statusColorAndIcons(response.status)['color'],
              ),
      ],
    );
  }

  Widget _statusChip(String status) {
    return SolidColorChip(
      label: status,
      fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
      color: statusColorAndIcons(status)['color'],
    );
  }

  Widget _statusAvatar(String status) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: BoxBorder.all(
          color: statusColorAndIcons(status)['color'],
          width: 2,
        ),
      ),
      child: Icon(
        statusColorAndIcons(status)['icon'],
        color: statusColorAndIcons(status)['color'],
        size: 20,
      ),
    );
  }

  Widget _signatoryActionButton({
    required String label,
    required VoidCallback onPressed,
    required bool isLoading,
  }) {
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
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
