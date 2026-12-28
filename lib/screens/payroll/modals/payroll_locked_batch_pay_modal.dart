import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_disbursement_settings_models.dart';
import '../../../repositories/payrollRepositories/payroll_disbursement_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../utils/payroll_batch_controller.dart';
import '../utils/payroll_disbursement_utils.dart';
import 'payroll_disbursement_amounts_step.dart';
import 'payroll_disbursement_pay_steps.dart';
import 'payroll_single_pay_modal.dart' show PayrollPayPickers;

/// The pay window for a batch **somebody else chose**: several salaries of one
/// run, ticked on another feature's list (emergency requests paid from
/// payroll). It is the run page's pay form without the Employees step —
/// Amounts, Payment, Exceptions (when the company allows them) and Review —
/// on the same controller and steps.
///
/// [onSubmit] gets `{payment_date, amounts, disbursement}`, with an amount for
/// **every** person: a server that fills a missing one from somewhere else
/// would pay a figure the Review step never showed. It answers whether the
/// batch went through; a refusal keeps the sheet open. Pops true.
///
/// A bank advice is not attached here (only its reference can be typed);
/// attaching stays on the run's pay form.
class PayrollLockedBatchPayModal extends StatefulWidget {
  final String title;
  final int companyId;

  /// Who is paid, with what each is still owed.
  final List<PayrollDisbursementRecord> records;

  /// `{employeeId: '12500.00'}` for those who start on less than they are owed.
  final Map<String, String> initialAmounts;

  /// The company's disbursement defaults; null opens on the form's own.
  final PayrollDisbursementSettingsModel? settings;
  final Future<bool> Function(Map<String, dynamic> payment) onSubmit;

  const PayrollLockedBatchPayModal({
    super.key,
    required this.title,
    required this.companyId,
    required this.records,
    required this.onSubmit,
    this.initialAmounts = const {},
    this.settings,
  });

  @override
  State<PayrollLockedBatchPayModal> createState() =>
      _PayrollLockedBatchPayModalState();
}

class _PayrollLockedBatchPayModalState
    extends State<PayrollLockedBatchPayModal> {
  late final _pickers = PayrollPayPickers(
    context.read<PayrollDisbursementRepository>(),
  );
  late final _c = PayrollBatchController(
    companyId: widget.companyId,
    roster: widget.records,
    settings: widget.settings,
    lockSelection: true,
    initialSelection: {for (final row in widget.records) row.employeeId},
    initialAmounts: widget.initialAmounts,
  );
  final _percent = TextEditingController();
  final _fixed = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _c.dispose();
    _pickers.dispose();
    _percent.dispose();
    _fixed.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_c.isLastStep) {
      _c.next();
      return;
    }
    if (_c.blockingReason != null) return;
    final payment = _c.buildPayload()
      ..remove('employee_ids')
      ..['amounts'] = {
        for (final row in _c.selected)
          row.employeeId: _c.payAmountOf(row).toStringAsFixed(2),
      };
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
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: Listenable.merge([_c, _pickers]),
          builder: (context, _) {
            final canSubmit =
                !_submitting &&
                (_c.isLastStep ? _c.blockingReason == null : _c.canContinue);
            return Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    key: ValueKey(_c.step),
                    slivers: [
                      ModalHeaderSliverAppBar(
                        icon: Icons.payments_outlined,
                        title: widget.title,
                        onClose: () => Navigator.pop(context),
                      ),
                      SliverToBoxAdapter(
                        child: PayrollBatchStepRail(controller: _c),
                      ),
                      ..._slivers(context),
                    ],
                  ),
                ),
                const Divider(height: 16),
                Row(
                  spacing: 12,
                  children: [
                    if (_c.stepIndex > 0)
                      OutlinedButton.icon(
                        onPressed: _submitting ? null : _c.back,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Back'),
                      ),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: canSubmit ? _submit : null,
                        style: _c.isLastStep
                            ? ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              )
                            : null,
                        icon: _submitting
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _c.isLastStep
                                    ? Icons.payments_outlined
                                    : Icons.arrow_forward_rounded,
                              ),
                        label: Text(
                          _submitting
                              ? 'Disbursing…'
                              : _c.isLastStep
                              ? 'Disburse ${payrollMoney(_c.selectedTotal)}'
                              : 'Continue',
                        ),
                      ),
                    ),
                  ],
                ),
                if (_c.isLastStep && _c.blockingReason != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      _c.blockingReason!,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _slivers(BuildContext context) {
    Widget padded(Widget child) => SliverPadding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      sliver: SliverToBoxAdapter(child: child),
    );
    Future<List<PayrollChequeLeaf>> loadLeaves(String chequeBookId) =>
        _pickers.repository.fetchErpChequeLeaves(
          companyId: widget.companyId,
          chequeBookId: chequeBookId,
        );

    switch (_c.step) {
      // Never offered: the batch is locked.
      case PayrollBatchStep.employees:
        return const [];
      case PayrollBatchStep.amounts:
        return payrollAmountsSlivers(
          context,
          controller: _c,
          percent: _percent,
          fixed: _fixed,
        );
      case PayrollBatchStep.payment:
        return [
          padded(
            PayrollPaymentStep(
              controller: _c,
              pickers: _pickers,
              companyId: widget.companyId,
              loadLeaves: loadLeaves,
              hideAdvice: true,
            ),
          ),
        ];
      case PayrollBatchStep.exceptions:
        return [
          padded(
            PayrollExceptionsStep(
              controller: _c,
              pickers: _pickers,
              companyId: widget.companyId,
              loadLeaves: loadLeaves,
            ),
          ),
        ];
      case PayrollBatchStep.review:
        final people = _c.selected;
        return [
          padded(PayrollReviewSummary(controller: _c)),
          SliverList.separated(
            itemCount: people.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) =>
                PayrollReviewRow(controller: _c, row: people[index]),
          ),
        ];
    }
  }
}
