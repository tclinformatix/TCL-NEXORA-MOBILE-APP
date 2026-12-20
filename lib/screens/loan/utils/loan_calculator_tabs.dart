import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/loan/loan_calculator_models.dart';
import '../../../providers/loanProviders/loan_calculator_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart';
import '../../salaryAdvance/utils/salary_advance_details_tabs.dart'
    show DetailsFigure;
import 'loan_calculator_widgets.dart';
import '../../../utils/date_formats.dart';

// The two tabs that need nothing but numbers: the monthly installment, and the
// full schedule it adds up to. Their inputs live in the tab (kept alive across
// tab switches, as the web keeps its form state); the results live in the
// provider.

String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

// ── Installment ──────────────────────────────────────────────────────────────

class LoanInstallmentTab extends StatefulWidget {
  const LoanInstallmentTab({super.key});

  @override
  State<LoanInstallmentTab> createState() => _LoanInstallmentTabState();
}

class _LoanInstallmentTabState extends State<LoanInstallmentTab>
    with AutomaticKeepAliveClientMixin {
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _installments = TextEditingController();
  var _method = LoanCalculationMethod.simple;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    for (final c in [_amount, _rate, _installments]) {
      c.addListener(_rebuild);
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _installments.dispose();
    super.dispose();
  }

  void _calculate() {
    final problem = projectionProblem(
      amount: _amount.text,
      rate: _rate.text,
      installments: _installments.text,
    );
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    context.read<LoanCalculatorProvider>().calculateInstallment(
      loanAmount: _amount.text.trim(),
      interestRate: _rate.text.trim(),
      totalInstallments: int.parse(_installments.text.trim()),
      method: _method,
    );
  }

  void _clear() {
    _amount.clear();
    _rate.clear();
    _installments.clear();
    setState(() => _method = LoanCalculationMethod.simple);
    context.read<LoanCalculatorProvider>().clearResult('installment');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<LoanCalculatorProvider>();
    final state = provider.installment;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        CalculatorFormCard(
          title: 'Loan Installment Calculator',
          children: [
            LoanProjectionFields(
              amountController: _amount,
              rateController: _rate,
              installmentsController: _installments,
            ),
            LoanMethodSelector(
              method: _method,
              onChanged: (m) => setState(() => _method = m),
            ),
            CalculatorActions(
              label: 'Calculate',
              icon: Icons.calculate_outlined,
              running: state.isRunning,
              canCalculate: provider.hasCalculatePermission,
              onCalculate: _calculate,
              onClear: _clear,
            ),
          ],
        ),
        const SizedBox(height: 12),
        CalculatorResultCard(
          title: 'Calculation Result',
          child: state.result == null
              ? const CalculatorEmptyState(
                  icon: Icons.calculate_outlined,
                  title: 'No calculation yet',
                  message: 'Enter the loan details and press Calculate.',
                )
              : _InstallmentResultView(result: state.result!),
        ),
      ],
    );
  }
}

class _InstallmentResultView extends StatelessWidget {
  final LoanInstallmentResult result;

  const _InstallmentResultView({required this.result});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        CalculatorFigures(
          tiles: [
            CalculatorFigureTile(
              label: 'Monthly Installment',
              value: calculatorMoney(result.installmentAmount),
              icon: Icons.event_repeat_rounded,
              color: AppTheme.primaryColor,
            ),
            CalculatorFigureTile(
              label: 'Total Payable',
              value: calculatorMoney(result.totalPayable),
              icon: Icons.summarize_outlined,
              color: Colors.green,
            ),
            CalculatorFigureTile(
              label: 'Total Interest',
              value: calculatorMoney(result.totalInterest),
              icon: Icons.percent_rounded,
              color: Colors.orange,
            ),
            CalculatorFigureTile(
              label: 'Effective Rate',
              value: calculatorPercent(result.effectiveRate),
              icon: Icons.trending_up_rounded,
              color: Colors.blueGrey,
            ),
          ],
        ),
        Column(
          children: [
            CalculatorLine(
              label: 'Loan Amount',
              value: calculatorMoney(result.loanAmount),
            ),
            CalculatorLine(
              label: 'Annual Rate',
              value: calculatorPercent(result.interestRate),
            ),
            CalculatorLine(
              label: 'Installments',
              value: result.totalInstallments.toString(),
            ),
            CalculatorLine(label: 'Method', value: result.method.label),
          ],
        ),
      ],
    );
  }
}

// ── Schedule ─────────────────────────────────────────────────────────────────

class LoanScheduleTab extends StatefulWidget {
  const LoanScheduleTab({super.key});

  @override
  State<LoanScheduleTab> createState() => _LoanScheduleTabState();
}

