import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/salary/bonus_record_models.dart';
import '../../../providers/salaryProviders/bonus_record_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/bonus_utils.dart';

// ── Single approve / reject ───────────────────────────────────────────────────

/// Asks for the remarks of an approve or reject and returns them (`''` when
/// left blank), or `null` when the dialog was cancelled. The caller makes the
/// call, so a second tap can't repeat it from in here.
///
/// Remarks are optional on approve; reject asks for a reason — the backend does
/// not insist, but the web does and a rejection with no explanation is useless
/// to whoever raised it.
Future<String?> askBonusDecisionRemarks(
  BuildContext context, {
  required bool approve,
  required String summary,
}) {
  return showAppDialog<String>(
    context: context,
    builder: (_) => _DecisionDialog(approve: approve, summary: summary),
  );
}

class _DecisionDialog extends StatefulWidget {
  final bool approve;
  final String summary;

  const _DecisionDialog({required this.approve, required this.summary});

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _remarksController = TextEditingController();

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approve = widget.approve;
    return ActionConfirmationDialog(
      icon: approve
          ? Icons.check_circle_outline_rounded
          : Icons.cancel_outlined,
      primaryColor: approve ? Colors.green : AppTheme.dangerColor,
      title: approve ? 'Approve Bonus Record' : 'Reject Bonus Record',
      subtitle: widget.summary,
      formKey: _formKey,
      content: CustomTextFormField(
        controller: _remarksController,
        isRequired: !approve,
        label: approve ? 'Remarks' : 'Rejection Reason',
        hint: approve
            ? 'Optional approval notes'
            : 'Why is this bonus being rejected?',
        minLines: 2,
        maxLines: 4,
        validator: approve
            ? null
            : (value) => (value ?? '').trim().isEmpty
                  ? 'Please give a reason for the rejection'
                  : null,
      ),
      isIrreversible: false,
      confirmLabel: approve ? 'Approve' : 'Reject',
      confirmIcon: approve ? Icons.check_rounded : Icons.close_rounded,
      onConfirm: () => Navigator.pop(context, _remarksController.text.trim()),
    );
  }
}

// ── Bulk approve / reject ─────────────────────────────────────────────────────

/// The confirmation of a bulk approve / reject over the rows selected on the
/// list: who and what is about to be decided, a remarks field, and — after the
/// call — the per-record outcome when the server skipped any.
///
/// [records] is captured when the sheet opens, because deciding clears the
/// selection and reloads the list underneath it. The call goes through
/// [BonusRecordProvider.bulkDecide], which leaves the selection alone when the
/// call itself fails so the user can retry.
class BonusBulkDecisionModal extends StatefulWidget {
  /// `approve` or `reject`.
  final String action;
  final List<BonusRecordModel> records;

  const BonusBulkDecisionModal({
    super.key,
    required this.action,
    required this.records,
  });

  bool get isApprove => action == 'approve';

  @override
  State<BonusBulkDecisionModal> createState() => _BonusBulkDecisionModalState();
}

class _BonusBulkDecisionModalState extends State<BonusBulkDecisionModal> {
  final _remarksController = TextEditingController();
  String? _remarksError;
  bool _submitting = false;
  BonusBulkDecisionResult? _result;

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_submitting) return;
    final remarks = _remarksController.text.trim();
    if (!widget.isApprove && remarks.isEmpty) {
      setState(() => _remarksError = 'Please give a reason for the rejection');
      return;
    }

    setState(() {
      _submitting = true;
      _remarksError = null;
    });
    final result = await context.read<BonusRecordProvider>().bulkDecide(
      action: widget.action,
      remarks: remarks,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (result == null) return; // The call failed; the toast said why.
    if (result.hasFailures) {
      setState(() => _result = result);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: widget.isApprove
                  ? Icons.check_circle_outline_rounded
                  : Icons.cancel_outlined,
              title: result != null
                  ? 'Bulk ${widget.isApprove ? 'Approval' : 'Rejection'} Results'
                  : 'Bulk ${widget.isApprove ? 'Approve' : 'Reject'} Bonus Records',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: result != null
                    ? _resultBody(context, result)
                    : _confirmBody(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _confirmBody(BuildContext context) {
    final theme = Theme.of(context);
    final count = widget.records.length;
    return [
      Text(
        'You have selected $count bonus record${count == 1 ? '' : 's'} to '
        '${widget.action}.'
        '${widget.isApprove ? ' Users who can mark bonuses as paid will be notified.' : ''}',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 12),
      for (final record in widget.records) _RecordTile(record: record),
      const SizedBox(height: 16),
      CustomTextFormField(
        controller: _remarksController,
        isRequired: !widget.isApprove,
        label: widget.isApprove ? 'Remarks' : 'Rejection Reason',
        hint: widget.isApprove
            ? 'Optional remarks for these bonuses'
            : 'Why are these bonuses being rejected?',
        minLines: 2,
        maxLines: 4,
        errorText: _remarksError,
        enabled: !_submitting,
        onChanged: (_) {
          if (_remarksError != null) setState(() => _remarksError = null);
        },
      ),
      const SizedBox(height: 24),
      ElevatedButton.icon(
        onPressed: _submitting ? null : _confirm,
        style: ElevatedButton.styleFrom(
          backgroundColor: widget.isApprove
              ? Colors.green
              : AppTheme.dangerColor,
          foregroundColor: Colors.white,
        ),
        icon: _submitting
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                widget.isApprove ? Icons.check_rounded : Icons.close_rounded,
              ),
        label: Text(widget.isApprove ? 'Approve Selected' : 'Reject Selected'),
      ),
    ];
  }

  List<Widget> _resultBody(BuildContext context, BonusBulkDecisionResult r) {
    final theme = Theme.of(context);
    final byId = {for (final record in widget.records) record.id: record};
    return [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          SolidColorChip(
            label: '${r.succeeded} successful',
            color: Colors.green,
            fontSize: theme.textTheme.labelLarge?.fontSize,
          ),
          SolidColorChip(
            label: '${r.failed} failed',
            color: AppTheme.dangerColor,
            fontSize: theme.textTheme.labelLarge?.fontSize,
          ),
        ],
      ),
      const SizedBox(height: 12),
      for (final item in r.results)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Icon(
                  item.success
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  size: 20,
                  color: item.success ? Colors.green : AppTheme.dangerColor,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.employeeName ??
                            byId[item.bonusRecordId]?.employeeFullName ??
                            'Bonus record #${item.bonusRecordId}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (byId[item.bonusRecordId] != null)
                        Text(
                          byId[item.bonusRecordId]!.bonusTypeName,
                          style: theme.textTheme.labelLarge,
                        ),
                      Text(item.message, style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _RecordTile extends StatelessWidget {
  final BonusRecordModel record;

  const _RecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.employeeFullName.isEmpty
                        ? record.employeeId
                        : record.employeeFullName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    [
                      record.bonusTypeName,
                      if (record.payPeriodName != null) record.payPeriodName!,
                    ].join(' • '),
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            Text(
              formatBonusAmount(record.bonusAmount),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
