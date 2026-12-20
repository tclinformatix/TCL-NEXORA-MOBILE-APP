import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import '../../../models/salaryAppraisal/salary_increment_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../providers/salaryAppraisalProviders/salary_increment_form_provider.dart';
import '../../../repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../utils/salary_increment_utils.dart';
import '../../salary/utils/salary_structure_utils.dart';
import '../../salary/utils/salary_type_utils.dart';
import '../../../utils/date_formats.dart';

String _dateParam(DateTime d) => dateFormat('yyyy-MM-dd').format(d);

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Create and edit form for a salary increment request, for HR and for the
/// employee. It validates locally and pops the request payload; the caller
/// sends it (the list provider's `createRequest`, the details provider's
/// `updateRequest`).
///
/// A request names a percentage and the designation, salary structure, working
/// location and department the employee holds once it is applied (all four,
/// as on the web), from a company's paged, server-searched lists that live in a
/// provider owned by this form ([SalaryIncrementFormProvider]). The employee's
/// own salary is shown above the figures, with the live effect of the
/// percentage.
///
/// [forEmployee] is HR's create form: it also picks the employee (whose salary
/// is then loaded) and the company. The employee's own create form loads their
/// salary at once and picks only the company (a user with one company can't
/// change it). Edit ([initial]) fixes both and shows the salary the request was
/// raised on; the PATCH body carries neither `employee` nor `company`.
class SalaryIncrementFormModal extends StatelessWidget {
  final SalaryIncrementRepositoryBase repository;

  /// HR picks an employee; the employee's own form doesn't.
  final bool pickEmployee;
  final List<SalaryTypeCompanyModel> companies;
  final int? defaultCompanyId;
  final SalaryIncrementDetailModel? initial;

  const SalaryIncrementFormModal({
    super.key,
    required this.repository,
    required this.pickEmployee,
    this.companies = const [],
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SalaryIncrementFormProvider(
        repository: repository,
        companyId: defaultCompanyId,
        withEmployees: pickEmployee && !isEdit,
      ),
      child: _IncrementForm(
        pickEmployee: pickEmployee,
        companies: companies,
        defaultCompanyId: defaultCompanyId,
        initial: initial,
      ),
    );
  }
}

class _IncrementForm extends StatefulWidget {
  final bool pickEmployee;
  final List<SalaryTypeCompanyModel> companies;
  final int? defaultCompanyId;
  final SalaryIncrementDetailModel? initial;

  const _IncrementForm({
    required this.pickEmployee,
    required this.companies,
    required this.defaultCompanyId,
    required this.initial,
  });

  @override
  State<_IncrementForm> createState() => _IncrementFormState();
}

class _IncrementFormState extends State<_IncrementForm> {
  static const int _remarksMaxLength = 500;

  final _percentageController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final _remarksController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();
  final _designationSearchController = TextEditingController();
  final _structureSearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  final _departmentSearchController = TextEditingController();

  final Map<TextEditingController, Timer?> _timers = {};
  final Map<TextEditingController, String> _searched = {};

  int? _companyId;
  BonusEmployeeOption? _employee;
  int? _designationId;
  int? _structureId;
  int? _locationId;
  int? _departmentId;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _percentageController.addListener(() => setState(() {}));

    // SearchableDropdown's search box has no onChanged of its own, so each
    // server search is driven by listening on its controller.
    _bind(_employeeSearchController, (p, q) => p.searchEmployees(q));
    _bind(_designationSearchController, (p, q) => p.searchDesignations(q));
    _bind(_structureSearchController, (p, q) => p.searchSalaryStructures(q));
    _bind(_locationSearchController, (p, q) => p.searchLocations(q));
    _bind(_departmentSearchController, (p, q) => p.searchDepartments(q));

