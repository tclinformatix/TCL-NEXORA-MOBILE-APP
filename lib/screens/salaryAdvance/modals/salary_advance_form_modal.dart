import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:nexora/widgets/general/chips.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/emergency_advance_payout_models.dart';
import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/early_payout_prefill.dart';
import '../utils/salary_advance_headroom_widgets.dart';
import '../utils/salary_advance_utils.dart';

// ── Salary Advance Form Modal (create + edit) ───────────────────────────────

/// Create form, or — with [initialDetails] — the edit form opened from the
/// details screen. Like every form modal it doesn't call the API: it validates
/// and pops the request body for the caller.
///
/// An advance is repaid in full from one pay period's salary, so there is no
/// installment count: the request is always sent with `recovery_installments:
/// 1`. What can be taken is capped by two limits — the basic salary and the
/// salary of the chosen period — which `advance-headroom/` works out once an
/// employee and a pay period are picked. The card shows both, the amount field
/// knows the limit, and submit is held back while the amount is over it (the
/// server enforces the same caps).
///
/// HR can also skip or reduce the employee's loan installments for that period
/// so the advance fits the salary. Those choices are re-projected (debounced)
/// and sent as `loan_adjustments`; the list is always sent, since an empty one
/// is what clears choices saved on an edited draft.
///
/// Pay periods are fetched for the chosen employee, because a period whose
/// payroll is already approved for them can't take an advance — the form says
/// so and blocks submit rather than letting the API refuse it.
class SalaryAdvanceFormModal extends StatefulWidget {
  final int? defaultCompanyId;

  /// Non-null opens the edit form for this advance (employee read-only).
  final SalaryAdvanceDetailModel? initialDetails;

  const SalaryAdvanceFormModal({
    super.key,
    this.defaultCompanyId,
    this.initialDetails,
  });

  bool get isEdit => initialDetails != null;

  @override
  State<SalaryAdvanceFormModal> createState() => _SalaryAdvanceFormModalState();
}

class _SalaryAdvanceFormModalState extends State<SalaryAdvanceFormModal> {
  final _advanceAmountController = TextEditingController();
  final _advanceDateController = TextEditingController();
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _payPeriodSearchDebounce;
  Timer? _adjustmentsDebounce;

  /// Held so `dispose` can drop the headroom without a (deactivated) context.
  late final SalaryAdvanceManagementProvider _provider;

  DateTime? _advanceDate;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPayPeriodId;

  /// HR's installment choices, and the payload the headroom was last asked
  /// about — typing a custom amount isn't re-projected on every keystroke.
  Map<int, LoanInstallmentChoice> _adjustments = {};
  List<Map<String, dynamic>> _projectedAdjustments = const [];

  /// The loans last listed, kept while a re-projection is in flight so the
  /// editor doesn't blink away under the user's finger.
  List<EmergencyAdvanceHeadroomLoan> _loans = const [];

  bool get _isEdit => widget.isEdit;

  @override
  void initState() {
    super.initState();
    _provider = context.read<SalaryAdvanceManagementProvider>();
    _provider.clearAdvanceHeadroom();
    _selectedCompanyId = widget.defaultCompanyId;

    // SearchableDropdown's search box has no onChanged of its own — see the
    // matching comment in _SalaryAdvanceManagementState.initState: the
    // server-side search is driven by listening on the controller directly.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    final details = widget.initialDetails;
    if (details != null) {
      _selectedEmployeeId = details.employeeId;
      _selectedPayPeriodId = details.recoveryStartPeriodId;
      _advanceDate = details.advanceDate;
      if (details.advanceDate != null) {
        _advanceDateController.text = _dateParam(details.advanceDate!);
      }
      _advanceAmountController.text = _trimTrailingZeros(details.advanceAmount);
      _reasonController.text = details.reason;
      _remarksController.text = details.remarks;
      // Seeded from what is saved on the advance.
      _adjustments = loanChoicesFromSaved(details.loanAdjustments);
      _projectedAdjustments = loanAdjustmentsPayload(_adjustments);
    } else {
      _advanceDate = DateTime.now();
      _advanceDateController.text = _dateParam(_advanceDate!);
    }
    _advanceAmountController.addListener(_rebuild);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final companyId = _selectedCompanyId;
      if (companyId == null) return;
      if (_isEdit) {
        // Employee is fixed, so only the pay periods (judged against them)
        // matter; the headroom waits for them, to know if the period is locked.
        await _provider.reloadFormPayPeriods(
          companyId: companyId,
          employeeId: _selectedEmployeeId,
        );
        if (mounted) _loadHeadroom();
      } else {
        await _provider.loadFormEntities(companyId: companyId);
      }
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// `5000.00` → `5000`, `5000.50` → `5000.5`, so the edit field doesn't open
  /// with noise the user didn't type.
  static String _trimTrailingZeros(String amount) {
    final value = double.tryParse(amount);
    if (value == null) return amount;
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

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

  void _onPayPeriodSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _provider.searchFormPayPeriods(
        companyId: companyId,
        query: _payPeriodSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _provider.clearAdvanceHeadroom();
    _advanceAmountController.dispose();
    _advanceDateController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    _adjustmentsDebounce?.cancel();
    super.dispose();
  }

  /// Installments are per period and per employee, so a new pick starts over.
  void _resetProjection() {
    _adjustmentsDebounce?.cancel();
    _adjustments = {};
    _projectedAdjustments = const [];
    _loans = const [];
    _provider.clearAdvanceHeadroom();
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedPayPeriodId = null;
      _resetProjection();
    });
    _employeeSearchController.clear();
    _payPeriodSearchController.clear();
    if (id != null) await _provider.loadFormEntities(companyId: id);
  }

