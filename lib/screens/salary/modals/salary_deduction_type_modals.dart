import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/salary/salary_deduction_type_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_type_utils.dart';

/// Create and edit form for a deduction type. It validates locally and pops
/// the request payload; the caller sends it (`SalaryDeductionTypeProvider.
/// createDeductionType` / `SalaryDeductionTypeDetailsProvider.update…`).
///
/// Edit seeds itself from [initial] and shows the company read-only: a record
/// cannot move companies and the update payload does not carry one.
class SalaryDeductionTypeFormModal extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> calculationTypes;
  final List<SalaryTypeChoice> categories;
  final int? defaultCompanyId;
  final SalaryDeductionTypeDetailModel? initial;

  const SalaryDeductionTypeFormModal({
    super.key,
    required this.companies,
    required this.calculationTypes,
    required this.categories,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<SalaryDeductionTypeFormModal> createState() =>
      _SalaryDeductionTypeFormModalState();
}

class _SalaryDeductionTypeFormModalState
    extends State<SalaryDeductionTypeFormModal> {
  /// `DeductionType.deduction_name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _maxAmountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  int? _selectedCompanyId;
  String? _category;
  String? _calculationType;
  bool _isMandatory = false;
  bool _isActive = true;

  bool get _isPercentage => _calculationType == 'PERCENTAGE';

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record == null) {
      _selectedCompanyId = widget.defaultCompanyId;
      _category = widget.categories.any((c) => c.value == 'STATUTORY')
          ? 'STATUTORY'
          : widget.categories.firstOrNull?.value;
      _calculationType = widget.calculationTypes.any((c) => c.value == 'FIXED')
          ? 'FIXED'
          : widget.calculationTypes.firstOrNull?.value;
    } else {
      _selectedCompanyId = record.company?.id ?? widget.defaultCompanyId;
      _nameController.text = record.deductionName;
      _category = record.category;
      _calculationType = record.calculationType;
      _amountController.text = salaryTypeAmountText(record.defaultAmount);
      final cap = record.maxDeductionAmount;
      if (cap != null) _maxAmountController.text = salaryTypeAmountText(cap);
      _descriptionController.text = record.description;
      _isMandatory = record.isMandatory;
      _isActive = record.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _maxAmountController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final capText = _maxAmountController.text.trim();
    final cap = capText.isEmpty ? null : double.tryParse(capText);

    if (!widget.isEdit && _selectedCompanyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.isEmpty) {
      _warn('Please enter a deduction name');
      return;
    }
    if (_category == null) {
      _warn('Please select a category');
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
    if (capText.isNotEmpty && (cap == null || cap < 0)) {
      _warn('Please enter a valid maximum deduction cap');
      return;
    }
    // A percentage default is a rate, not an amount, so the cap only bounds a
    // fixed deduction (the serializer applies the same rule).
    if (!_isPercentage && cap != null && cap < amount!) {
      _warn('Maximum deduction cap cannot be less than the default amount');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': _selectedCompanyId,
      'deduction_name': name,
      'category': _category,
      'calculation_type': _calculationType,
      'default_amount': salaryTypeAmountText(amount!),
      // `null` means no cap; on edit it clears one that was set.
      'max_deduction_amount': cap == null ? null : salaryTypeAmountText(cap),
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
                  ? 'Edit Salary Deduction Type'
                  : 'Create Salary Deduction Type',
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
                    label: 'Deduction Name',
                    hint: 'e.g. Provident Fund, Mess Fooding',
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(_nameMaxLength),
                    ],
                  ),
                  const SizedBox(height: 16),

                  EntityFilterDropdown<SalaryTypeChoice>(
                    isRequired: true,
                    label: 'Category',
                    icon: Icons.category_outlined,
                    defaultValue: 'Select Category',
                    items: widget.categories,
                    displayText: (c) => c.label,
                    idOf: (c) => c.value,
                    selectedId: _category,
                    onChanged: (value) =>
                        setState(() => _category = value as String?),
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

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final amountField = CustomTextFormField(
                        isRequired: true,
                        controller: _amountController,
                        label: _isPercentage
                            ? 'Percentage of Gross Salary (%)'
                            : 'Default Amount (৳)',
                        hint: _isPercentage ? 'e.g. 10' : '0.00',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [InputFormatting.toDecimalPlaces()],
                      );
                      final capField = CustomTextFormField(
                        controller: _maxAmountController,
                        label: 'Maximum Deduction Cap (৳)',
                        hint: 'Optional, e.g. 8000.00',
                        textInputType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [InputFormatting.toDecimalPlaces()],
                      );

                      if (constraints.maxWidth > 500) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: amountField),
                            const SizedBox(width: 16),
                            Expanded(child: capField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          amountField,
                          const SizedBox(height: 16),
                          capField,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes about this deduction',
                    minLines: 3,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isMandatory,
                    onChanged: (value) => setState(() => _isMandatory = value),
                    title: const Text('Mandatory Deduction'),
                    subtitle: const Text(
                      'Compulsory for all eligible employees in payroll.',
                    ),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(salaryTypeStatusLabel(_isActive)),
                    subtitle: const Text(
                      'Active deduction types can be assigned in salary structures.',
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
                          ? 'Update Deduction Type'
                          : 'Create Deduction Type',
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
