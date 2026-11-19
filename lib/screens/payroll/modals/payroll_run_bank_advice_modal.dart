import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/payroll/payroll_run_models.dart';
import '../../../providers/payrollProviders/bank_advice_generate_provider.dart';
import '../../../repositories/payrollRepositories/bank_advice_repository.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../utils/payroll_disbursement_utils.dart';
import '../utils/payroll_disbursement_widgets.dart';
import '../utils/payroll_run_widgets.dart';
import '../utils/tax_utils.dart' show TaxDateField;
import 'payroll_run_modals.dart';

/// Generate Bank Advice: raise a salary letter for part of a payroll run.
///
/// The employees are the server's candidates, ticked per employee and grouped
/// by location. **The bank block is derived, then editable:** picking the ERP
/// account fills in the bank, branch, city and the account to debit — except
/// the short code, which feeds the reference-number pattern and is never
/// overwritten. Pops the raised [BankAdviceGenerated] (or nothing when it was
/// cancelled).
///
/// Raised from a disbursement batch it is handed the batch ([initialSelection])
/// and any part-payments ([amounts]) to advise, and offers "Issue now" so the
/// letter can be paid against straight away.
class PayrollRunBankAdviceModal extends StatefulWidget {
  final int runId;
  final int? companyId;

  /// Employee codes to open ticked — the disburse form's batch.
  final Set<String>? initialSelection;

  /// `{employeeCode: '12500.00'}` — advised instead of the whole balance.
  final Map<String, String> amounts;

  /// Offer "Issue now".
  final bool offerIssue;

  const PayrollRunBankAdviceModal({
    super.key,
    required this.runId,
    required this.companyId,
    this.initialSelection,
    this.amounts = const {},
    this.offerIssue = false,
  });

  @override
  State<PayrollRunBankAdviceModal> createState() =>
      _PayrollRunBankAdviceModalState();
}

class _PayrollRunBankAdviceModalState extends State<PayrollRunBankAdviceModal> {
  late final BankAdviceGenerateProvider _provider;
  final _search = TextEditingController();
  final _accountSearch = TextEditingController();
  final _bankName = TextEditingController();
  final _bankShort = TextEditingController();
  final _branchName = TextEditingController();
  final _branchCity = TextEditingController();
  final _recipient = TextEditingController(text: 'The Manager');
  final _accountNo = TextEditingController();
  final _signatoryName = TextEditingController();
  final _signatoryDesignation = TextEditingController(
    text: 'Managing Director',
  );
  final _purpose = TextEditingController(text: 'Salary');
  final _referenceNo = TextEditingController();
  final _notes = TextEditingController();

  String? _accountId;
  int? _layoutId;
  DateTime? _adviceDate;

  @override
  void initState() {
    super.initState();
    _provider = BankAdviceGenerateProvider(
      repository: context.read<BankAdviceRepository>(),
      runId: widget.runId,
      companyId: widget.companyId,
      initialSelection: widget.initialSelection,
      amounts: widget.amounts,
      offerIssue: widget.offerIssue,
    );
    _provider.load().then((_) {
      if (!mounted) return;
      setState(() => _layoutId = _provider.defaultLayoutId);
      // The preselect must not overwrite anything already typed.
      final preferred = _provider.defaultAccount;
      if (preferred != null) _applyAccount(preferred, overwrite: false);
    });
  }

