import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';

import '../../../models/payroll/payroll_disbursement_models.dart';
import '../../../models/payroll/payroll_run_models.dart'
    show BankAdviceGenerated;
import '../../../providers/payrollProviders/payroll_disbursement_details_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/payroll_batch_controller.dart';
import '../utils/payroll_disbursement_utils.dart';
import 'payroll_disbursement_pay_steps.dart';
import 'payroll_run_bank_advice_modal.dart';

/// Disburse a payroll run, or part of one.
///
/// Five steps, in the order the decisions actually get made — **Employees**
/// (who, filtered by location, because that is how a batch is usually decided:
/// "pay Head Office today, the sites on Thursday"; a held salary is shown but
/// cannot be ticked; or the batch can be a bank advice), **Amounts** (all or
/// part of what each is owed), **Payment** (date, method and the account behind
/// it), **Exceptions** (the few paid differently) and **Review** (totals, then
/// confirm). Exceptions disappears when the company turned overrides off, and
/// Amounts for a batch paid against an advice, which pays what the letter said.
///
/// Opened by the run page with the whole run (it builds the batch from
/// everybody, not from the page that was on screen) and, optionally, the people
/// already ticked there. Closes with the [PayrollDisburseResult] when the
/// server accepted the batch; a refusal keeps the form open, because ERP's
/// message names the account to set or the employee missing a cost centre and
/// nothing was changed. All the arithmetic lives in [PayrollBatchController].
class PayrollDisbursementPayModal extends StatefulWidget {
  final int companyId;
  final List<PayrollDisbursementRecord> roster;
  final Set<String>? initialSelection;
  final int? initialAdviceId;

  /// The batch is pinned to [initialAdviceId] (the advice tab's own button).
  final bool lockAdvice;

  const PayrollDisbursementPayModal({
    super.key,
    required this.companyId,
    required this.roster,
    this.initialSelection,
    this.initialAdviceId,
    this.lockAdvice = false,
  });

  @override
  State<PayrollDisbursementPayModal> createState() =>
      _PayrollDisbursementPayModalState();
}

