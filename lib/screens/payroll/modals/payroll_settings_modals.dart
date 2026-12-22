import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/payroll/payroll_settings_models.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../widgets/general/text_item_display_widgets.dart';
import '../utils/payroll_settings_utils.dart';

/// Create / edit form for a company's payroll settings. Pops the **whole
/// record** as a request body — the update view validates it as one even
/// though the route is a PATCH — which the caller hands to the provider.
class PayrollSettingsFormModal extends StatefulWidget {
  final bool isEdit;
  final int companyId;
  final String companyName;
  final Map<String, String> frequencyChoices;
  final Map<String, String> currencyChoices;
  final Map<String, String> exemptionChoices;
  final PayrollSettingsModel? initialSettings;

  const PayrollSettingsFormModal({
    super.key,
    required this.isEdit,
    required this.companyId,
    required this.companyName,
    required this.frequencyChoices,
    required this.currencyChoices,
    required this.exemptionChoices,
    this.initialSettings,
  });

  @override
  State<PayrollSettingsFormModal> createState() =>
      _PayrollSettingsFormModalState();
}

class _PayrollSettingsFormModalState extends State<PayrollSettingsFormModal>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  final _formKey = GlobalKey<FormState>();

  final _frequencySearch = TextEditingController();
  final _currencySearch = TextEditingController();
  final _exemptionSearch = TextEditingController();

  late final TextEditingController _startDayController;
  late final TextEditingController _endDayController;
  late final TextEditingController _paymentDayController;
  late final TextEditingController _hoursController;
  late final TextEditingController _multiplierController;
  late final TextEditingController _fiscalStartController;
  late final TextEditingController _fiscalEndController;
  late final TextEditingController _exemptionAmountController;
  late final TextEditingController _taxPercentController;
  late final TextEditingController _rebatePercentController;
  late final TextEditingController _lateDaysController;
  late final TextEditingController _lateThresholdController;
  late final TextEditingController _latePercentController;

  late String _frequency;
  late String _currency;
  late String _exemptionType;
  late DateTime _fiscalStart;
  late DateTime _fiscalEnd;

  bool _useFixed30Days = true;
  bool _overtimeEnabled = true;
  bool _allowNegativePay = false;
  bool _roundToNearestCent = true;
  bool _taxEnabled = true;
  bool _autoTax = true;
  bool _roundTax = true;
  bool _autoDeductions = true;
  bool _latePenalty = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialSettings;
    final fiscal = defaultFiscalYear();

    _frequency = initial?.payrollFrequency ?? 'MONTHLY';
    _currency =
        initial?.currency ??
        (widget.currencyChoices.containsKey('BDT')
            ? 'BDT'
            : (widget.currencyChoices.keys.firstOrNull ?? 'BDT'));
    _exemptionType = initial?.exemptionType ?? 'FIXED';
    _fiscalStart = initial?.fiscalStart ?? fiscal.start;
    _fiscalEnd = initial?.fiscalEnd ?? fiscal.end;

    _startDayController = TextEditingController(
      text: (initial?.payPeriodStartDay ?? 1).toString(),
    );
    _endDayController = TextEditingController(
      text: (initial?.payPeriodEndDay ?? 31).toString(),
    );
    _paymentDayController = TextEditingController(
      text: (initial?.defaultPaymentDate ?? 5).toString(),
    );
    _hoursController = TextEditingController(
      text: (initial?.standardWorkingHoursPerDay ?? 8).toStringAsFixed(2),
    );
    _multiplierController = TextEditingController(
      text: (initial?.overtimeMultiplier ?? 1.5).toStringAsFixed(2),
    );
    _fiscalStartController = TextEditingController(
      text: formatPayrollDate(_fiscalStart),
    );
    _fiscalEndController = TextEditingController(
      text: formatPayrollDate(_fiscalEnd),
    );
    _exemptionAmountController = TextEditingController(
      text: (initial?.exemptionAmount ?? 450000).toString(),
    );
    _taxPercentController = TextEditingController(
      text: (initial?.companyTaxPercentage ?? 100).toStringAsFixed(2),
    );
    _rebatePercentController = TextEditingController(
      text: (initial?.rebatePercentage ?? 3).toStringAsFixed(2),
    );
    _lateDaysController = TextEditingController(
      text: (initial?.lateDaysAmount ?? 1).toStringAsFixed(2),
    );
    _lateThresholdController = TextEditingController(
      text: (initial?.lateDaysThreshold ?? 3).toString(),
    );
    _latePercentController = TextEditingController(
      text: (initial?.latePenaltyPercentage ?? 80).toStringAsFixed(2),
    );

    if (initial != null) {
      _useFixed30Days = initial.useFixed30Days;
      _overtimeEnabled = initial.overtimeCalculationEnabled;
      _allowNegativePay = initial.allowNegativePay;
      _roundToNearestCent = initial.roundToNearestCent;
      _taxEnabled = initial.taxCalculationEnabled;
      _autoTax = initial.autoCalculateTax;
      _roundTax = initial.roundTax;
      _autoDeductions = initial.autoCalculateStatutoryDeductions;
      _latePenalty = initial.allowLatePenalty;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _frequencySearch.dispose();
    _currencySearch.dispose();
    _exemptionSearch.dispose();
    _startDayController.dispose();
    _endDayController.dispose();
    _paymentDayController.dispose();
    _hoursController.dispose();
    _multiplierController.dispose();
    _fiscalStartController.dispose();
    _fiscalEndController.dispose();
    _exemptionAmountController.dispose();
    _taxPercentController.dispose();
    _rebatePercentController.dispose();
    _lateDaysController.dispose();
    _lateThresholdController.dispose();
    _latePercentController.dispose();
    super.dispose();
  }

  bool get _hasAutoTax => _taxEnabled && _autoTax;

  void _warn(String message, {int? tab}) {
    if (tab != null) _tabs.animateTo(tab);
    CustomToast.showToast(message, type: ToastType.warning);
  }

  /// Checks what the serializer and the model's `clean()` would refuse, so the
  /// user hears it here rather than from a 400 after filling everything in.
  /// On success pops the request body.
  void _submit() {
    final startDay = int.tryParse(_startDayController.text.trim());
    final endDay = int.tryParse(_endDayController.text.trim());
    final paymentDay = int.tryParse(_paymentDayController.text.trim());

    bool validDay(int? day) => day != null && day >= 1 && day <= 31;

    if (!validDay(startDay) || !validDay(endDay) || !validDay(paymentDay)) {
      _warn('Pay period and payment days must be between 1 and 31', tab: 0);
      return;
    }
    if (startDay! > endDay!) {
      _warn('Pay period end day must be on or after the start day', tab: 0);
      return;
    }

    final hours = double.tryParse(_hoursController.text.trim());
    if (hours == null || hours <= 0 || hours > 24) {
      _warn('Standard working hours must be between 0 and 24', tab: 1);
      return;
    }
    final multiplier = double.tryParse(_multiplierController.text.trim());
    if (multiplier == null || multiplier <= 0) {
      _warn('Overtime multiplier must be greater than 0', tab: 1);
      return;
    }

    final exemptionAmount = int.tryParse(
      _exemptionAmountController.text.trim(),
    );
    final taxPercent = double.tryParse(_taxPercentController.text.trim());
    final rebatePercent = double.tryParse(_rebatePercentController.text.trim());
    if (_hasAutoTax) {
      if (!_fiscalEnd.isAfter(_fiscalStart)) {
        _warn('Fiscal year end must be after the fiscal year start', tab: 2);
        return;
      }
      if (exemptionAmount == null || exemptionAmount < 0) {
        _warn('Please enter a valid exemption amount', tab: 2);
        return;
      }
      if (_exemptionType == 'PERCENTAGE' &&
          (exemptionAmount <= 0 || exemptionAmount >= 100)) {
        _warn('A percentage exemption must be between 0 and 100', tab: 2);
        return;
      }
      if (taxPercent == null || taxPercent <= 0 || taxPercent > 100) {
        _warn('Company tax percentage must be above 0 and at most 100', tab: 2);
        return;
      }
      if (rebatePercent == null || rebatePercent < 0 || rebatePercent > 100) {
        _warn('Rebate percentage must be between 0 and 100', tab: 2);
        return;
      }
    }

    final lateDays = double.tryParse(_lateDaysController.text.trim());
    final lateThreshold = int.tryParse(_lateThresholdController.text.trim());
    final latePercent = double.tryParse(_latePercentController.text.trim());
    if (_latePenalty) {
      if (lateDays == null || lateDays < 1) {
        _warn("Days' salary to deduct must be at least 1", tab: 3);
        return;
      }
      if (lateThreshold == null || lateThreshold < 1) {
        _warn('Late days threshold must be at least 1', tab: 3);
        return;
      }
      if (latePercent == null || latePercent < 0 || latePercent > 100) {
        _warn('Late penalty percentage must be between 0 and 100', tab: 3);
        return;
      }
    }

    Navigator.pop(context, <String, dynamic>{
      'company': widget.companyId,
      'payroll_frequency': _frequency,
      'currency': _currency,
      'pay_period_start_day': startDay,
      'pay_period_end_day': endDay,
      'default_payment_date': paymentDay,
      'use_fixed_30_days': _useFixed30Days,
      'overtime_calculation_enabled': _overtimeEnabled,
      'standard_working_hours_per_day': hours.toStringAsFixed(2),
      'overtime_multiplier': multiplier.toStringAsFixed(2),
      'allow_negative_pay': _allowNegativePay,
      'round_to_nearest_cent': _roundToNearestCent,
      'tax_calculation_enabled': _taxEnabled,
      'auto_calculate_tax': _autoTax,
      // Sent explicitly (false) rather than left out: the serializer refuses
      // "round tax" without "auto tax", and an update that omits the field is
      // checked against the value the record already holds.
      'round_tax': _hasAutoTax && _roundTax,
      'auto_calculate_statutory_deductions': _autoDeductions,
      // The tax details and the late penalty's numbers only mean something
      // while their switch is on; left out otherwise, as the web does, so
      // turning a switch off never overwrites what was configured.
      if (_hasAutoTax) ...{
        'fiscal_start': payrollSettingsDateParam(_fiscalStart),
        'fiscal_end': payrollSettingsDateParam(_fiscalEnd),
        'exemption_type': _exemptionType,
        'exemption_amount': exemptionAmount,
        'company_tax_percentage': taxPercent!.toStringAsFixed(2),
        'rebate_percentage': rebatePercent!.toStringAsFixed(2),
      },
      'allow_late_penalty': _latePenalty,
      if (_latePenalty) ...{
        'late_days_amount': lateDays!.toStringAsFixed(2),
        'late_days_threshold': lateThreshold,
        'late_penalty_percentage': latePercent!.toStringAsFixed(2),
      },
    });
  }

  Future<void> _pickDate({
    required DateTime current,
    required TextEditingController controller,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      onPicked(picked);
      controller.text = formatPayrollDate(picked);
    });
  }

  /// Fields side by side on a wide sheet, stacked on a narrow one.
  Widget _fieldRow(List<Widget> fields) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 600) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, field) in fields.indexed) ...[
                if (index > 0) const SizedBox(width: 16),
                Expanded(child: field),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0) const SizedBox(height: 16),
              field,
            ],
          ],
        );
      },
    );
  }

  Widget _switch({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: (v) => setState(() => onChanged(v)),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, style: Theme.of(context).textTheme.labelLarge),
    );
  }

  /// A dropdown over a `{key: label}` choice map. A key the server did not
  /// list (or a failed utils load) still shows as its own key.
  Widget _choiceDropdown({
    required String label,
    required Map<String, String> choices,
    required String selectedKey,
    required TextEditingController searchController,
    required ValueChanged<String> onChanged,
  }) {
    final labels = choices.values.toList(growable: false);
    return SearchableDropdown(
      isDense: false,
      isRequired: true,
      label: label,
      defaultValue: 'Select ${label.toLowerCase()}',
      selectedValue: choices[selectedKey] ?? selectedKey,
      values: labels,
      searchController: searchController,
      filterLocally: true,
      onChanged: (value) {
        if (value == null) return;
        for (final entry in choices.entries) {
          if (entry.value == value) {
            setState(() => onChanged(entry.key));
            break;
          }
        }
        searchController.clear();
      },
    );
  }

  /// The sheet's side margin, applied to the header, the company field, the tab
  /// bar, each tab page and the buttons separately (as the Company form does),
  /// so a tab page is not clipped against its neighbour while the tabs slide.
  static const EdgeInsets _sidePadding = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = widget.isEdit
        ? 'Edit Payroll Settings'
        : 'Create Payroll Settings';
    final submitLabel = widget.isEdit ? 'Update Settings' : 'Create Settings';

    final generalTab = <Widget>[
      _fieldRow([
        _choiceDropdown(
          label: 'Payroll Frequency',
          choices: widget.frequencyChoices,
          selectedKey: _frequency,
          searchController: _frequencySearch,
          onChanged: (key) => _frequency = key,
        ),
        _choiceDropdown(
          label: 'Currency',
          choices: widget.currencyChoices,
          selectedKey: _currency,
          searchController: _currencySearch,
          onChanged: (key) => _currency = key,
        ),
      ]),
      const SizedBox(height: 16),
      _fieldRow([
        CustomTextFormField(
          isRequired: true,
          label: 'Pay Period Start Day',
          hint: '1 - 31',
          controller: _startDayController,
          textInputType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
        ),
        CustomTextFormField(
          isRequired: true,
          label: 'Pay Period End Day',
          hint: '1 - 31',
          controller: _endDayController,
          textInputType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
        ),
        CustomTextFormField(
          isRequired: true,
          label: 'Default Payment Date',
          hint: '1 - 31',
          controller: _paymentDayController,
          textInputType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
        ),
      ]),
      const SizedBox(height: 8),
      _switch(
        title: 'Use Fixed 30 Days',
        subtitle: 'Standard month calculation.',
        value: _useFixed30Days,
        onChanged: (v) => _useFixed30Days = v,
      ),
    ];

    final overtimeTab = <Widget>[
      _switch(
        title: 'Enable Overtime Calculation',
        value: _overtimeEnabled,
        onChanged: (v) => _overtimeEnabled = v,
      ),
      if (_overtimeEnabled) ...[
        const SizedBox(height: 8),
        _fieldRow([
          CustomTextFormField(
            isRequired: true,
            label: 'Standard Working Hours Per Day',
            hint: 'e.g. 8',
            controller: _hoursController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          CustomTextFormField(
            isRequired: true,
            label: 'Overtime Multiplier',
            hint: 'e.g. 1.5',
            controller: _multiplierController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
        ]),
        const SizedBox(height: 8),
      ],
      _switch(
        title: 'Allow Negative Pay',
        value: _allowNegativePay,
        onChanged: (v) => _allowNegativePay = v,
      ),
      _switch(
        title: 'Round to Nearest Cent',
        value: _roundToNearestCent,
        onChanged: (v) => _roundToNearestCent = v,
      ),
    ];

    final taxTab = <Widget>[
      _switch(
        title: 'Enable Tax Calculation',
        value: _taxEnabled,
        onChanged: (v) => _taxEnabled = v,
      ),
      if (_taxEnabled) ...[
        _switch(
          title: 'Auto Calculate Tax',
          value: _autoTax,
          onChanged: (v) => _autoTax = v,
        ),
        if (_autoTax)
          _switch(
            title: 'Round Tax',
            subtitle:
                'Under 100: nearest 50 · 100 to 999: '
                'nearest 100 · 1,000 or more: nearest 500.',
            value: _roundTax,
            onChanged: (v) => _roundTax = v,
          ),
        _switch(
          title: 'Auto Calculate Statutory Deductions',
          value: _autoDeductions,
          onChanged: (v) => _autoDeductions = v,
        ),
      ],
      if (_hasAutoTax) ...[
        const SizedBox(height: 8),
        _fieldRow([
          CustomTextFormField(
            isRequired: true,
            label: 'Fiscal Year Start',
            hint: 'Select date',
            controller: _fiscalStartController,
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
            onTap: () => _pickDate(
              current: _fiscalStart,
              controller: _fiscalStartController,
              onPicked: (d) => _fiscalStart = d,
            ),
          ),
          CustomTextFormField(
            isRequired: true,
            label: 'Fiscal Year End',
            hint: 'Select date',
            controller: _fiscalEndController,
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
            onTap: () => _pickDate(
              current: _fiscalEnd,
              controller: _fiscalEndController,
              onPicked: (d) => _fiscalEnd = d,
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _fieldRow([
          _choiceDropdown(
            label: 'Exemption Type',
            choices: widget.exemptionChoices,
            selectedKey: _exemptionType,
            searchController: _exemptionSearch,
            onChanged: (key) => _exemptionType = key,
          ),
          CustomTextFormField(
            isRequired: true,
            label: _exemptionType == 'PERCENTAGE'
                ? 'Exemption Rate (%)'
                : 'Exemption Amount',
            hint: _exemptionType == 'PERCENTAGE' ? '1 - 99' : 'e.g. 450000',
            controller: _exemptionAmountController,
            textInputType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ]),
        const SizedBox(height: 16),
        _fieldRow([
          CustomTextFormField(
            isRequired: true,
            label: 'Company Tax Percentage (%)',
            hint: 'e.g. 100',
            controller: _taxPercentController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          CustomTextFormField(
            isRequired: true,
            label: 'Rebate Percentage (%)',
            hint: 'e.g. 3',
            controller: _rebatePercentController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
        ]),
      ],
    ];

    final lateTab = <Widget>[
      _switch(
        title: 'Allow Late Penalty',
        subtitle:
            'Kept in step with the company-wide Late '
            'rule in Attendance Pay Rules.',
        value: _latePenalty,
        onChanged: (v) => _latePenalty = v,
      ),
      if (_latePenalty) ...[
        const SizedBox(height: 8),
        _fieldRow([
          CustomTextFormField(
            isRequired: true,
            label: "No. of days' salary to deduct",
            hint: 'e.g. 1',
            controller: _lateDaysController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          CustomTextFormField(
            isRequired: true,
            label: 'Late Days Threshold',
            hint: 'e.g. 3',
            controller: _lateThresholdController,
            textInputType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          CustomTextFormField(
            isRequired: true,
            label: 'Late Penalty Percentage (%)',
            hint: 'e.g. 80',
            controller: _latePercentController,
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          'One penalty is deducted for every '
          'threshold-many late days.',
          style: theme.textTheme.labelLarge,
        ),
      ],
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          top: 8,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // `ModalHeaderSliverAppBar` is a sliver; this gives it its own
              // one-toolbar-high scroll view so it can sit above the tabs.
              Padding(
                padding: _sidePadding,
                child: SizedBox(
                  height: kToolbarHeight,
                  child: CustomScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    slivers: [
                      ModalHeaderSliverAppBar(
                        icon: widget.isEdit
                            ? Icons.edit_note_rounded
                            : Icons.add_circle_outline_rounded,
                        title: title,
                        onClose: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: _sidePadding.copyWith(top: 8),
                child: SearchableDropdown(
                  isDense: true,
                  isRequired: true,
                  enabled: false,
                  label: 'Company',
                  defaultValue: widget.companyName,
                  selectedValue: widget.companyName,
                  values: [widget.companyName],
                  onChanged: (_) {},
                ),
              ),
              Padding(
                padding: _sidePadding,
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: const [
                    TabHeader(
                      title: 'General',
                      icon: Icons.calendar_month_rounded,
                    ),
                    TabHeader(title: 'Overtime', icon: Icons.timelapse_rounded),
                    TabHeader(title: 'Tax', icon: Icons.percent_rounded),
                    TabHeader(title: 'Late Penalty', icon: Icons.alarm_rounded),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _PayrollTabPage(children: generalTab),
                    _PayrollTabPage(children: overtimeTab),
                    _PayrollTabPage(children: taxTab),
                    _PayrollTabPage(children: lateTab),
                  ],
                ),
              ),

              const Divider(height: 16),
              Padding(
                padding: _sidePadding,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _submit,
                      icon: Icon(
                        widget.isEdit
                            ? Icons.check_circle_outline_rounded
                            : Icons.save_rounded,
                      ),
                      label: Text(submitLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tab of the form. Kept alive, so a tab left and returned to keeps its
/// scroll position (its fields' values live in the form state either way).
class _PayrollTabPage extends StatefulWidget {
  final List<Widget> children;

  const _PayrollTabPage({required this.children});

  @override
  State<_PayrollTabPage> createState() => _PayrollTabPageState();
}

class _PayrollTabPageState extends State<_PayrollTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: widget.children,
    );
  }
}