class _LoanScheduleTabState extends State<LoanScheduleTab>
    with AutomaticKeepAliveClientMixin {
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _installments = TextEditingController();
  final _startDateController = TextEditingController();
  var _method = LoanCalculationMethod.simple;
  late DateTime _startDate;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _startDate = DateUtils.dateOnly(DateTime.now());
    _startDateController.text = _dateParam(_startDate);
    for (final c in [_amount, _rate, _installments]) {
      c.addListener(_rebuild);
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _installments.dispose();
    _startDateController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _startDateController.text = _dateParam(picked);
    });
  }

  void _generate() {
    final problem = projectionProblem(
      amount: _amount.text,
      rate: _rate.text,
      installments: _installments.text,
    );
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    context.read<LoanCalculatorProvider>().generateSchedule(
      loanAmount: _amount.text.trim(),
      interestRate: _rate.text.trim(),
      totalInstallments: int.parse(_installments.text.trim()),
      startDate: _startDateController.text,
      method: _method,
    );
  }

  void _clear() {
    _amount.clear();
    _rate.clear();
    _installments.clear();
    setState(() {
      _method = LoanCalculationMethod.simple;
      _startDate = DateUtils.dateOnly(DateTime.now());
      _startDateController.text = _dateParam(_startDate);
    });
    context.read<LoanCalculatorProvider>().clearResult('schedule');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<LoanCalculatorProvider>();
    final state = provider.schedule;
    final result = state.result;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          sliver: SliverList.list(
            children: [
              CalculatorFormCard(
                title: 'Generate Amortization Schedule',
                children: [
                  LoanProjectionFields(
                    amountController: _amount,
                    rateController: _rate,
                    installmentsController: _installments,
                  ),
                  CustomTextFormField(
                    isRequired: true,
                    controller: _startDateController,
                    label: 'Start Date',
                    hint: 'Select date',
                    isReadOnly: true,
                    suffixIcon: const Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                    ),
                    onTap: _pickStartDate,
                  ),
                  LoanMethodSelector(
                    method: _method,
                    onChanged: (m) => setState(() => _method = m),
                  ),
                  CalculatorActions(
                    label: 'Generate',
                    icon: Icons.calendar_month_outlined,
                    running: state.isRunning,
                    canCalculate: provider.hasCalculatePermission,
                    onCalculate: _generate,
                    onClear: _clear,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (result == null)
                const CalculatorResultCard(
                  title: 'Amortization Schedule',
                  child: CalculatorEmptyState(
                    icon: Icons.calendar_month_outlined,
                    title: 'No schedule generated',
                    message: 'Enter the loan details and press Generate.',
                  ),
                )
              else
                CalculatorResultCard(
                  title: 'Amortization Schedule',
                  child: CalculatorFigures(
                    tiles: [
                      CalculatorFigureTile(
                        label: 'Total Payable',
                        value: calculatorMoney(result.totalPayable),
                        icon: Icons.summarize_outlined,
                        color: AppTheme.primaryColor,
                      ),
                      CalculatorFigureTile(
                        label: 'Total Interest',
                        value: calculatorMoney(result.totalInterest),
                        icon: Icons.percent_rounded,
                        color: Colors.orange,
                      ),
                      CalculatorFigureTile(
                        label: 'Monthly Installment',
                        value: calculatorMoney(result.monthlyInstallment),
                        icon: Icons.event_repeat_rounded,
                        color: Colors.green,
                      ),
                      CalculatorFigureTile(
                        label: 'Installments',
                        value: result.rows.length.toString(),
                        icon: Icons.format_list_numbered_rounded,
                        color: Colors.blue,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (result != null)
          // Up to 600 rows: built lazily.
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList.builder(
              itemCount: result.rows.length,
              itemBuilder: (context, i) =>
                  _ScheduleRowCard(row: result.rows[i]),
            ),
          )
        else
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _ScheduleRowCard extends StatelessWidget {
  final LoanScheduleRow row;

  const _ScheduleRowCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final due = row.dueDate;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              due == null
                  ? '#${row.installmentNumber}'
                  : '#${row.installmentNumber}  •  ${formatDate(due)}',
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 24,
              runSpacing: 4,
              children: [
                DetailsFigure(
                  label: 'Installment',
                  value: calculatorMoney(row.installmentAmount),
                ),
                DetailsFigure(
                  label: 'Principal',
                  value: calculatorMoney(row.principal),
                ),
                DetailsFigure(
                  label: 'Interest',
                  value: calculatorMoney(row.interest),
                  color: Colors.orange,
                ),
                DetailsFigure(
                  label: 'Balance',
                  value: calculatorMoney(row.balanceAfter),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
