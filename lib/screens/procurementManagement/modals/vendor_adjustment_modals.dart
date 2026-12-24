import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/vendor_adjustment_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../repositories/procurementManagementRepositories/vendor_adjustment_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'vendor_adjustment_form_modals.dart';

export 'vendor_adjustment_form_modals.dart' show VendorAdjustmentFormModal;

/// Shows the form for a new adjustment and makes what it sends. Returns what
/// the server made, or null when nothing was made.
Future<VendorAdjustmentCreated?> showCreateVendorAdjustment(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<VendorAdjustmentRepository>();
  VendorAdjustmentCreated? created;
  await showErpSheet<void>(
    context,
    VendorAdjustmentFormModal(
      repository: repository,
      companyId: companyId,
      onSave: (draft) async {
        try {
          created = await repository.create(draft);
          CustomToast.showToast(
            'Vendor Adjustment draft created.',
            type: ToastType.success,
          );
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to create the vendor adjustment'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Shows the form for changing a draft. [onSave] sends it and says whether it
/// worked (the details page does it through its provider, which reloads);
/// without one the form sends it itself. The draft is fetched when [record] is
/// not given. Returns whether it was saved.
Future<bool> showEditVendorAdjustment(
  BuildContext context, {
  required String id,
  VendorAdjustmentRecord? record,
  Future<bool> Function(VendorAdjustmentDraft draft)? onSave,
}) async {
  final repository = context.read<VendorAdjustmentRepository>();
  var draftRecord = record;
  if (draftRecord == null) {
    try {
      draftRecord = await repository.fetchRecord(id);
    } catch (e) {
      CustomToast.showToast(
        erpErrorText(e, 'Failed to load the vendor adjustment'),
        type: ToastType.error,
      );
      return false;
    }
  }
  if (!context.mounted) return false;
  var saved = false;
  await showErpSheet<void>(
    context,
    VendorAdjustmentFormModal(
      repository: repository,
      companyId: draftRecord.companyId,
      record: draftRecord,
      onSave: (draft) async {
        if (onSave != null) {
          saved = await onSave(draft);
          return saved;
        }
        try {
          await repository.update(id, draft);
          CustomToast.showToast(
            'Vendor Adjustment updated.',
            type: ToastType.success,
          );
          saved = true;
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to update the vendor adjustment'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return saved;
}

/// What an adjustment's reason sheet is asked for.
enum AdjustmentReasonKind { reject, cancel, reverse }

/// Asks why an adjustment is turned down, cancelled or reversed, and for the
/// date of a reversal.
class AdjustmentReasonModal extends StatefulWidget {
  final AdjustmentReasonKind kind;
  final String adjustmentNo;

  /// Called with the reason and, for a reversal, its date. Whether it worked.
  final Future<bool> Function(String reason, String date) onSave;

  const AdjustmentReasonModal({
    super.key,
    required this.kind,
    required this.adjustmentNo,
    required this.onSave,
  });

  @override
  State<AdjustmentReasonModal> createState() => _AdjustmentReasonModalState();
}

class _AdjustmentReasonModalState extends State<AdjustmentReasonModal> {
  final _reason = TextEditingController();
  String _date = erpApiDate(DateTime.now());

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<bool> _submit() {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      CustomToast.showToast('Reason is required.', type: ToastType.warning);
      return Future.value(false);
    }
    if (widget.kind == AdjustmentReasonKind.reverse && _date.isEmpty) {
      CustomToast.showToast(
        'Reversal Date is required.',
        type: ToastType.warning,
      );
      return Future.value(false);
    }
    return widget.onSave(reason, _date);
  }

  @override
  Widget build(BuildContext context) {
    final no = widget.adjustmentNo;
    final (title, label, hint, icon, submit, note) = switch (widget.kind) {
      AdjustmentReasonKind.reject => (
        'Reject $no',
        'Rejection Reason',
        'Explain why this adjustment is being rejected…',
        Icons.block_rounded,
        'Reject Adjustment',
        'Rejecting stops it: it cannot be approved or posted afterwards.',
      ),
      AdjustmentReasonKind.cancel => (
        'Cancel $no',
        'Cancellation Reason',
        'Enter reason for cancelling…',
        Icons.cancel_outlined,
        'Cancel Adjustment',
        null,
      ),
      AdjustmentReasonKind.reverse => (
        'Reverse $no',
        'Reversal Reason',
        'Explain why this adjustment is being reversed…',
        Icons.undo_rounded,
        'Reverse Adjustment',
        'Posts a mirror voucher and puts the amounts back on the bills and '
            'credits.',
      ),
    };
    return ErpFormSheet(
      icon: icon,
      title: title,
      submitLabel: submit,
      onSubmit: _submit,
      children: [
        if (note != null) Text(note, style: const TextStyle(fontSize: 12)),
        if (widget.kind == AdjustmentReasonKind.reverse)
          ErpDateField(
            label: 'Reversal Date',
            isRequired: true,
            value: _date.isEmpty ? null : _date,
            onChanged: (v) => setState(() => _date = v ?? ''),
          ),
        CustomTextFormField(
          label: label,
          hint: hint,
          controller: _reason,
          isRequired: true,
          minLines: 3,
          maxLines: 5,
        ),
      ],
    );
  }
}
