import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salary/salary_structure_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../providers/salaryProviders/salary_structure_form_provider.dart';
import '../../../repositories/salaryRepositories/salary_structure_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_structure_utils.dart';
import '../utils/salary_type_utils.dart';

/// Create and edit form for a salary structure. It validates locally and pops
/// the request payload; the caller sends it (`SalaryStructureProvider.
/// createStructure` / `SalaryStructureDetailsProvider.updateStructure`).
///
/// The salary grade (and, on create, the allowance and deduction types) are
/// picked from the company's paged, server-searched lists, which live in a
/// provider owned by this form ([SalaryStructureFormProvider]) so it works the
/// same from the list and from the details page.
///
/// Edit ([initial]) fixes the company and leaves the components to the details
/// page's own tab, so the PATCH body carries neither `company` nor
/// `allowances` / `deductions` — the update is partial and leaves them alone.
class SalaryStructureFormModal extends StatelessWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> salaryTypes;
  final int? defaultCompanyId;
  final SalaryStructureDetailModel? initial;

  const SalaryStructureFormModal({
    super.key,
    required this.companies,
    required this.salaryTypes,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SalaryStructureFormProvider(
        repository: context.read<SalaryStructureRepository>(),
        companyId: initial?.company?.id ?? defaultCompanyId,
        withComponents: !isEdit,
      ),
      child: _SalaryStructureForm(
        companies: companies,
        salaryTypes: salaryTypes,
        defaultCompanyId: defaultCompanyId,
        initial: initial,
      ),
    );
  }
}

class _SalaryStructureForm extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> salaryTypes;
  final int? defaultCompanyId;
  final SalaryStructureDetailModel? initial;

  const _SalaryStructureForm({
    required this.companies,
    required this.salaryTypes,
    required this.defaultCompanyId,
    required this.initial,
  });

  @override
  State<_SalaryStructureForm> createState() => _SalaryStructureFormState();
}

class _SalaryStructureFormState extends State<_SalaryStructureForm> {
  /// `SalaryStructure.structure_name` is a `CharField(max_length=100)`.
  static const int _nameMaxLength = 100;

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _gradeSearchController = TextEditingController();
  final _allowanceSearchController = TextEditingController();
  final _deductionSearchController = TextEditingController();

  Timer? _gradeDebounce;
  Timer? _allowanceDebounce;
  Timer? _deductionDebounce;

  int? _companyId;
  int? _gradeId;
  String _salaryType = salaryStructureBaseSalary;
  bool _isActive = true;
  List<SalaryComponentOption> _allowances = [];
  List<SalaryComponentOption> _deductions = [];

  bool get _isEdit => widget.initial != null;
  bool get _isHourly => isHourlySalaryType(_salaryType);

