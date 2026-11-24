import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../models/salary/bonus_record_models.dart'
    show BonusEmployeeOption;
import '../../../models/salaryAppraisal/salary_appraisal_record_models.dart';
import '../../../models/salaryAppraisal/salary_increment_models.dart';
import '../../../models/salary/salary_type_common_models.dart';
import '../../../providers/salaryAppraisalProviders/salary_increment_form_provider.dart';
import '../../../repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/common_primitives.dart';
import '../../../utils/input_formatting.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../salary/utils/salary_structure_utils.dart';
import '../../salary/utils/salary_type_utils.dart';
import '../utils/salary_increment_utils.dart';

// The two forms of the salary appraisal records: HR's create / edit form and
// the approval form of an automated appraisal. HR's form takes the final
// salary (the server derives the percentage and the type from it), the approval
// form a percentage; both choose the designation, salary structure, working location and department the
// employee holds once the appraisal is applied, from a company's paged,
// server-searched lists that live in a provider each form owns
// ([SalaryIncrementFormProvider], shared with the salary increment form).

String _dateParam(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

void _warn(String message) =>
    CustomToast.showToast(message, type: ToastType.warning);

/// [loaded] plus the record's own value when the loaded page doesn't hold it
/// (it may be inactive now, or on a later page).
List<SalaryIncrementOption> _withOwn(
  List<SalaryIncrementOption> loaded,
  SalaryIncrementRef? own,
) {
  if (own == null || loaded.any((o) => o.id == own.id)) return loaded;
  return [SalaryIncrementOption.fromRef(own), ...loaded];
}

/// Debounces the server search of each option dropdown: `SearchableDropdown`'s
/// search box has no `onChanged` of its own, so each search is driven by
/// listening on its controller.
class _SearchBinder {
  final bool Function() _isMounted;
  final Map<TextEditingController, Timer?> _timers = {};
  final Map<TextEditingController, String> _searched = {};

  _SearchBinder(this._isMounted);

  void bind(TextEditingController controller, void Function(String) search) {
    controller.addListener(() {
      _timers[controller]?.cancel();
      _timers[controller] = Timer(const Duration(milliseconds: 500), () {
        if (!_isMounted()) return;
        final text = controller.text.trim();
        // A pick or a company change empties the box; that only needs a
        // search when the list was last searched for something.
        if (text == (_searched[controller] ?? '')) return;
        _searched[controller] = text;
        search(text);
      });
    });
  }

  void dispose() {
    for (final timer in _timers.values) {
      timer?.cancel();
    }
  }
}

// ── The placement the employee holds afterwards ──────────────────────────────

/// The four "final" picks both forms make, with their search boxes and the
/// payload and validation that go with them.
mixin _PlacementState<T extends StatefulWidget> on State<T> {
  final designationSearchController = TextEditingController();
  final structureSearchController = TextEditingController();
  final locationSearchController = TextEditingController();
  final departmentSearchController = TextEditingController();

  late final _SearchBinder searches = _SearchBinder(() => mounted);

  int? designationId;
  int? structureId;
  int? locationId;
  int? departmentId;

  /// The employee's placement today, when the four picks were defaulted to it
  /// (create). Their names are kept so each dropdown can show its pick before
  /// the option list holds it.
  SalaryIncrementCurrentPlacement? prefilled;

  void initPlacement() {
    searches.bind(
      designationSearchController,
      (q) => context.read<SalaryIncrementFormProvider>().searchDesignations(q),
    );
    searches.bind(
      structureSearchController,
      (q) =>
          context.read<SalaryIncrementFormProvider>().searchSalaryStructures(q),
    );
    searches.bind(
      locationSearchController,
      (q) => context.read<SalaryIncrementFormProvider>().searchLocations(q),
    );
    searches.bind(
      departmentSearchController,
      (q) => context.read<SalaryIncrementFormProvider>().searchDepartments(q),
    );
  }

  void disposePlacement() {
    searches.dispose();
    designationSearchController.dispose();
    structureSearchController.dispose();
    locationSearchController.dispose();
    departmentSearchController.dispose();
  }

  /// Starts from a record's picks: what it will leave the employee with, else
  /// what they hold now.
  void takePlacementFrom(SalaryAppraisalDetail record) {
    designationId = (record.finalDesignation ?? record.currentDesignation)?.id;
    structureId =
        (record.finalSalaryStructure ?? record.currentSalaryStructure)?.id;
    locationId =
        (record.finalWorkingLocation ?? record.currentWorkingLocation)?.id;
    departmentId = (record.finalDepartment ?? record.currentDepartment)?.id;
  }

  void clearPlacement() {
    designationId = null;
    structureId = null;
    locationId = null;
    departmentId = null;
    prefilled = null;
  }

  /// Defaults the four final picks to where the employee is placed today (HR's
  /// `current_placement`) — the common appraisal changes the pay, not the post.
  /// `null` clears them.
  void takeCurrentPlacement(SalaryIncrementCurrentPlacement? placement) {
    prefilled = placement;
    designationId = placement?.designation?.id;
    structureId = placement?.salaryStructure?.id;
    locationId = placement?.workingLocation?.id;
    departmentId = placement?.department?.id;
  }

  /// What is missing, or null when all four are picked.
  String? placementProblem() {
    if (designationId == null) return 'Please select a final designation';
    if (structureId == null) return 'Please select a final salary structure';
    if (locationId == null) return 'Please select a final working location';
    if (departmentId == null) return 'Please select a final department';
    return null;
  }

  Map<String, dynamic> placementPayload() => {
    'final_designation': designationId,
    'final_salary_structure': structureId,
    'final_working_location': locationId,
    'final_department': departmentId,
  };

  /// The four dropdowns. [record] supplies the saved picks to keep selectable
  /// when the loaded page doesn't hold them.
  List<Widget> buildPlacementFields(
    SalaryIncrementFormProvider provider, {
    required bool noCompany,
    SalaryAppraisalDetail? record,
  }) {
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;

    Widget dropdown({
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
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: EntityFilterDropdown<SalaryIncrementOption>(
          isRequired: true,
          label: label,
          icon: icon,
          defaultValue: 'Select ${label.replaceFirst('Final ', '')}',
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
        ),
      );
    }

    return [
      dropdown(
        label: 'Final Designation',
        icon: Icons.work_outline_rounded,
        items: _withOwn(
          provider.designations,
          record?.finalDesignation ??
              record?.currentDesignation ??
              prefilled?.designation,
        ),
        selectedId: designationId,
        controller: designationSearchController,
        hasMore: provider.designationsHasMore,
        isLoadingMore: provider.designationsLoadingMore,
        onLoadMore: provider.loadMoreDesignations,
        onPicked: (id) => designationId = id,
      ),
      dropdown(
        label: 'Final Salary Structure',
        icon: Icons.layers_outlined,
        items: _withOwn(
          provider.salaryStructures,
          record?.finalSalaryStructure ??
              record?.currentSalaryStructure ??
              prefilled?.salaryStructure,
        ),
        selectedId: structureId,
        controller: structureSearchController,
        hasMore: provider.salaryStructuresHasMore,
        isLoadingMore: provider.salaryStructuresLoadingMore,
        onLoadMore: provider.loadMoreSalaryStructures,
        onPicked: (id) => structureId = id,
      ),
      dropdown(
        label: 'Final Working Location',
        icon: Icons.location_on_outlined,
        items: _withOwn(
          provider.locations,
          record?.finalWorkingLocation ??
              record?.currentWorkingLocation ??
              prefilled?.workingLocation,
        ),
        selectedId: locationId,
        controller: locationSearchController,
        hasMore: provider.locationsHasMore,
        isLoadingMore: provider.locationsLoadingMore,
        onLoadMore: provider.loadMoreLocations,
        onPicked: (id) => locationId = id,
      ),
      dropdown(
        label: 'Final Department',
        icon: Icons.apartment_rounded,
        items: _withOwn(
          provider.departments,
          record?.finalDepartment ??
              record?.currentDepartment ??
              prefilled?.department,
        ),
        selectedId: departmentId,
        controller: departmentSearchController,
        hasMore: provider.departmentsHasMore,
        isLoadingMore: provider.departmentsLoadingMore,
        onLoadMore: provider.loadMoreDepartments,
        onPicked: (id) => departmentId = id,
      ),
      if (provider.error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            provider.error!,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ),
    ];
  }
}

// ── HR: create / edit ────────────────────────────────────────────────────────

/// Create and edit form for an appraisal HR raises. It validates locally and
/// pops the payload; the caller sends it (the list provider's `createRecord`,
/// the details provider's `updateRecord`).
///
/// Create picks the company and the employee (whose salary is then loaded and
/// shown with the live effect of the final salary); edit ([initial]) fixes both
/// and shows the salary the appraisal was raised on. The PATCH body carries
/// neither `employee` nor `company`. [exclude] adds the employee to the
/// company's skip list for the yearly automatic appraisal.
class SalaryAppraisalFormModal extends StatelessWidget {
  final HrSalaryAppraisalRepository repository;
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> appraisalTypes;
  final int? defaultCompanyId;
  final SalaryAppraisalDetail? initial;

  const SalaryAppraisalFormModal({
    super.key,
    required this.repository,
    this.companies = const [],
    this.appraisalTypes = defaultSalaryAppraisalTypes,
    this.defaultCompanyId,
    this.initial,
  });

  bool get isEdit => initial != null;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SalaryIncrementFormProvider(
        repository: repository,
        companyId: isEdit ? initial!.companyId : defaultCompanyId,
        withEmployees: !isEdit,
      ),
      child: _AppraisalForm(
        companies: companies,
        appraisalTypes: appraisalTypes.isEmpty
            ? defaultSalaryAppraisalTypes
            : appraisalTypes,
        defaultCompanyId: defaultCompanyId,
        initial: initial,
      ),
    );
  }
}

