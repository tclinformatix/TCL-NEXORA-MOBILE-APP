import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/loan/loan_details_models.dart';
import '../../../models/loan/loan_management_models.dart';
import '../../../providers/loanProviders/my_loan_form_provider.dart';
import '../../../repositories/loanRepositories/my_loan_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart' show formatAmount;
import '../utils/loan_form_widgets.dart';
import '../utils/loan_utils.dart';
import '../../../utils/date_formats.dart';

/// Request form for the employee's own loan: create, or — with
/// [initialDetails] — edit a Draft. Like every form modal it doesn't call the
/// API: it validates and pops the request body for the caller.
///
/// There is no company or employee to pick (the request is always the
/// signed-in employee's, in their own company). What the employee chooses is
/// the loan type — which sets the interest rate and the ceilings the form warns
/// about — then the amount, the installments, when repayment starts (which the
/// backend suggests once a type is picked) and why they need the loan.
///
/// There is no Remarks field: an edit leaves any saved remarks as they are.
class MyLoanFormModal extends StatelessWidget {
  /// The employee's company; scopes the loan-type lookup.
  final int companyId;

  /// Non-null opens the edit form for this loan.
  final LoanDetailModel? initialDetails;

  const MyLoanFormModal({
    super.key,
    required this.companyId,
    this.initialDetails,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyLoanFormProvider(
        repository: context.read<MyLoanRepository>(),
        companyId: companyId,
      ),
      child: _MyLoanForm(initialDetails: initialDetails),
    );
  }
}

class _MyLoanForm extends StatefulWidget {
  final LoanDetailModel? initialDetails;

  const _MyLoanForm({required this.initialDetails});

  @override
  State<_MyLoanForm> createState() => _MyLoanFormState();
}

class _MyLoanFormState extends State<_MyLoanForm> {
  final _amountController = TextEditingController();
  final _loanDateController = TextEditingController();
  final _installmentsController = TextEditingController();
  final _repaymentStartController = TextEditingController();
  final _interestController = TextEditingController();
  final _reasonController = TextEditingController();
  final _loanTypeSearchController = TextEditingController();

  Timer? _loanTypeSearchDebounce;
  DateTime? _loanDate;
  DateTime? _repaymentStart;
  int? _selectedLoanTypeId;

  /// The last type the user picked from the list, kept apart from it: the
  /// (searchable) list can stop holding it, but its ceilings still apply.
  LoanTypeOptionModel? _pickedType;
  int _suggestionToken = 0;

  bool get _isEdit => widget.initialDetails != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controller.
    _loanTypeSearchController.addListener(_onLoanTypeSearchChanged);
    _amountController.addListener(_rebuild);
    _installmentsController.addListener(_rebuild);