  @override
  void initState() {
    super.initState();
    // SearchableDropdown's search box has no onChanged of its own, so the grade
    // search is driven by listening on its controller.
    _gradeSearchController.addListener(
      () => _debounce(
        _gradeSearchController,
        (t) => _gradeDebounce = t,
        _gradeDebounce,
        (p, q) => p.searchGrades(q),
      ),
    );

    final record = widget.initial;
    if (record == null) {
      _companyId = widget.defaultCompanyId;
    } else {
      _companyId = record.company?.id ?? widget.defaultCompanyId;
      _nameController.text = record.structureName;
      _gradeId = record.salaryGrade?.id;
      _salaryType = record.isHourly
          ? salaryStructureHourlyRate
          : salaryStructureBaseSalary;
      final amount = record.amount;
      if (amount != null) _amountController.text = salaryTypeAmountText(amount);
      _descriptionController.text = record.description;
      _isActive = record.isActive;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryStructureFormProvider>().load();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _companySearchController.dispose();
    _gradeSearchController.dispose();
    _allowanceSearchController.dispose();
    _deductionSearchController.dispose();
    _gradeDebounce?.cancel();
    _allowanceDebounce?.cancel();
    _deductionDebounce?.cancel();
    super.dispose();
  }

  void _debounce(
    TextEditingController controller,
    void Function(Timer) store,
    Timer? previous,
    Future<void> Function(SalaryStructureFormProvider, String) search,
  ) {
    previous?.cancel();
    store(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<SalaryStructureFormProvider>(), controller.text);
      }),
    );
  }

  void _onSearch(
    String query,
    void Function(Timer) store,
    Timer? previous,
    Future<void> Function(SalaryStructureFormProvider, String) search,
  ) {
    previous?.cancel();
    store(
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        search(context.read<SalaryStructureFormProvider>(), query);
      }),
    );
  }

  void _onCompanyChanged(int? id) {
    if (id == _companyId) return;
    setState(() {
      _companyId = id;
      // Grade and components belong to the company.
      _gradeId = null;
      _allowances = [];
      _deductions = [];
    });
    _companySearchController.clear();
    context.read<SalaryStructureFormProvider>().setCompany(id);
  }

  void _onSalaryTypeChanged(String? value) {
    if (value == null || value == _salaryType) return;
    setState(() {
      _salaryType = value;
      // The two figures are not interchangeable (a month vs an hour).
      _amountController.clear();
    });
  }

  /// The grade options plus the record's own grade when the loaded page doesn't
  /// hold it (it may be inactive now, and the list only has active ones).
  List<SalaryStructureGradeOption> _gradeItems(
    List<SalaryStructureGradeOption> loaded,
  ) {
    final own = widget.initial?.salaryGrade;
    if (own == null || loaded.any((g) => g.id == own.id)) return loaded;
    return [SalaryStructureGradeOption.fromInfo(own), ...loaded];
  }

  SalaryStructureGradeOption? _selectedGrade(
    List<SalaryStructureGradeOption> options,
  ) {
    final id = _gradeId;
    if (id == null) return null;
    for (final g in options) {
      if (g.id == id) return g;
    }
    return null;
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final provider = context.read<SalaryStructureFormProvider>();
    final grade = _selectedGrade(_gradeItems(provider.grades));

    String? problem;
    if (!_isEdit && _companyId == null) {
      problem = 'Please select a company';
    } else if (name.isEmpty) {
      problem = 'Please enter a structure name';
    } else if (_gradeId == null) {
      problem = 'Please select a salary grade';
    } else if (amount == null || amount <= 0) {
      problem =
          'Please enter ${_isHourly ? 'an hourly rate' : 'a base salary'} '
          'greater than 0';
    } else if (!_isHourly) {
      problem = validateBaseSalaryAgainstGrade(amount, grade);
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    final amountText = salaryTypeAmountText(amount!);
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'company': _companyId,
      'structure_name': name,
      'salary_grade': _gradeId,
      // Exactly one of the two, the other explicitly cleared.
      'base_salary': _isHourly ? null : amountText,
      'hourly_rate': _isHourly ? amountText : null,
      if (!_isEdit) 'allowances': _allowances.map((a) => a.id).toList(),
      if (!_isEdit) 'deductions': _deductions.map((d) => d.id).toList(),
      'is_active': _isActive,
      'description': _descriptionController.text.trim(),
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
                  ? 'Edit Salary Structure'
                  : 'Create Salary Structure',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<SalaryStructureFormProvider>();
    final textTheme = Theme.of(context).textTheme;
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;

    // The record's own company may not be among the user's companies; keep it
    // resolvable so the read-only field shows its name.
    final companyItems = List<SalaryTypeCompanyModel>.from(widget.companies);
    final ownCompany = widget.initial?.company;
    if (ownCompany != null && !companyItems.any((c) => c.id == ownCompany.id)) {
      companyItems.insert(0, ownCompany);
    }

    final grades = _gradeItems(provider.grades);
    final grade = _selectedGrade(grades);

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
            controller: _nameController,
            label: 'Structure Name',
            hint: 'e.g. Site Supervisor, Junior Executive',
            inputFormatters: [LengthLimitingTextInputFormatter(_nameMaxLength)],
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryStructureGradeOption>(
            isRequired: true,
            label: 'Salary Grade',
            icon: Icons.stacked_bar_chart_rounded,
            defaultValue: 'Select Salary Grade',
            enabled: _companyId != null,
            disabledHint: 'Select a company first',
            items: grades,
            displayText: (g) => g.label,
            idOf: (g) => g.id,
            selectedId: _gradeId,
            searchController: _gradeSearchController,
            isLoading: loading,
            hasMore: provider.gradesHasMore,
            isLoadingMore: provider.gradesLoadingMore,
            onLoadMore: provider.loadMoreGrades,
            onChanged: (id) {
              setState(() => _gradeId = id as int?);
              _gradeSearchController.clear();
            },
          ),
          if (grade != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Grade range: ${formatSalaryTypeAmount(grade.minSalary)}'
                ' – ${formatSalaryTypeAmount(grade.maxSalary)}',
                style: textTheme.labelLarge,
              ),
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
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryTypeChoice>(
            isRequired: true,
            label: 'Salary Type',
            icon: Icons.payments_outlined,
            defaultValue: 'Select Salary Type',
            items: widget.salaryTypes,
            displayText: (c) => c.label,
            idOf: (c) => c.value,
            selectedId: _salaryType,
            onChanged: (value) => _onSalaryTypeChanged(value as String?),
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _amountController,
            label: _isHourly
                ? 'Hourly Rate (৳ / hour)'
                : 'Base Salary (৳ / month)',
            hint: '0.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          if (!_isEdit) ...[
            _componentPicker(
              provider: provider,
              loading: loading,
              label: 'Applicable Allowances',
              icon: Icons.add_circle_outline_rounded,
              color: Colors.green,
              options: provider.allowanceTypes,
              selected: _allowances,
              controller: _allowanceSearchController,
              hasMore: provider.allowanceTypesHasMore,
              isLoadingMore: provider.allowanceTypesLoadingMore,
              onLoadMore: provider.loadMoreAllowanceTypes,
              onSearch: (q) => _onSearch(
                q,
                (t) => _allowanceDebounce = t,
                _allowanceDebounce,
                (p, text) => p.searchAllowanceTypes(text),
              ),
              onChanged: (next) => setState(() => _allowances = next),
            ),
            const SizedBox(height: 16),
            _componentPicker(
              provider: provider,
              loading: loading,
              label: 'Applicable Deductions',
              icon: Icons.remove_circle_outline_rounded,
              color: Colors.orange,
              options: provider.deductionTypes,
              selected: _deductions,
              controller: _deductionSearchController,
              hasMore: provider.deductionTypesHasMore,
              isLoadingMore: provider.deductionTypesLoadingMore,
              onLoadMore: provider.loadMoreDeductionTypes,
              onSearch: (q) => _onSearch(
                q,
                (t) => _deductionDebounce = t,
                _deductionDebounce,
                (p, text) => p.searchDeductionTypes(text),
              ),
              onChanged: (next) => setState(() => _deductions = next),
            ),
            const SizedBox(height: 16),
          ],

          CustomTextFormField(
            controller: _descriptionController,
            label: 'Description',
            hint: 'Optional notes or terms regarding this structure',
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 8),

          SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
            title: Text(salaryTypeStatusLabel(_isActive)),
            subtitle: const Text(
              'Only an active structure can be assigned to employees.',
            ),
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _submit,
            icon: Icon(
              _isEdit ? Icons.check_circle_outline_rounded : Icons.save_rounded,
            ),
            label: Text(_isEdit ? 'Update Structure' : 'Create Structure'),
          ),
        ],
      ),
    );
  }

  Widget _componentPicker({
    required SalaryStructureFormProvider provider,
    required bool loading,
    required String label,
    required IconData icon,
    required Color color,
    required List<SalaryComponentOption> options,
    required List<SalaryComponentOption> selected,
    required TextEditingController controller,
    required bool hasMore,
    required bool isLoadingMore,
    required VoidCallback onLoadMore,
    required ValueChanged<String> onSearch,
    required ValueChanged<List<SalaryComponentOption>> onChanged,
  }) {
    return MultiSelectSearchableDropdown<SalaryComponentOption>(
      label: label,
      icon: icon,
      enabled: _companyId != null,
      disabledHint: 'Select a company first',
      hint: 'Optional — add from the company\'s types',
      searchHint: 'Search by name or code…',
      options: options,
      selectedItems: selected,
      idOf: (o) => o.id,
      chipLabel: (o) => o.name,
      isLoading: loading,
      hasMore: hasMore,
      isLoadingMore: isLoadingMore,
      onLoadMore: onLoadMore,
      searchController: controller,
      onSearchChanged: onSearch,
      onChanged: onChanged,
      optionBuilder: (context, option, isSelected) =>
          SalaryComponentOptionRow(option: option, color: color),
    );
  }
}

/// One allowance / deduction type in a multi-select panel: the name and its
/// code as a chip.
class SalaryComponentOptionRow extends StatelessWidget {
  final SalaryComponentOption option;
  final Color color;

  const SalaryComponentOptionRow({
    super.key,
    required this.option,
    this.color = AppTheme.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        Text(
          option.name,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (option.code.isNotEmpty)
          GenericChip(
            label: option.code,
            color: color,
            fontSize: theme.textTheme.labelMedium?.fontSize,
          ),
      ],
    );
  }
}