class _AppraisalForm extends StatefulWidget {
  final List<SalaryTypeCompanyModel> companies;
  final List<SalaryTypeChoice> appraisalTypes;
  final int? defaultCompanyId;
  final SalaryAppraisalDetail? initial;

  const _AppraisalForm({
    required this.companies,
    required this.appraisalTypes,
    required this.defaultCompanyId,
    required this.initial,
  });

  @override
  State<_AppraisalForm> createState() => _AppraisalFormState();
}

class _AppraisalFormState extends State<_AppraisalForm>
    with _PlacementState<_AppraisalForm> {
  final _finalSalaryController = TextEditingController();
  final _fromController = TextEditingController();
  final _toController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _employeeSearchController = TextEditingController();

  int? _companyId;
  BonusEmployeeOption? _employee;
  String _appraisalType = salaryAppraisalIncrement;

  /// What the appraisal applies (a promotion, a demotion or a salary change).
  String _actionType = salaryActionSalaryChange;
  DateTime? _effectiveFrom;
  DateTime? _effectiveTo;
  bool _exclude = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _finalSalaryController.addListener(() => setState(() {}));
    initPlacement();
    searches.bind(
      _employeeSearchController,
      (q) => context.read<SalaryIncrementFormProvider>().searchEmployees(q),
    );

    final record = widget.initial;
    if (record == null) {
      _companyId = widget.defaultCompanyId;
    } else {
      _companyId = record.companyId;
      _appraisalType = record.appraisalType;
      _actionType = record.actionType;
      _finalSalaryController.text = record.finalSalary.toStringAsFixed(2);
      takePlacementFrom(record);
      _setFrom(record.effectiveFrom);
      _setTo(record.effectiveTo);
      _exclude = record.isSkippedFromPolicy;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryIncrementFormProvider>().load();
    });
  }

  @override
  void dispose() {
    disposePlacement();
    _finalSalaryController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _companySearchController.dispose();
    _employeeSearchController.dispose();
    super.dispose();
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
      clearPlacement();
    });
    _companySearchController.clear();
    context.read<SalaryIncrementFormProvider>()
      ..clearCurrentSalary()
      ..setCompany(id);
  }

  void _onEmployeeChanged(Object? id, SalaryIncrementFormProvider provider) {
    BonusEmployeeOption? picked;
    for (final e in provider.employees) {
      if (e.employeeId == id) picked = e;
    }
    setState(() {
      _employee = picked ?? (id == null ? null : _employee);
      // The last employee's placement is not this one's.
      clearPlacement();
    });
    _employeeSearchController.clear();
    if (id == null) {
      provider.clearCurrentSalary();
    } else {
      _loadSalaryAndPlacement(provider, id as String);
    }
  }

  /// Loads the employee's salary, then defaults the final placement to where
  /// they are today. A slow answer for an employee already swapped out is
  /// ignored, and a failure leaves the four fields empty.
  Future<void> _loadSalaryAndPlacement(
    SalaryIncrementFormProvider provider,
    String employeeId,
  ) async {
    await provider.loadCurrentSalary(employeeId: employeeId);
    if (!mounted || _employee?.employeeId != employeeId) return;
    setState(() => takeCurrentPlacement(provider.currentSalary?.placement));
  }

  Future<void> _pickFrom() async {
    final current = _effectiveFrom;
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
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
    final from = _effectiveFrom ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveTo ?? from,
      firstDate: from,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _setTo(picked));
  }

  bool get _isDecrement => _appraisalType == salaryAppraisalDecrement;

  /// What the employee is paid now: the salary the appraisal was raised on
  /// (edit), else the one loaded for the picked employee.
  double? _currentSalary(SalaryIncrementFormProvider provider) =>
      widget.initial?.currentSalary ?? provider.currentSalary?.amount;

  SalaryAppraisalPreview? _preview(SalaryIncrementFormProvider provider) =>
      SalaryAppraisalPreview.toward(
        salary: _currentSalary(provider),
        finalSalary: double.tryParse(_finalSalaryController.text.trim()),
      );

  /// The designation the employee holds now: the one the appraisal was raised
  /// on (edit), else the one loaded for the picked employee.
  int? _currentDesignationId(SalaryIncrementFormProvider provider) =>
      widget.initial != null
      ? widget.initial!.currentDesignation?.id
      : provider.currentSalary?.placement?.designation?.id;

  /// A promotion or demotion may keep the salary as it is; a salary change may
  /// not.
  bool get _movesDesignation => salaryActionChangesDesignation(_actionType);

  /// The typed final salary equals the current one.
  bool _keepsSalary(SalaryIncrementFormProvider provider) {
    final current = _currentSalary(provider);
    final typed = double.tryParse(_finalSalaryController.text.trim());
    return current != null &&
        current > 0 &&
        typed != null &&
        (typed - current).abs() < 0.005;
  }

  /// A final salary above or below the current one decides the type, as on the
  /// web; the dropdown stays editable but a contradicting pick is refused. The
  /// same salary is "no change" - only a promotion or demotion may keep it.
  void _syncTypeToFinalSalary() {
    final provider = context.read<SalaryIncrementFormProvider>();
    final preview = _preview(provider);
    if (preview == null) {
      if (_keepsSalary(provider)) {
        setState(() => _appraisalType = salaryAppraisalNoChange);
      }
      return;
    }
    setState(
      () => _appraisalType = preview.decrement
          ? salaryAppraisalDecrement
          : salaryAppraisalIncrement,
    );
  }

  /// Why the typed final salary can't be saved, or null when it can.
  String? _finalSalaryProblem(SalaryIncrementFormProvider provider) {
    final text = _finalSalaryController.text.trim();
    if (text.isEmpty) return null;
    final finalSalary = double.tryParse(text);
    final current = _currentSalary(provider);
    if (finalSalary == null || finalSalary < 0) {
      return 'Enter a final salary of 0 or more';
    }
    if (current == null || current <= 0) return null;
    final preview = _preview(provider);
    if (preview == null) {
      // A promotion or demotion may leave the salary where it is.
      if (_movesDesignation && _keepsSalary(provider)) return null;
      return 'Final salary must differ from the current salary';
    }
    if (preview.decrement != _isDecrement) {
      return 'Final salary is ${preview.decrement ? 'lower' : 'higher'} than '
          'the current salary; the appraisal type must be '
          '${preview.decrement ? 'decrement' : 'increment'}';
    }
    return null;
  }

  void _submit() {
    final provider = context.read<SalaryIncrementFormProvider>();
    final finalSalary = double.tryParse(_finalSalaryController.text.trim());
    final current = _currentSalary(provider);
    final preview = _preview(provider);
    final from = _effectiveFrom;
    final to = _effectiveTo;

    String? problem;
    if (!_isEdit && _companyId == null) {
      problem = 'Please select a company';
    } else if (!_isEdit && _employee == null) {
      problem = 'Please select an employee';
    } else if (current == null || current <= 0) {
      problem = "The employee's current salary is not available";
    } else if (finalSalary == null) {
      problem = 'Please enter the final salary';
    } else if (_finalSalaryProblem(provider) != null) {
      problem = _finalSalaryProblem(provider);
    } else if (placementProblem() != null) {
      problem = placementProblem();
    } else if (_movesDesignation &&
        designationId != null &&
        designationId == _currentDesignationId(provider)) {
      problem =
          'A ${_actionType == salaryActionPromotion ? 'promotion' : 'demotion'} '
          'must change the designation';
    } else if (from == null) {
      problem = 'Please select the effective date';
    } else if (to != null && to.isBefore(from)) {
      problem = 'The end date cannot be before the effective date';
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    // The server keeps the final salary exactly and derives the percentage and
    // the type from it; both are sent as the web does. A promotion or demotion
    // that keeps the salary has no change to measure.
    Navigator.pop(context, <String, dynamic>{
      if (!_isEdit) 'employee': _employee!.employeeId,
      'action_type': _actionType,
      'appraisal_type': preview == null
          ? salaryAppraisalNoChange
          : _appraisalType,
      'change_by': (preview?.percentage ?? 0).toStringAsFixed(2),
      'final_salary': finalSalary!.toStringAsFixed(2),
      ...placementPayload(),
      'effective_from': _dateParam(from!),
      'effective_to': to == null ? null : _dateParam(to),
      'exclude': _exclude,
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
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: _isEdit
                  ? Icons.edit_note_rounded
                  : Icons.add_circle_outline_rounded,
              title: _isEdit
                  ? 'Edit Salary Appraisal'
                  : 'Create Salary Appraisal',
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
    final loading =
        provider.status == DataUiStatus.initial ||
        provider.status == DataUiStatus.loading;
    final noCompany = _companyId == null;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          if (!_isEdit) ...[
            CompanyFilterDropdown<SalaryTypeCompanyModel>(
              isRequired: true,
              items: widget.companies,
              displayText: (c) => c.name,
              idOf: (c) => c.id,
              selectedId: _companyId,
              searchController: _companySearchController,
              filterLocally: true,
              onChanged: (id) => _onCompanyChanged(id as int?),
            ),
            const SizedBox(height: 16),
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

          _salaryCard(context, provider),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryTypeChoice>(
            isRequired: true,
            label: 'Action',
            icon: Icons.workspace_premium_outlined,
            defaultValue: 'Select Action',
            items: defaultSalaryAppraisalActionTypes,
            displayText: (t) => t.label,
            idOf: (t) => t.value,
            selectedId: _actionType,
            onChanged: (value) {
              if (value == null) return;
              setState(() => _actionType = value as String);
            },
          ),
          const SizedBox(height: 16),

          EntityFilterDropdown<SalaryTypeChoice>(
            isRequired: true,
            label: 'Appraisal Type',
            icon: Icons.compare_arrows_rounded,
            defaultValue: 'Select Type',
            items: widget.appraisalTypes,
            displayText: (t) => t.label,
            idOf: (t) => t.value,
            selectedId: _appraisalType,
            onChanged: (value) {
              if (value == null) return;
              setState(() => _appraisalType = value as String);
            },
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _finalSalaryController,
            label: 'Final Salary (৳)',
            hint: _currentSalary(provider) == null
                ? 'e.g. 55000.00'
                : 'Current: ${_currentSalary(provider)!.toStringAsFixed(2)}',
            // Nothing to compare with until the salary is known.
            enabled: (_currentSalary(provider) ?? 0) > 0,
            errorText: _finalSalaryProblem(provider),
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
            onChanged: (_) => _syncTypeToFinalSalary(),
          ),
          const SizedBox(height: 16),

          ...buildPlacementFields(
            provider,
            noCompany: noCompany,
            record: widget.initial,
          ),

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
          const SizedBox(height: 8),

          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _exclude,
            onChanged: (value) => setState(() => _exclude = value ?? false),
            title: const Text('Exclude from Salary Appraisal Policy'),
            subtitle: const Text(
              'Keeps the employee out of the yearly automatic appraisal, by '
              "adding them to the company's skip list.",
            ),
          ),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            // An appraisal can't be raised without a salary to raise.
            onPressed:
                !_isEdit && provider.currentSalaryStatus == DataUiStatus.error
                ? null
                : _submit,
            icon: Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
            label: Text(_isEdit ? 'Save Changes' : 'Create Appraisal'),
          ),
        ],
      ),
    );
  }

  /// Who the appraisal is for and what they are paid now, with the live effect
  /// of the final salary. A new appraisal shows the salary loaded for the
  /// employee; an edit shows the salary the appraisal was raised on.
  Widget _salaryCard(
    BuildContext context,
    SalaryIncrementFormProvider provider,
  ) {
    final theme = Theme.of(context);
    final preview = _preview(provider);
    final record = widget.initial;

    if (record != null) {
      return _SalaryFrame(
        title: record.employee?.displayName ?? 'Employee',
        code: record.employee?.employeeId,
        subtitle: [
          record.employee?.designation,
          record.employee?.department,
        ].where((e) => e != null && e.isNotEmpty).join(' • '),
        structure: record.currentSalaryStructure?.label,
        salary: record.currentSalary,
        hourly: false,
        preview: preview,
        note: 'The salary is read again when the appraisal is saved.',
      );
    }

    if (_employee == null) {
      return const _SalaryHint(
        'Select an employee to see their current salary.',
      );
    }

    switch (provider.currentSalaryStatus) {
      case DataUiStatus.initial:
      case DataUiStatus.loading:
        return const _SalaryHint.loading();
      case DataUiStatus.error:
        return _SalaryHint(
          provider.currentSalaryError ??
              'The current salary could not be loaded.',
          color: theme.colorScheme.error,
        );
      default:
        final salary = provider.currentSalary;
        if (salary == null) return const SizedBox.shrink();
        return _SalaryFrame(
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
          preview: preview,
        );
    }
  }
}

