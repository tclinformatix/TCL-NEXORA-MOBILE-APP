import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/loan/loan_details_models.dart';
import '../../../models/loan/loan_management_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/loanProviders/loan_management_provider.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salaryAdvance/utils/salary_advance_utils.dart' show formatAmount;
import '../utils/loan_form_widgets.dart';
import '../utils/loan_utils.dart';
import '../../../utils/date_formats.dart';

// ── Loan Form Modal (create + edit) ─────────────────────────────────────────

/// Create form, or — with [initialDetails] — the edit form opened from the
/// details screen. Like every form modal it doesn't call the API: it validates
/// and pops the request body for the caller.
///
/// Creating raises a loan for any employee of the chosen company: employee, loan
/// type, amount, date, installments, the first repayment date, the reason and
/// remarks. The loan type decides the interest rate (shown, not editable) and the
/// ceilings the form warns about before the server would refuse; picking an
/// employee and a type also asks the backend when repayment could start and
/// pre-fills it.
///
/// Editing a draft keeps the employee fixed; the loan type, amount, dates,
/// installments, reason and remarks can change. The reason is mandatory, so a
/// draft saved without one has to be given one before it can be saved again.
///
/// With a [seed] (the Loan Calculator's "Apply for This Loan") it is the create
/// form opened already filled in, for [defaultCompanyId]'s company — which is
/// therefore not asked again. Everything stays editable.
class LoanFormModal extends StatefulWidget {
  final int? defaultCompanyId;

  /// Non-null opens the edit form for this loan (employee read-only).
  final LoanDetailModel? initialDetails;

  /// Non-null opens the create form pre-filled.
  final LoanFormSeed? seed;

  const LoanFormModal({
    super.key,
    this.defaultCompanyId,
    this.initialDetails,
    this.seed,
  });

  bool get isEdit => initialDetails != null;

  @override
  State<LoanFormModal> createState() => _LoanFormModalState();
}

class _LoanFormModalState extends State<LoanFormModal> {
  final _amountController = TextEditingController();
  final _loanDateController = TextEditingController();
  final _installmentsController = TextEditingController();
  final _repaymentStartController = TextEditingController();
  final _interestController = TextEditingController();
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _loanTypeSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;

  late final LoanManagementProvider _provider;

  DateTime? _loanDate;
  DateTime? _repaymentStart;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedLoanTypeId;

  /// Bumped for every suggestion asked for, so a slow answer for a pick the
  /// user has since changed is dropped.
  int _suggestionToken = 0;

  bool get _isEdit => widget.isEdit;

  @override
  void initState() {
    super.initState();
    _provider = context.read<LoanManagementProvider>();
    _selectedCompanyId = widget.defaultCompanyId;

    // SearchableDropdown's search box has no onChanged of its own — the
    // server-side employee search is driven by listening on the controller.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    for (final c in [_amountController, _installmentsController]) {
      c.addListener(_rebuild);
    }

