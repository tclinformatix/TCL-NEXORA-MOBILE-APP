import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_erp_pickers_mixin.dart';
import '../../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/payroll_batch_controller.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import 'payroll_disbursement_pay_steps.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// The payment window for **one** salary and a fixed amount: when it is paid,
/// how and from which account. Used where something other than the disbursement
/// run page pays a salary — an emergency record paid from payroll, and an advance
/// converted to a salary payment (the web opens its disbursement window with
/// the one employee locked).
///
/// It reuses the pay form's controller and Payment step, starting from the
/// company's disbursement settings. [onSubmit] gets `{payment_date,
/// disbursement}` — the server fixes who is paid and how much — and answers
/// whether it went through: a refusal keeps the sheet open. Pops true.
///
/// A bank advice is not attached here; that stays on the run's pay form.
class PayrollSinglePayModal extends StatefulWidget {
  final String title;
  final int companyId;

  /// Who is paid; [PayrollDisbursementRecord.outstanding] is what will be paid.
  final PayrollDisbursementRecord record;

  /// Which salary it comes out of ("October 2026 · October run").
  final String periodLabel;
  final Future<bool> Function(Map<String, dynamic> payment) onSubmit;

  const PayrollSinglePayModal({
    super.key,
    required this.title,
    required this.companyId,
    required this.record,
    required this.periodLabel,
    required this.onSubmit,
  });

  @override
  State<PayrollSinglePayModal> createState() => _PayrollSinglePayModalState();
}

/// The account pickers of the sheet, through payroll's own ERP proxies.
class _PayPickers extends SafeChangeNotifier with SalaryAdvanceErpPickersMixin {
  final PayrollDisbursementRepository repository;

  _PayPickers(this.repository);

  bool _disposed = false;

  @override
  ErpDisbursementLookups get erpRepository => repository;

  @override
  void notifyListeners() {
    // A list can answer after the sheet was closed.
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _PayrollSinglePayModalState extends State<PayrollSinglePayModal> {
  late final _PayPickers _pickers = _PayPickers(
    context.read<PayrollDisbursementRepository>(),
  );
  PayrollBatchController? _c;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The company's defaults seed the form. Unreadable, it opens on its own
  /// defaults and the server still refuses what cannot be paid.
  Future<void> _load() async {
    PayrollDisbursementSettingsModel? settings;
    try {
      settings = await _pickers.repository.fetchSettings(
        companyId: widget.companyId,
      );
    } catch (_) {
      settings = null;
    }
    if (!mounted) return;
    setState(() {
      _c = PayrollBatchController(
        companyId: widget.companyId,
        roster: [widget.record],
        settings: settings,
        allowPartial: false,
        initialSelection: {widget.record.employeeId},
      );
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    _pickers.dispose();
    super.dispose();
  }

  /// Why it cannot be sent yet, worded for a form without steps.
  String? _problem(PayrollBatchController c) {
    if (c.needsChequeBook) {
      return 'Choose the cheque book the cheque is written from.';
    }
    final reason = c.blockingReason?.replaceFirst('Payment step: ', '');
    if (reason == null || reason.isEmpty) return reason;
    return '${reason[0].toUpperCase()}${reason.substring(1)}';
  }

  Future<void> _submit(PayrollBatchController c) async {
    // Who and how much are the server's to say.
    final payment = c.buildPayload()
      ..remove('employee_ids')
      ..remove('amounts');
    setState(() => _submitting = true);
    final paid = await widget.onSubmit(payment);
    if (!mounted) return;
    if (paid) {
      Navigator.pop(context, true);
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.payments_outlined,
              title: widget.title,
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverToBoxAdapter(
                child: c == null
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator.adaptive(),
                        ),
                      )
                    : ListenableBuilder(
                        listenable: Listenable.merge([c, _pickers]),
                        builder: (context, _) => _form(theme, c),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(ThemeData theme, PayrollBatchController c) {
    final record = widget.record;
    final problem = _problem(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              '${record.employeeFullName} (${record.employeeId})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(widget.periodLabel, style: theme.textTheme.labelLarge),
            TitleValueText(
              title: 'Pays:',
              value: payrollMoney(record.outstanding),
              style: theme.textTheme.bodySmall,
              valueStyle: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
          ],
        ),
        PayrollPaymentStep(
          controller: c,
          pickers: _pickers,
          companyId: widget.companyId,
          singlePayee: true,
          loadLeaves: (chequeBookId) =>
              _pickers.repository.fetchErpChequeLeaves(
                companyId: widget.companyId,
                chequeBookId: chequeBookId,
              ),
        ),
        const PayrollNote(
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
          text:
              'The payroll record is marked paid and the payment voucher is '
              'posted to accounting. Only a payroll reversal undoes it.',
        ),
        if (problem != null)
          Text(
            problem,
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppTheme.dangerColor,
            ),
          ),
        ElevatedButton.icon(
          onPressed: problem != null || _submitting ? null : () => _submit(c),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
          icon: _submitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.payments_outlined),
          label: Text('Pay ${payrollMoney(record.outstanding)}'),
        ),
      ],
    );
  }
}
