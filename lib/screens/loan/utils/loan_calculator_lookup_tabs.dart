import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/loan/loan_calculator_models.dart';
import '../../../models/loan/loan_management_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/loanProviders/loan_calculator_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart' show formatDate;
import '../modals/loan_form_modal.dart';
import 'loan_calculator_widgets.dart';
import 'loan_form_widgets.dart';
import 'loan_utils.dart';
import '../../../utils/date_formats.dart';

// The two tabs that pick from a company's own records: whether an employee
// qualifies for a loan type, and what it would cost to settle a running loan
// today. Both read the calculator's own lookups (`calculator/utils/`), scoped to
// a company chosen in the tab (the Installment and Schedule tabs need none).

String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

/// The company picker both tabs open with. Its pick is the provider's, so the
/// two tabs always agree.
class _CompanyField extends StatelessWidget {
  final LoanCalculatorProvider provider;
  final TextEditingController searchController;

  const _CompanyField({required this.provider, required this.searchController});

  @override
  Widget build(BuildContext context) {
    return CompanyFilterDropdown<SalaryAdvanceCompanyModel>(
      isRequired: true,
      items: provider.companies,
      displayText: (c) => c.name,
      idOf: (c) => c.id,
      selectedId: provider.selectedCompanyId,
      searchController: searchController,
      isLoading: provider.utilsStatus == DataUiStatus.loading,
      onChanged: (id) => provider.selectCompany(id as int?),
    );
  }
}

// ── Eligibility ──────────────────────────────────────────────────────────────

class LoanEligibilityTab extends StatefulWidget {
  const LoanEligibilityTab({super.key});

  @override
  State<LoanEligibilityTab> createState() => _LoanEligibilityTabState();
}

