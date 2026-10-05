import 'package:material_ui/material_ui.dart';
import 'package:nexora/utils/input_formatting.dart';
import 'package:nexora/widgets/general/text_item_display_widgets.dart';

import '../../../models/leaveManagement/leave_policy_models.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/leave_policy_approval_workflow.dart';

class LeavePolicyFormModal extends StatefulWidget {
  final List<LeavePolicyCompanyModel> companies;
  final int? defaultCompanyId;
  final LeavePolicyDetailModel? initialData;

  const LeavePolicyFormModal.create({
    super.key,
    required this.companies,
    this.defaultCompanyId,
  }) : initialData = null;

  const LeavePolicyFormModal.edit({
    super.key,
    required this.companies,
    required LeavePolicyDetailModel this.initialData,
  }) : defaultCompanyId = null;

  bool get isEdit => initialData != null;

  @override
  State<LeavePolicyFormModal> createState() => _LeavePolicyFormModalState();
}

class _LeavePolicyFormModalState extends State<LeavePolicyFormModal> {
  final _companySearchController = TextEditingController();
  final _leaveTypeController = TextEditingController();
  final _daysPerYearController = TextEditingController(text: '0');
  final _maxCarryForwardController = TextEditingController(text: '0');
  final _termsController = TextEditingController();
  final _eligibilityController = TextEditingController();
  final _maxBalanceController = TextEditingController();
  final _encashmentsPerYearController = TextEditingController(text: '2');
  final _encashmentPolicyController = TextEditingController(text: '10.00');
  final _workDaysRequiredController = TextEditingController();
  final _leaveDaysEarnedController = TextEditingController();

  int? _companyId;
  bool _isPaid = true;
  bool _isActive = true;
  bool _isSpecialLeave = false;
  bool _includeHolidays = false;
  bool _allowDocumentUpload = false;
  bool _allowPreviousDate = false;
  bool _includeEarnedLeave = false;
  bool _lineManagerEnabled = false;
  bool _departmentLeadEnabled = false;
  bool _skipLineManager = false;
  bool _skipDepartmentLead = false;

  @override
  void initState() {
    super.initState();
    _companyId = widget.defaultCompanyId ?? widget.companies.firstOrNull?.id;
    final data = widget.initialData;
    if (data != null) _applyInitialData(data);
  }

  void _applyInitialData(LeavePolicyDetailModel data) {
    _companyId = data.companyId;
    _leaveTypeController.text = data.leaveType;
    _daysPerYearController.text = data.leaveDaysPerYear.toString();
    _maxCarryForwardController.text = data.maxCarryForwardDays.toString();
    _termsController.text = data.termsAndConditions;
    _eligibilityController.text = data.employeeEligibility?.toString() ?? '';
    _maxBalanceController.text = data.maxEarnedLeaveBalance?.toString() ?? '';
    _encashmentsPerYearController.text =
        data.encashmentRequestsPerYear?.toString() ?? '';
    _encashmentPolicyController.text = data.encashmentPolicy == null
        ? ''
        : data.encashmentPolicy!.toStringAsFixed(2);
    _workDaysRequiredController.text = data.numberOfDays?.toString() ?? '';
    _leaveDaysEarnedController.text =
        data.leaveEarnedForNumberOfDays?.toString() ?? '';
    _isPaid = data.isPaid;
    _isActive = data.isActive;
    _isSpecialLeave = data.isSpecialLeave;
    _includeHolidays = data.includeHolidays;
    _allowDocumentUpload = data.allowDocumentUpload;
    _allowPreviousDate = data.allowPreviousDate;
    _includeEarnedLeave = data.includeEarnedLeave;
    _lineManagerEnabled = data.isLineManagerFirstSignatory;
    _departmentLeadEnabled = data.isDepartmentLeadFirstSignatory;
    _skipLineManager = data.skipLineManagerIfInSignatory;
    _skipDepartmentLead = data.skipDepartmentLeadIfInSignatory;
  }

  @override
  void dispose() {
    _companySearchController.dispose();
    _leaveTypeController.dispose();
    _daysPerYearController.dispose();
    _maxCarryForwardController.dispose();
    _termsController.dispose();
    _eligibilityController.dispose();
    _maxBalanceController.dispose();
    _encashmentsPerYearController.dispose();
    _encashmentPolicyController.dispose();
    _workDaysRequiredController.dispose();
    _leaveDaysEarnedController.dispose();
    super.dispose();
  }

  void _setSpecialLeave(bool? value) {
    setState(() {
      _isSpecialLeave = value ?? false;
      if (value == true) _maxCarryForwardController.text = '0';
    });
  }

  void _setEarnedLeave(bool? value) {
    setState(() {
      _includeEarnedLeave = value ?? false;
      if (value == true) {
        _daysPerYearController.text = '0';
        _maxCarryForwardController.text = '0';
      }
    });
  }