// ── Automated: approve ───────────────────────────────────────────────────────

/// The approval form of an automated appraisal. HR may adjust the percentage
/// and the placement the policy proposed before approving, which applies the
/// appraisal at once. It starts from the record's own values (so approving
/// without touching anything accepts the proposal), validates locally and pops
/// the payload; the caller sends it (the details provider's `approveRecord`).
class SalaryAppraisalApproveModal extends StatelessWidget {
  final AutoSalaryAppraisalRepository repository;
  final SalaryAppraisalDetail record;

  const SalaryAppraisalApproveModal({
    super.key,
    required this.repository,
    required this.record,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SalaryIncrementFormProvider(
        repository: repository,
        companyId: record.companyId,
      ),
      child: _ApproveForm(record: record),
    );
  }
}

class _ApproveForm extends StatefulWidget {
  final SalaryAppraisalDetail record;

  const _ApproveForm({required this.record});

  @override
  State<_ApproveForm> createState() => _ApproveFormState();
}

class _ApproveFormState extends State<_ApproveForm>
    with _PlacementState<_ApproveForm> {
  final _percentageController = TextEditingController();

  SalaryAppraisalDetail get _record => widget.record;

  @override
  void initState() {
    super.initState();
    _percentageController.addListener(() => setState(() {}));
    initPlacement();
    _percentageController.text = _record.changeBy.toStringAsFixed(2);
    takePlacementFrom(_record);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SalaryIncrementFormProvider>().load();
    });
  }

  @override
  void dispose() {
    disposePlacement();
    _percentageController.dispose();
    super.dispose();
  }

  void _submit() {
    final percentage = double.tryParse(_percentageController.text.trim());

    String? problem;
    if (percentage == null ||
        percentage <= 0 ||
        percentage > salaryAppraisalMaxPercentage) {
      problem =
          'Please enter a change above 0% and up to '
          '${salaryAppraisalMaxPercentage.toStringAsFixed(0)}%';
    } else if (_record.isDecrement &&
        percentage > salaryAppraisalMaxDecrement) {
      problem = 'A decrement cannot exceed 100%';
    } else {
      problem = placementProblem();
    }
    if (problem != null) {
      _warn(problem);
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'change_by': percentage!.toStringAsFixed(2),
      ...placementPayload(),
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
          bottom: MediaQuery.of(context).viewInsets.bottom + 8,
        ),
        child: CustomScrollView(
          slivers: [
            ModalHeaderSliverAppBar(
              icon: Icons.check_circle_outline_rounded,
              title: 'Approve Salary Appraisal',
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
    final percentage = double.tryParse(_percentageController.text.trim());
    final employee = _record.employee;

    return SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      sliver: SliverList.list(
        children: [
          _SalaryFrame(
            title: employee?.displayName ?? 'Employee',
            code: employee?.employeeId,
            subtitle: [
              employee?.designation,
              employee?.department,
            ].where((e) => e != null && e.isNotEmpty).join(' • '),
            structure: _record.currentSalaryStructure?.label,
            salary: _record.currentSalary,
            hourly: false,
            preview: SalaryAppraisalPreview.of(
              salary: _record.currentSalary,
              percentage: percentage,
              decrement: _record.isDecrement,
            ),
            note:
                '${_record.appraisalTypeDisplay} proposed by the yearly policy.',
          ),
          const SizedBox(height: 16),

          CustomTextFormField(
            isRequired: true,
            controller: _percentageController,
            label: 'Adjustment Rate (%)',
            hint: 'e.g. 10.00',
            textInputType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [InputFormatting.toDecimalPlaces()],
          ),
          const SizedBox(height: 16),

          ...buildPlacementFields(
            provider,
            noCompany: _record.companyId == null,
            record: _record,
          ),

          Text(
            "Approving finalises this appraisal, assigns the chosen placement "
            "and updates the employee's salary record at once.",
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Confirm & Approve'),
          ),
        ],
      ),
    );
  }
}

// ── Salary frame ─────────────────────────────────────────────────────────────

ShapeDecoration _frameDecoration(ThemeData theme) => ShapeDecoration(
  color: Colors.blueGrey.withAlpha(
    theme.brightness == Brightness.dark ? 30 : 40,
  ),
  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
);

/// A one-line message (or a spinner) in the salary card's slot.
class _SalaryHint extends StatelessWidget {
  final String? text;
  final Color? color;
  final bool _loading;

  const _SalaryHint(this.text, {this.color}) : _loading = false;

  const _SalaryHint.loading() : text = null, color = null, _loading = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _frameDecoration(theme),
        child: const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _frameDecoration(theme),
      child: Text(
        text ?? '',
        style: theme.textTheme.bodySmall?.copyWith(color: color),
      ),
    );
  }
}