class _LoanEligibilityTabState extends State<LoanEligibilityTab>
    with AutomaticKeepAliveClientMixin {
  final _amount = TextEditingController();
  final _installments = TextEditingController();
  final _companySearch = TextEditingController();
  final _employeeSearch = TextEditingController();
  final _loanTypeSearch = TextEditingController();
  Timer? _employeeSearchDebounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _employeeSearch.addListener(_onEmployeeSearchChanged);
    for (final c in [_amount, _installments]) {
      c.addListener(_rebuild);
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _onEmployeeSearchChanged() {
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<LoanCalculatorProvider>().searchEmployees(
        _employeeSearch.text,
      );
    });
  }

  @override
  void dispose() {
    _employeeSearchDebounce?.cancel();
    _amount.dispose();
    _installments.dispose();
    _companySearch.dispose();
    _employeeSearch.dispose();
    _loanTypeSearch.dispose();
    super.dispose();
  }

  double? get _requested => double.tryParse(_amount.text.trim());
  int? get _tenure => int.tryParse(_installments.text.trim());

  LoanTermsProblems _problems(LoanCalculatorProvider provider) =>
      checkLoanTerms(
        type: provider.selectedLoanType,
        amount: _requested,
        installments: _tenure,
        loanDate: null,
        repaymentStart: null,
        money: calculatorMoney,
      );

  void _check(LoanCalculatorProvider provider) {
    final problems = _problems(provider);
    String? problem;
    if (provider.selectedEmployeeId == null) {
      problem = 'Select an employee';
    } else if (provider.selectedLoanTypeId == null) {
      problem = 'Select a loan type';
    } else if ((_requested ?? 0) <= 0) {
      problem = 'Enter an amount greater than 0';
    } else if ((_tenure ?? 0) < 1) {
      problem = 'Enter at least 1 installment';
    } else if (problems.any) {
      problem = problems.amount ?? problems.installments;
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    provider.checkEligibility(
      requestedAmount: _amount.text.trim(),
      totalInstallments: _tenure,
    );
  }

  void _clear(LoanCalculatorProvider provider) {
    _amount.clear();
    _installments.clear();
    _employeeSearch.clear();
    provider.clearResult('eligibility');
  }

  /// Carries the checked figures into Loan Management's own create form rather
  /// than a second creation path: its ceilings, its suggested repayment date and
  /// its validation all apply.
  Future<void> _apply(
    LoanCalculatorProvider provider,
    LoanEligibilityResult result,
  ) async {
    final companyId = provider.selectedCompanyId;
    final employeeId = provider.selectedEmployeeId;
    final typeId = provider.selectedLoanTypeId;
    if (companyId == null || employeeId == null || typeId == null) return;

    final amount = result.recommendedAmount ?? _requested ?? 0;
    final seed = LoanFormSeed(
      employeeId: employeeId,
      employeeName: provider.selectedEmployee?.fullName ?? '',
      loanTypeId: typeId,
      amount: trimTrailingZeros(amount.toString()),
      installments: result.totalInstallments ?? _tenure ?? 1,
    );

    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      requestFocus: false,
      builder: (context) =>
          LoanFormModal(defaultCompanyId: companyId, seed: seed),
    );
    if (payload == null || !mounted) return;
    await provider.createLoan(payload);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<LoanCalculatorProvider>();
    final state = provider.eligibility;
    final type = provider.selectedLoanType;
    final problems = _problems(provider);
    final lookupsLoading =
        provider.utilsStatus == DataUiStatus.loading ||
        provider.lookupsStatus == DataUiStatus.loading;
    final needsCompany = provider.selectedCompanyId == null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        CalculatorFormCard(
          title: 'Loan Eligibility Check',
          children: [
            if (provider.utilsStatus == DataUiStatus.error)
              CalculatorNote(
                message:
                    provider.utilsError ??
                    'The employee and loan type lists could not be loaded.',
                onRetry: () => provider.fetchUtils(force: true),
              )
            else if (provider.lookupsStatus == DataUiStatus.error)
              CalculatorNote(
                message:
                    provider.lookupsError ??
                    'The employee and loan type lists could not be loaded.',
                onRetry: provider.fetchLookups,
              ),
            _CompanyField(provider: provider, searchController: _companySearch),
            EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
              isRequired: true,
              label: 'Employee',
              icon: Icons.badge_outlined,
              defaultValue: 'Select Employee',
              enabled: !needsCompany,
              items: provider.employees,
              displayText: employeeOptionDisplay,
              idOf: (e) => e.employeeId,
              selectedId: provider.selectedEmployeeId,
              searchController: _employeeSearch,
              isLoading: lookupsLoading,
              hasMore: provider.employeesHasMore,
              isLoadingMore: provider.employeesLoadingMore,
              onLoadMore: provider.loadMoreEmployees,
              onChanged: (id) {
                provider.selectEmployee(id as String?);
                _employeeSearch.clear();
              },
            ),
            EntityFilterDropdown<LoanTypeOptionModel>(
              isRequired: true,
              label: 'Loan Type',
              icon: Icons.category_outlined,
              defaultValue: 'Select Loan Type',
              enabled: !needsCompany,
              // A company's loan types are a small set, all of them loaded.
              filterLocally: true,
              items: provider.loanTypes,
              displayText: loanTypeOptionDisplay,
              idOf: (t) => t.id,
              selectedId: provider.selectedLoanTypeId,
              searchController: _loanTypeSearch,
              isLoading: lookupsLoading,
              onChanged: (id) {
                provider.selectLoanType(id as int?);
                _loanTypeSearch.clear();
              },
            ),
            if (type != null && type.maxRepaymentPeriodMonths > 0)
              LoanTypeReferenceCard(type: type),
            CustomTextFormField(
              isRequired: true,
              controller: _amount,
              label: 'Requested Amount',
              hint: 'e.g. 50000',
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                InputFormatting.toDecimalPlaces(decimalPlaces: 2),
              ],
              errorText: problems.amount,
            ),
            CustomTextFormField(
              isRequired: true,
              controller: _installments,
              label: 'Total Installments',
              hint: 'Monthly installments',
              textInputType: TextInputType.number,
              inputFormatters: [InputFormatting.digitsOnly],
              errorText: problems.installments,
            ),
            CalculatorActions(
              label: 'Check Eligibility',
              icon: Icons.fact_check_outlined,
              running: state.isRunning,
              canCalculate: provider.hasCalculatePermission,
              onCalculate: () => _check(provider),
              onClear: () => _clear(provider),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CalculatorResultCard(
          title: 'Eligibility Result',
          child: state.result == null
              ? const CalculatorEmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'No eligibility check',
                  message:
                      'Select an employee and a loan type to check eligibility.',
                )
              : _EligibilityResultView(
                  result: state.result!,
                  canApply: provider.canApply,
                  onApply: () => _apply(provider, state.result!),
                ),
        ),
      ],
    );
  }
}

class _EligibilityResultView extends StatelessWidget {
  final LoanEligibilityResult result;
  final bool canApply;
  final VoidCallback onApply;

