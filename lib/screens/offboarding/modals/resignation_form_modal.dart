import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../theme/app_status_colors.dart';
import '../../../models/offboarding/offboarding_common_models.dart';
import '../../../models/offboarding/resignation_models.dart';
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

/// Create and edit form for a resignation request, for HR and for the employee.
/// It validates locally, then saves through [onSave] (the list provider's
/// `createResignation`, the details provider's `updateResignation`) and stays
/// open until that succeeds, so a rejected save keeps what was typed.
///
/// A resignation names a reason, the company's notice-period policy it is filed
/// under, the day the notice starts and, optionally, the employee's own words and
/// a letter. The policy list is the company's paged, server-searched one and
/// lives in a provider owned by this form ([OffboardingFormProvider]).
///
/// [forHr] is Employee Resignation Management: the notice length is HR's to agree
/// (the employee's form shows the policy's, read-only), the start date may be in
/// the past, and an edit says whose resignation it is. Handing the form an
/// [employeeSource] is HR's create form, which first shows the company (it only
/// scopes the lookups and is never submitted, so it is read-only) and picks the
/// employee.
class ResignationFormModal extends StatelessWidget {
  final OffboardingNoticePolicySource policySource;
  final OffboardingEmployeeSource? employeeSource;

  /// Resignation reason key → label.
  final Map<String, String> reasons;

  /// The company whose policies (and employees) the form lists.
  final int? companyId;

  /// HR's create form shows the company it is filing under.
  final List<OffboardingCompanyModel> companies;
  final bool forHr;
  final ResignationDetailModel? initial;

  /// Sends the form. Null means the save failed (the caller has said why) and
  /// the form stays open, keeping what was typed; anything else closes it with
  /// that value.
  final Future<Object?> Function(ResignationFormData data) onSave;

  const ResignationFormModal({
    super.key,
    required this.policySource,
    required this.onSave,
    this.employeeSource,
    required this.reasons,
    required this.companyId,
    this.companies = const [],
    this.forHr = false,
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
      child: _ResignationForm(
        reasons: reasons,
        companyId: companyId,
        companies: companies,
        forHr: forHr,
        pickEmployee: initial == null && employeeSource != null,
        initial: initial,
        onSave: onSave,
      ),
    );
  }
}

class _ResignationForm extends StatefulWidget {
  final Map<String, String> reasons;
  final int? companyId;
  final List<OffboardingCompanyModel> companies;
  final bool forHr;
  final bool pickEmployee;
  final ResignationDetailModel? initial;
  final Future<Object?> Function(ResignationFormData data) onSave;

  const _ResignationForm({
    required this.reasons,
    required this.companyId,
    required this.companies,
    required this.forHr,
    required this.pickEmployee,
    required this.initial,
    required this.onSave,
  });

  @override
  State<_ResignationForm> createState() => _ResignationFormState();
}

class _ResignationFormState extends State<_ResignationForm> {
  static const int _textMaxLength = 1000;
  bool _saving = false;

  final _startController = TextEditingController();
  final _daysController = TextEditingController();
  final _paymentController = TextEditingController();
  final _detailsController = TextEditingController();
  final _commentsController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _reasonSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _policySearchController = TextEditingController();

  final Map<TextEditingController, Timer?> _timers = {};
  final Map<TextEditingController, String> _searched = {};