    final record = widget.initial;
    if (record == null) {
      _companyId = widget.defaultCompanyId;
    } else {
      _companyId = widget.defaultCompanyId;
      _percentageController.text = record.incrementPercentage.toStringAsFixed(
        2,
      );
      _designationId = record.finalDesignation?.id;
      _structureId = record.finalSalaryStructure?.id;
      _locationId = record.finalWorkingLocation?.id;
      _departmentId = record.finalDepartment?.id;
      _setFrom(record.effectiveFrom);
      _setTo(record.effectiveTo);
      _remarksController.text = record.remarks ?? '';
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<SalaryIncrementFormProvider>();
      provider.load();
      // The employee's own form starts from their salary at once; HR's waits
      // for the employee.
      if (!_isEdit && !widget.pickEmployee) provider.loadCurrentSalary();
    });
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer?.cancel();
    }
    _percentageController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _remarksController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    _designationSearchController.dispose();
    _structureSearchController.dispose();
    _locationSearchController.dispose();
    _departmentSearchController.dispose();
    super.dispose();
  }

  void _bind(
    TextEditingController controller,
    Future<void> Function(SalaryIncrementFormProvider, String) search,
  ) {
    controller.addListener(() {
      _timers[controller]?.cancel();
      _timers[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        final text = controller.text.trim();
        // A pick or a company change empties the box; that only needs a
        // search when the list was last searched for something.
        if (text == (_searched[controller] ?? '')) return;
        _searched[controller] = text;
        search(context.read<SalaryIncrementFormProvider>(), text);
      });
    });
  }

  void _setFrom(DateTime? date) {
    _effectiveFrom = date;
    _fromController.text = date == null ? '' : _dateParam(date);
  }

  void _setTo(DateTime? date) {
    _effectiveTo = date;
    _toController.text = date == null ? '' : _dateParam(date);
  }

  void _onCompanyChanged(int? id) {
    if (id == _companyId) return;
    setState(() {
      _companyId = id;
      // Everything chosen below belongs to the company.
      _employee = null;
      _designationId = null;
      _structureId = null;
      _locationId = null;
      _departmentId = null;
    });
    _companySearchController.clear();
    final provider = context.read<SalaryIncrementFormProvider>()
      ..clearCurrentSalary();
    provider.setCompany(id);
    // The employee's own salary doesn't depend on the company.
    if (!widget.pickEmployee) provider.loadCurrentSalary();
  }

  void _onEmployeeChanged(Object? id, SalaryIncrementFormProvider provider) {
    BonusEmployeeOption? picked;
    for (final e in provider.employees) {
      if (e.employeeId == id) picked = e;
    }
    setState(() => _employee = picked ?? (id == null ? null : _employee));
    _employeeSearchController.clear();
    if (id == null) {
      provider.clearCurrentSalary();
    } else {
      provider.loadCurrentSalary(employeeId: id as String);
    }
  }

  Future<void> _pickFrom() async {
    final today = _today();
    final current = _effectiveFrom;
    // An edit may keep a date that has since passed.
    final first = current != null && current.isBefore(today) ? current : today;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: first,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _setFrom(picked);
      final to = _effectiveTo;
      if (to != null && to.isBefore(picked)) _setTo(null);
    });
  }

  Future<void> _pickTo() async {
    final from = _effectiveFrom ?? _today();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _effectiveTo ?? from,
      firstDate: from,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _setTo(picked));
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  void _submit() {
    final percentage = double.tryParse(_percentageController.text.trim());
    final from = _effectiveFrom;
    final to = _effectiveTo;
    final unchangedFrom =
        _isEdit && from != null && from == widget.initial?.effectiveFrom;

    String? problem;
    if (!_isEdit && _companyId == null) {
      problem = 'Please select a company';
    } else if (!_isEdit && widget.pickEmployee && _employee == null) {
      problem = 'Please select an employee';
    } else if (percentage == null ||
        percentage <= 0 ||
        percentage > salaryIncrementMaxPercentage) {
      problem =
          'Please enter an increment above 0% and up to '
          '${salaryIncrementMaxPercentage.toStringAsFixed(0)}%';
    } else if (_designationId == null) {
      problem = 'Please select a proposed designation';
    } else if (_structureId == null) {
      problem = 'Please select a proposed salary structure';
    } else if (_locationId == null) {
      problem = 'Please select a proposed working location';
    } else if (_departmentId == null) {
      problem = 'Please select a proposed department';
    } else if (from == null) {
      problem = 'Please select the effective date';
    } else if (from.isBefore(_today()) && !unchangedFrom) {
      problem = 'The effective date cannot be in the past';
    } else if (to != null && to.isBefore(from)) {
      problem = 'The end date cannot be before the effective date';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit && widget.pickEmployee) 'employee': _employee!.employeeId,
      'increment_percentage': percentage!.toStringAsFixed(2),
      'final_designation': _designationId,
      'final_salary_structure': _structureId,
      'final_working_location': _locationId,
      'final_department': _departmentId,
      'effective_from': _dateParam(from!),
      'effective_to': to == null ? null : _dateParam(to),
      'remarks': _remarksController.text.trim(),
    });
  }

  /// [loaded] plus the record's own value when the loaded page doesn't hold it
  /// (it may be inactive now, or on a later page).
  List<SalaryIncrementOption> _withOwn(
    List<SalaryIncrementOption> loaded,
    SalaryIncrementRef? own,
  ) {
    if (own == null || loaded.any((o) => o.id == own.id)) return loaded;
    return [SalaryIncrementOption.fromRef(own), ...loaded];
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
                  ? 'Edit Salary Increment Request'
                  : 'New Salary Increment Request',
              onClose: () => Navigator.pop(context),
            ),
            _buildFormBody(context),
          ],
        ),
      ),
    );
  }

  Widget _buildFormBody(BuildContext context) {
    final provider = context.watch<SalaryIncrementFormProvider>();
    final theme = Theme.of(context);
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final record = widget.initial;
    final noCompany = _companyId == null;

    final companyItems = List<SalaryTypeCompanyModel>.from(widget.companies);

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (!_isEdit) ...[
            CompanyFilterDropdown<SalaryTypeCompanyModel>(
              isRequired: true,
              items: companyItems,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: _companyId,
              searchController: _companySearchController,
              filterLocally: true,
              onChanged: (id) => _onCompanyChanged(id as int?),
            ),
            const SizedBox(height: 16),
          ],

          if (!_isEdit && widget.pickEmployee) ...[
            EntityFilterDropdown<BonusEmployeeOption>(
              isRequired: true,
              label: 'Employee',
              icon: Icons.person_outline_rounded,
              defaultValue: 'Select Employee',
              enabled: !noCompany,
              disabledHint: 'Select a company first',
              items: provider.employees,
              displayText: (e) => e.label,
              idOf: (e) => e.employeeId,
              selectedId: _employee?.employeeId,
              searchController: _employeeSearchController,
              isLoading: loading,
              hasMore: provider.employeesHasMore,
              isLoadingMore: provider.employeesLoadingMore,
              onLoadMore: provider.loadMoreEmployees,
              onChanged: (id) => _onEmployeeChanged(id, provider),
            ),
            const SizedBox(height: 16),
          ],

          _SalaryCard(
            provider: provider,
            percentage: double.tryParse(_percentageController.text.trim()),
            recorded: record,
            waitingForEmployee:
                !_isEdit && widget.pickEmployee && _employee == null,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _percentageController,
            label: 'Increment Percentage (%)',
            hint: 'e.g. 10.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          _optionDropdown(
            provider: provider,
            loading: loading,
            noCompany: noCompany,
            label: 'Proposed Designation',
            icon: Icons.work_outline_rounded,
            items: _withOwn(provider.designations, record?.finalDesignation),
            selectedId: _designationId,
            controller: _designationSearchController,
            hasMore: provider.designationsHasMore,
            isLoadingMore: provider.designationsLoadingMore,
            onLoadMore: provider.loadMoreDesignations,
            onPicked: (id) => _designationId = id,
          ),
          const SizedBox(height: 16),

          _optionDropdown(
            provider: provider,
            loading: loading,
            noCompany: noCompany,
            label: 'Proposed Salary Structure',
            icon: Icons.layers_outlined,
            items: _withOwn(
              provider.salaryStructures,
              record?.finalSalaryStructure,
            ),
            selectedId: _structureId,
            controller: _structureSearchController,
            hasMore: provider.salaryStructuresHasMore,
            isLoadingMore: provider.salaryStructuresLoadingMore,
            onLoadMore: provider.loadMoreSalaryStructures,
            onPicked: (id) => _structureId = id,
          ),
          const SizedBox(height: 16),

          _optionDropdown(
            provider: provider,
            loading: loading,
            noCompany: noCompany,
            label: 'Proposed Working Location',
            icon: Icons.location_on_outlined,
            items: _withOwn(provider.locations, record?.finalWorkingLocation),
            selectedId: _locationId,
            controller: _locationSearchController,
            hasMore: provider.locationsHasMore,
            isLoadingMore: provider.locationsLoadingMore,
            onLoadMore: provider.loadMoreLocations,
            onPicked: (id) => _locationId = id,
          ),
          const SizedBox(height: 16),

          _optionDropdown(
            provider: provider,
            loading: loading,
            noCompany: noCompany,
            label: 'Proposed Department',
            icon: Icons.apartment_rounded,
            items: _withOwn(provider.departments, record?.finalDepartment),
            selectedId: _departmentId,
            controller: _departmentSearchController,
            hasMore: provider.departmentsHasMore,
            isLoadingMore: provider.departmentsLoadingMore,
            onLoadMore: provider.loadMoreDepartments,
            onPicked: (id) => _departmentId = id,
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
            controller: _fromController,
            label: 'Effective From',
            hint: 'Select date',
            isReadOnly: true,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            onTap: _pickFrom,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _toController,
            label: 'Effective To (optional)',
            hint: 'Open-ended',
            isReadOnly: true,
            suffixIcon: _effectiveTo == null
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : IconButton(
                    tooltip: 'Clear end date',
                    onPressed: () => setState(() => _setTo(null)),
                    icon: const Icon(Icons.close_rounded),
                  ),
            onTap: _pickTo,
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            controller: _remarksController,
            label: 'Remarks (optional)',
            hint: 'The reason for the increment',
            minLines: 2,
            maxLines: 4,
            inputFormatters: [
              LengthLimitingTextInputFormatter(_remarksMaxLength),
            ],
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            // A new request can't be raised without a salary to raise.
            onPressed:
                !_isEdit && provider.currentSalaryStatus == DataUiStatus.error
                ? null
                : _submit,
            icon: Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
            label: Text(_isEdit ? 'Save Changes' : 'Create Request'),
          ),
        ],
      ),
    );
  }

  Widget _optionDropdown({
    required SalaryIncrementFormProvider provider,
    required bool loading,
    required bool noCompany,
    required String label,
    required IconData icon,
    required List<SalaryIncrementOption> items,
    required int? selectedId,
    required TextEditingController controller,
    required bool hasMore,
    required bool isLoadingMore,
    required VoidCallback onLoadMore,
    required void Function(int? id) onPicked,
  }) {
    return EntityFilterDropdown<SalaryIncrementOption>(
      isRequired: true,
      label: label,
      icon: icon,
      defaultValue: 'Select ${label.replaceFirst('Proposed ', '')}',
      enabled: !noCompany,
      disabledHint: 'Select a company first',
      items: items,
      displayText: (o) => o.display,
      idOf: (o) => o.id,
      selectedId: selectedId,
      searchController: controller,
      isLoading: loading,
      hasMore: hasMore,
      isLoadingMore: isLoadingMore,
      onLoadMore: onLoadMore,
      onChanged: (id) {
        setState(() => onPicked(id as int?));
        controller.clear();
      },
    );
  }
}