  Future<void> _onEmployeeChanged(String? id) async {
    if (id == _selectedEmployeeId) return;
    setState(() {
      _selectedEmployeeId = id;
      // Periods are judged per employee, so the old pick may no longer apply.
      _selectedPayPeriodId = null;
      _resetProjection();
    });
    _employeeSearchController.clear();
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    await _provider.reloadFormPayPeriods(companyId: companyId, employeeId: id);
  }

  void _onPayPeriodChanged(int? id) {
    if (id == _selectedPayPeriodId) return;
    setState(() {
      _selectedPayPeriodId = id;
      _resetProjection();
    });
    _payPeriodSearchController.clear();
    _loadHeadroom();
  }

  /// HR changed an installment: re-project once the typing settles.
  void _onAdjustmentsChanged(Map<int, LoanInstallmentChoice> next) {
    setState(() => _adjustments = next);
    _adjustmentsDebounce?.cancel();
    _adjustmentsDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final payload = loanAdjustmentsPayload(_adjustments);
      // Toggled and toggled back: nothing new to project.
      if (jsonEncode(payload) == jsonEncode(_projectedAdjustments)) return;
      setState(() => _projectedAdjustments = payload);
      _loadHeadroom();
    });
  }

  /// Asks how much may be advanced against the chosen period, with the current
  /// installment choices. A period locked by an approved payroll is asked too:
  /// the form says an early payout is the way unless the answer is `BLOCKED`
  /// (the salary is already paid, or nothing is left to pay), when the reason
  /// is shown instead — the same rule as the web form.
  void _loadHeadroom() {
    final employeeId = _selectedEmployeeId;
    final periodId = _selectedPayPeriodId;
    if (employeeId == null || periodId == null) {
      _provider.clearAdvanceHeadroom();
      if (mounted) setState(() {});
      return;
    }
    _provider.fetchAdvanceHeadroom(
      employeeId: employeeId,
      payPeriodId: periodId,
      excludeAdvanceId: widget.initialDetails?.id,
      loanAdjustments: _projectedAdjustments,
    );
  }

  Future<void> _pickAdvanceDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (_advanceDate != null && !_advanceDate!.isAfter(today))
          ? _advanceDate!
          : today,
      firstDate: DateTime(2000),
      // The backend refuses a future advance date.
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      _advanceDate = picked;
      _advanceDateController.text = _dateParam(picked);
    });
  }

  /// The chosen pay period, if it's an option the form knows about.
  SalaryAdvancePayPeriodModel? _selectedPayPeriod(
    List<SalaryAdvancePayPeriodModel> options,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null) return null;
    for (final period in options) {
      if (period.id == id) return period;
    }
    return null;
  }

  /// Only meaningful once an employee is chosen: the id is that employee's
  /// approved, unpaid payroll run for the period.
  bool _isPayrollApproved(SalaryAdvancePayPeriodModel? period) =>
      _selectedEmployeeId != null && period?.approvedPayrollRunId != null;

  /// Pay-period options plus the current pick when the (employee-scoped) list
  /// doesn't hold it — the advance being edited can name a period that isn't a
  /// valid recovery start any more, and the dropdown can only show what is in
  /// its items.
  List<SalaryAdvancePayPeriodModel> _payPeriodItems(
    List<SalaryAdvancePayPeriodModel> loaded,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null || loaded.any((p) => p.id == id)) return loaded;
    final name = widget.initialDetails?.recoveryPeriodName ?? '';
    if (name.isEmpty) return loaded;
    return [SalaryAdvancePayPeriodModel(id: id, periodName: name), ...loaded];
  }

  /// Employee options plus the one the edit form is fixed to when the loaded
  /// page doesn't include them.
  List<SalaryAdvanceEmployeeOptionModel> _employeeItems(
    List<SalaryAdvanceEmployeeOptionModel> loaded,
  ) {
    final id = _selectedEmployeeId;
    if (id == null || loaded.any((e) => e.employeeId == id)) return loaded;
    final name = widget.initialDetails?.displayName ?? '';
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

  double get _amount =>
      double.tryParse(_advanceAmountController.text.trim()) ?? 0;

  /// The employee's name for the early payout form, which may not list them on
  /// its first page.
  String? get _employeeName {
    final id = _selectedEmployeeId;
    for (final employee in _provider.formEmployees) {
      if (employee.employeeId == id) return employee.fullName;
    }
    return widget.initialDetails?.displayName;
  }

  /// Sends HR to Employee Early Payouts with the request already filled in. It
  /// opens on top of this form, so what was typed here is still waiting.
  void _requestEarlyPayout(int payrollRunId, String periodName) {
    openEarlyPayoutRequest(
      EarlyPayoutPrefill(
        payrollRunId: payrollRunId,
        companyId: _selectedCompanyId,
        employeeId: _selectedEmployeeId,
        employeeName: _employeeName,
        periodName: periodName,
        reason: _reasonController.text.trim(),
        remarks: _remarksController.text.trim(),
      ),
      onBehalfOfEmployee: true,
    );
  }

  /// The installment choices are typed faster than they are projected.
  bool get _adjustmentsPending =>
      jsonEncode(loanAdjustmentsPayload(_adjustments)) !=
      jsonEncode(_projectedAdjustments);

  Map<String, dynamic> _buildPayload() {
    return {
      'employee': _selectedEmployeeId,
      'advance_amount': _amount,
      'advance_date': _advanceDateController.text.trim(),
      // Repaid in full from one period's salary; the server accepts nothing else.
      'recovery_installments': 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
      'loan_adjustments': loanAdjustmentsPayload(_adjustments),
    };
  }

  void _submit() {
    if (_selectedCompanyId == null) {
      CustomToast.showToast('Please select a company', type: ToastType.warning);
      return;
    }
    if (_selectedEmployeeId == null) {
      CustomToast.showToast(
        'Please select an employee',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(
        'Please select the pay period the advance is repaid from',
        type: ToastType.warning,
      );
      return;
    }
    if (_amount <= 0) {
      CustomToast.showToast(
        'Please enter a valid advance amount',
        type: ToastType.warning,
      );
      return;
    }
    if (_advanceDate == null) {
      CustomToast.showToast(
        'Please select an advance date',
        type: ToastType.warning,
      );
      return;
    }
    if (_advanceDate!.isAfter(DateTime.now())) {
      CustomToast.showToast(
        'Advance date cannot be in the future',
        type: ToastType.warning,
      );
      return;
    }
    if (_reasonController.text.trim().isEmpty) {
      CustomToast.showToast('Please enter a reason', type: ToastType.warning);
      return;
    }

    Navigator.pop(context, _buildPayload());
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
              icon: _isEdit
                  ? Icons.edit_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Salary Advance' : 'Create Salary Advance',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<SalaryAdvanceManagementProvider>();
    final payPeriods = _payPeriodItems(provider.formPayPeriods);
    final selectedPeriod = _selectedPayPeriod(payPeriods);
    final payrollApproved = _isPayrollApproved(selectedPeriod);
    final periodName =
        selectedPeriod?.periodName ??
        widget.initialDetails?.recoveryPeriodName ??
        '';
    final legacyInstallments =
        _isEdit && (widget.initialDetails?.recoveryInstallments ?? 1) > 1;

    // What the headroom said. The loans stay listed while a re-projection
    // loads (the provider holds no answer meanwhile), and a new pick empties
    // them in `_resetProjection`.
    final evaluation = provider.headroom;
    final figures = evaluation?.figures;
    final freshLoans = figures?.loans;
    if (freshLoans != null) _loans = freshLoans;
    final maxRequestable = figures?.maxRequestable;
    final headroomLoading = provider.headroomStatus == DataUiStatus.loading;
    // Answered, but with no figures: blocked, an invalid period, or payroll
    // that is already approved.
    final periodBlocked =
        provider.headroomStatus == DataUiStatus.loaded && figures == null;
    final overCap = exceedsAdvanceLimit(_amount, maxRequestable);
    // An approved payroll points to an early payout — unless the server says
    // nothing can be paid at all, which the headroom panel explains.
    final showApprovedCard = payrollApproved && !(evaluation?.isBlocked ?? false);
    final ready = _selectedEmployeeId != null && _selectedPayPeriodId != null;
    // The payroll run an early payout would be raised against: the period's
    // approved one, or the one the headroom itself reports.
    final earlyPayoutRunId = payrollApproved
        ? selectedPeriod?.approvedPayrollRunId
        : (evaluation?.isEarlyPayout ?? false)
        ? evaluation?.payrollRunId
        : null;
    final submitBlocked =
        payrollApproved ||
        periodBlocked ||
        overCap ||
        headroomLoading ||
        _adjustmentsPending;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (!_isEdit) ...[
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
            isLoading: provider.formEmployeesLoading,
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

          if (legacyInstallments) ...[
            InfoCard(
              info:
                  'This draft was raised over ${widget.initialDetails!.recoveryInstallments} installments. Advances are now repaid in full from one pay period\'s salary — saving switches it to that.',
              color: Colors.blue,
              fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
            ),
            const SizedBox(height: 16),
          ],

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Repaid From (Pay Period)',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            enabled: _selectedCompanyId != null,
            items: payPeriods,
            displayText: payPeriodOptionDisplay,
            idOf: (p) => p.id,
            selectedId: _selectedPayPeriodId,
            searchController: _payPeriodSearchController,
            isLoading: provider.formPayPeriodsLoading,
            hasMore: provider.formPayPeriodsHasMore,
            isLoadingMore: provider.formPayPeriodsLoadingMore,
            onLoadMore: _selectedCompanyId == null
                ? null
                : () => provider.loadMoreFormPayPeriods(
                    companyId: _selectedCompanyId!,
                  ),
            onChanged: (id) => _onPayPeriodChanged(id as int?),
          ),
          if (showApprovedCard) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(12)
                ),
                color: Colors.amber.withAlpha(40),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Row(
                    spacing: 6,
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Colors.amber,
                      ),
                      Expanded(
                        child: Text(
                          "${selectedPeriod?.periodName} is already approved",
                        ),
                      )
                    ],
                  ),

                  Text(
                    "This employee's payroll for ${selectedPeriod?.periodName ?? 'this period'} is already approved, "
                    "so an advance can't be raised against it. Request an early payout instead, or choose a later recovery period.",
                    style: Theme.of(context).textTheme.labelLarge,
                  ),

                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      OutlinedChip(
                        label: "Salary Advance",
                        labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.lineThrough,
                          color: Colors.grey
                        ),
                        color: Colors.grey
                      ),
                      const Icon(Icons.arrow_right_alt, color: Colors.grey,),
                      OutlinedChip(
                        label: "Early Payout",
                        fontSize: Theme.of(context).textTheme.labelLarge?.fontSize,
                        color: Colors.amber
                      ),
                    ],
                  ),

                  if (earlyPayoutRunId != null)...[
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ElevatedButton.icon(
                        onPressed: () => _requestEarlyPayout(earlyPayoutRunId, periodName),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: const Text('Request Early Payout'),
                        style: ElevatedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ]
          else...[
            if (_loans.isNotEmpty) ...[
              SalaryAdvanceLoanAdjustmentsEditor(
                loans: _loans,
                choices: _adjustments,
                onChanged: _onAdjustmentsChanged,
                periodName: periodName,
              ),
              const SizedBox(height: 16),
            ],
            if (ready) ...[
              const SizedBox(height: 12),
              SalaryAdvanceHeadroomPanel(
                status: provider.headroomStatus,
                error: provider.headroomError,
                evaluation: evaluation,
                periodName: periodName,
                amount: _amount,
                onRetry: _loadHeadroom,
              ),
            ] else ...[
              const OutlinedInfoCard(
                icon: Icons.account_balance_wallet_outlined,
                message:
                'Choose the employee and the pay period the advance is repaid from to see how much they can take.',
                isExpanded: true,
              ),
            ],
          ],

          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceDateController,
            label: 'Advance Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickAdvanceDate,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Advance date cannot be in the future.',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 16),

          AdvanceAmountField(
            controller: _advanceAmountController,
            maxRequestable: maxRequestable,
            netBinding: figures?.isNetBinding ?? false,
            enabled: !payrollApproved && !periodBlocked,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _reasonController,
            label: 'Reason',
            hint: 'e.g. Personal financial requirements',
            minLines: 3,
            maxLines: 7,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks',
            hint: 'Optional remarks',
            minLines: 2,
            maxLines: 5,
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: submitBlocked ? null : _submit,
            icon: const Icon(Icons.save_rounded),
            label: Text(
              _isEdit ? 'Update Salary Advance' : 'Create Salary Advance',
            ),
          ),
        ],
      ),
    );
  }
}
