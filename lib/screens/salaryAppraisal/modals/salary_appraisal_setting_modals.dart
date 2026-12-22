import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/dialogs/app_dialog.dart';

import '../../../models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import '../../../models/salaryAppraisal/salary_appraisal_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../providers/salaryAppraisalProviders/salary_appraisal_employee_picker_provider.dart';
import '../../../repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/dialogs/confirmation_dialogs.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_appraisal_utils.dart';

/// Whether the yearly run may be scheduled on [day] of [month], and what to say
/// when not. The backend counts February as 28 days.
String? salaryAppraisalScheduleProblem({
  required int? day,
  required int? month,
}) {
  if (month == null) return 'Please select the month the run happens in';
  final days = salaryAppraisalDaysInMonth(month);
  if (day == null || day < 1 || day > days) {
    return 'The day must be between 1 and $days for '
        '${salaryAppraisalMonthName(month)}';
  }
  return null;
}

// ── Create / edit ─────────────────────────────────────────────────────────────

/// Create and edit form for a company's salary appraisal setting. It validates
/// locally and pops the request payload; the caller sends it
/// (`SalaryAppraisalSettingProvider.createSetting` /
/// `SalaryAppraisalSettingDetailsProvider.updateSetting`).
///
/// Create also picks the company and, optionally, the employees to exempt from
/// the start (a company's active employees: paged and searched on the server,
/// in a provider owned by the form). Edit ([initial]) fixes the company and
/// leaves the exempted employees to the details page, so its PATCH body carries
/// neither — the update is partial and leaves the list alone.
class SalaryAppraisalSettingFormModal extends StatelessWidget {
  final List<SalaryTypeCompanyModel> companies;
  final int? defaultCompanyId;
  final SalaryAppraisalSettingDetailModel? initial;

  const SalaryAppraisalSettingFormModal({
    super.key,
    required this.companies,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryAppraisalEmployeePickerProvider(
        repository: context.read<SalaryAppraisalSettingRepository>(),
        companyId: defaultCompanyId,
      ),
      child: _SettingForm(
        companies: companies,
        defaultCompanyId: defaultCompanyId,
        initial: initial,
      ),
    );
  }
}

class _SettingForm extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final int? defaultCompanyId;
  final SalaryAppraisalSettingDetailModel? initial;

  const _SettingForm({
    required this.companies,
    required this.defaultCompanyId,
    required this.initial,
  });

  @override
  State<_SettingForm> createState() => _SettingFormState();
}

class _SettingFormState extends State<_SettingForm> {
  final _policyController = TextEditingController();
  final _dayController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _monthSearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  Timer? _employeeDebounce;

  int? _companyId;
  int _month = 7;
  List<BonusEmployeeOption> _exempted = [];

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final record = widget.initial;
    if (record == null) {
      _companyId = widget.defaultCompanyId;
      _dayController.text = '1';
    } else {
      _companyId = record.company?.id;
      _policyController.text = record.policy.toStringAsFixed(2);
      _dayController.text = '${record.date}';
      _month = record.month;
    }

