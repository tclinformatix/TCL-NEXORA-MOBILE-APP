import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/salaryAdvance/salary_advance_management_models.dart';
import '../../../providers/salaryAdvanceProviders/salary_advance_management_provider.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_advance_utils.dart';

// ── Salary Advance Form Modal (create only) ─────────────────────────────────

class SalaryAdvanceFormModal extends StatefulWidget {
  final int? defaultCompanyId;

  const SalaryAdvanceFormModal({super.key, this.defaultCompanyId});

  @override
  State<SalaryAdvanceFormModal> createState() => _SalaryAdvanceFormModalState();
}

class _SalaryAdvanceFormModalState extends State<SalaryAdvanceFormModal> {
  final _advanceAmountController = TextEditingController();
  final _advanceDateController = TextEditingController();
  final _recoveryInstallmentsController = TextEditingController(text: '1');
  final _reasonController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _payPeriodSearchController = TextEditingController();

  Timer? _employeeSearchDebounce;
  Timer? _payPeriodSearchDebounce;

  DateTime? _advanceDate;
  int? _selectedCompanyId;
  String? _selectedEmployeeId;
  int? _selectedPayPeriodId;

  @override
  void initState() {
    super.initState();
    _selectedCompanyId = widget.defaultCompanyId;

    // See the matching comment in _SalaryAdvanceManagementState.initState —
    // SearchableDropdown's search box has no onChanged of its own, so the
    // actual server-side search request is driven by listening on the
    // controller directly.
    _employeeSearchController.addListener(_onEmployeeSearchChanged);
    _payPeriodSearchController.addListener(_onPayPeriodSearchChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _selectedCompanyId;
      if (companyId != null) {
        context.read<SalaryAdvanceManagementProvider>().loadFormEntities(
          companyId: companyId,
        );
      }
    });
  }

  void _onEmployeeSearchChanged() {
    final companyId = _selectedCompanyId;
    if (companyId == null) return;
    _employeeSearchDebounce?.cancel();
    _employeeSearchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAdvanceManagementProvider>().searchFormEmployees(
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
      context.read<SalaryAdvanceManagementProvider>().searchFormPayPeriods(
        companyId: companyId,
        query: _payPeriodSearchController.text,
      );
    });
  }

  @override
  void dispose() {
    _advanceAmountController.dispose();
    _advanceDateController.dispose();
    _recoveryInstallmentsController.dispose();
    _reasonController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _payPeriodSearchController.dispose();
    _employeeSearchDebounce?.cancel();
    _payPeriodSearchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (id == _selectedCompanyId) return;
    setState(() {
      _selectedCompanyId = id;
      _selectedEmployeeId = null;
      _selectedPayPeriodId = null;
    });
    _employeeSearchController.clear();
    _payPeriodSearchController.clear();
    if (id != null) {
      await context.read<SalaryAdvanceManagementProvider>().loadFormEntities(
        companyId: id,
      );
    }
  }

  Future<void> _pickAdvanceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _advanceDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _advanceDate = picked;
      _advanceDateController.text = DateFormat('yyyy-MM-dd').format(picked);
    });
  }

  Map<String, dynamic> _buildPayload() {
    return {
      'employee': _selectedEmployeeId,
      'advance_amount':
          double.tryParse(_advanceAmountController.text.trim()) ?? 0,
      'advance_date': _advanceDateController.text.trim(),
      'recovery_installments':
          int.tryParse(_recoveryInstallmentsController.text.trim()) ?? 1,
      'recovery_start_period': _selectedPayPeriodId,
      'reason': _reasonController.text.trim(),
      'remarks': _remarksController.text.trim(),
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
    final amount = double.tryParse(_advanceAmountController.text.trim());
    if (amount == null || amount <= 0) {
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
    final installments = int.tryParse(
      _recoveryInstallmentsController.text.trim(),
    );
    if (installments == null || installments < 1) {
      CustomToast.showToast(
        'Please enter valid recovery installments',
        type: ToastType.warning,
      );
      return;
    }
    if (_selectedPayPeriodId == null) {
      CustomToast.showToast(
        'Please select a recovery start period',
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
              icon: Icons.add_circle_outline_rounded,
              title: 'Create Salary Advance',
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

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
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

          EntityFilterDropdown<SalaryAdvanceEmployeeOptionModel>(
            isRequired: true,
            label: 'Employee',
            icon: Icons.badge_outlined,
            defaultValue: 'Select Employee',
            enabled: _selectedCompanyId != null,
            items: provider.formEmployees,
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
            onChanged: (id) {
              setState(() => _selectedEmployeeId = id as String?);
              _employeeSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _advanceAmountController,
            label: 'Advance Amount',
            hint: 'e.g. 40000',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              InputFormatting.toDecimalPlaces(decimalPlaces: 3),
            ],
          ),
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
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryAdvancePayPeriodModel>(
            isRequired: true,
            label: 'Recovery Start Period',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Pay Period',
            enabled: _selectedCompanyId != null,
            items: provider.formPayPeriods,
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
            onChanged: (id) {
              setState(() => _selectedPayPeriodId = id as int?);
              _payPeriodSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _recoveryInstallmentsController,
            label: 'Recovery Installments',
            hint: 'e.g. 1',
            textInputType: TextInputType.number,
            inputFormatters: [InputFormatting.digitsOnly],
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
            onPressed: _submit,
            icon: const Icon(Icons.save_rounded),
            label: const Text('Create Salary Advance'),
          ),
        ],
      ),
    );
  }
}