// ── Salary card ───────────────────────────────────────────────────────────────

/// Who the request is for and what they are paid now, with the live effect of
/// the percentage typed below. A new request shows the salary loaded for the
/// employee; an edit shows the salary the request was raised on.
class _SalaryCard extends StatelessWidget {
  final SalaryIncrementFormProvider provider;
  final double? percentage;
  final SalaryIncrementDetailModel? recorded;
  final bool waitingForEmployee;

  const _SalaryCard({
    required this.provider,
    required this.percentage,
    required this.recorded,
    required this.waitingForEmployee,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final record = recorded;

    if (record != null) {
      return _frame(
        context,
        title: record.employee?.displayName ?? 'Employee',
        code: record.employee?.employeeId,
        subtitle: [
          record.employee?.designation,
          record.employee?.department,
        ].where((e) => e != null && e.isNotEmpty).join(' • '),
        structure: record.currentSalaryStructure?.label,
        salary: record.currentSalary,
        hourly: false,
        note: 'The salary is read again when the request is submitted.',
      );
    }

    if (waitingForEmployee) {
      return _hint(context, 'Select an employee to see their current salary.');
    }

    switch (provider.currentSalaryStatus) {
      // Their own salary is requested as soon as the form opens.
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _decoration(theme),
          child: const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        );
      case DataUiStatus.error:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: _decoration(theme),
          child: Text(
            provider.currentSalaryError ??
                'The current salary could not be loaded.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        );
      default:
        final salary = provider.currentSalary;
        if (salary == null) return const SizedBox.shrink();
        return _frame(
          context,
          title: salary.employeeName,
          code: salary.employeeId,
          subtitle: [
            salary.designation,
            salary.department,
          ].where((e) => e != null && e.isNotEmpty).join(' • '),
          structure: salary.structureName,
          salary: salary.amount,
          hourly: salary.isHourly,
          since: salary.effectiveFrom,
        );
    }
  }

  ShapeDecoration _decoration(ThemeData theme) => ShapeDecoration(
    color: Colors.blueGrey.withAlpha(
      theme.brightness == Brightness.dark ? 30 : 40,
    ),
    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
  );

  Widget _hint(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _decoration(theme),
      child: Text(text, style: theme.textTheme.bodySmall),
    );
  }