    if (!_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<SalaryAppraisalEmployeePickerProvider>().load();
      });
    }
  }

  @override
  void dispose() {
    _policyController.dispose();
    _dayController.dispose();
    _companySearchController.dispose();
    _monthSearchController.dispose();
    _employeeSearchController.dispose();
    _employeeDebounce?.cancel();
    super.dispose();
  }

  void _onEmployeeSearch(String query) {
    _employeeDebounce?.cancel();
    _employeeDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAppraisalEmployeePickerProvider>().search(query);
    });
  }

  void _onCompanyChanged(int? id) {
    if (id == _companyId) return;
    setState(() {
      _companyId = id;
      // The exempted employees belong to the company.
      _exempted = [];
    });
    _companySearchController.clear();
    _employeeSearchController.clear();
    context.read<SalaryAppraisalEmployeePickerProvider>().setCompany(id);
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final policy = double.tryParse(_policyController.text.trim());
    final day = int.tryParse(_dayController.text.trim());

    String? problem;
    if (!_isEdit && _companyId == null) {
      problem = 'Please select a company';
    } else if (policy == null || policy < 0 || policy > 100) {
      problem = 'Please enter a policy between 0% and 100%';
    } else {
      problem = salaryAppraisalScheduleProblem(day: day, month: _month);
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'company': _companyId,
      'policy': policy!.toStringAsFixed(2),
      'date': day,
      'month': _month,
      if (!_isEdit)
        'skip_employees': _exempted.map((e) => e.employeeId).toList(),
    });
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
                  ? 'Edit Salary Appraisal Setting'
                  : 'Create Salary Appraisal Setting',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final theme = Theme.of(context);
    final picker = context.watch<SalaryAppraisalEmployeePickerProvider>();
    final loading =
        picker.status == DataUiStatus.initial ||
        picker.status == DataUiStatus.loading;

    // The record's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final companyItems = List<SalaryTypeCompanyModel>.from(widget.companies);
    final ownCompany = widget.initial?.company;
    if (ownCompany != null && !companyItems.any((c) => c.id == ownCompany.id)) {
      companyItems.insert(0, ownCompany);
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          CompanyFilterDropdown<SalaryTypeCompanyModel>(
            isRequired: true,
            enabled: !_isEdit,
            items: companyItems,
            displayText: (c) => c.name,
            idOf: (c) => c.id,
            selectedId: _companyId,
            searchController: _companySearchController,
            filterLocally: true,
            onChanged: (id) => _onCompanyChanged(id as int?),
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _policyController,
            label: 'Appraisal Policy (%)',
            hint: 'e.g. 5.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 4),
          Text(
            'The yearly increment applied to base salary.',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<int>(
            isRequired: true,
            label: 'Execution Month',
            icon: Icons.calendar_month_outlined,
            defaultValue: 'Select Month',
            items: List<int>.generate(12, (i) => i + 1),
            displayText: salaryAppraisalMonthName,
            idOf: (m) => m,
            selectedId: _month,
            searchController: _monthSearchController,
            filterLocally: true,
            onChanged: (id) {
              if (id is int) setState(() => _month = id);
              _monthSearchController.clear();
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _dayController,
            label: 'Execution Day',
            hint: 'e.g. 1',
            textInputType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'The day of the month the run happens on (1–'
            '${salaryAppraisalDaysInMonth(_month)} for '
            '${salaryAppraisalMonthName(_month)}).',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 16),

          if (!_isEdit) ...[
            MultiSelectSearchableDropdown<BonusEmployeeOption>(
              label: 'Exempted Employees',
              icon: Icons.person_off_outlined,
              hint: 'Optional — search by name or ID…',
              searchHint: 'Search by name or ID…',
              enabled: _companyId != null,
              disabledHint: 'Select a company first',
              options: picker.employees,
              selectedItems: _exempted,
              idOf: (e) => e.employeeId,
              chipLabel: (e) => e.fullName.isEmpty ? e.employeeId : e.fullName,
              isLoading: loading && _companyId != null,
              hasMore: picker.hasMore,
              isLoadingMore: picker.isLoadingMore,
              onLoadMore: picker.loadMore,
              searchController: _employeeSearchController,
              onSearchChanged: _onEmployeeSearch,
              onChanged: (next) => setState(() => _exempted = next),
              optionBuilder: (context, employee, isSelected) =>
                  SalaryAppraisalEmployeeOptionRow(employee: employee),
            ),
            if (picker.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  picker.error!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              'These employees are skipped by the automatic yearly appraisal.',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 8),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
            label: Text(_isEdit ? 'Save Changes' : 'Create Setting'),
          ),
        ],
      ),
    );
  }
}

// ── Add exempted employees ────────────────────────────────────────────────────

/// Exempts more of a company's employees from the yearly run. Pops the codes of
/// the chosen employees; the caller adds them to the setting's list. Employees
/// who are already exempted are left out of the choices.
class SalaryAppraisalAddExemptModal extends StatelessWidget {
  final int companyId;
  final String? companyName;
  final Set<String> alreadyExempt;

  const SalaryAppraisalAddExemptModal({
    super.key,
    required this.companyId,
    this.companyName,
    this.alreadyExempt = const {},
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryAppraisalEmployeePickerProvider(
        repository: context.read<SalaryAppraisalSettingRepository>(),
        companyId: companyId,
      ),
      child: _AddExemptSheet(
        companyName: companyName,
        alreadyExempt: alreadyExempt,
      ),
    );
  }
}

