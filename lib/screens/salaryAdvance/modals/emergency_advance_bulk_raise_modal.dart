import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/api_exception.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/sections/payroll_breakdown_view.dart'
    show formatPayrollAmount;

/// Raises the salary advances of several emergency records at once — the bulk
/// form of the raise-advance sheet.
///
/// Each record opens on its requested amount within the most the employee can
/// take (unless the record was confirmed above it), and the advances are
/// approved as they are raised. Raising moves no money, so each record stands
/// alone: the ones the server refuses are listed with the reason and left as
/// they were. So the sheet stays open on the outcome, row by row.
class EmergencyAdvanceBulkRaiseModal extends StatefulWidget {
  final List<EmergencyAdvanceBulkRecord> records;

  /// Throws when nothing at all was raised.
  final Future<EmergencyAdvanceBulkRaiseResult> Function(
    List<({int id, double amount})> items,
    String remarks,
  )
  onRaise;

  const EmergencyAdvanceBulkRaiseModal({
    super.key,
    required this.records,
    required this.onRaise,
  });

  @override
  State<EmergencyAdvanceBulkRaiseModal> createState() =>
      _EmergencyAdvanceBulkRaiseModalState();
}

class _EmergencyAdvanceBulkRaiseModalState
    extends State<EmergencyAdvanceBulkRaiseModal> {
  static final _amountPattern = RegExp(r'^\d+(\.\d{1,2})?$');

  late final Map<int, TextEditingController> _amounts = {
    for (final record in widget.records)
      record.id: TextEditingController(text: _openingAmount(record))
        ..addListener(_rebuild),
  };
  final _remarks = TextEditingController();

  bool _submitting = false;
  String? _error;

  /// The outcome per record once the request has answered.
  Map<int, EmergencyAdvanceRaiseOutcome>? _outcomes;

  static String _openingAmount(EmergencyAdvanceBulkRecord record) {
    final max = record.maxAdvance;
    final amount = max == null ? record.amount : math.min(record.amount, max);
    return math.max(0.0, amount).toStringAsFixed(2);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    _remarks.dispose();
    super.dispose();
  }

  double _amountOf(EmergencyAdvanceBulkRecord record) =>
      double.tryParse(_amounts[record.id]!.text.trim()) ?? 0;

  String? _errorOf(EmergencyAdvanceBulkRecord record) {
    final raw = _amounts[record.id]!.text.trim();
    if (!_amountPattern.hasMatch(raw)) {
      return 'Enter an amount with up to 2 decimals.';
    }
    final amount = double.parse(raw);
    if (amount <= 0) return 'Must be more than zero.';
    final max = record.maxAdvance;
    if (max != null && amount > max + 0.001) {
      return 'Above the most this employee can take.';
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.onRaise([
        for (final record in widget.records)
          (id: record.id, amount: _amountOf(record)),
      ], _remarks.text.trim());
      if (!mounted) return;
      setState(() {
        _outcomes = {for (final row in result.results) row.id: row};
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error.message ??
            'Could not raise the advances. Nothing was raised.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Network error. Please check your connection and try again.';
      });
    }
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.request_quote_outlined,
              title: 'Raise Salary Advances',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(children: _children(context)),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _children(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outcomes = _outcomes;
    final count = widget.records.length;
    final valid = count > 0 && widget.records.every((r) => _errorOf(r) == null);
    final failures = outcomes == null
        ? 0
        : outcomes.values.where((o) => !o.ok).length;
    final total = widget.records.fold<double>(
      0,
      (sum, record) => sum + _amountOf(record),
    );

    return [
      Text(
        "Payroll for these periods is not approved, so each request goes out as "
        "a salary advance, repaid in full from its period's salary. Each one is "
        'approved as it is raised and is then ready to disburse.',
        style: textTheme.labelLarge,
      ),
      const SizedBox(height: 12),
      for (final record in widget.records) ...[
        _row(context, record, outcomes?[record.id]),
        const SizedBox(height: 8),
      ],
      if (outcomes == null) ...[
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Total ${formatPayrollAmount(total)}',
              textAlign: TextAlign.end,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        const SizedBox(height: 12),
        CustomTextFormField(
          controller: _remarks,
          label: 'Remarks (Optional)',
          hint:
              "Put on every advance raised; each record's own remarks are kept "
              'when left blank',
          maxLines: 2,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          OutlinedErrorCard(
            icon: Icons.error_outline_rounded,
            message: _error,
            isExpanded: true,
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: valid && !_submitting ? _submit : null,
          icon: _submitting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.request_quote_outlined),
          label: Text('Raise $count Approved Advance${count == 1 ? '' : 's'}'),
        ),
      ] else ...[
        const SizedBox(height: 4),
        OutlinedInfoCard(
          icon: failures > 0
              ? Icons.warning_amber_rounded
              : Icons.check_circle_outline_rounded,
          color: failures > 0 ? Colors.orange : Colors.green,
          isExpanded: true,
          message:
              '${count - failures} of $count raised and ready to disburse.'
              '${failures == 0 ? '' : ' $failures ${failures == 1 ? 'was' : 'were'} refused and left as ${failures == 1 ? 'it was' : 'they were'} — the reason is on each row.'}',
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ];
  }

  Widget _row(
    BuildContext context,
    EmergencyAdvanceBulkRecord record,
    EmergencyAdvanceRaiseOutcome? outcome,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final max = record.maxAdvance;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            record.employeeName,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(
            // One employee can have a request in several periods: the period
            // tells the rows apart.
            '${record.employeeId}  •  ${record.payPeriodName}',
            style: textTheme.labelLarge,
          ),
          Text(
            'Requested ${formatPayrollAmount(record.amount)}  •  '
            '${max == null
                ? record.overCapAcknowledged
                      ? 'Confirmed above limit'
                      : 'No limit given'
                : 'Most allowed ${formatPayrollAmount(max)}'}',
            style: textTheme.labelLarge,
          ),
          if (_outcomes == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: CustomTextFormField(
                isDense: true,
                controller: _amounts[record.id]!,
                label: 'Advance',
                errorText: _errorOf(record),
                textInputType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  InputFormatting.toDecimalPlaces(decimalPlaces: 2),
                ],
              ),
            )
          else
            Text(
              outcome == null
                  ? 'Not raised.'
                  : outcome.ok
                  ? 'Advance #${outcome.advanceId} raised for '
                        '${formatPayrollAmount(_amountOf(record))}'
                  : outcome.error ?? 'Not raised.',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: outcome?.ok == true
                    ? Colors.green
                    : AppTheme.dangerColor,
              ),
            ),
        ],
      ),
    );
  }
}
