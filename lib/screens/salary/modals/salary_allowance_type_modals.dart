import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/salary/salary_allowance_type_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_type_utils.dart';

/// Create and edit form for an allowance type. It validates locally and pops
/// the request payload; the caller sends it (`SalaryAllowanceTypeProvider.
/// createAllowanceType` / `SalaryAllowanceTypeDetailsProvider.update…`).
///
/// Edit seeds itself from [initial] and shows the company read-only: a record
/// cannot move companies and the update payload does not carry one.
class SalaryAllowanceTypeFormModal extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> calculationTypes;
  final int? defaultCompanyId;
  final SalaryAllowanceTypeDetailModel? initial;

  const SalaryAllowanceTypeFormModal({
    super.key,
    required this.companies,
    required this.calculationTypes,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<SalaryAllowanceTypeFormModal> createState() =>
      _SalaryAllowanceTypeFormModalState();
}

class _SalaryAllowanceTypeFormModalState
    extends State<SalaryAllowanceTypeFormModal> {
  /// `AllowanceType.allowance_name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  int? _selectedCompanyId;
  String? _calculationType;
  bool _isTaxable = true;
  bool _isMandatory = false;
  bool _isActive = true;

  bool get _isPercentage => _calculationType == 'PERCENTAGE';

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record == null) {
      _selectedCompanyId = widget.defaultCompanyId;
      _calculationType = widget.calculationTypes.any((c) => c.value == 'FIXED')
          ? 'FIXED'
          : widget.calculationTypes.firstOrNull?.value;
    } else {
      _selectedCompanyId = record.company?.id ?? widget.defaultCompanyId;
      _nameController.text = record.allowanceName;
      _calculationType = record.calculationType;
      _amountController.text = salaryTypeAmountText(record.defaultAmount);
      _descriptionController.text = record.description;
      _isTaxable = record.isTaxable;
      _isMandatory = record.isMandatory;
      _isActive = record.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());

    if (!widget.isEdit && _selectedCompanyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter an allowance name');
      return;
    }
    if (_calculationType == null) {
      _warn('Please select a calculation type');
      return;
    }
    final amountError = validateSalaryTypeDefaultAmount(
      amount,
      isPercentage: _isPercentage,
    );
    if (amountError != null) {
      _warn(amountError);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': _selectedCompanyId,
      'allowance_name': name,
      'calculation_type': _calculationType,
      'default_amount': salaryTypeAmountText(amount!),
      'is_taxable': _isTaxable,
      'is_mandatory': _isMandatory,
      'is_active': _isActive,
      'description': _descriptionController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    // The record's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final companyItems = List<SalaryTypeCompanyModel>.from(widget.companies);
    final ownCompany = widget.initial?.company;
    if (ownCompany != null && !companyItems.any((c) => c.id == ownCompany.id)) {
      companyItems.insert(0, ownCompany);
    }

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
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Salary Allowance Type'
                  : 'Create Salary Allowance Type',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<SalaryTypeCompanyModel>(
                    isRequired: true,
                    enabled: !widget.isEdit,
                    items: companyItems,
                    displayText: (c) => c.name,
                    idOf: (c) => c.id,
                    selectedId: _selectedCompanyId,
                    searchController: _companySearchController,
                    filterLocally: true,
                    onChanged: (id) {
                      setState(() => _selectedCompanyId = id as int?);
                      _companySearchController.clear();
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _nameController,
                    label: 'Allowance Name',
                    hint: 'e.g. House Rent, Mobile Allowance',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<SalaryTypeChoice>(
                    isRequired: true,
                    label: 'Calculation Type',
                    icon: Icons.calculate_outlined,
                    defaultValue: 'Select Calculation Type',
                    items: widget.calculationTypes,
                    displayText: (c) => c.label,
                    idOf: (c) => c.value,
                    selectedId: _calculationType,
                    onChanged: (value) =>
                        setState(() => _calculationType = value as String?),
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    isRequired: true,
                    controller: _amountController,
                    label: _isPercentage
                        ? 'Percentage of Base Salary (%)'
                        : 'Default Amount (৳)',
                    hint: _isPercentage ? 'e.g. 40' : '0.00',
                    textInputType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [InputFormatting.toDecimalPlaces()],
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes about this allowance',
                    minLines: 3,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isTaxable,
                    onChanged: (value) => setState(() => _isTaxable = value),
                    title: const Text('Taxable Allowance'),
                    subtitle: const Text(
                      'Subject to payroll income tax withholding.',
                    ),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isMandatory,
                    onChanged: (value) => setState(() => _isMandatory = value),
                    title: const Text('Mandatory Allowance'),
                    subtitle: const Text(
                      'Compulsory for all employees in the grade.',
                    ),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(salaryTypeStatusLabel(_isActive)),
                    subtitle: const Text(
                      'Active allowance types can be assigned in payroll.',
                    ),
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit
                          ? Icons.check_circle_outline_rounded
                          : Icons.save_rounded,
                    ),
                    label: Text(
                      widget.isEdit
                          ? 'Update Allowance Type'
                          : 'Create Allowance Type',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