  Widget _frame(
    BuildContext context, {
    required String title,
    required String? code,
    required String subtitle,
    required String? structure,
    required double? salary,
    required bool hourly,
    DateTime? since,
    String? note,
  }) {
    final theme = Theme.of(context);
    final preview = SalaryIncrementPreview.of(
      salary: salary,
      percentage: percentage,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _decoration(theme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                title.isEmpty ? 'Employee' : title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (code != null && code.isNotEmpty)
                GenericChip(
                  label: code,
                  color: AppTheme.secondaryColor,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
            ],
          ),
          if (subtitle.isNotEmpty)
            Text(subtitle, style: theme.textTheme.labelLarge),
          if (structure != null && structure.isNotEmpty)
            Text('Structure: $structure', style: theme.textTheme.labelLarge),
          if (since != null)
            Text(
              'Since ${formatSalaryStructureDate(since)}',
              style: theme.textTheme.labelLarge,
            ),
          const Divider(height: 8),
          Wrap(
            spacing: 24,
            runSpacing: 6,
            children: [
              _figure(
                context,
                hourly ? 'Current Rate' : 'Current Salary',
                formatIncrementAmount(salary, hourly: hourly),
              ),
              if (preview != null) ...[
                _figure(
                  context,
                  'Increment',
                  '+${formatSalaryTypeAmount(preview.incrementAmount)}'
                      '${hourly ? ' / hr' : ''}',
                  color: AppTheme.primaryColor,
                ),
                _figure(
                  context,
                  hourly ? 'Proposed Rate' : 'Proposed Salary',
                  formatIncrementAmount(preview.finalSalary, hourly: hourly),
                  color: Colors.green,
                ),
              ],
            ],
          ),
          if (note != null) Text(note, style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }

  Widget _figure(
    BuildContext context,
    String label,
    String value, {
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