    final details = widget.initialDetails;
    if (details != null) {
      _selectedEmployeeId = details.employeeId;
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
      _remarksController.text = details.remarks;
    } else {
      _loanDate = DateTime.now();
      _loanDateController.text = _dateParam(_loanDate!);
      _interestController.text = '0';
      final seed = widget.seed;
      if (seed != null) {
        _selectedEmployeeId = seed.employeeId;
        _selectedLoanTypeId = seed.loanTypeId;
        _amountController.text = seed.amount;
        _installmentsController.text = seed.installments.toString();
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final companyId = _selectedCompanyId;
      if (companyId == null) return;
      await _provider.loadFormEntities(companyId: companyId);
      if (!mounted || widget.seed == null) return;
      // The type's rate and the suggested first repayment date are what picking
      // them by hand would have filled in.
      final type = _typeById(_provider.formLoanTypes, _selectedLoanTypeId);
      if (type != null) {
        setState(() {
          _interestController.text = trimTrailingZeros(
            type.interestRate.toString(),
          );
        });
      }
      await _suggestRepaymentStart();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFormEmployees(
        companyId: companyId,
        query: _employeeSearchController.text,
      );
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
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _loanTypeSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    super.dispose();
  }

  // ── Picks ──────────────────────────────────────────────────────────────────

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedLoanTypeId = null;
      _interestController.text = '0';
      _suggestionToken++;
    });
    _employeeSearchController.clear();
    _loanTypeSearchController.clear();
    if (id != null) await _provider.loadFormEntities(companyId: id);
  }

  void _onEmployeeChanged(String? id) {
    if (id == _selectedEmployeeId) return;
    setState(() => _selectedEmployeeId = id);
    _employeeSearchController.clear();
    _suggestRepaymentStart();
  }

  void _onLoanTypeChanged(int? id, List<LoanTypeOptionModel> options) {
    if (id == _selectedLoanTypeId) return;
    final type = _typeById(options, id);
    setState(() {
      _selectedLoanTypeId = id;
      // The loan type decides the rate; it isn't typed.
      _interestController.text = type == null
          ? '0'
          : trimTrailingZeros(type.interestRate.toString());
    });
    _loanTypeSearchController.clear();
    _suggestRepaymentStart();
  }

  /// Asks when repayment of a loan of this type could start for this employee —
  /// after the one they already have, when the type allows only one — and fills
  /// it in. Only a creation: an edit keeps the date it was saved with.
  Future<void> _suggestRepaymentStart() async {
    final employeeId = _selectedEmployeeId;
    final typeId = _selectedLoanTypeId;
    if (_isEdit || employeeId == null || typeId == null) return;
    final token = ++_suggestionToken;
    final suggested = await _provider.suggestRepaymentStart(
      loanTypeId: typeId,
      employeeId: employeeId,
    );
    if (!mounted || token != _suggestionToken || suggested == null) return;
    setState(() {
      _repaymentStart = suggested;
      _repaymentStartController.text = _dateParam(suggested);
    });
  }

  LoanTypeOptionModel? _typeById(List<LoanTypeOptionModel> options, int? id) {
    if (id == null) return null;
    for (final type in options) {
      if (type.id == id) return type;
    }
    return null;
  }

  /// Loan-type options plus the current pick when the loaded list doesn't hold
  /// it — a loan being edited can name a type the dropdown can't show otherwise.
  List<LoanTypeOptionModel> _loanTypeItems(List<LoanTypeOptionModel> loaded) {
    final id = _selectedLoanTypeId;
    if (id == null || loaded.any((t) => t.id == id)) return loaded;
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

  /// Employee options plus the one the edit form is fixed to when the loaded
  /// page doesn't include them.
  List<SalaryAdvanceEmployeeOptionModel> _employeeItems(
    List<SalaryAdvanceEmployeeOptionModel> loaded,
  ) {
    final id = _selectedEmployeeId;
    if (id == null || loaded.any((e) => e.employeeId == id)) return loaded;
    final name =
        widget.initialDetails?.displayName ?? widget.seed?.employeeName ?? '';
    return [
      SalaryAdvanceEmployeeOptionModel(
        employeeId: id,
        firstName: name,
        middleName: '',
        lastName: '',
      ),
      ...loaded,
    ];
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
      if (!_isEdit) 'employee': _selectedEmployeeId,
      'loan_type': _selectedLoanTypeId,
      // A string: the backend reads it as a decimal.
      'loan_amount': _amountController.text.trim(),
      'loan_date': _loanDateController.text.trim(),
      'total_installments': _installments,
      if (!_isEdit) 'interest_rate': _interestRate,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
      'repayment_start_date': _repaymentStartController.text.trim().isEmpty
          ? null
          : _repaymentStartController.text.trim(),
    };
  }

  void _submit(LoanTermsProblems problems) {
    String? problem;
    if (_selectedCompanyId == null) {
      problem = 'Please select a company';
    } else if (_selectedEmployeeId == null) {
      problem = 'Please select an employee';
    } else if (_selectedLoanTypeId == null) {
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
              title: _isEdit ? 'Edit Loan Request' : 'Create Loan Request',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<LoanManagementProvider>();
    final loanTypes = _loanTypeItems(provider.formLoanTypes);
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
          if (!_isEdit && widget.seed == null) ...[
            CompanyFilterDropdown<SalaryAdvanceCompanyModel>(
              isRequired: true,
              items: provider.filterCompanies,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: _selectedCompanyId,
              searchController: _companySearchController,
              onChanged: (id) => _onCompanyChanged(id as int?),
            ),
            const SizedBox(height: 16),
          ],

          EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
            isRequired: true,
            label: 'Employee',
            icon: Icons.badge_outlined,
            defaultValue: 'Select Employee',
            enabled: _selectedCompanyId != null && !_isEdit,
            items: _employeeItems(provider.formEmployees),
            displayText: employeeOptionDisplay,
            idOf: (e) => e.employeeId,
            selectedId: _selectedEmployeeId,
            searchController: _employeeSearchController,
            isLoading: provider.formLoading,
            hasMore: provider.formEmployeesHasMore,
            isLoadingMore: provider.formEmployeesLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormEmployees(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) => _onEmployeeChanged(id as String?),
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<LoanTypeOptionModel>(
            isRequired: true,
            label: 'Loan Type',
            icon: Icons.category_outlined,
            defaultValue: 'Select Loan Type',
            enabled: _selectedCompanyId != null,
            // A company's loan types are a small set, all of them loaded.
            filterLocally: true,
            items: loanTypes,
            displayText: loanTypeOptionDisplay,
            idOf: (t) => t.id,
            selectedId: _selectedLoanTypeId,
            searchController: _loanTypeSearchController,
            isLoading: provider.formLoading,
            onChanged: (id) => _onLoanTypeChanged(id as int?, loanTypes),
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
            reasonHint: 'Why is this loan being requested?',
            remarksController: _remarksController,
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
            label: Text(
              _isEdit ? 'Update Loan Request' : 'Create Loan Request',
            ),
          ),
        ],
      ),
    );
  }
}