class _PayrollDisbursementPayModalState
    extends State<PayrollDisbursementPayModal> {
  late final PayrollBatchController _c;
  final _search = TextEditingController();
  final _locationSearch = TextEditingController();
  final _adviceSearch = TextEditingController();
  final _percent = TextEditingController();
  final _fixed = TextEditingController();

  @override
  void initState() {
    super.initState();
    final provider = context.read<PayrollDisbursementDetailsProvider>();
    _c = PayrollBatchController(
      companyId: widget.companyId,
      roster: widget.roster,
      payableAdvices: provider.attachableAdvices,
      settings: provider.settings,
      initialSelection: widget.initialSelection,
      initialAdviceId: widget.initialAdviceId,
    );
    // Lists loaded for a previous batch are not this batch's (silent: this is
    // the build phase, and each dropdown loads its list when it opens).
    provider.resetErpPickers();
    final adviceId = widget.initialAdviceId;
    if (adviceId != null) _loadAdvice(adviceId);
  }

  @override
  void dispose() {
    _c.dispose();
    _search.dispose();
    _locationSearch.dispose();
    _adviceSearch.dispose();
    _percent.dispose();
    _fixed.dispose();
    super.dispose();
  }

  /// The list endpoint carries no lines on purpose (a year of letters would be
  /// thousands of rows), so who the bank was told to pay is only on the detail.
  Future<void> _loadAdvice(int id) async {
    _c.setAdviceLoading(true);
    final lines = await context
        .read<PayrollDisbursementDetailsProvider>()
        .loadAdviceLines(id);
    if (!mounted || _c.adviceId != id) return;
    if (lines == null) {
      _c.setAdviceLoading(false);
    } else {
      _c.setAdviceLines(lines);
    }
  }

  void _pickAdvice(int? id) {
    _c.setAdvice(id);
    if (id != null) _loadAdvice(id);
  }

  /// Ties the batch to a letter (picked on either step) and reads its lines.
  void _attachAdvice(PayrollBankAdvice advice) {
    _c.attachAdvice(advice);
    _loadAdvice(advice.id);
  }

  void _changeSource(PayrollBatchSource mode) {
    _c.setSourceMode(mode);
    if (mode == PayrollBatchSource.advice) {
      final first = _c.payableAdvices.firstOrNull;
      if (first != null && _c.adviceId == null) _pickAdvice(first.id);
    }
  }

  /// Raises a letter from this very batch — the people ticked, and any
  /// part-payments typed — then attaches it. The pay form stays underneath, so
  /// the batch the user built survives the round trip.
  Future<void> _createAdvice() async {
    final provider = context.read<PayrollDisbursementDetailsProvider>();
    final runId = provider.runId;
    if (runId == null) return;
    final raised = await showAppSheet<BankAdviceGenerated>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (_) => PayrollRunBankAdviceModal(
        runId: runId,
        companyId: widget.companyId,
        initialSelection: {for (final row in _c.selected) row.employeeId},
        amounts: _c.partAmountsForAdvice,
        offerIssue: true,
      ),
    );
    if (raised == null || !mounted) return;
    // The new letter has to be in the list before it can be attached.
    await provider.fetchAdvices(silent: true);
    if (!mounted) return;
    _c.setPayableAdvices(provider.attachableAdvices);
    final created = _c.payableAdvices
        .where((a) => a.id == raised.id)
        .firstOrNull;
    if (created != null) _attachAdvice(created);
  }

  Future<List<PayrollChequeLeaf>> _loadLeaves(String chequeBookId) =>
      context.read<PayrollDisbursementDetailsProvider>().loadChequeLeaves(
        companyId: widget.companyId,
        chequeBookId: chequeBookId,
      );

  Future<void> _submit() async {
    if (!_c.isLastStep) {
      _c.next();
      return;
    }
    if (_c.blockingReason != null) return;
    final result = await context
        .read<PayrollDisbursementDetailsProvider>()
        .disburse(_c.buildPayload());
    if (!mounted || result == null) return;
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PayrollDisbursementDetailsProvider>();
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            return Column(
              children: [
                _header(context),
                _stepRail(context),
                Expanded(
                  child: CustomScrollView(
                    key: ValueKey(_c.step),
                    slivers: _slivers(context, provider),
                  ),
                ),
                const Divider(height: 16),
                Row(
                  spacing: 12,
                  children: [
                    if (_c.stepIndex > 0)
                      OutlinedButton.icon(
                        onPressed: provider.disbursing ? null : _c.back,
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
                        onPressed: _canSubmit(provider) ? _submit : null,
                        style: _c.isLastStep
                            ? ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                              )
                            : null,
                        icon: provider.disbursing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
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
                          provider.disbursing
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

  bool _canSubmit(PayrollDisbursementDetailsProvider provider) {
    if (provider.disbursing) return false;
    if (_c.isLastStep) return _c.blockingReason == null;
    return _c.canContinue;
  }

  Widget _header(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Disburse Payroll',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            tooltip: 'Close',
          ),
        ],
      ),
    );
  }

  Widget _stepRail(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                for (final (i, step) in _c.steps.indexed)
                  ChoiceChip(
                    avatar: Icon(step.icon, size: 16),
                    label: Text(step.label),
                    selected: i == _c.stepIndex,
                    showCheckmark: false,
                    // Backwards only; see PayrollBatchController.goBackTo.
                    onSelected: i < _c.stepIndex ? (_) => _c.goBackTo(i) : null,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${_c.selected.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(text: ' selected · '),
                TextSpan(
                  text: payrollMoney(_c.selectedTotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  List<Widget> _slivers(
    BuildContext context,
    PayrollDisbursementDetailsProvider provider,
  ) {
    switch (_c.step) {
      case PayrollBatchStep.employees:
        return _employeesSlivers(context);
      case PayrollBatchStep.amounts:
        return _amountsSlivers(context);
      case PayrollBatchStep.payment:
        return [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            sliver: SliverToBoxAdapter(
              child: PayrollPaymentStep(
                controller: _c,
                pickers: provider,
                companyId: widget.companyId,
                loadLeaves: _loadLeaves,
                lockAdvice: widget.lockAdvice,
                onAttachAdvice: _attachAdvice,
                onDetachAdvice: _c.detachAdvice,
                // Only for a batch of chosen people — a letter already is the
                // batch — and only for somebody who may raise one.
                onCreateAdvice:
                    provider.canCreateAdvice &&
                        !widget.lockAdvice &&
                        _c.sourceMode == PayrollBatchSource.select
                    ? _createAdvice
                    : null,
              ),
            ),
          ),
        ];
      case PayrollBatchStep.exceptions:
        return [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            sliver: SliverToBoxAdapter(
              child: PayrollExceptionsStep(
                controller: _c,
                pickers: provider,
                companyId: widget.companyId,
                loadLeaves: _loadLeaves,
              ),
            ),
          ),
        ];
      case PayrollBatchStep.review:
        final people = _c.selected;
        return [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8),
            sliver: SliverToBoxAdapter(
              child: PayrollReviewSummary(controller: _c),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 16),
            sliver: SliverList.separated(
              itemCount: people.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) =>
                  PayrollReviewRow(controller: _c, row: people[index]),
            ),
          ),
        ];
    }
  }

  // ── Step 1: Employees ─────────────────────────────────────────────────────

  List<Widget> _employeesSlivers(BuildContext context) {
    final theme = Theme.of(context);
    final listed = _c.listed;
    final counts = _c.listCounts;
    final onHold = _c.rows.where((r) => r.onHold).length;
    final locations = _c.locations;

    return [
      SliverToBoxAdapter(child: _sourceCard(context)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: CustomTextFormField(
            controller: _search,
            hint: 'Search by name or employee ID...',
            isDense: true,
            prefixIcon: const Icon(Icons.search_rounded),
            suffix: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: () {
                      _search.clear();
                      _c.setSearch('');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            onChanged: (v) => _c.setSearch(v ?? ''),
            maxLines: 1,
          ),
        ),
      ),
      if (locations.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: EntityFilterDropdown<MapEntry<String, int>>(
              isDense: true,
              label: 'Location',
              icon: Icons.place_outlined,
              defaultValue: 'All locations',
              items: locations,
              displayText: (e) => '${e.key} (${e.value})',
              idOf: (e) => e.key,
              selectedId: _c.locationFilter.isEmpty ? null : _c.locationFilter,
              searchController: _locationSearch,
              filterLocally: true,
              onChanged: (id) {
                _c.setLocationFilter((id as String?) ?? '');
                _locationSearch.clear();
              },
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _c.visiblePayable.isEmpty
                    ? null
                    : () => _c.toggleVisible(false),
                icon: const Icon(Icons.deselect_rounded, size: 18),
                label: const Text('Deselect all'),
              ),
              TextButton.icon(
                onPressed: _c.visiblePayable.isEmpty
                    ? null
                    : () => _c.toggleVisible(true),
                icon: const Icon(Icons.select_all_rounded, size: 18),
                label: const Text('Select all unpaid'),
              ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Text(
          '${_c.visible.length} shown · ${_c.payable.length} payable of '
          '${_c.rows.length}${onHold > 0 ? ' · $onHold on hold' : ''}',
          style: theme.textTheme.labelLarge,
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (view, label) in const [
                (PayrollBatchListView.selected, 'Selected'),
                (PayrollBatchListView.available, 'Not selected'),
                (PayrollBatchListView.all, 'Everyone'),
              ])
                ChoiceChip(
                  label: Text('$label (${counts[view] ?? 0})'),
                  selected: _c.listView == view,
                  onSelected: (_) => _c.setListView(view),
                ),
            ],
          ),
        ),
      ),
      if (listed.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              switch (_c.listView) {
                PayrollBatchListView.selected =>
                  'Nobody is selected yet — pick people from "Not selected".',
                PayrollBatchListView.available =>
                  'Everyone who can be paid is already selected.',
                PayrollBatchListView.all => 'No employees match this filter.',
              },
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: listed.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) => _EmployeeRow(
            row: listed[index],
            selected: _c.selectedIds.contains(listed[index].employeeId),
            onTap: () => _c.toggle(listed[index]),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 16)),
    ];
  }

  Widget _sourceCard(BuildContext context) {
    final theme = Theme.of(context);
    final advice = _c.sourceMode == PayrollBatchSource.advice;
    final hasAdvices = _c.payableAdvices.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            'BATCH SOURCE',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Choose employees'),
                selected: !advice,
                onSelected: widget.lockAdvice
                    ? null
                    : (_) => _changeSource(PayrollBatchSource.select),
              ),
              // Disabled rather than hidden when no letter has been issued: a
              // control that is simply absent teaches nobody why.
              ChoiceChip(
                label: const Text('From a bank advice'),
                selected: advice,
                onSelected: hasAdvices
                    ? (_) => _changeSource(PayrollBatchSource.advice)
                    : null,
              ),
            ],
          ),
          if (advice)
            EntityFilterDropdown<PayrollBankAdvice>(
              isDense: true,
              label: 'Bank Advice',
              icon: Icons.description_outlined,
              defaultValue: 'Pick the letter this batch pays',
              enabled: !widget.lockAdvice,
              searchController: _adviceSearch,
              filterLocally: true,
              items: _c.payableAdvices,
              displayText: (a) => a.optionLabel(payrollMoney),
              idOf: (a) => a.id,
              selectedId: _c.adviceId,
              onChanged: (id) => _pickAdvice(id as int?),
            ),
          Text(
            advice
                ? 'The letter is the batch: the bank was instructed to pay '
                      'exactly these people, and the server refuses a batch '
                      'naming anybody else.'
                : hasAdvices
                ? 'Pays a free selection. To tie a batch to a letter, pick the '
                      'letter here first — that way the two can never disagree '
                      'about who was paid.'
                : 'Pays a free selection. No issued or draft advice letter '
                      'exists for this run.',
            style: theme.textTheme.labelLarge,
          ),
          if (advice && _c.adviceLoading)
            const LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }

  // ── Step 2: Amounts ───────────────────────────────────────────────────────

  List<Widget> _amountsSlivers(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _c.selected;
    final errors = _c.amountErrors;
    final partial = _c.partialRows;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Text(
            'Everyone is paid what they are still owed unless you enter less. '
            'A part-payment posts its own voucher now and leaves the rest owed '
            'for a later batch; the salary only counts as paid once the last '
            'part is.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: ShapeDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Row(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: CustomTextFormField(
                      controller: _percent,
                      label: '% of what is owed',
                      hint: '50',
                      isDense: true,
                      textInputType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () =>
                        _c.applyPercent(double.tryParse(_percent.text) ?? 0),
                    child: const Text('Apply'),
                  ),
                ],
              ),
              Row(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: CustomTextFormField(
                      controller: _fixed,
                      label: 'Fixed amount each',
                      hint: '10000',
                      isDense: true,
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () =>
                        _c.applyFixed(double.tryParse(_fixed.text) ?? 0),
                    child: const Text('Apply'),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _c.amounts.isEmpty ? null : _c.payEveryoneInFull,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Pay everyone in full'),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverList.builder(
        itemCount: selected.length,
        itemBuilder: (context, index) {
          final row = selected[index];
          return _AmountRow(
            controller: _c,
            row: row,
            error: errors[row.employeeId],
          );
        },
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  partial.isNotEmpty
                      ? '${partial.length} of ${selected.length} paid in part'
                      : 'Everyone paid in full',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              Text(
                'Paying ${payrollMoney(_c.selectedTotal)}',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// One person in the Employees list: tick box, who, where, what they are owed
/// and why they cannot be ticked, when they cannot.
class _EmployeeRow extends StatelessWidget {
  final PayrollDisbursementRecord row;
  final bool selected;
  final VoidCallback onTap;

  const _EmployeeRow({
    required this.row,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelLarge;
    final payable = row.isPayable;

    return InkWell(
      onTap: payable ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Checkbox(
              value: selected,
              onChanged: payable ? (_) => onTap() : null,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Opacity(
                opacity: payable ? 1 : 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      '${row.employeeId}  ${row.employeeFullName}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(row.locationName, style: labelStyle),
                    if (row.isPaid || row.onHold || row.isPartial)
                      OutlinedChip(
                        label: row.isPaid
                            ? (row.methodValue.isEmpty
                                  ? 'Paid'
                                  : 'Paid · ${payrollMethodLabel(row.methodValue)}')
                            : row.onHold
                            ? 'On hold'
                            : 'Part paid',
                        color: row.isPaid
                            ? Colors.green
                            : row.onHold
                            ? AppTheme.dangerColor
                            : Colors.orange,
                        fontSize: labelStyle?.fontSize,
                      ),
                  ],
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  payrollMoney(payrollOwed(row)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (row.amountPaid > 0 && !row.isPaid)
                  Text('of ${payrollMoney(row.netSalary)}', style: labelStyle),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// One selected person on the Amounts step: owed, a field for what to pay now,
/// and what would be left after. Owns its text field, and follows the
/// controller when a bulk action replaces every amount at once.
class _AmountRow extends StatefulWidget {
  final PayrollBatchController controller;
  final PayrollDisbursementRecord row;
  final String? error;

  const _AmountRow({
    required this.controller,
    required this.row,
    required this.error,
  });

  @override
  State<_AmountRow> createState() => _AmountRowState();
}

class _AmountRowState extends State<_AmountRow> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.amounts[widget.row.employeeId] ?? '',
  );
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _revision = widget.controller.amountsRevision;
  }

  @override
  void didUpdateWidget(covariant _AmountRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final revision = widget.controller.amountsRevision;
    if (revision != _revision) {
      _revision = revision;
      _text.text = widget.controller.amounts[widget.row.employeeId] ?? '';
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final row = widget.row;
    final theme = Theme.of(context);
    final owed = payrollOwed(row);
    final payNow = c.payAmountOf(row);
    final left = (owed - payNow).clamp(0, owed);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              '${row.employeeId}  ${row.employeeFullName}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Wrap(
              spacing: 20,
              runSpacing: 2,
              children: [
                Text(
                  'Net ${payrollMoney(row.netSalary)}',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Paid ${payrollMoney(row.amountPaid)}',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Owed ${payrollMoney(owed)}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Row(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CustomTextFormField(
                    controller: _text,
                    label: 'Pay now',
                    hint: payrollAmountText(owed),
                    isDense: true,
                    enabled: owed > 0,
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    onChanged: (v) => c.setAmount(row.employeeId, v ?? ''),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    'Left ${payrollMoney(left)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: left > 0.001 ? Colors.orange : null,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.error != null)
              Text(
                widget.error!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppTheme.dangerColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
