import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/offboarding_common_models.dart';
import '../../../models/offboarding/termination_models.dart';
import '../../../providers/offboardingProviders/offboarding_form_provider.dart';
import '../../../repositories/offboardingRepositories/offboarding_repository_base.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/exit_date_utils.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/offboarding_widgets.dart';

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// [wanted] when the choices have it, else the first choice (or null for none).
String? _choiceOrFirst(Map<String, String> choices, String wanted) {
  if (choices.containsKey(wanted)) return wanted;
  return choices.isEmpty ? null : choices.keys.first;
}

/// Create and edit form for a termination. It validates locally, then saves
/// through [onSave] (the list provider's `createTermination`, the details
/// provider's `updateTermination`) and stays open until that succeeds, so a
/// rejected save keeps what was typed.
///
/// A termination names its type, reason and who initiated it, the company's
/// notice-period policy it is filed under and the day the notice starts; the
/// notice length defaults to the policy's and HR may agree another. A mutual kind
/// (mutual agreement, early retirement, voluntary redundancy) also needs a
/// settlement amount and the employee's acknowledged agreement. Payment in lieu,
/// comments and two documents are optional. The policy list is the company's
/// paged, server-searched one and lives in a provider owned by this form
/// ([OffboardingFormProvider]).
///
/// Creating (an [employeeSource]) first shows the company (it only scopes the
/// lookups and is never submitted, so it is read-only) and picks the employee.
/// Editing ([initial]) says whose termination it is and can't change that.
class TerminationFormModal extends StatelessWidget {
  final OffboardingNoticePolicySource policySource;
  final OffboardingEmployeeSource? employeeSource;
  final TerminationChoices choices;

  /// The company whose policies (and employees) the form lists.
  final int? companyId;

  /// The create form shows the company it is filing under.
  final List<OffboardingCompanyModel> companies;
  final TerminationDetailModel? initial;

  /// Sends the form. Null means the save failed (the caller has said why) and
  /// the form stays open, keeping what was typed; anything else closes it with
  /// that value.
  final Future<Object?> Function(TerminationFormData data) onSave;

  const TerminationFormModal({
    super.key,
    required this.policySource,
    required this.onSave,
    this.employeeSource,
    required this.choices,
    required this.companyId,
    this.companies = const [],
    this.initial,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => OffboardingFormProvider(
        policySource: policySource,
        employeeSource: initial == null ? employeeSource : null,
        companyId: companyId,
      ),
      child: _TerminationForm(
        choices: choices,
        companyId: companyId,
        companies: companies,
        pickEmployee: initial == null && employeeSource != null,
        initial: initial,
        onSave: onSave,
      ),
    );
  }
}

class _TerminationForm extends StatefulWidget {
  final TerminationChoices choices;
  final int? companyId;
  final List<OffboardingCompanyModel> companies;
  final bool pickEmployee;
  final TerminationDetailModel? initial;
  final Future<Object?> Function(TerminationFormData data) onSave;

  const _TerminationForm({
    required this.choices,
    required this.companyId,
    required this.companies,
    required this.pickEmployee,
    required this.initial,
    required this.onSave,
  });

  @override
  State<_TerminationForm> createState() => _TerminationFormState();
}

class _TerminationFormState extends State<_TerminationForm> {
  static const int _textMaxLength = 1000;
  bool _saving = false;

  final _startController = TextEditingController();
  final _daysController = TextEditingController();
  final _paymentController = TextEditingController();
  final _settlementController = TextEditingController();
  final _detailsController = TextEditingController();
  final _commentsController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _typeSearchController = TextEditingController();
  final _reasonSearchController = TextEditingController();
  final _initiatedBySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _policySearchController = TextEditingController();

  final Map<TextEditingController, Timer?> _timers = {};
  final Map<TextEditingController, String> _searched = {};

  OffboardingFormProvider? _provider;
  OffboardingEmployeeOption? _employee;
  String? _type;
  String? _reason;
  String? _initiatedBy;
  int? _policyId;
  DateTime? _startDate;
  bool _agreement = false;
  PlatformFile? _letter;
  PlatformFile? _supportingDocument;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    // Typing a day count moves the last working day.
    _daysController.addListener(() => setState(() {}));

    // SearchableDropdown's search box has no onChanged of its own, so each
    // server search is driven by listening on its controller.
    _bind(_employeeSearchController, (p, q) => p.searchEmployees(q));
    _bind(_policySearchController, (p, q) => p.searchPolicies(q));