    final details = widget.initialDetails;
    if (details != null) {
      _selectedLoanTypeId = details.loanTypeId;
      _loanDate = details.loanDate;
      _repaymentStart = details.repaymentStartDate;
      if (details.loanDate != null) {
        _loanDateController.text = _dateParam(details.loanDate!);
      }
      if (details.repaymentStartDate != null) {
        _repaymentStartController.text = _dateParam(
          details.repaymentStartDate!,
        );
      }
      _amountController.text = trimTrailingZeros(details.loanAmount);
      _installmentsController.text = details.totalInstallments.toString();
      _interestController.text = trimTrailingZeros(details.interestRate);
      _reasonController.text = details.reason;
    } else {
      _loanDate = DateTime.now();
      _loanDateController.text = _dateParam(_loanDate!);
      _interestController.text = '0';
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MyLoanFormProvider>().load();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

  void _onLoanTypeSearchChanged() {
    _loanTypeSearchDebounce?.cancel();
    _loanTypeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MyLoanFormProvider>().search(_loanTypeSearchController.text);
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _loanDateController.dispose();
    _installmentsController.dispose();
    _repaymentStartController.dispose();
    _interestController.dispose();
    _reasonController.dispose();
    _loanTypeSearchController.dispose();
    _loanTypeSearchDebounce?.cancel();
    super.dispose();
  }

  // ── Picks ──────────────────────────────────────────────────────────────────

  LoanTypeOptionModel? _typeById(List<LoanTypeOptionModel> options, int? id) {
    if (id == null) return null;
    if (_pickedType?.id == id) return _pickedType;
    for (final type in options) {
      if (type.id == id) return type;
    }
    return null;
  }

  /// Loan-type options plus the current pick when the loaded list doesn't hold
  /// it — a loan being edited can name a type the dropdown can't show otherwise.
  List<LoanTypeOptionModel> _items(List<LoanTypeOptionModel> loaded) {
    final id = _selectedLoanTypeId;
    if (id == null || loaded.any((t) => t.id == id)) return loaded;
    final picked = _pickedType;
    if (picked != null && picked.id == id) return [picked, ...loaded];
    final details = widget.initialDetails;
    if (details == null || details.loanTypeName.isEmpty) return loaded;
    return [
      LoanTypeOptionModel(
        id: id,
        code: '',
        name: details.loanTypeName,
        maxLoanAmount: null,
        interestRate: double.tryParse(details.interestRate) ?? 0,
        maxRepaymentPeriodMonths: 0,
        repaymentType: '',
      ),
      ...loaded,
    ];
  }

  Future<void> _onLoanTypeChanged(
    int? id,
    List<LoanTypeOptionModel> options,
  ) async {
    if (id == _selectedLoanTypeId) return;
    final type = _typeById(options, id);
    setState(() {
      _selectedLoanTypeId = id;
      _pickedType = type;
      // The loan type decides the rate; it isn't typed.
      _interestController.text = type == null
          ? '0'
          : trimTrailingZeros(type.interestRate.toString());
    });
    _loanTypeSearchController.clear();
    if (id == null || _isEdit) return;

    // When repayment could start — after the loan they already have of this
    // type, if it allows only one. A suggestion, replaced by whatever they pick.
    final token = ++_suggestionToken;
    final suggested = await context
        .read<MyLoanFormProvider>()
        .suggestRepaymentStart(id);
    if (!mounted || token != _suggestionToken || suggested == null) return;
    setState(() {
      _repaymentStart = suggested;
      _repaymentStartController.text = _dateParam(suggested);
    });
  }

  // ── Dates ──────────────────────────────────────────────────────────────────

  Future<void> _pickLoanDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _loanDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _loanDate = picked;
      _loanDateController.text = _dateParam(picked);
    });
  }

  Future<void> _pickRepaymentStart() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _repaymentStart ?? _loanDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _repaymentStart = picked;
      _repaymentStartController.text = _dateParam(picked);
    });
  }

  // ── Submit ─────────────────────────────────────────────────────────────────

  double? get _amount => double.tryParse(_amountController.text.trim());
  int? get _installments => int.tryParse(_installmentsController.text.trim());
  double get _interestRate => double.tryParse(_interestController.text) ?? 0;

  Map<String, dynamic> _buildPayload() {
    return {
      'loan_type': _selectedLoanTypeId,
      // A string: the backend reads it as a decimal.
      'loan_amount': _amountController.text.trim(),
      'loan_date': _loanDateController.text.trim(),
      'total_installments': _installments,
      'interest_rate': _interestRate,
      'reason': _reasonController.text.trim(),
      'repayment_start_date': _repaymentStartController.text.trim().isEmpty
          ? null
          : _repaymentStartController.text.trim(),
    };
  }

  void _submit(LoanTermsProblems problems) {
    String? problem;
    if (_selectedLoanTypeId == null) {
      problem = 'Please select a loan type';
    } else if ((_amount ?? 0) <= 0) {
      problem = 'Please enter a valid loan amount';
    } else if (_loanDate == null) {
      problem = 'Please select a loan date';
    } else if ((_installments ?? 0) < 1) {
      problem = 'Please enter the total installments';
    } else if (_repaymentStart == null) {
      problem = 'Please select the repayment start date';
    } else if (_reasonController.text.trim().isEmpty) {
      problem = 'Please enter the reason for the loan';
    } else if (problems.any) {
      problem =
          problems.amount ?? problems.installments ?? problems.repaymentStart;
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, _buildPayload());
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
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
              icon: _isEdit
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Loan Request' : 'Apply for a Loan',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<MyLoanFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final loanTypes = _items(provider.loanTypes);
    final selectedType = _typeById(loanTypes, _selectedLoanTypeId);
    final problems = checkLoanTerms(
      type: selectedType,
      amount: _amount,
      installments: _installments,
      loanDate: _loanDate,
      repaymentStart: _repaymentStart,
      money: (v) => formatAmount(v.toString()),
    );

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          EntityFilterDropdown<LoanTypeOptionModel>(
            isRequired: true,
            label: 'Loan Type',
            icon: Icons.category_outlined,
            defaultValue: 'Select Loan Type',
            items: loanTypes,
            displayText: loanTypeOptionDisplay,
            idOf: (t) => t.id,
            selectedId: _selectedLoanTypeId,
            searchController: _loanTypeSearchController,
            isLoading:
                provider.status == DataUiStatus.initial ||
                provider.status == DataUiStatus.loading,
            hasMore: provider.hasMore,
            isLoadingMore: provider.isLoadingMore,
            onLoadMore: provider.loadMore,
            onChanged: (id) => _onLoanTypeChanged(id as int?, loanTypes),
          ),
          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                provider.error!,
                style: textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          if (selectedType != null &&
              selectedType.maxRepaymentPeriodMonths > 0) ...[
            const SizedBox(height: 12),
            LoanTypeReferenceCard(type: selectedType),
          ],
          const SizedBox(height: 16),

          LoanTermsFields(
            amountController: _amountController,
            loanDateController: _loanDateController,
            installmentsController: _installmentsController,
            repaymentStartController: _repaymentStartController,
            interestController: _interestController,
            reasonController: _reasonController,
            reasonHint: 'Why do you need this loan?',
            problems: problems,
            estimate: estimatedInstallment(
              amount: _amount,
              installments: _installments,
              interestRate: _interestRate,
            ),
            onPickLoanDate: _pickLoanDate,
            onPickRepaymentStart: _pickRepaymentStart,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: problems.any ? null : () => _submit(problems),
            icon: const Icon(Icons.save_rounded),
            // A new request is a Draft until it is submitted for approval, so this says
            // "create", not "submit" (as the web form does).
            label: Text(_isEdit ? 'Save Changes' : 'Create Loan Request'),
          ),
        ],
      ),
    );
  }
}
