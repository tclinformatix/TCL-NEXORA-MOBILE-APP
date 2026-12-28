import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/procurementManagement/vendor_bill_models.dart';
import '../../../providers/common/erp_feature_provider.dart';
import '../../../repositories/procurementManagementRepositories/vendor_bill_repository.dart';
import '../../../widgets/erp/erp_date_field.dart';
import '../../../widgets/erp/erp_widgets.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import 'vendor_bill_form_modals.dart';

export 'vendor_bill_form_modals.dart' show CreateVendorBillModal;

/// Shows the form for a new bill and makes what it sends. Returns what the
/// server made, or null when nothing was made.
Future<VendorBillCreated?> showCreateVendorBill(
  BuildContext context, {
  required String companyId,
}) async {
  final repository = context.read<VendorBillRepository>();
  VendorBillCreated? created;
  await showErpSheet<void>(
    context,
    CreateVendorBillModal(
      repository: repository,
      companyId: companyId,
      onSave: (draft) async {
        try {
          created = await repository.create(draft);
          CustomToast.showToast('Vendor Bill created', type: ToastType.success);
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to create the vendor bill'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return created;
}

/// Shows the form for changing a draft. [onSave] sends what changed and says
/// whether it worked (the details page does it through its provider, which
/// reloads); without one the form sends it itself. Returns whether the draft
/// was saved.
Future<bool> showEditVendorBill(
  BuildContext context, {
  required String billId,
  VendorBillRecord? record,
  Future<bool> Function(Map<String, dynamic> body)? onSave,
}) async {
  final repository = context.read<VendorBillRepository>();
  var saved = false;
  await showErpSheet<void>(
    context,
    EditVendorBillModal(
      repository: repository,
      billId: billId,
      record: record,
      onSave: (body) async {
        if (onSave != null) {
          saved = await onSave(body);
          return saved;
        }
        try {
          await repository.update(billId, body);
          CustomToast.showToast('Vendor Bill updated', type: ToastType.success);
          saved = true;
          return true;
        } catch (e) {
          CustomToast.showToast(
            erpErrorText(e, 'Failed to update the vendor bill'),
            type: ToastType.error,
          );
          return false;
        }
      },
    ),
  );
  return saved;
}

/// Sends a draft for approval, saying so either way. Whether it worked.
Future<bool> submitVendorBill(BuildContext context, String id) async {
  final repository = context.read<VendorBillRepository>();
  try {
    await repository.submit(id);
    CustomToast.showToast(
      'Vendor Bill submitted for approval.',
      type: ToastType.success,
    );
    return true;
  } catch (e) {
    CustomToast.showToast(
      erpErrorText(e, 'Failed to submit the vendor bill for approval'),
      type: ToastType.error,
    );
    return false;
  }
}

/// What a bill's reason sheet is asked for.
enum BillReasonKind { reject, reverse, hold }

/// Asks why a bill is turned down, reversed or held, and for the date of a
/// reversal.
class BillReasonModal extends StatefulWidget {
  final BillReasonKind kind;
  final String billNo;

  /// Called with the reason and, for a reversal, its date. Whether it worked.
  final Future<bool> Function(String reason, String date) onSave;

  const BillReasonModal({
    super.key,
    required this.kind,
    required this.billNo,
    required this.onSave,
  });

  @override
  State<BillReasonModal> createState() => _BillReasonModalState();
}

class _BillReasonModalState extends State<BillReasonModal> {
  final _reason = TextEditingController();
  String _date = erpApiDate(DateTime.now());

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _needsReason => widget.kind != BillReasonKind.reverse;

  Future<bool> _submit() {
    final reason = _reason.text.trim();
    if (_needsReason && reason.isEmpty) {
      CustomToast.showToast(
        widget.kind == BillReasonKind.hold
            ? 'A reason is required to hold a bill.'
            : 'rejection_reason is required.',
        type: ToastType.warning,
      );
      return Future.value(false);
    }
    if (widget.kind == BillReasonKind.reverse && _date.isEmpty) {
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
    final (title, label, hint, icon, submit) = switch (widget.kind) {
      BillReasonKind.reject => (
        'Reject ${widget.billNo}',
        'Rejection Reason',
        'Why is this bill being rejected?',
        Icons.block_rounded,
        'Reject Bill',
      ),
      BillReasonKind.reverse => (
        'Reverse ${widget.billNo}',
        'Reversal Reason',
        'Optional reason for reversing this vendor bill…',
        Icons.undo_rounded,
        'Reverse Bill',
      ),
      BillReasonKind.hold => (
        'Hold Payment of ${widget.billNo}',
        'Reason To Hold',
        'Disputed delivery, missing credit note…',
        Icons.pause_circle_outline_rounded,
        'Hold Payment',
      ),
    };
    return ErpFormSheet(
      icon: icon,
      title: title,
      submitLabel: submit,
      onSubmit: _submit,
      children: [
        if (widget.kind == BillReasonKind.reverse) ...[
          const Text(
            'Posts a mirror entry and unwinds the AP booking.',
            style: TextStyle(fontSize: 12),
          ),
          ErpDateField(
            label: 'Reversal Date',
            isRequired: true,
            value: _date.isEmpty ? null : _date,
            onChanged: (v) => setState(() => _date = v ?? ''),
          ),
        ],
        CustomTextFormField(
          label: label,
          hint: hint,
          controller: _reason,
          isRequired: _needsReason,
          minLines: 3,
          maxLines: 5,
        ),
      ],
    );
  }
}
