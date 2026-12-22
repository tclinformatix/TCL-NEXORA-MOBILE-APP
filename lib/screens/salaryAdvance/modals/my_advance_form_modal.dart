import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/my_advance_form_provider.dart';
import '../../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../../utils/common_primitives.dart';
import '../../../widgets/cards/outlined_cards.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/early_payout_prefill.dart';
import '../utils/salary_advance_headroom_widgets.dart';
import '../utils/salary_advance_utils.dart';
import '../../../utils/date_formats.dart';

/// Request form for the employee's own advance: create, or — with
/// [initialDetails] — edit a Draft. Like every form modal it doesn't call the
/// API: it validates and pops the request body for the caller.
///
/// There is no company or employee to pick (the request is always the signed-in
/// employee's) and no loan installment choices (those are HR's, from the
/// management form). What the employee does pick is the pay period the advance
/// is repaid from: an advance is repaid in full from one period's salary, so
/// there is no installment count and the request is always sent with
/// `recovery_installments: 1`.
///
/// How much can be requested comes from `employee/advance-headroom/`, asked when
/// the period is picked: a card with the basic-salary and projected-net-pay
/// limits, and an amount field that knows them. Submit is held back while the
/// amount is over the limit (the server enforces the same caps). The backend
/// also judges the periods against the employee's own payroll — one whose payroll
/// is already approved can't take an advance, so the form says so, blocks submit
/// and offers the early payout request instead, pre-filled.
class MyAdvanceFormModal extends StatelessWidget {
  /// The employee's company; scopes the pay-period lookup.
  final int companyId;

  /// Non-null opens the edit form for this advance.
  final SalaryAdvanceDetailModel? initialDetails;

  const MyAdvanceFormModal({
    super.key,
    required this.companyId,
    this.initialDetails,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyAdvanceFormProvider(
        repository: context.read<MyAdvanceRepository>(),
        companyId: companyId,
      ),
      child: _MyAdvanceForm(
        companyId: companyId,
        initialDetails: initialDetails,
      ),
    );
  }
}

class _MyAdvanceForm extends StatefulWidget {
  final int companyId;
  final SalaryAdvanceDetailModel? initialDetails;

  const _MyAdvanceForm({required this.companyId, required this.initialDetails});

  @override
  State<_MyAdvanceForm> createState() => _MyAdvanceFormState();
}

class _MyAdvanceFormState extends State<_MyAdvanceForm> {
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _payPeriodSearchDebounce;
  DateTime? _advanceDate;
  int? _selectedPayPeriodId;