class _AddExemptSheet extends StatefulWidget {
  final String? companyName;
  final Set<String> alreadyExempt;

  const _AddExemptSheet({
    required this.companyName,
    required this.alreadyExempt,
  });

  @override
  State<_AddExemptSheet> createState() => _AddExemptSheetState();
}

class _AddExemptSheetState extends State<_AddExemptSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<BonusEmployeeOption> _selected = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryAppraisalEmployeePickerProvider>().load();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      context.read<SalaryAppraisalEmployeePickerProvider>().search(query);
    });
  }

  void _submit() {
    if (_selected.isEmpty) {
      CustomToast.showToast(
        'Please select at least one employee',
        type: ToastType.warning,
      );
      return;
    }
    Navigator.pop(context, _selected.map((e) => e.employeeId).toList());
  }

  @override
  Widget build(BuildContext context) {
    final picker = context.watch<SalaryAppraisalEmployeePickerProvider>();
    final theme = Theme.of(context);
    final loading =
        picker.status == DataUiStatus.initial ||
        picker.status == DataUiStatus.loading;
    final options = [
      for (final e in picker.employees)
        if (!widget.alreadyExempt.contains(e.employeeId)) e,
    ];
    final name = widget.companyName;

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
              icon: Icons.person_off_outlined,
              title: 'Add Exempted Employees',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  Text(
                    'Employees${name == null ? '' : ' of $name'} chosen here are '
                    'skipped by the automatic yearly appraisal. '
                    '${widget.alreadyExempt.length} already '
                    '${widget.alreadyExempt.length == 1 ? 'is' : 'are'} '
                    'exempted and left out of the list.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),

                  MultiSelectSearchableDropdown<BonusEmployeeOption>(
                    label: 'Employees',
                    isRequired: true,
                    icon: Icons.people_outline_rounded,
                    hint: 'Search by name or ID…',
                    searchHint: 'Search by name or ID…',
                    options: options,
                    selectedItems: _selected,
                    idOf: (e) => e.employeeId,
                    chipLabel: (e) =>
                        e.fullName.isEmpty ? e.employeeId : e.fullName,
                    isLoading: loading,
                    hasMore: picker.hasMore,
                    isLoadingMore: picker.isLoadingMore,
                    onLoadMore: picker.loadMore,
                    searchController: _searchController,
                    onSearchChanged: _onSearch,
                    onChanged: (next) => setState(() => _selected = next),
                    optionBuilder: (context, employee, isSelected) =>
                        SalaryAppraisalEmployeeOptionRow(employee: employee),
                  ),
                  if (picker.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        picker.error!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.person_off_outlined),
                    label: Text(
                      _selected.isEmpty
                          ? 'Add Exempted Employees'
                          : 'Exempt ${_selected.length} '
                                'Employee${_selected.length == 1 ? '' : 's'}',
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

// ── Remove exempted employees ─────────────────────────────────────────────────

/// Asks before taking [employees] off the exempted list. True when confirmed.
/// [isAll] words it for removing every exemption.
Future<bool> confirmRemoveExemptedEmployees(
  BuildContext context, {
  required List<SalaryAppraisalExemptedEmployee> employees,
  required bool isAll,
}) async {
  const shown = 5;
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      return ActionConfirmationDialog(
        icon: Icons.person_add_alt_1_rounded,
        primaryColor: AppTheme.dangerColor,
        title: isAll ? 'Remove All Exemptions' : 'Remove Exemptions',
        subtitle:
            'These employees become eligible for the next automatic yearly '
            'appraisal.',
        isContentBoxed: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${employees.length} '
              '${employees.length == 1 ? 'employee' : 'employees'}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            for (final e in employees.take(shown))
              Text(
                '${e.displayName} (${e.employeeId})',
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            if (employees.length > shown)
              Text(
                'and ${employees.length - shown} more',
                style: theme.textTheme.labelLarge,
              ),
          ],
        ),
        isIrreversible: false,
        confirmLabel: 'Remove',
        confirmIcon: Icons.person_add_alt_1_rounded,
        onConfirm: () => Navigator.pop(dialogContext, true),
      );
    },
  );
  return confirmed == true;
}