  void _submit() {
    if (_companyId == null) return _warn('Please select a company');
    if (_leaveTypeController.text.trim().isEmpty) {
      return _warn('Please enter a leave type name');
    }
    final daysPerYear = int.tryParse(_daysPerYearController.text.trim());
    final carryForward = int.tryParse(_maxCarryForwardController.text.trim());
    if (daysPerYear == null || daysPerYear < 0) {
      return _warn('Days per year must be zero or greater');
    }
    if (carryForward == null || carryForward < 0) {
      return _warn('Max carry forward must be zero or greater');
    }

    final payload = <String, dynamic>{
      'company': _companyId,
      'leave_type': _leaveTypeController.text.trim(),
      'leave_days_per_year': _includeEarnedLeave ? 0 : daysPerYear,
      'max_carry_forward_days': (_isSpecialLeave || _includeEarnedLeave)
          ? 0
          : carryForward,
      'is_paid': _isPaid,
      'terms_and_conditions': _termsController.text.trim(),
      'include_holidays': _includeHolidays,
      'is_department_lead_first_signatory': _departmentLeadEnabled,
      'is_line_manager_first_signatory': _lineManagerEnabled,
      'skip_line_manager_if_in_signatory':
          _lineManagerEnabled && _skipLineManager,
      'skip_department_lead_if_in_signatory':
          _departmentLeadEnabled && _skipDepartmentLead,
      'include_earned_leave': _includeEarnedLeave,
      'is_special_leave': _isSpecialLeave,
      'allow_document_upload': _allowDocumentUpload,
      'allow_previous_date': _allowPreviousDate,
      'is_active': _isActive,
    };

    if (_includeEarnedLeave) {
      final eligibility = _requiredInt(
        _eligibilityController,
        'Eligibility months',
      );
      final requests = _requiredInt(
        _encashmentsPerYearController,
        'Encashments per year',
      );
      final workDays = _requiredInt(
        _workDaysRequiredController,
        'Work days required',
      );
      final earnedDays = _requiredInt(
        _leaveDaysEarnedController,
        'Leave days earned',
      );
      final maxBalance = _requiredInt(
        _maxBalanceController,
        'Max earned leave balance',
      );
      final encashmentPolicy = double.tryParse(
        _encashmentPolicyController.text.trim(),
      );
      if (eligibility == null ||
          requests == null ||
          workDays == null ||
          earnedDays == null ||
          maxBalance == null) {
        return;
      }
      if (encashmentPolicy == null ||
          encashmentPolicy < 0 ||
          encashmentPolicy > 100) {
        return _warn('Encashment policy must be between 0 and 100');
      }
      payload.addAll({
        // The backend field is intentionally misspelled in the API contract.
        'employee_eligibilty': eligibility,
        'encashment_requests_per_year': requests,
        'number_of_days': workDays,
        'leave_earned_for_number_of_days': earnedDays,
        'encashment_policy': encashmentPolicy.toStringAsFixed(2),
        'max_earned_leave_balance': maxBalance,
      });
    }
    Navigator.pop(context, payload);
  }

  int? _requiredInt(TextEditingController controller, String label) {
    final value = int.tryParse(controller.text.trim());
    if (value == null || value < 0) {
      _warn('$label must be zero or greater');
      return null;
    }
    return value;
  }