  const _EligibilityResultView({
    required this.result,
    required this.canApply,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = result.eligible ? Colors.green : AppTheme.dangerColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Column(
          spacing: 4,
          children: [
            Icon(
              result.eligible
                  ? Icons.check_circle_rounded
                  : Icons.cancel_rounded,
              size: 44,
              color: color,
            ),
            Text(
              result.eligible ? 'Eligible for Loan' : 'Not Eligible',
              style: textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
            // An unknown employee or loan type: a verdict with nothing behind it.
            if (!result.hasAssessment && result.reason != null)
              Text(
                result.reason!,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
          ],
        ),
        if (result.hasAssessment) ...[
          CalculatorFigures(
            tiles: [
              if (result.recommendedAmount != null)
                CalculatorFigureTile(
                  label: 'Recommended Amount',
                  value: calculatorMoney(result.recommendedAmount!),
                  icon: Icons.thumb_up_alt_outlined,
                  color: AppTheme.primaryColor,
                ),
              if (result.estimatedInstallment != null)
                CalculatorFigureTile(
                  label: 'Estimated Installment',
                  value: calculatorMoney(result.estimatedInstallment!),
                  icon: Icons.event_repeat_rounded,
                  color: Colors.green,
                ),
              if (result.totalMonthlyObligations != null)
                CalculatorFigureTile(
                  label: 'Monthly Obligations',
                  value: calculatorMoney(result.totalMonthlyObligations!),
                  icon: Icons.account_balance_wallet_outlined,
                  color: Colors.orange,
                ),
            ],
          ),
          Column(
            children: [
              if (result.totalInstallments != null)
                CalculatorLine(
                  label: 'Priced over',
                  value: '${result.totalInstallments} installments',
                ),
              if (result.maxLoanAmount != null)
                CalculatorLine(
                  label: 'Maximum for this employee',
                  value: calculatorMoney(result.maxLoanAmount!),
                ),
              if (result.monthlyGross != null)
                CalculatorLine(
                  label: 'Monthly gross salary',
                  value: calculatorMoney(result.monthlyGross!),
                ),
              if (result.debtToIncomeRatio != null)
                CalculatorLine(
                  label: 'Debt-to-income ratio',
                  value: calculatorPercent(result.debtToIncomeRatio!),
                ),
            ],
          ),
          Text(
            'Eligibility Checks',
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          for (final check in result.checks) _CheckRow(check: check),
        ],
        if (result.eligible && canApply)
          ElevatedButton.icon(
            onPressed: onApply,
            icon: const Icon(Icons.assignment_turned_in_outlined),
            label: const Text('Apply for This Loan'),
          ),
        if (result.eligible && !canApply)
          Text(
            'This employee is eligible. You do not have permission to raise the application yourself.',
            style: textTheme.labelLarge,
          ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  final LoanEligibilityCheck check;

  const _CheckRow({required this.check});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = check.passed ? Colors.green : AppTheme.dangerColor;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: color.withAlpha(20),
        shape: RoundedSuperellipseBorder(
          side: BorderSide(color: color.withAlpha(90)),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(
            check.passed ? Icons.check_circle_outline : Icons.highlight_off,
            color: color,
            size: 20,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  check.name,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(check.message, style: textTheme.labelLarge),
              ],
            ),
          ),
          Text(
            check.passed ? 'Passed' : 'Failed',
            style: textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Early settlement ─────────────────────────────────────────────────────────

class LoanSettlementTab extends StatefulWidget {
  const LoanSettlementTab({super.key});

  @override
  State<LoanSettlementTab> createState() => _LoanSettlementTabState();
}

class _LoanSettlementTabState extends State<LoanSettlementTab>
    with AutomaticKeepAliveClientMixin {
  final _penalty = TextEditingController(text: '0');
  final _dateController = TextEditingController();
  final _companySearch = TextEditingController();
  final _loanSearch = TextEditingController();
  Timer? _loanSearchDebounce;
  late DateTime _date;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _date = DateUtils.dateOnly(DateTime.now());
    _dateController.text = _dateParam(_date);
    _penalty.addListener(_rebuild);
    _loanSearch.addListener(_onLoanSearchChanged);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  /// The loans are searched on the server (employee, code or loan type), so a
  /// company with more than a page of them is still reachable.
  void _onLoanSearchChanged() {
    _loanSearchDebounce?.cancel();
    _loanSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<LoanCalculatorProvider>().searchLoans(_loanSearch.text);
    });
  }

  @override
  void dispose() {
    _loanSearchDebounce?.cancel();
    _penalty.dispose();
    _dateController.dispose();
    _companySearch.dispose();
    _loanSearch.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = _dateParam(picked);
    });
  }

  void _calculate(LoanCalculatorProvider provider) {
    final penalty = double.tryParse(_penalty.text.trim());
    String? problem;
    if (provider.selectedLoanId == null) {
      problem = 'Select a loan';
    } else if (_dateController.text.isEmpty) {
      problem = 'Pick a settlement date';
    } else if (_penalty.text.trim().isNotEmpty &&
        (penalty == null || penalty < 0 || penalty > 100)) {
      problem = 'The penalty rate must be between 0% and 100%';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    provider.calculateEarlySettlement(
      settlementDate: _dateController.text,
      penaltyRate: _penalty.text.trim().isEmpty ? '0' : _penalty.text.trim(),
    );
  }

  void _clear(LoanCalculatorProvider provider) {
    _penalty.text = '0';
    setState(() {
      _date = DateUtils.dateOnly(DateTime.now());
      _dateController.text = _dateParam(_date);
    });
    provider.clearResult('settlement');
  }

  String _loanLabel(LoanSettlementOption loan) =>
      '${loan.employeeName.isEmpty ? loan.employeeId : '${loan.employeeName} (${loan.employeeId})'}'
      ' — ${loan.loanTypeName} '
      '(${calculatorMoney(loan.remainingBalance)} remaining)';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<LoanCalculatorProvider>();
    final state = provider.settlement;
    final result = state.result;
    final penalty = double.tryParse(_penalty.text.trim());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        CalculatorFormCard(
          title: 'Early Settlement Calculator',
          children: [
            if (provider.utilsStatus == DataUiStatus.error)
              CalculatorNote(
                message:
                    provider.utilsError ?? 'The companies could not be loaded.',
                onRetry: () => provider.fetchUtils(force: true),
              )
            else if (provider.lookupsStatus == DataUiStatus.error)
              CalculatorNote(
                message:
                    provider.lookupsError ?? 'The loans could not be loaded.',
                onRetry: provider.fetchLookups,
              ),
            _CompanyField(provider: provider, searchController: _companySearch),
            EntityFilterDropdown<LoanSettlementOption>(
              isRequired: true,
              label: 'Loan',
              icon: Icons.request_quote_outlined,
              defaultValue: 'Select a loan to settle',
              enabled: provider.selectedCompanyId != null,
              items: provider.loans,
              displayText: _loanLabel,
              idOf: (l) => l.id,
              selectedId: provider.selectedLoanId,
              searchController: _loanSearch,
              isLoading:
                  provider.utilsStatus == DataUiStatus.loading ||
                  provider.lookupsStatus == DataUiStatus.loading,
              hasMore: provider.loansHasMore,
              isLoadingMore: provider.loansLoadingMore,
              onLoadMore: provider.loadMoreLoans,
              onChanged: (id) {
                provider.selectLoan(id as int?);
                _loanSearch.clear();
              },
            ),
            CustomTextFormField(
              isRequired: true,
              controller: _dateController,
              label: 'Settlement Date',
              hint: 'Select date',
              isReadOnly: true,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
              onTap: _pickDate,
            ),
            CustomTextFormField(
              controller: _penalty,
              label: 'Penalty Rate (%)',
              hint: 'e.g. 2',
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                InputFormatting.toDecimalPlaces(decimalPlaces: 2),
              ],
              errorText: penalty != null && penalty > 100
                  ? 'The penalty cannot be more than 100%'
                  : null,
            ),
            CalculatorActions(
              label: 'Calculate',
              icon: Icons.price_check_rounded,
              running: state.isRunning,
              canCalculate: provider.hasCalculatePermission,
              onCalculate: () => _calculate(provider),
              onClear: () => _clear(provider),
            ),
          ],
        ),
        const SizedBox(height: 12),
        CalculatorResultCard(
          title: 'Settlement Calculation',
          child: result == null
              ? const CalculatorEmptyState(
                  icon: Icons.price_check_rounded,
                  title: 'No settlement calculation',
                  message: 'Select a loan and press Calculate.',
                )
              : _SettlementResultView(result: result),
        ),
      ],
    );
  }
}