/// Who the appraisal is for and what they are paid, with the live effect of
/// the percentage when [preview] has one.
class _SalaryFrame extends StatelessWidget {
  final String title;
  final String? code;
  final String subtitle;
  final String? structure;
  final double? salary;
  final bool hourly;
  final DateTime? since;
  final SalaryAppraisalPreview? preview;
  final String? note;

  const _SalaryFrame({
    required this.title,
    required this.code,
    required this.subtitle,
    required this.structure,
    required this.salary,
    required this.hourly,
    required this.preview,
    this.since,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = this.preview;
    final changeColor = preview != null && preview.decrement
        ? AppTheme.dangerColor
        : Colors.green;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: _frameDecoration(theme),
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
              if (code != null && code!.isNotEmpty)
                GenericChip(
                  label: code!,
                  color: AppTheme.secondaryColor,
                  fontSize: theme.textTheme.labelLarge?.fontSize,
                ),
            ],
          ),
          if (subtitle.isNotEmpty)
            Text(subtitle, style: theme.textTheme.labelLarge),
          if (structure != null && structure!.isNotEmpty)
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
                  preview.decrement ? 'Decrement' : 'Increment',
                  '${preview.decrement ? '-' : '+'}'
                  '${formatSalaryTypeAmount(preview.changeAmount)}'
                  '${hourly ? ' / hr' : ''}',
                  color: changeColor,
                ),
                _figure(
                  context,
                  hourly ? 'Final Rate' : 'Final Salary',
                  formatIncrementAmount(preview.finalSalary, hourly: hourly),
                  color: changeColor,
                ),
              ],
            ],
          ),
          if (note != null) Text(note!, style: theme.textTheme.labelLarge),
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