  @override
  void dispose() {
    _provider.dispose();
    for (final c in [
      _search,
      _accountSearch,
      _bankName,
      _bankShort,
      _branchName,
      _branchCity,
      _recipient,
      _accountNo,
      _signatoryName,
      _signatoryDesignation,
      _purpose,
      _referenceNo,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyAccount(BankAdviceAccount account, {required bool overwrite}) {
    void fill(TextEditingController controller, String value) {
      if (value.isEmpty) return;
      if (overwrite || controller.text.isEmpty) controller.text = value;
    }

    setState(() {
      _accountId = account.id;
      fill(_bankName, account.bankName);
      fill(_branchName, account.branchName);
      fill(_branchCity, account.branchCity);
      fill(_accountNo, account.accountNumber);
    });
  }

  Future<void> _submit() async {
    final advice = await _provider.generate({
      'bank_name': _bankName.text.trim(),
      'bank_short': _bankShort.text.trim(),
      'branch_name': _branchName.text.trim(),
      'branch_city': _branchCity.text.trim(),
      'recipient_designation': _recipient.text.trim(),
      'company_account_no': _accountNo.text.trim(),
      'erp_bank_account_id': _accountId ?? '',
      'signatory_name': _signatoryName.text.trim(),
      'signatory_designation': _signatoryDesignation.text.trim(),
      'purpose': _purpose.text.trim(),
      'advice_date': _adviceDate == null ? '' : payrollApiDate(_adviceDate!),
      'reference_no': _referenceNo.text.trim(),
      'notes': _notes.text.trim(),
      if (_layoutId != null) 'template_id': _layoutId,
    });
    if (advice != null && mounted) Navigator.pop(context, advice);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        final theme = Theme.of(context);
        final account = _provider.defaultAccount;
        return PayrollRunSheet(
          icon: Icons.mail_outline_rounded,
          title: 'Generate Bank Advice',
          children: [
            if (!_provider.canGenerate) ...[
              PayrollNote(
                icon: Icons.warning_amber_rounded,
                color: Colors.orange,
                text: _provider.refusal,
              ),
              const SizedBox(height: 12),
            ],
            EntityFilterDropdown<BankAdviceAccount>(
              label: 'ERP Bank Account',
              icon: Icons.account_balance_outlined,
              defaultValue: _provider.accounts.isEmpty
                  ? 'No bank account is tagged to a ledger account'
                  : 'The account this salary is paid from',
              enabled: _provider.accounts.isNotEmpty,
              items: _provider.accounts,
              displayText: (a) => a.label,
              idOf: (a) => a.id,
              selectedId: _accountId,
              searchController: _accountSearch,
              filterLocally: true,
              onChanged: (id) {
                if (id == null) {
                  setState(() => _accountId = null);
                  return;
                }
                for (final a in _provider.accounts) {
                  if (a.id == id) _applyAccount(a, overwrite: true);
                }
              },
            ),
            Text(
              'Fills in the bank block below. Every field stays editable.',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 16),
            EntityFilterDropdown<BankAdviceLayoutOption>(
              label: 'Layout',
              icon: Icons.article_outlined,
              defaultValue: 'Company default',
              items: _provider.layouts,
              displayText: (l) => l.label,
              idOf: (l) => l.id,
              selectedId: _layoutId,
              onChanged: (id) => setState(() => _layoutId = id as int?),
            ),
            const SizedBox(height: 16),
            _employees(theme),
            const SizedBox(height: 16),
            CustomTextFormField(
              isRequired: true,
              controller: _bankName,
              label: 'Bank Name',
              hint: 'e.g. Trust Bank Ltd',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _bankShort,
              label: 'Bank Short Code',
              hint: account != null && account.bankShort.isNotEmpty
                  ? 'Derived from the name if blank — ERP has '
                        '${account.bankShort}'
                  : 'Derived from the name if blank — e.g. TBL',
            ),
            Text(
              'Used by the reference number pattern, so it is never '
              'overwritten by the account picker.',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _branchName,
              label: 'Branch',
              hint: 'e.g. Gulshan Corporate Branch',
            ),
            const SizedBox(height: 16),
            CustomTextFormField(controller: _branchCity, label: 'City'),
            const SizedBox(height: 16),
            CustomTextFormField(controller: _recipient, label: 'Addressed To'),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _accountNo,
              label: 'Account to Debit',
              hint: 'The company account the salary leaves',
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _signatoryName,
              label: 'Signed By',
              hint: 'The authorised signatory on the mandate',
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _signatoryDesignation,
              label: 'Signatory Designation',
            ),
            const SizedBox(height: 16),
            TaxDateField(
              label: 'Advice Date',
              value: _adviceDate,
              onChanged: (d) => setState(() => _adviceDate = d),
            ),
            Text(
              "Blank uses the pay period's last date.",
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 16),
            CustomTextFormField(controller: _purpose, label: 'Purpose'),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _referenceNo,
              label: 'Reference No',
              hint: 'Auto from your pattern',
            ),
            const SizedBox(height: 16),
            CustomTextFormField(
              controller: _notes,
              label: 'Internal Notes',
              hint: 'Not printed on the letter.',
              minLines: 2,
              maxLines: 4,
            ),
            if (widget.offerIssue) ...[
              const SizedBox(height: 8),
              PayrollSwitchRow(
                label: 'Issue now',
                value: _provider.issueNow,
                onChanged: _provider.setIssueNow,
              ),
              Text(
                _provider.issueNow
                    ? 'Marks the letter as handed to the bank and freezes its '
                          'figures.'
                    : 'Saved as a draft. It is issued automatically when you '
                          'disburse against it.',
                style: theme.textTheme.labelLarge,
              ),
            ],
            const SizedBox(height: 20),
            PayrollSubmitButton(
              label: 'Generate Advice',
              icon: Icons.mail_outline_rounded,
              busy: _provider.isSubmitting,
              onPressed:
                  _provider.selectedCount == 0 ||
                      _bankName.text.trim().isEmpty ||
                      !_provider.canGenerate
                  ? null
                  : _submit,
            ),
          ],
        );
      },
    );
  }

  Widget _employees(ThemeData theme) {
    final visible = _provider.visible;
    final groups = _provider.byLocation;
    return PayrollRunSection(
      icon: Icons.groups_outlined,
      title: 'Employees this advice covers',
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          if (_provider.flaggedCount > 0)
            PayrollSwitchRow(
              label: 'Show flagged (${_provider.flaggedCount})',
              value: _provider.showFlagged,
              onChanged: _provider.setShowFlagged,
            ),
          CustomTextFormField(
            controller: _search,
            isDense: true,
            hint: 'Search by name or employee code',
            prefixIcon: const Icon(Icons.search_rounded, size: 18),
            maxLines: 1,
            onChanged: (v) => _provider.setSearch(v ?? ''),
          ),
          Row(
            children: [
              TextButton(
                onPressed: _provider.isLoading || visible.isEmpty
                    ? null
                    : _provider.deselectAllVisible,
                child: const Text('Deselect all'),
              ),
              TextButton(
                onPressed: _provider.isLoading || visible.isEmpty
                    ? null
                    : _provider.selectAllVisible,
                child: Text(
                  _provider.search.trim().isEmpty
                      ? 'Select all'
                      : 'Select all matching',
                ),
              ),
            ],
          ),
          if (_provider.isLoading)
            Row(
              spacing: 10,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                Text(
                  "Loading this run's employees…",
                  style: theme.textTheme.labelLarge,
                ),
              ],
            )
          else if (visible.isEmpty)
            Text(
              _provider.employees.isEmpty
                  ? 'This run has no calculated payroll records to advise.'
                  : 'Nobody matches that search.',
              style: theme.textTheme.labelLarge,
            ),
          if (!_provider.isLoading)
            for (final entry in groups.entries) ...[
              Divider(height: 1, color: theme.dividerColor),
              _location(theme, entry.key, entry.value),
            ],
          Divider(height: 1, color: theme.dividerColor),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_provider.selectedCount} of ${_provider.selectableCount} '
                  'employees selected',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                payrollMoney(_provider.selectedTotal),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _location(
    ThemeData theme,
    int? locationId,
    List<BankAdviceCandidate> rows,
  ) {
    final open = _provider.isExpanded(locationId);
    final name = rows.first.locationName.isEmpty
        ? 'Unassigned'
        : rows.first.locationName;
    final tickable = _provider.tickableIn(rows);
    return Column(
      children: [
        Row(
          children: [
            Checkbox(
              tristate: true,
              value: _provider.locationState(rows),
              onChanged: tickable == 0
                  ? null
                  : (_) => _provider.toggleLocation(rows),
            ),
            Expanded(
              child: InkWell(
                onTap: () => _provider.toggleExpanded(locationId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            open
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_right_rounded,
                            size: 18,
                          ),
                          Expanded(
                            child: Text(
                              name,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${_provider.tickedIn(rows)} of $tickable selected',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Text(
              payrollMoney(_provider.selectableTotalOf(locationId)),
              style: theme.textTheme.labelLarge,
            ),
          ],
        ),
        if (open)
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: [
                  Checkbox(
                    value: _provider.isSelected(row.employeeId),
                    onChanged: row.isBlocked
                        ? null
                        : (_) => _provider.toggleEmployee(row),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          '${row.name} (${row.employeeId})',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: row.isBlocked ? theme.hintColor : null,
                          ),
                        ),
                        if (row.flagLabels.isNotEmpty ||
                            _provider.isPartLine(row))
                          Wrap(
                            spacing: 4,
                            runSpacing: 2,
                            children: [
                              for (final label in row.flagLabels)
                                GenericChip(
                                  label: label,
                                  color: row.isBlocked
                                      ? Colors.blueGrey
                                      : Colors.orange.shade800,
                                  fontSize:
                                      theme.textTheme.labelMedium?.fontSize,
                                ),
                              if (_provider.isPartLine(row))
                                GenericChip(
                                  label: 'Part-payment',
                                  color: Colors.blue,
                                  fontSize:
                                      theme.textTheme.labelMedium?.fontSize,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        payrollMoney(
                          _provider.isPartLine(row)
                              ? _provider.amountFor(row)
                              : row.netSalary,
                        ),
                        style: theme.textTheme.labelLarge,
                      ),
                      if (_provider.isPartLine(row))
                        Text(
                          'of ${payrollMoney(row.netSalary)}',
                          style: theme.textTheme.labelMedium,
                        ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