class _SettlementResultView extends StatelessWidget {
  final LoanSettlementResult result;

  const _SettlementResultView({required this.result});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = result.settlementDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        CalculatorFigures(
          tiles: [
            CalculatorFigureTile(
              label: 'Remaining Principal',
              value: calculatorMoney(result.remainingPrincipal),
              icon: Icons.account_balance_outlined,
              color: Colors.blueGrey,
            ),
            CalculatorFigureTile(
              label: 'Accrued Interest',
              value: calculatorMoney(result.accruedInterest),
              icon: Icons.percent_rounded,
              color: Colors.orange,
            ),
            CalculatorFigureTile(
              label: 'Penalty',
              value: calculatorMoney(result.penaltyAmount),
              icon: Icons.gavel_rounded,
              color: AppTheme.dangerColor,
            ),
            CalculatorFigureTile(
              label: 'Total Settlement',
              value: calculatorMoney(result.totalSettlementAmount),
              icon: Icons.price_check_rounded,
              color: AppTheme.primaryColor,
            ),
          ],
        ),
        Text(
          [
            if (date != null) 'Settlement date ${formatDate(date)}',
            '${result.daysSinceLastPayment} days since the last payment',
          ].join(' · '),
          style: textTheme.labelLarge,
        ),
      ],
    );
  }
}
