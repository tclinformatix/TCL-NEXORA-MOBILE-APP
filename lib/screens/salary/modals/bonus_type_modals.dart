import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/salary/bonus_type_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/bonus_utils.dart';
import '../utils/salary_type_utils.dart';

/// Create and edit form for a bonus type. It validates locally and pops the
/// request payload; the caller sends it (`BonusTypeProvider.createBonusType` /
/// `BonusTypeDetailsProvider.updateBonusType`).
///
/// Which amount field shows depends on the calculation type: a fixed type has
/// an amount, a percentage one a share of salary, a performance one an optional
/// baseline. The field a type doesn't use is sent as `null`, which is how
/// switching type on edit clears the old one.
///
/// Edit seeds itself from [initial] and shows the company read-only: a record
/// cannot move companies and the update payload does not carry one.
class BonusTypeFormModal extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> calculationTypes;
  final int? defaultCompanyId;
  final BonusTypeDetailModel? initial;

  const BonusTypeFormModal({
    super.key,
    required this.companies,
    required this.calculationTypes,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  State<BonusTypeFormModal> createState() => _BonusTypeFormModalState();
}

class _BonusTypeFormModalState extends State<BonusTypeFormModal> {
  /// `BonusType.bonus_name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _percentageController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();

  int? _selectedCompanyId;
  String? _calculationType;
  bool _isTaxable = true;
  bool _isRecurring = false;
  bool _isActive = true;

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
      _nameController.text = record.bonusName;
      _calculationType = record.calculationType;
      final amount = record.defaultAmount;
      if (amount != null) _amountController.text = salaryTypeAmountText(amount);
      final percentage = record.percentage;
      if (percentage != null) {
        _percentageController.text = salaryTypeAmountText(percentage);
      }
      _descriptionController.text = record.description;
      _isTaxable = record.isTaxable;
      _isRecurring = record.isRecurring;
      _isActive = record.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _percentageController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    super.dispose();
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final type = _calculationType;

    if (!widget.isEdit && _selectedCompanyId == null) {
      _warn('Please select a company');
      return;
    }
    if (name.length < 3) {
      _warn('Bonus name must be at least 3 characters long');
      return;
    }
    if (type == null) {
      _warn('Please select a calculation type');
      return;
    }
    final amountError = validateBonusTypeAmounts(
      calculationType: type,
      amountText: _amountController.text,
      percentageText: _percentageController.text,
    );
    if (amountError != null) {
      _warn(amountError);
      return;
    }

    final amount = double.tryParse(_amountController.text.trim());
    final percentage = double.tryParse(_percentageController.text.trim());
    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': _selectedCompanyId,
      'bonus_name': name,
      'calculation_type': type,
      'default_amount': type != 'PERCENTAGE' && amount != null
          ? salaryTypeAmountText(amount)
          : null,
      'percentage': type == 'PERCENTAGE' && percentage != null
          ? salaryTypeAmountText(percentage)
          : null,
      'is_taxable': _isTaxable,
      'is_recurring': _isRecurring,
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
    final type = _calculationType;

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
              title: widget.isEdit ? 'Edit Bonus Type' : 'Create Bonus Type',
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
                    label: 'Bonus Name',
                    hint: 'e.g. Eid Bonus, Performance Bonus',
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
                    selectedId: type,
                    onChanged: (value) =>
                        setState(() => _calculationType = value as String?),
                  ),
                  const SizedBox(height: 16),

                  if (type == 'PERCENTAGE') ...[
                    CustomTextFormField(
                      isRequired: true,
                      controller: _percentageController,
                      label: 'Percentage of Salary (%)',
                      hint: 'e.g. 50',
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [InputFormatting.toDecimalPlaces()],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Worked out from each employee\'s salary when a bonus is raised.',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ] else if (type != null) ...[
                    CustomTextFormField(
                      isRequired: type == 'FIXED',
                      controller: _amountController,
                      label: type == 'PERFORMANCE'
                          ? 'Baseline Amount (৳)'
                          : 'Default Amount (৳)',
                      hint: type == 'PERFORMANCE' ? 'Optional' : '0.00',
                      textInputType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [InputFormatting.toDecimalPlaces()],
                    ),
                  ],
                  const SizedBox(height: 16),

                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Optional notes or policy guidelines',
                    minLines: 3,
                    maxLines: 5,
                  ),
                  const SizedBox(height: 8),

                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isTaxable,
                    onChanged: (value) => setState(() => _isTaxable = value),
                    title: const Text('Taxable'),
                    subtitle: const Text('Subject to payroll tax withholding.'),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isRecurring,
                    onChanged: (value) => setState(() => _isRecurring = value),
                    title: const Text('Recurring'),
                    subtitle: const Text('Given every year.'),
                  ),
                  SwitchListTile.adaptive(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                    title: Text(salaryTypeStatusLabel(_isActive)),
                    subtitle: const Text(
                      'Active bonus types can be raised for employees.',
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
                      widget.isEdit ? 'Update Bonus Type' : 'Create Bonus Type',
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
