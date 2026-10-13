import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/cards/info_cards.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_details_models.dart';
import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/my_advance_form_provider.dart';
import '../../../repositories/salaryAdvanceRepositories/my_advance_repository.dart';
import '../../../routes/app_routes.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_advance_utils.dart';

/// Request form for the employee's own advance: create, or — with
/// [initialDetails] — edit a Draft. Like every form modal it doesn't call the
/// API: it validates and pops the request body for the caller.
///
/// There is no company or employee to pick (the request is always the signed-in
/// employee's) and no import: those belong to the management form. What the
/// employee does pick is the recovery start period, and the backend judges the
/// options against their own payroll — a period whose payroll is already
/// approved can't take an advance, so the form says so and blocks submit rather
/// than letting the API refuse.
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
      )..load(),
      child: _MyAdvanceForm(initialDetails: initialDetails),
    );
  }
}

class _MyAdvanceForm extends StatefulWidget {
  final SalaryAdvanceDetailModel? initialDetails;

  const _MyAdvanceForm({required this.initialDetails});

  @override
  State<_MyAdvanceForm> createState() => _MyAdvanceFormState();
}

class _MyAdvanceFormState extends State<_MyAdvanceForm> {
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  final _installmentsController = TextEditingController(text: '1');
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
    _installmentsController.addListener(_rebuild);

    final details = widget.initialDetails;
    if (details != null) {
      _selectedPayPeriodId = details.recoveryStartPeriodId;
      _advanceDate = details.advanceDate;
      if (details.advanceDate != null) {
        _dateController.text = _dateParam(details.advanceDate!);
      }
      _amountController.text = _trimTrailingZeros(details.advanceAmount);
      _installmentsController.text = details.recoveryInstallments.toString();
      _reasonController.text = details.reason;
      _remarksController.text = details.remarks;
    } else {
      _advanceDate = DateTime.now();
      _dateController.text = _dateParam(_advanceDate!);
    }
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
    _installmentsController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _payPeriodSearchController.dispose();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _pickDate() async {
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

  double? get _installmentPreview {
    final amount = double.tryParse(_amountController.text.trim());
    final installments = int.tryParse(_installmentsController.text.trim());
    if (amount == null || amount <= 0) return null;
    if (installments == null || installments < 1) return null;
    return amount / installments;
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'advance_amount': double.tryParse(_amountController.text.trim()) ?? 0,
      'advance_date': _dateController.text.trim(),
      'recovery_installments':
          int.tryParse(_installmentsController.text.trim()) ?? 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
    };
  }

  void _submit() {
    String? problem;
    final amount = double.tryParse(_amountController.text.trim());
    final installments = int.tryParse(_installmentsController.text.trim());
    if (amount == null || amount <= 0) {
      problem = 'Please enter a valid advance amount';
    } else if (_advanceDate == null) {
      problem = 'Please select an advance date';
    } else if (_advanceDate!.isAfter(DateTime.now())) {
      problem = 'Advance date cannot be in the future';
    } else if (installments == null || installments < 1) {
      problem = 'Please enter valid recovery installments';
    } else if (_selectedPayPeriodId == null) {
      problem = 'Please select a recovery start period';
    } else if (_reasonController.text.trim().isEmpty) {
      problem = 'Please enter a reason';
    }
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return;
    }
    Navigator.pop(context, _buildPayload());
  }

  /// Opens My Early Payouts on top of this form, so what was typed survives a
  /// trip there and back.
  void _openEarlyPayouts() {
    AppRoutes.navigatorKey.currentState?.pushNamed(AppRoutes.myEarlyPayouts);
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
    final preview = _installmentPreview;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          CustomTextFormField(
            isRequired: true,
            controller: _amountController,
            label: 'Advance Amount',
            hint: 'e.g. 40000',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              InputFormatting.toDecimalPlaces(decimalPlaces: 2),
            ],
          ),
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

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Recovery Start Period',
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
            onChanged: (id) {
              setState(() => _selectedPayPeriodId = id as int?);
              _payPeriodSearchController.clear();
            },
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
          if (payrollApproved) ...[
            const SizedBox(height: 12),
            InfoCard(
              info:
                  'Your payroll for ${selectedPeriod?.periodName ?? 'this period'} is already approved, so an advance can\'t be raised against it. Request an early payout instead, or choose a later recovery period.',
              color: Colors.amber,
              fontSize: textTheme.labelLarge?.fontSize,
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _openEarlyPayouts,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open My Early Payouts'),
              ),
            ),
          ],
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _installmentsController,
            label: 'Recovery Installments',
            hint: 'e.g. 1',
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
          ),
          if (preview != null) ...[
            const SizedBox(height: 8),
            Text(
              'Monthly deduction: ${formatAmount(preview.toStringAsFixed(2))}',
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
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
            onPressed: payrollApproved ? null : _submit,
            icon: const Icon(Icons.save_rounded),
            // Saves a Draft: submitting for approval is a separate, later step.
            label: Text(_isEdit ? 'Save Changes' : 'Save as Draft'),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _isEdit
                  ? 'Saving keeps it as a draft until you submit it.'
                  : 'It is saved as a draft — you submit it for approval from its page or the list.',
              textAlign: TextAlign.center,
              style: textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