  bool get _isEdit => widget.initialDetails != null;

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the
    // server-side search is driven by listening on the controller.
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);
    _amountController.addListener(_rebuild);

    final details = widget.initialDetails;
    if (details != null) {
      _selectedPayPeriodId = details.recoveryStartPeriodId;
      _advanceDate = details.advanceDate;
      if (details.advanceDate != null) {
        _dateController.text = _dateParam(details.advanceDate!);
      }
      _amountController.text = _trimTrailingZeros(details.advanceAmount);
      _reasonController.text = details.reason;
      _remarksController.text = details.remarks;
    } else {
      _advanceDate = DateTime.now();
      _dateController.text = _dateParam(_advanceDate!);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<MyAdvanceFormProvider>();
      await provider.load();
      // The period's options say whether its payroll is approved, which decides
      // whether the draft's own period is worth projecting.
      if (mounted && _isEdit) _loadHeadroom();
    });
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  static String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

  /// `5000.00` → `5000`, `5000.50` → `5000.5`, so the edit field doesn't open
  /// with noise the user didn't type.
  static String _trimTrailingZeros(String amount) {
    final value = double.tryParse(amount);
    if (value == null) return amount;
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }

  void _onPayPeriodSearchChanged() {
    _payPeriodSearchDebounce?.cancel();
    _payPeriodSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<MyAdvanceFormProvider>().search(
        _payPeriodSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _payPeriodSearchController.dispose();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showAppDatePicker(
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
      _dateController.text = _dateParam(picked);
    });
  }

  /// The period options plus the current pick when the list doesn't hold it —
  /// the advance being edited can name a period that is no longer a valid
  /// recovery start, and the dropdown can only show what is in its items.
  List<SalaryAdvancePayPeriodModel> _items(
    List<SalaryAdvancePayPeriodModel> loaded,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null || loaded.any((p) => p.id == id)) return loaded;
    final name = widget.initialDetails?.recoveryPeriodName ?? '';
    if (name.isEmpty) return loaded;
    return [SalaryAdvancePayPeriodModel(id: id, periodName: name), ...loaded];
  }

  SalaryAdvancePayPeriodModel? _selected(
    List<SalaryAdvancePayPeriodModel> options,
  ) {
    final id = _selectedPayPeriodId;
    if (id == null) return null;
    for (final period in options) {
      if (period.id == id) return period;
    }
    return null;
  }

  void _onPayPeriodChanged(int? id) {
    setState(() => _selectedPayPeriodId = id);
    _payPeriodSearchController.clear();
    _loadHeadroom();
  }

  /// Asks how much may be requested against the chosen period. A period locked
  /// by an approved payroll is asked too: the form points to an early payout
  /// unless the answer is `BLOCKED` (the salary is already paid, or nothing is
  /// left to pay), when the reason is shown instead — the web form's rule.
  void _loadHeadroom() {
    final provider = context.read<MyAdvanceFormProvider>();
    final id = _selectedPayPeriodId;
    if (id == null) {
      provider.clearHeadroom();
      return;
    }
    provider.loadHeadroom(
      payPeriodId: id,
      // The Draft being edited doesn't count against itself.
      excludeAdvanceId: widget.initialDetails?.id,
    );
  }

  double get _amount => double.tryParse(_amountController.text.trim()) ?? 0;

  Map<String, dynamic> _buildPayload() {
    return {
      'advance_amount': _amount,
      'advance_date': _dateController.text.trim(),
      // Repaid in full from one period's salary; the server accepts nothing else.
      'recovery_installments': 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
    };
  }

  void _submit() {
    String? problem;
    if (_selectedPayPeriodId == null) {
      problem = 'Please select the pay period the advance is repaid from';
    } else if (_amount <= 0) {
      problem = 'Please enter a valid advance amount';
    } else if (_advanceDate == null) {
      problem = 'Please select an advance date';
    } else if (_advanceDate!.isAfter(DateTime.now())) {
      problem = 'Advance date cannot be in the future';
    } else if (_reasonController.text.trim().isEmpty) {
      problem = 'Please enter a reason';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, _buildPayload());
  }

  /// Opens My Early Payouts on top of this form with the request already filled
  /// in, so what was typed survives a trip there and back.
  void _requestEarlyPayout(int payrollRunId, String periodName) {
    openEarlyPayoutRequest(
      EarlyPayoutPrefill(
        payrollRunId: payrollRunId,
        companyId: widget.companyId,
        periodName: periodName,
        reason: _reasonController.text.trim(),
        remarks: _remarksController.text.trim(),
      ),
      onBehalfOfEmployee: false,
    );
  }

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
              title: _isEdit
                  ? 'Edit Advance Request'
                  : 'Request Salary Advance',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<MyAdvanceFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final payPeriods = _items(provider.payPeriods);
    final selectedPeriod = _selected(payPeriods);
    final payrollApproved = selectedPeriod?.approvedPayrollRunId != null;
    final periodName =
        selectedPeriod?.periodName ??
        widget.initialDetails?.recoveryPeriodName ??
        '';
    final legacyInstallments =
        _isEdit && (widget.initialDetails?.recoveryInstallments ?? 1) > 1;

    final evaluation = provider.headroom;
    final figures = evaluation?.figures;
    final maxRequestable = figures?.maxRequestable;
    final headroomLoading = provider.headroomStatus == DataUiStatus.loading;
    // Answered, but with no figures: blocked, an invalid period, or payroll
    // that is already approved.
    final periodBlocked =
        provider.headroomStatus == DataUiStatus.loaded && figures == null;
    final overCap = exceedsAdvanceLimit(_amount, maxRequestable);
    final submitBlocked =
        payrollApproved || periodBlocked || overCap || headroomLoading;
    // An approved payroll points to an early payout — unless the server says
    // nothing can be paid at all, which the headroom panel explains.
    // The server can also say so for a period the list didn't flag
    // (`EARLY_PAYOUT`), with the run it reports.
    final showApprovedNotice =
        (payrollApproved || (evaluation?.isEarlyPayout ?? false)) &&
        !(evaluation?.isBlocked ?? false);
    // The payroll run an early payout would be raised against: the period's
    // approved one, or the one the headroom itself reports.
    final earlyPayoutRunId = payrollApproved
        ? selectedPeriod?.approvedPayrollRunId
        : (evaluation?.isEarlyPayout ?? false)
        ? evaluation?.payrollRunId
        : null;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (legacyInstallments) ...[
            InfoCard(
              info:
                  'This draft was raised over ${widget.initialDetails!.recoveryInstallments} installments. Advances are now repaid in full from one pay period\'s salary — saving switches it to that.',
              color: Colors.blue,
              fontSize: textTheme.labelLarge?.fontSize,
            ),
            const SizedBox(height: 16),
          ],

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Repaid From (Pay Period)',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            items: payPeriods,
            displayText: payPeriodOptionDisplay,
            idOf: (p) => p.id,
            selectedId: _selectedPayPeriodId,
            searchController: _payPeriodSearchController,
            isLoading:
                provider.status == DataUiStatus.initial ||
                provider.status == DataUiStatus.loading,
            hasMore: provider.hasMore,
            isLoadingMore: provider.isLoadingMore,
            onLoadMore: provider.loadMore,
            onChanged: (id) => _onPayPeriodChanged(id as int?),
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
          if (showApprovedNotice) ...[
            const SizedBox(height: 12),
            AdvancePayrollApprovedCard(
              periodName: periodName,
              subject: 'Your',
              onRequestEarlyPayout: earlyPayoutRunId == null
                  ? null
                  : () => _requestEarlyPayout(earlyPayoutRunId, periodName),
            ),
          ],
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _dateController,
            label: 'Advance Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickDate,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Advance date cannot be in the future.',
              style: textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 16),

          if (!showApprovedNotice) ...[
            if (_selectedPayPeriodId != null)
              SalaryAdvanceHeadroomPanel(
                status: provider.headroomStatus,
                error: provider.headroomError,
                evaluation: evaluation,
                periodName: periodName,
                amount: _amount,
                onRetry: _loadHeadroom,
              )
            else
              const OutlinedInfoCard(
                icon: Icons.account_balance_wallet_outlined,
                message:
                    'Choose the pay period the advance is repaid from to see how much you can request.',
                isExpanded: true,
              ),
            const SizedBox(height: 16),
          ],

          AdvanceAmountField(
            controller: _amountController,
            maxRequestable: maxRequestable,
            netBinding: figures?.isNetBinding ?? false,
            enabled: !payrollApproved && !periodBlocked,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _reasonController,
            label: 'Reason',
            hint: 'Why are you requesting a salary advance?',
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
            label: Text(_isEdit ? 'Save Changes' : 'Submit Request'),
          ),
        ],
      ),
    );
  }
}