  OffboardingFormProvider? _provider;
  OffboardingEmployeeOption? _employee;
  String? _reason;
  int? _policyId;
  DateTime? _startDate;
  PlatformFile? _letter;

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
      _reason = record.reason;
      _policyId = record.noticePeriodTypeId;
      _daysController.text =
          (record.actualNoticePeriodDays ??
                  record.standardNoticePeriodDays ??
                  record.noticePeriodPolicyDays ??
                  0)
              .toString();
      _setStart(record.noticePeriodStartDate);
      final payment = record.paymentInLieuAmount;
      if (payment != null) _paymentController.text = payment.toStringAsFixed(2);
      _detailsController.text = record.reasonDetails ?? '';
      _commentsController.text = record.employeeComments ?? '';
    } else {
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
    _detailsController.dispose();
    _commentsController.dispose();
    _companySearchController.dispose();
    _reasonSearchController.dispose();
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

  /// The web starts a new request on the company's first policy.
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

  /// The policy the form has chosen, from the loaded options or the record's own.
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
    final current = _startDate;
    // The employee can't start a notice in the past — unless an edit keeps the
    // date it already has. HR files after the fact, so any date will do.
    final DateTime first;
    if (widget.forHr) {
      first = DateTime(2000);
    } else {
      first = current != null && current.isBefore(today) ? current : today;
    }
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _setStart(picked));
  }

  int? get _days => int.tryParse(_daysController.text.trim());

  DateTime? get _lastWorkingDay {
    final start = _startDate;
    final days = _days;
    if (start == null || days == null) return null;
    return start.add(Duration(days: days));
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  Future<void> _submit(OffboardingFormProvider provider) async {
    if (_saving) return;
    final policy = _selectedPolicy(_withOwnPolicy(provider.policies));
    final days = _days;
    final start = _startDate;
    final details = _detailsController.text.trim();
    final payment = double.tryParse(_paymentController.text.trim());
    final needsPayment = policy?.isPaymentInLieu ?? false;
    final unchangedStart =
        _isEdit &&
        start != null &&
        start == widget.initial?.noticePeriodStartDate;

    String? problem;
    if (widget.pickEmployee && _employee == null) {
      problem = 'Please select an employee';
    } else if (_reason == null) {
      problem = 'Please select a resignation reason';
    } else if (_reason == resignationOtherReason && details.isEmpty) {
      problem = 'Reason details are required when the reason is "Other"';
    } else if (policy == null) {
      problem = 'Please select a notice period policy';
    } else if (start == null) {
      problem = 'Please select the notice start date';
    } else if (!widget.forHr && start.isBefore(_today()) && !unchangedStart) {
      problem = 'The notice start date cannot be in the past';
    } else if (days == null || days < 0 || days > offboardingMaxNoticeDays) {
      problem =
          'The notice period must be between 0 and $offboardingMaxNoticeDays days';
    } else if (needsPayment && (payment == null || payment <= 0)) {
      problem = 'Please enter the payment in lieu amount';
    } else if (payment != null && payment > offboardingMaxAmount) {
      problem = 'The payment in lieu amount is too large';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    setState(() => _saving = true);
    final result = await widget.onSave(
      ResignationFormData(
        employeeId: widget.pickEmployee ? _employee!.employeeId : null,
        reason: _reason!,
        reasonDetails: details,
        policyId: policy!.id,
        noticeDays: days!,
        startDate: start!,
        paymentInLieu: needsPayment ? payment : null,
        employeeComments: _commentsController.text.trim(),
        letter: _letter,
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
              title: _isEdit
                  ? 'Edit Resignation Request'
                  : 'New Resignation Request',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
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
    final isOther = _reason == resignationOtherReason;
    final lastDay = _lastWorkingDay;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (record != null && widget.forHr) ...[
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

          EntityFilterDropdown<MapEntry<String, String>>(
            isRequired: true,
            label: 'Resignation Reason',
            icon: Icons.help_outline_rounded,
            defaultValue: 'Select Reason',
            items: widget.reasons.entries.toList(),
            displayText: (entry) => entry.value,
            idOf: (entry) => entry.key,
            selectedId: _reason,
            searchController: _reasonSearchController,
            filterLocally: true,
            onChanged: (id) => setState(() => _reason = id as String?),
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
            label: 'Notice Start Date',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickStart,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _daysController,
            label: widget.forHr
                ? 'Notice Period (Days)'
                : 'Notice Period (Days) — set by the policy',
            hint: 'e.g. 30',
            // The employee serves the policy's notice; HR may agree another.
            isReadOnly: !widget.forHr,
            textInputType: TextInputType.number,
            inputFormatters: [
              InputFormatting.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Last working day: ${formatOffboardingDate(lastDay)}\n'
            'Becomes Resigned on: ${lastDay == null ? '—' : formatOffboardingDate(exitDateForLastWorkingDay(lastDay))}',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (policy?.isPaymentInLieu ?? false) ...[
            CustomTextFormField(
              isRequired: true,
              controller: _paymentController,
              label: 'Payment In Lieu Amount (৳)',
              hint: 'e.g. 25000.00',
              textInputType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [InputFormatting.toDecimalPlaces()],
            ),
            const SizedBox(height: 16),
          ],

          CustomTextFormField(
            isRequired: isOther,
            controller: _detailsController,
            label: 'Reason Details',
            hint: 'A statement or explanation for the resignation',
            minLines: 3,
            maxLines: 5,
            inputFormatters: [LengthLimitingTextInputFormatter(_textMaxLength)],
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _commentsController,
            label: 'Employee Comments (optional)',
            hint: 'Handover, transition or general remarks',
            minLines: 2,
            maxLines: 4,
            inputFormatters: [LengthLimitingTextInputFormatter(_textMaxLength)],
          ),
          const SizedBox(height: 16),

          OffboardingDocumentField(
            label: 'Resignation Letter (optional)',
            existingUrl: record?.letterUrl,
            value: _letter,
            onChanged: (file) => setState(() => _letter = file),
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
            label: Text(_isEdit ? 'Save Changes' : 'Create Request'),
          ),
        ],
      ),
    );
  }
}

/// Whose resignation an HR edit is: the one thing it can't change.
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