    final record = widget.initial;
    if (record != null) {
      _type = record.type;
      _reason = record.reason;
      _initiatedBy = record.initiatedBy;
      _policyId = record.noticePeriodTypeId;
      _daysController.text = record.actualNoticePeriodDays?.toString() ?? '';
      _setStart(record.noticePeriodStartDate);
      final payment = record.paymentInLieuAmount;
      if (payment != null) _paymentController.text = payment.toStringAsFixed(2);
      final settlement = record.settlementAmount;
      if (settlement != null) {
        _settlementController.text = settlement.toStringAsFixed(2);
      }
      _agreement = record.employeeAgreement;
      _detailsController.text = record.reasonDetails ?? '';
      _commentsController.text = record.employeeComments ?? '';
    } else {
      final choices = widget.choices;
      _type = _choiceOrFirst(choices.types, terminationDefaultType);
      _reason = _choiceOrFirst(choices.reasons, terminationDefaultReason);
      _initiatedBy = _choiceOrFirst(
        choices.initiatedBy,
        terminationDefaultInitiatedBy,
      );
      _setStart(_today());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<OffboardingFormProvider>();
      _provider = provider;
      provider.addListener(_pickDefaultPolicy);
      provider.load();
    });
  }

  @override
  void dispose() {
    _provider?.removeListener(_pickDefaultPolicy);
    for (final timer in _timers.values) {
      timer?.cancel();
    }
    _startController.dispose();
    _daysController.dispose();
    _paymentController.dispose();
    _settlementController.dispose();
    _detailsController.dispose();
    _commentsController.dispose();
    _companySearchController.dispose();
    _typeSearchController.dispose();
    _reasonSearchController.dispose();
    _initiatedBySearchController.dispose();
    _employeeSearchController.dispose();
    _policySearchController.dispose();
    super.dispose();
  }

  void _bind(
    TextEditingController controller,
    Future<void> Function(OffboardingFormProvider, String) search,
  ) {
    controller.addListener(() {
      _timers[controller]?.cancel();
      _timers[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        final text = controller.text.trim();
        // A pick empties the box; that only needs a search when the list was
        // last searched for something.
        if (text == (_searched[controller] ?? '')) return;
        _searched[controller] = text;
        search(context.read<OffboardingFormProvider>(), text);
      });
    });
  }

  /// The web starts a new termination on the company's first policy.
  void _pickDefaultPolicy() {
    final provider = _provider;
    if (provider == null || _isEdit || _policyId != null) return;
    if (provider.policies.isEmpty) return;
    _applyPolicy(provider.policies.first);
  }

  void _applyPolicy(OffboardingNoticePolicyOption policy) {
    if (!mounted) return;
    setState(() {
      _policyId = policy.id;
      _daysController.text = policy.days.toString();
    });
  }

  void _setStart(DateTime? date) {
    _startDate = date;
    _startController.text = date == null ? '' : offboardingApiDate(date);
  }

  OffboardingNoticePolicyOption? _selectedPolicy(
    List<OffboardingNoticePolicyOption> options,
  ) {
    for (final option in options) {
      if (option.id == _policyId) return option;
    }
    return null;
  }

  /// [loaded] plus the record's own policy when the loaded page doesn't hold it
  /// (it may be on a later page).
  List<OffboardingNoticePolicyOption> _withOwnPolicy(
    List<OffboardingNoticePolicyOption> loaded,
  ) {
    final record = widget.initial;
    final id = record?.noticePeriodTypeId;
    if (record == null || id == null || loaded.any((p) => p.id == id)) {
      return loaded;
    }
    return [
      OffboardingNoticePolicyOption(
        id: id,
        name: record.noticePeriodTypeDisplay,
        days:
            record.noticePeriodPolicyDays ??
            record.standardNoticePeriodDays ??
            0,
      ),
      ...loaded,
    ];
  }

  Future<void> _pickStart() async {
    final today = _today();
    // HR files after the fact as well, so any date will do.
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _startDate ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _setStart(picked));
  }

  int? get _days => int.tryParse(_daysController.text.trim());

  /// The notice that applies: the days typed, else the policy's own.
  int? _noticeDays(OffboardingNoticePolicyOption? policy) =>
      _days ?? policy?.days;

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  Future<void> _submit(OffboardingFormProvider provider) async {
    if (_saving) return;
    final policy = _selectedPolicy(_withOwnPolicy(provider.policies));
    final days = _days;
    final start = _startDate;
    final details = _detailsController.text.trim();
    final payment = double.tryParse(_paymentController.text.trim());
    final settlement = double.tryParse(_settlementController.text.trim());
    final mutual = isTerminationMutualType(_type);

    String? problem;
    if (widget.pickEmployee && _employee == null) {
      problem = 'Please select an employee';
    } else if (_type == null) {
      problem = 'Please select a termination type';
    } else if (_reason == null) {
      problem = 'Please select a termination reason';
    } else if (_initiatedBy == null) {
      problem = 'Please select who initiated the termination';
    } else if (policy == null) {
      problem = 'Please select a notice period policy';
    } else if (start == null) {
      problem = 'Please select the notice start date';
    } else if (_reason == terminationOtherReason && details.isEmpty) {
      problem = 'Reason details are required when the reason is "Other"';
    } else if (_daysController.text.trim().isNotEmpty &&
        (days == null || days < 0 || days > offboardingMaxNoticeDays)) {
      problem =
          'The notice period must be between 0 and $offboardingMaxNoticeDays days';
    } else if (payment != null && payment > offboardingMaxAmount) {
      problem = 'The payment in lieu amount is too large';
    } else if (mutual && (settlement == null || settlement <= 0)) {
      problem = 'A settlement amount is required for this termination type';
    } else if (settlement != null && settlement > offboardingMaxAmount) {
      problem = 'The settlement amount is too large';
    } else if (mutual && !_agreement) {
      problem =
          "The employee's agreement is required for this termination type";
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    setState(() => _saving = true);
    final result = await widget.onSave(
      TerminationFormData(
        employeeId: widget.pickEmployee ? _employee!.employeeId : null,
        type: _type!,
        reason: _reason!,
        initiatedBy: _initiatedBy!,
        reasonDetails: details,
        policyId: policy!.id,
        noticeDays: days,
        startDate: start!,
        paymentInLieu: payment,
        settlementAmount: settlement,
        employeeAgreement: _agreement,
        employeeComments: _commentsController.text.trim(),
        letter: _letter,
        supportingDocument: _supportingDocument,
      ),
    );
    if (!mounted) return;
    if (result == null) {
      setState(() => _saving = false);
      return;
    }
    Navigator.pop(context, result);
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
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit ? 'Edit Termination' : 'New Termination',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _choiceDropdown({
    required String label,
    required IconData icon,
    required Map<String, String> items,
    required String? selected,
    required TextEditingController controller,
    required ValueChanged<String?> onPicked,
  }) {
    return EntityFilterDropdown<MapEntry<String, String>>(
      isRequired: true,
      label: label,
      icon: icon,
      defaultValue: 'Select ${label.replaceFirst('Termination ', '')}',
      items: items.entries.toList(),
      displayText: (entry) => entry.value,
      idOf: (entry) => entry.key,
      selectedId: selected,
      searchController: controller,
      filterLocally: true,
      onChanged: (id) => setState(() => onPicked(id as String?)),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<OffboardingFormProvider>();
    final theme = Theme.of(context);
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final policies = _withOwnPolicy(provider.policies);
    final policy = _selectedPolicy(policies);
    final record = widget.initial;
    final choices = widget.choices;
    final mutual = isTerminationMutualType(_type);
    final isOther = _reason == terminationOtherReason;

    final start = _startDate;
    final noticeDays = _noticeDays(policy);
    final lastDay = start == null || noticeDays == null
        ? null
        : start.add(Duration(days: noticeDays));
    // With no notice the termination takes effect the same day, otherwise the day
    // after the last working day (the model's own rule).
    final effectiveDay = lastDay == null
        ? null
        : (noticeDays == 0 ? lastDay : lastDay.add(const Duration(days: 1)));

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (record != null) ...[
            _FixedEmployeeSummary(employee: record.employee),
            const SizedBox(height: 16),
          ],

          if (widget.pickEmployee) ...[
            if (widget.companies.isNotEmpty) ...[
              CompanyFilterDropdown<OffboardingCompanyModel>(
                isRequired: true,
                enabled: false,
                items: widget.companies,
                displayText: (c) => c.name,
                idOf: (c) => c.id,
                selectedId: widget.companyId,
                searchController: _companySearchController,
                filterLocally: true,
                onChanged: (_) {},
              ),
              const SizedBox(height: 16),
            ],
            EntityFilterDropdown<OffboardingEmployeeOption>(
              isRequired: true,
              label: 'Employee',
              icon: Icons.person_outline_rounded,
              defaultValue: 'Select Employee',
              items: provider.employees,
              displayText: (e) => e.label,
              idOf: (e) => e.employeeId,
              selectedId: _employee?.employeeId,
              searchController: _employeeSearchController,
              isLoading: loading,
              hasMore: provider.employeesHasMore,
              isLoadingMore: provider.employeesLoadingMore,
              onLoadMore: provider.loadMoreEmployees,
              onChanged: (id) {
                OffboardingEmployeeOption? picked;
                for (final e in provider.employees) {
                  if (e.employeeId == id) picked = e;
                }
                setState(() => _employee = picked);
                _employeeSearchController.clear();
              },
            ),
            const SizedBox(height: 16),
          ],

          _choiceDropdown(
            label: 'Termination Type',
            icon: Icons.category_outlined,
            items: choices.types,
            selected: _type,
            controller: _typeSearchController,
            onPicked: (value) => _type = value,
          ),
          const SizedBox(height: 16),

          _choiceDropdown(
            label: 'Termination Reason',
            icon: Icons.help_outline_rounded,
            items: choices.reasons,
            selected: _reason,
            controller: _reasonSearchController,
            onPicked: (value) => _reason = value,
          ),
          const SizedBox(height: 16),

          _choiceDropdown(
            label: 'Initiated By',
            icon: Icons.assignment_ind_outlined,
            items: choices.initiatedBy,
            selected: _initiatedBy,
            controller: _initiatedBySearchController,
            onPicked: (value) => _initiatedBy = value,
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<OffboardingNoticePolicyOption>(
            isRequired: true,
            label: 'Notice Period Policy',
            icon: Icons.policy_outlined,
            defaultValue: 'Select Notice Period Policy',
            items: policies,
            displayText: (p) => p.label,
            idOf: (p) => p.id,
            selectedId: _policyId,
            searchController: _policySearchController,
            isLoading: loading,
            hasMore: provider.policiesHasMore,
            isLoadingMore: provider.policiesLoadingMore,
            onLoadMore: provider.loadMorePolicies,
            onChanged: (id) {
              OffboardingNoticePolicyOption? picked;
              for (final p in policies) {
                if (p.id == id) picked = p;
              }
              if (picked == null) {
                setState(() => _policyId = null);
              } else {
                _applyPolicy(picked);
              }
              _policySearchController.clear();
            },
          ),
          if (provider.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                provider.error!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _startController,
            label: 'Notice Period Start Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickStart,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _daysController,
            label: 'Actual Notice Period (Days)',
            hint: "Leave empty to use the policy's days",
            textInputType: TextInputType.number,
            inputFormatters: [
              InputFormatting.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Last working day: ${formatOffboardingDate(lastDay)}\n'
            'Becomes Terminated on: ${lastDay == null ? '—' : formatOffboardingDate(exitDateForLastWorkingDay(lastDay))}\n'
            'Effective date: ${formatOffboardingDate(effectiveDay)}',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _paymentController,
            label: 'Payment In Lieu Amount (optional)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: mutual,
            controller: _settlementController,
            label: mutual
                ? 'Settlement Amount'
                : 'Settlement Amount (optional)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 8),

          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _agreement,
            onChanged: (value) => setState(() => _agreement = value ?? false),
            title: Text(
              mutual
                  ? 'Employee mutual agreement acknowledged *'
                  : 'Employee mutual agreement acknowledged',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 8),

          CustomTextFormField(
            isRequired: isOther,
            controller: _detailsController,
            label: 'Reason Details',
            hint: 'A detailed explanation or background',
            minLines: 3,
            maxLines: 5,
            inputFormatters: [LengthLimitingTextInputFormatter(_textMaxLength)],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _commentsController,
            label: 'Employee Comments (optional)',
            hint: 'Comments, notes or the employee\'s response',
            minLines: 2,
            maxLines: 4,
            inputFormatters: [LengthLimitingTextInputFormatter(_textMaxLength)],
          ),
          const SizedBox(height: 16),

          OffboardingDocumentField(
            label: 'Termination Letter (optional)',
            existingUrl: record?.letterUrl,
            value: _letter,
            onChanged: (file) => setState(() => _letter = file),
          ),
          const SizedBox(height: 16),

          OffboardingDocumentField(
            label: 'Supporting Documents (optional)',
            existingUrl: record?.supportingDocumentUrl,
            value: _supportingDocument,
            onChanged: (file) => setState(() => _supportingDocument = file),
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _saving ? null : () => _submit(provider),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
            label: Text(_isEdit ? 'Save Changes' : 'Create Termination'),
          ),
        ],
      ),
    );
  }
}

/// Whose termination an edit is: the one thing it can't change.
class _FixedEmployeeSummary extends StatelessWidget {
  final OffboardingEmployeeModel employee;

  const _FixedEmployeeSummary({required this.employee});

  @override
  Widget build(BuildContext context) {
    if (employee.fullName.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: context.statusColors.fill(StatusTone.neutral),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text('Employee', style: textTheme.labelMedium),
          Text(
            employee.displayName,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
