import 'package:flutter/material.dart';

import '../../../models/leaveManagement/employee_leave_management_models.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/employee_leave_management_utils.dart';

class EmployeeLeaveBulkActionConfirmationModal extends StatefulWidget {
  final EmployeeLeaveBulkAction action;
  final List<EmployeeLeaveRequestListItemModel> requests;

  const EmployeeLeaveBulkActionConfirmationModal({
    super.key,
    required this.action,
    required this.requests,
  });

  @override
  State<EmployeeLeaveBulkActionConfirmationModal> createState() =>
      _EmployeeLeaveBulkActionConfirmationModalState();
}

class _EmployeeLeaveBulkActionConfirmationModalState
    extends State<EmployeeLeaveBulkActionConfirmationModal> {
  final _formKey = GlobalKey<FormState>();
  final _commentsController = TextEditingController();

  @override
  void dispose() {
    _commentsController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _commentsController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final isReject = widget.action == EmployeeLeaveBulkAction.reject;
    final actionLabel = isReject ? 'Reject' : 'Approve';
    final actionColor = isReject ? AppTheme.dangerColor : Colors.green.shade700;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: Column(
          children: [
            _BulkActionModalHeader(
              actionLabel: actionLabel,
              actionColor: actionColor,
              isReject: isReject,
              onClose: () => Navigator.pop(context),
            ),
            const Divider(height: 2),
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Review the selected requests before confirming '
                        'this bulk action.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: ShapeDecoration(
                          color: actionColor.withAlpha(24),
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: actionColor.withAlpha(70),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: actionColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'You have selected ${widget.requests.length} '
                                'leave request${widget.requests.length == 1 ? '' : 's'} '
                                'to ${widget.action.apiValue}.',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: actionColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Selected Requests (${widget.requests.length})',
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      for (final request in widget.requests) ...[
                        _SelectedLeaveRequestCard(request: request),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 2),
            const SizedBox(height: 8),
            CustomTextFormField(
              controller: _commentsController,
              label: isReject
                  ? 'Rejection Reason'
                  : 'Comments (Optional)',
              hint: isReject
                  ? 'Enter reason for rejecting these leave requests...'
                  : 'Add comments for approving these leave requests...',
              isRequired: isReject,
              minLines: 2,
              maxLines: 5,
              validator: isReject
                  ? (value) => value == null || value.trim().isEmpty
                  ? 'Rejection reason is required'
                  : null
                  : null,
            ),

            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: actionColor,
                          foregroundColor: Colors.white,
                        ),
                        icon: Icon(
                          isReject
                              ? Icons.block_rounded
                              : Icons.done_all_rounded,
                        ),
                        label: Text('$actionLabel Selected'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BulkActionModalHeader extends StatelessWidget {
  final String actionLabel;
  final Color actionColor;
  final bool isReject;
  final VoidCallback onClose;

  const _BulkActionModalHeader({
    required this.actionLabel,
    required this.actionColor,
    required this.isReject,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isReject ? Icons.cancel_outlined : Icons.check_circle_outline,
            color: actionColor,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Bulk $actionLabel Leave Requests',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: actionColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _SelectedLeaveRequestCard extends StatelessWidget {
  final EmployeeLeaveRequestListItemModel request;

  const _SelectedLeaveRequestCard({required this.request});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.employee.fullName,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              SolidColorChip(
                label: request.status,
                color: employeeLeaveStatusColor(request.status),
              ),
            ],
          ),
          Text(
            request.employee.employeeId,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Text(
            '${request.leavePolicy.leaveType}  •  '
            '${employeeLeavePeriod(request.leaveStartDate, request.leaveEndDate)}  •  '
            '${request.leaveDays} day${request.leaveDays == 1 ? '' : 's'}',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
    );
  }
}

class EmployeeLeaveBulkActionResultsDialog extends StatelessWidget {
  final EmployeeLeaveBulkActionResult result;

  const EmployeeLeaveBulkActionResultsDialog({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final isReject = result.action == EmployeeLeaveBulkAction.reject;
    final pastTense = isReject ? 'Rejection' : 'Approval';

    return AlertDialog(
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 8, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.all(16),
      title: Row(
        children: [
          Expanded(child: Text('Bulk $pastTense Results')),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 620,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _ResultMetric(
                        label: 'Successful',
                        description: 'Processed with no issues',
                        value: result.succeeded,
                        color: Colors.green.shade700,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ResultMetric(
                        label: 'Failed',
                        description: 'Could not be processed',
                        value: result.failed,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (result.results.isEmpty)
                  const Center(child: Text('No item-level results returned.'))
                else
                  for (final item in result.results) ...[
                    _BulkResultRow(item: item),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ResultMetric extends StatelessWidget {
  final String label;
  final String description;
  final int value;
  final Color color;

  const _ResultMetric({
    required this.label,
    required this.description,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: color.withAlpha(24),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withAlpha(90)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  description,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _BulkResultRow extends StatelessWidget {
  final EmployeeLeaveBulkActionResultItem item;

  const _BulkResultRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final color = item.success ? Colors.green.shade700 : AppTheme.dangerColor;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${item.employeeName} (${item.employeeId})',
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedChip(
                label: item.success ? 'Successful' : 'Failed',
                color: color,
              ),
            ],
          ),
          Text(item.message, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}