  void _warn(String message) {
    CustomToast.showToast(message, type: ToastType.warning);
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
              icon: widget.isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: widget.isEdit
                  ? 'Edit Leave Policy'
                  : 'Create Leave Policy',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  _sectionHeader(
                    icon: Icons.badge_outlined,
                    title: 'BASIC INFORMATION',
                  ),

                  CompanyFilterDropdown<LeavePolicyCompanyModel>(
                    isRequired: true,
                    items: widget.companies,
                    displayText: (company) => company.name,
                    idOf: (company) => company.id,
                    selectedId: _companyId,
                    searchController: _companySearchController,
                    onChanged: (value) =>
                        setState(() => _companyId = value as int?),
                  ),
                  const SizedBox(height: 16),
                  _basicFields(context),
                  const SizedBox(height: 12),

                  _toggle(
                    title: 'Paid Leave',
                    value: _isPaid,
                    onChanged: (v) {
                      setState(() => _isPaid = v ?? false);
                    }
                  ),
                  _toggle(
                    title: 'Active Policy',
                    value: _isActive,
                    onChanged: (v) {
                      setState(() => _isActive = v ?? false);
                    }
                  ),
                  _toggle(
                    title: 'Special Leave',
                    value: _isSpecialLeave,
                    onChanged: _setSpecialLeave,
                  ),

                  const SizedBox(height: 24),

                  _sectionHeader(
                    icon: Icons.tune_rounded,
                    title: 'APPLICATION RULES',
                  ),

                  _toggle(
                    title: 'Include Holidays & Weekends',
                    value: _includeHolidays,
                    onChanged: (v) => setState(() => _includeHolidays = v ?? false),
                  ),
                  _toggle(
                    title: 'Allow Document Upload',
                    value: _allowDocumentUpload,
                    onChanged: (v) => setState(() => _allowDocumentUpload = v ?? false),
                  ),
                  _toggle(
                    title: 'Allow Backdated Requests',
                    value: _allowPreviousDate,
                    onChanged: (v) => setState(() => _allowPreviousDate = v ?? false),
                  ),

                  const SizedBox(height: 24),

                  _sectionHeader(
                    icon: Icons.description_outlined,
                    title: 'TERMS & CONDITIONS',
                  ),

                  CustomTextFormField(
                    controller: _termsController,
                    hint:
                    'Enter policy terms, conditions, or special instructions...',
                    minLines: 3,
                    maxLines: 6,
                  ),

                  const SizedBox(height: 24),

                  _sectionHeader(
                    icon: Icons.savings_outlined,
                    title: 'EARNED LEAVE & ENCASEMENT SETTINGS',
                  ),

                  _toggle(
                    title: 'Enable Earned Leave',
                    subtitle: 'Enable earned leave to configure accrual, balance, and encashment rules.',
                    value: _includeEarnedLeave,
                    onChanged: _setEarnedLeave
                  ),
                  if (_includeEarnedLeave)...[
                    const SizedBox(height: 12),
                    _earnedLeaveFields(context)
                  ],

                  const SizedBox(height: 24),

                  LeavePolicyApprovalWorkflow(
                    lineManagerEnabled: _lineManagerEnabled,
                    departmentLeadEnabled: _departmentLeadEnabled,
                    skipLineManagerIfSignatory: _skipLineManager,
                    skipDepartmentLeadIfSignatory: _skipDepartmentLead,
                    onLineManagerChanged: (value) => setState(() {
                      _lineManagerEnabled = value;
                      if (!value) _skipLineManager = false;
                    }),
                    onDepartmentLeadChanged: (value) => setState(() {
                      _departmentLeadEnabled = value;
                      if (!value) _skipDepartmentLead = false;
                    }),
                    onSkipLineManagerChanged: (value) =>
                        setState(() => _skipLineManager = value),
                    onSkipDepartmentLeadChanged: (value) =>
                        setState(() => _skipDepartmentLead = value),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(widget.isEdit ? Icons.save_rounded : Icons.add),
                    label: Text(
                      widget.isEdit ? 'Update Policy' : 'Create Policy',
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

  Widget _basicFields(BuildContext context) {
    final fields = [
      CustomTextFormField(
        isRequired: true,
        controller: _leaveTypeController,
        label: 'Leave Type Name',
        hint: 'e.g. Casual Leave',
      ),
      CustomTextFormField(
        controller: _daysPerYearController,
        label: 'Days Per Year',
        enabled: !_includeEarnedLeave,
        textInputType: TextInputType.number,
        inputFormatters: [InputFormatting.digitsOnly],
      ),
      CustomTextFormField(
        controller: _maxCarryForwardController,
        label: 'Max Carry Forward',
        enabled: !_isSpecialLeave && !_includeEarnedLeave,
        textInputType: TextInputType.number,
        inputFormatters: [InputFormatting.digitsOnly],
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: fields[0]),
              const SizedBox(width: 16),
              Expanded(child: fields[1]),
              const SizedBox(width: 16),
              Expanded(child: fields[2]),
            ],
          );
        }
        return Column(
          children: [
            fields[0],
            const SizedBox(height: 16),
            fields[1],
            const SizedBox(height: 16),
            fields[2],
          ],
        );
      },
    );
  }

  Widget _earnedLeaveFields(BuildContext context) {
    final fields = <Widget>[
      _numberField(_eligibilityController, 'Eligibility (Months)', 'e.g. 6'),
      _numberField(_maxBalanceController, 'Max Balance (Days)', 'e.g. 40'),
      _numberField(
        _encashmentsPerYearController,
        'Encashments / Year',
        'e.g. 2',
      ),
      CustomTextFormField(
        controller: _encashmentPolicyController,
        label: 'Encashment Policy (%)',
        hint: 'e.g. 10.00',
        textInputType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          InputFormatting.toDecimalPlaces(decimalPlaces: 2)
        ],
      ),
      _numberField(
        _workDaysRequiredController,
        'Work Days Required',
        'e.g. 18',
      ),
      _numberField(_leaveDaysEarnedController, 'Leave Days Earned', 'e.g. 1'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 4 : 2;
        final width = (constraints.maxWidth - ((columns - 1) * 12)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 16,
          children: [
            for (final field in fields) SizedBox(width: width, child: field),
          ],
        );
      },
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    String hint,
  ) {
    return CustomTextFormField(
      controller: controller,
      label: label,
      hint: hint,
      textInputType: TextInputType.number,
      inputFormatters: [InputFormatting.digitsOnly],
    );
  }

  Widget _sectionHeader({required IconData icon, required String title}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      color: Colors.blueGrey.withAlpha(40),
      child: IconLeadingRow(
        icon: icon,
        child: Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Text(
            title,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }

  Widget _toggle({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool?> onChanged
  }) {
    return Material(
      color: Colors.transparent,
      child: CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(
          title,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        subtitle: subtitle != null ? Text(
          subtitle,
          style: Theme.of(context).textTheme.labelMedium,
        ) : null,
        value: value,
        onChanged: onChanged,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
