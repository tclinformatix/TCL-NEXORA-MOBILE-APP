import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:nexora/widgets/general/app_pickers.dart';

import '../../../models/attendance/holiday_models.dart';
import '../../../providers/attendanceProviders/company_holiday_provider.dart';
import '../../../providers/attendanceProviders/employee_specific_holiday_provider.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/filters/company_filter_dropdown.dart';
import '../../../widgets/filters/entity_filter_dropdown.dart';
import '../../../widgets/filters/multi_select_searchable_dropdown.dart';
import '../../../widgets/forms/custom_text_form_field.dart';
import '../../../widgets/general/chips.dart';
import '../../../widgets/general/modal_header_sliver_app_bar.dart';
import '../../../widgets/general/show_toast_message.dart';
import '../../../utils/date_formats.dart';

String holidayEntityDisplay(String name, String? code) {
  return code == null || code.trim().isEmpty ? name : '$name ($code)';
}

String holidayEmployeeDisplay(HolidayEmployeeOptionModel employee) {
  final name = employee.fullName.trim();
  return name.isEmpty ? employee.employeeId : '$name (${employee.employeeId})';
}

const Map<String, String> _companyHolidayTypes = {
  'none': 'One Time (default)',
  'weekly': 'Weekly',
  'monthly': 'Monthly',
  'yearly': 'Yearly',
};

const Map<String, String> _companyHolidayWeekdays = {
  'saturday': 'Saturday',
  'sunday': 'Sunday',
  'monday': 'Monday',
  'tuesday': 'Tuesday',
  'wednesday': 'Wednesday',
  'thursday': 'Thursday',
  'friday': 'Friday',
};

class CompanyHolidayFormModal extends StatefulWidget {
  final CompanyHolidayDetailModel? initialData;
  final int? defaultCompanyId;

  const CompanyHolidayFormModal({
    super.key,
    this.initialData,
    this.defaultCompanyId,
  });

  bool get isEdit => initialData != null;

  @override
  State<CompanyHolidayFormModal> createState() =>
      _CompanyHolidayFormModalState();
}

class _CompanyHolidayFormModalState extends State<CompanyHolidayFormModal> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _dateController = TextEditingController();
  final _endDateController = TextEditingController();
  final _companySearchController = TextEditingController();
  final _locationSearchController = TextEditingController();
  Timer? _locationDebounce;

  int? _companyId;
  int? _locationId;
  DateTime? _date;
  DateTime? _endDate;
  String _holidayType = 'none';
  final Set<String> _nonWorkingDays = {};

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    _companyId = data?.companyId ?? widget.defaultCompanyId;
    if (data != null) {
      _locationId = data.locationId;
      _nameController.text = data.name;
      _descriptionController.text = data.description;
      _date = data.date;
      _endDate = data.endDate;
      _dateController.text = _formatDate(_date);
      _endDateController.text = _formatDate(_endDate);
      final nonWorkingDays = data.nonWorkingDays;
      if (nonWorkingDays != null && nonWorkingDays.trim().isNotEmpty) {
        _nonWorkingDays.addAll(
          nonWorkingDays.split(',').map((day) => day.trim()),
        );
      }
      if (data.isRecurringWeekly) {
        _holidayType = 'weekly';
      } else if (data.isRecurringMonthly) {
        _holidayType = 'monthly';
      } else if (data.isRecurringYearly) {
        _holidayType = 'yearly';
      }
    }
    _locationSearchController.addListener(_onLocationSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final companyId = _companyId;
      if (mounted && companyId != null) {
        context.read<CompanyHolidayProvider>().loadFormLocations(
          companyId: companyId,
        );
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _dateController.dispose();
    _endDateController.dispose();
    _companySearchController.dispose();
    _locationSearchController.dispose();
    _locationDebounce?.cancel();
    super.dispose();
  }

  String _formatDate(DateTime? value) =>
      value == null ? '' : dateFormat('yyyy-MM-dd').format(value);

  void _onLocationSearch() {
    _locationDebounce?.cancel();
    _locationDebounce = Timer(const Duration(milliseconds: 500), () {
      final companyId = _companyId;
      if (!mounted || companyId == null) return;
      context.read<CompanyHolidayProvider>().searchFormLocations(
        companyId,
        _locationSearchController.text,
      );
    });
  }

  Future<void> _pickDate({required bool end}) async {
    final initial = end ? (_endDate ?? _date) : _date;
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _endDate = picked;
        _endDateController.text = _formatDate(picked);
      } else {
        _date = picked;
        _dateController.text = _formatDate(picked);
        if (_endDate == null || _endDate!.isBefore(picked)) {
          _endDate = picked;
          _endDateController.text = _formatDate(picked);
        }
      }
    });
  }

  Future<void> _onCompanyChanged(int? id) async {
    if (widget.isEdit) return;
    setState(() {
      _companyId = id;
      _locationId = null;
    });
    if (id != null) {
      await context.read<CompanyHolidayProvider>().loadFormLocations(
        companyId: id,
      );
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    final isWeekly = _holidayType == 'weekly';
    if (_companyId == null) return _warn('Select a company.');
    if (_locationId == null) return _warn('Select a location.');
    if (name.isEmpty) return _warn('Enter a holiday name.');
    if (isWeekly) {
      if (_nonWorkingDays.isEmpty) {
        return _warn('Select at least one non-working day.');
      }
    } else {
      if (_date == null || _endDate == null) {
        return _warn('Select both start and end dates.');
      }
      if (_endDate!.isBefore(_date!)) {
        return _warn('End date cannot be before start date.');
      }
    }

    Navigator.pop(context, <String, dynamic>{
      if (!widget.isEdit) 'company': _companyId,
      'location': _locationId,
      'name': name,
      'date': isWeekly ? '' : _formatDate(_date),
      'end_date': isWeekly ? '' : _formatDate(_endDate),
      'description': _descriptionController.text.trim(),
      'is_recurring_weekly': isWeekly,
      'is_recurring_monthly': _holidayType == 'monthly',
      'is_recurring_yearly': _holidayType == 'yearly',
      'recurring_weekly': 0,
      'recurring_monthly': 0,
      'recurring_yearly': 0,
      'non_working_days': isWeekly
          ? _orderedDays(_companyHolidayWeekdays, _nonWorkingDays).join(',')
          : '',
    });
  }

  void _warn(String message) {
    CustomToast.showToast(message, type: ToastType.warning);
  }

  List<HolidayCompanyModel> _companies(CompanyHolidayProvider provider) {
    final result = [...provider.companies];
    final data = widget.initialData;
    if (data != null && !result.any((item) => item.id == data.companyId)) {
      result.add(
        HolidayCompanyModel(id: data.companyId, name: data.companyName),
      );
    }
    return result;
  }

  List<HolidayLocationModel> _locations(CompanyHolidayProvider provider) {
    final result = [...provider.formLocations];
    final data = widget.initialData;
    if (data != null && !result.any((item) => item.id == data.locationId)) {
      result.add(
        HolidayLocationModel(id: data.locationId, name: data.locationName),
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CompanyHolidayProvider>();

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
              icon: Icons.event_available_rounded,
              title: widget.isEdit
                  ? 'Edit Company Holiday'
                  : 'Create Company Holiday',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<HolidayCompanyModel>(
                    isRequired: true,
                    enabled: !widget.isEdit,
                    items: _companies(provider),
                    displayText: (item) => item.name,
                    idOf: (item) => item.id,
                    selectedId: _companyId,
                    searchController: _companySearchController,
                    onChanged: (id) => _onCompanyChanged(id as int?),
                  ),
                  const SizedBox(height: 16),
                  EntityFilterDropdown<HolidayLocationModel>(
                    label: 'Location',
                    icon: Icons.location_on_outlined,
                    isRequired: true,
                    defaultValue: 'Select Location',
                    enabled: _companyId != null,
                    isLoading: provider.formLocationsLoading,
                    items: _locations(provider),
                    displayText: (item) =>
                        holidayEntityDisplay(item.name, item.code),
                    idOf: (item) => item.id,
                    selectedId: _locationId,
                    searchController: _locationSearchController,
                    hasMore: provider.formLocationsHasMore,
                    isLoadingMore: provider.formLocationsLoadingMore,
                    onLoadMore: _companyId == null
                        ? null
                        : () => provider.loadMoreFormLocations(_companyId!),
                    onChanged: (id) => setState(() => _locationId = id as int?),
                  ),
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _nameController,
                    label: 'Holiday Name',
                    hint: 'Enter holiday name',
                    isRequired: true,
                  ),
                  const SizedBox(height: 16),
                  _HolidayTypeField(
                    value: _holidayType,
                    onChanged: (value) => setState(() {
                      _holidayType = value;
                      if (_holidayType != 'weekly') _nonWorkingDays.clear();
                    }),
                  ),
                  if (_holidayType == 'weekly') ...[
                    const SizedBox(height: 20),
                    _WeekdaysField(
                      title: 'Non-working Days',
                      isRequired: true,
                      choices: _companyHolidayWeekdays,
                      selected: _nonWorkingDays,
                      onToggle: (day) => setState(() {
                        _nonWorkingDays.contains(day)
                            ? _nonWorkingDays.remove(day)
                            : _nonWorkingDays.add(day);
                      }),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    _responsiveFields(
                      CustomTextFormField(
                        controller: _dateController,
                        label: 'Start Date',
                        hint: 'Select date',
                        isRequired: true,
                        isReadOnly: true,
                        suffixIcon: const Icon(Icons.calendar_today_outlined),
                        onTap: () => _pickDate(end: false),
                      ),
                      CustomTextFormField(
                        controller: _endDateController,
                        label: 'End Date',
                        hint: 'Select date',
                        isRequired: true,
                        isReadOnly: true,
                        suffixIcon: const Icon(Icons.event_outlined),
                        onTap: () => _pickDate(end: true),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  CustomTextFormField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Enter a description',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit ? Icons.save_outlined : Icons.add_rounded,
                    ),
                    label: Text(widget.isEdit ? 'Save Changes' : 'Create'),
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

class EmployeeHolidayFormModal extends StatefulWidget {
  final EmployeeSpecificHolidayModel? initialData;
  final int? defaultCompanyId;

  const EmployeeHolidayFormModal({
    super.key,
    this.initialData,
    this.defaultCompanyId,
  });

  bool get isEdit => initialData != null;

  @override
  State<EmployeeHolidayFormModal> createState() =>
      _EmployeeHolidayFormModalState();
}

class _EmployeeHolidayFormModalState extends State<EmployeeHolidayFormModal> {
  final _companySearch = TextEditingController();
  final _locationSearch = TextEditingController();
  final _departmentSearch = TextEditingController();
  final _designationSearch = TextEditingController();
  final _employeeSearch = TextEditingController();
  final Map<HolidayFormEntity, Timer?> _debounces = {};

  int? _companyId;
  int? _locationId;
  int? _departmentId;
  int? _designationId;
  String? _employeeId;
  final Set<String> _days = {};

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    _companyId = data?.employeeDetails.companyId ?? widget.defaultCompanyId;
    _employeeId = data?.employeeId;
    _days.addAll(data?.holidayDays ?? const []);
    _bindSearch(HolidayFormEntity.location, _locationSearch);
    _bindSearch(HolidayFormEntity.department, _departmentSearch);
    _bindSearch(HolidayFormEntity.designation, _designationSearch);
    _bindSearch(HolidayFormEntity.employee, _employeeSearch);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialOptions());
  }

  void _bindSearch(HolidayFormEntity entity, TextEditingController controller) {
    controller.addListener(() {
      _debounces[entity]?.cancel();
      _debounces[entity] = Timer(const Duration(milliseconds: 500), () {
        if (!mounted || _companyId == null) return;
        context.read<EmployeeSpecificHolidayProvider>().searchFormEntity(
          entity: entity,
          companyId: _companyId!,
          locationId: _locationId,
          departmentId: _departmentId,
          query: controller.text,
        );
      });
    });
  }

  Future<void> _loadInitialOptions() async {
    final companyId = _companyId;
    if (!mounted || companyId == null) return;
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    await provider.loadFormOptions(companyId: companyId);
    if (!mounted || widget.initialData == null) return;
    final details = widget.initialData!.employeeDetails;
    setState(() {
      _locationId = provider.formLocations
          .where((item) => item.name == details.location)
          .firstOrNull
          ?.id;
      _departmentId = provider.formDepartments
          .where((item) => item.name == details.department)
          .firstOrNull
          ?.id;
      _designationId = provider.formDesignations
          .where((item) => item.title == details.designation)
          .firstOrNull
          ?.id;
    });
  }

  @override
  void dispose() {
    _companySearch.dispose();
    _locationSearch.dispose();
    _departmentSearch.dispose();
    _designationSearch.dispose();
    _employeeSearch.dispose();
    for (final timer in _debounces.values) {
      timer?.cancel();
    }
    super.dispose();
  }

  Future<void> _onCompany(int? id) async {
    setState(() {
      _companyId = id;
      _locationId = null;
      _departmentId = null;
      _designationId = null;
      _employeeId = null;
    });
    if (id != null) {
      await context.read<EmployeeSpecificHolidayProvider>().loadFormOptions(
        companyId: id,
      );
    }
  }

  Future<void> _onLocation(int? id) async {
    setState(() {
      _locationId = id;
      _departmentId = null;
      _designationId = null;
      _employeeId = null;
    });
    if (_companyId != null) {
      await context
          .read<EmployeeSpecificHolidayProvider>()
          .reloadFormDependents(
            companyId: _companyId!,
            locationId: id,
            includeDepartment: true,
          );
    }
  }

  Future<void> _onDepartment(int? id) async {
    setState(() {
      _departmentId = id;
      _designationId = null;
      _employeeId = null;
    });
    if (_companyId != null) {
      await context
          .read<EmployeeSpecificHolidayProvider>()
          .reloadFormDependents(
            companyId: _companyId!,
            locationId: _locationId,
            departmentId: id,
            includeDepartment: false,
          );
    }
  }

  void _submit() {
    if (_employeeId == null) return _warn('Select an employee.');
    if (_days.isEmpty) return _warn('Select at least one holiday day.');
    Navigator.pop(context, {
      'employee': _employeeId,
      'holiday_days': _orderedDays(
        context.read<EmployeeSpecificHolidayProvider>().dayChoices,
        _days,
      ),
    });
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  List<HolidayEmployeeOptionModel> _employeeOptions(
    EmployeeSpecificHolidayProvider provider,
  ) {
    final result = [...provider.formEmployees];
    final data = widget.initialData;
    if (data != null &&
        !result.any((item) => item.employeeId == data.employeeId)) {
      result.add(
        HolidayEmployeeOptionModel(
          employeeId: data.employeeId,
          firstName: data.employeeDetails.employeeName,
          middleName: '',
          lastName: '',
          department: data.employeeDetails.department,
          designation: data.employeeDetails.designation,
        ),
      );
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeSpecificHolidayProvider>();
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
              icon: Icons.person_pin_circle_outlined,
              title: widget.isEdit
                  ? 'Edit Employee Holiday'
                  : 'Create Employee Holiday',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<HolidayCompanyModel>(
                    isRequired: true,
                    items: provider.companies,
                    displayText: (item) => item.name,
                    idOf: (item) => item.id,
                    selectedId: _companyId,
                    searchController: _companySearch,
                    onChanged: (id) => _onCompany(id as int?),
                  ),
                  const SizedBox(height: 16),
                  _responsiveFields(
                    _locationField(provider),
                    _departmentField(provider),
                  ),
                  const SizedBox(height: 16),
                  _responsiveFields(
                    _designationField(provider),
                    _employeeField(provider),
                  ),
                  const SizedBox(height: 20),
                  _WeekdaysField(
                    title: 'Holiday Days',
                    isRequired: true,
                    choices: provider.dayChoices,
                    selected: _days,
                    onToggle: (day) => setState(() {
                      _days.contains(day) ? _days.remove(day) : _days.add(day);
                    }),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: Icon(
                      widget.isEdit ? Icons.save_outlined : Icons.add_rounded,
                    ),
                    label: Text(widget.isEdit ? 'Save Changes' : 'Create'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _locationField(EmployeeSpecificHolidayProvider provider) {
    return _entityField<HolidayLocationModel>(
      provider: provider,
      entity: HolidayFormEntity.location,
      label: 'Location',
      icon: Icons.location_on_outlined,
      items: provider.formLocations,
      display: (item) => holidayEntityDisplay(item.name, item.code),
      idOf: (item) => item.id,
      selectedId: _locationId,
      controller: _locationSearch,
      onChanged: (id) => _onLocation(id as int?),
    );
  }

  Widget _departmentField(EmployeeSpecificHolidayProvider provider) {
    return _entityField<HolidayDepartmentModel>(
      provider: provider,
      entity: HolidayFormEntity.department,
      label: 'Department',
      icon: Icons.groups_2_outlined,
      items: provider.formDepartments,
      display: (item) => holidayEntityDisplay(item.name, item.code),
      idOf: (item) => item.id,
      selectedId: _departmentId,
      controller: _departmentSearch,
      onChanged: (id) => _onDepartment(id as int?),
    );
  }

  Widget _designationField(EmployeeSpecificHolidayProvider provider) {
    return _entityField<HolidayDesignationModel>(
      provider: provider,
      entity: HolidayFormEntity.designation,
      label: 'Designation',
      icon: Icons.workspace_premium_outlined,
      items: provider.formDesignations,
      display: (item) => holidayEntityDisplay(item.title, item.code),
      idOf: (item) => item.id,
      selectedId: _designationId,
      controller: _designationSearch,
      onChanged: (id) => setState(() => _designationId = id as int?),
    );
  }

  Widget _employeeField(EmployeeSpecificHolidayProvider provider) {
    return _entityField<HolidayEmployeeOptionModel>(
      provider: provider,
      entity: HolidayFormEntity.employee,
      label: 'Employee',
      icon: Icons.badge_outlined,
      required: true,
      items: _employeeOptions(provider),
      display: holidayEmployeeDisplay,
      idOf: (item) => item.employeeId,
      selectedId: _employeeId,
      controller: _employeeSearch,
      onChanged: (id) => setState(() => _employeeId = id as String?),
    );
  }

  Widget _entityField<T>({
    required EmployeeSpecificHolidayProvider provider,
    required HolidayFormEntity entity,
    required String label,
    required IconData icon,
    required List<T> items,
    required String Function(T) display,
    required Object Function(T) idOf,
    required Object? selectedId,
    required TextEditingController controller,
    required ValueChanged<Object?> onChanged,
    bool required = false,
  }) {
    return EntityFilterDropdown<T>(
      label: label,
      icon: icon,
      isRequired: required,
      defaultValue: required ? 'Select $label' : 'All $label',
      enabled: _companyId != null,
      isLoading: provider.formIsLoading(entity),
      items: items,
      displayText: display,
      idOf: idOf,
      selectedId: selectedId,
      searchController: controller,
      hasMore: provider.formHasMore(entity),
      isLoadingMore: provider.formIsLoadingMore(entity),
      onLoadMore: _companyId == null
          ? null
          : () => provider.loadMoreFormEntity(
              entity: entity,
              companyId: _companyId!,
              locationId: _locationId,
              departmentId: _departmentId,
            ),
      onChanged: onChanged,
    );
  }
}

class EmployeeHolidayBulkUpdateModal extends StatefulWidget {
  final int? defaultCompanyId;

  const EmployeeHolidayBulkUpdateModal({super.key, this.defaultCompanyId});

  @override
  State<EmployeeHolidayBulkUpdateModal> createState() =>
      _EmployeeHolidayBulkUpdateModalState();
}

class _EmployeeHolidayBulkUpdateModalState
    extends State<EmployeeHolidayBulkUpdateModal> {
  final _companySearch = TextEditingController();
  final _locationSearch = TextEditingController();
  final _departmentSearch = TextEditingController();
  final _designationSearch = TextEditingController();
  final _employeeSearch = TextEditingController();
  final Map<HolidayFormEntity, Timer?> _debounces = {};
  final List<HolidayEmployeeOptionModel> _selectedEmployees = [];
  final Set<String> _days = {};
  int? _companyId;
  int? _locationId;
  int? _departmentId;
  int? _designationId;

  @override
  void initState() {
    super.initState();
    _companyId = widget.defaultCompanyId;
    for (final pair in [
      (HolidayFormEntity.location, _locationSearch),
      (HolidayFormEntity.department, _departmentSearch),
      (HolidayFormEntity.designation, _designationSearch),
      (HolidayFormEntity.employee, _employeeSearch),
    ]) {
      pair.$2.addListener(() => _onSearch(pair.$1, pair.$2.text));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _companyId == null) return;
      await context.read<EmployeeSpecificHolidayProvider>().loadFormOptions(
        companyId: _companyId!,
      );
    });
  }

  void _onSearch(HolidayFormEntity entity, String query) {
    _debounces[entity]?.cancel();
    _debounces[entity] = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || _companyId == null) return;
      context.read<EmployeeSpecificHolidayProvider>().searchFormEntity(
        entity: entity,
        companyId: _companyId!,
        locationId: _locationId,
        departmentId: _departmentId,
        query: query,
      );
    });
  }

  @override
  void dispose() {
    _companySearch.dispose();
    _locationSearch.dispose();
    _departmentSearch.dispose();
    _designationSearch.dispose();
    _employeeSearch.dispose();
    for (final timer in _debounces.values) {
      timer?.cancel();
    }
    super.dispose();
  }

  Future<void> _selectCompany(int? id) async {
    setState(() {
      _companyId = id;
      _locationId = null;
      _departmentId = null;
      _designationId = null;
      _selectedEmployees.clear();
    });
    if (id != null) {
      await context.read<EmployeeSpecificHolidayProvider>().loadFormOptions(
        companyId: id,
      );
    }
  }

  Future<void> _selectLocation(int? id) async {
    setState(() {
      _locationId = id;
      _departmentId = null;
      _designationId = null;
      _selectedEmployees.clear();
    });
    if (_companyId != null) {
      await context
          .read<EmployeeSpecificHolidayProvider>()
          .reloadFormDependents(
            companyId: _companyId!,
            locationId: id,
            includeDepartment: true,
          );
    }
  }

  Future<void> _selectDepartment(int? id) async {
    setState(() {
      _departmentId = id;
      _designationId = null;
      _selectedEmployees.clear();
    });
    if (_companyId != null) {
      await context
          .read<EmployeeSpecificHolidayProvider>()
          .reloadFormDependents(
            companyId: _companyId!,
            locationId: _locationId,
            departmentId: id,
            includeDepartment: false,
          );
    }
  }

  Future<void> _submit() async {
    if (_selectedEmployees.isEmpty) {
      return _warn('Select at least one employee.');
    }
    if (_days.isEmpty) return _warn('Select at least one holiday day.');
    final provider = context.read<EmployeeSpecificHolidayProvider>();
    final result = await provider.submitBulkUpdate(
      _selectedEmployees,
      _orderedDays(provider.dayChoices, _days),
    );
    if (!mounted || result == null || result.failed > 0) return;
    Navigator.pop(context, true);
  }

  void _warn(String message) =>
      CustomToast.showToast(message, type: ToastType.warning);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeSpecificHolidayProvider>();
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
              icon: Icons.group_work_outlined,
              title: 'Bulk Update Employee Holidays',
              onClose: () => Navigator.pop(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              sliver: SliverList.list(
                children: [
                  CompanyFilterDropdown<HolidayCompanyModel>(
                    isRequired: true,
                    items: provider.companies,
                    displayText: (item) => item.name,
                    idOf: (item) => item.id,
                    selectedId: _companyId,
                    searchController: _companySearch,
                    onChanged: (id) => _selectCompany(id as int?),
                  ),
                  const SizedBox(height: 16),
                  _responsiveFields(
                    _field<HolidayLocationModel>(
                      provider,
                      HolidayFormEntity.location,
                      'Location',
                      Icons.location_on_outlined,
                      provider.formLocations,
                      (item) => holidayEntityDisplay(item.name, item.code),
                      (item) => item.id,
                      _locationId,
                      _locationSearch,
                      (id) => _selectLocation(id as int?),
                    ),
                    _field<HolidayDepartmentModel>(
                      provider,
                      HolidayFormEntity.department,
                      'Department',
                      Icons.groups_2_outlined,
                      provider.formDepartments,
                      (item) => holidayEntityDisplay(item.name, item.code),
                      (item) => item.id,
                      _departmentId,
                      _departmentSearch,
                      (id) => _selectDepartment(id as int?),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _field<HolidayDesignationModel>(
                    provider,
                    HolidayFormEntity.designation,
                    'Designation',
                    Icons.workspace_premium_outlined,
                    provider.formDesignations,
                    (item) => holidayEntityDisplay(item.title, item.code),
                    (item) => item.id,
                    _designationId,
                    _designationSearch,
                    (id) => setState(() => _designationId = id as int?),
                  ),
                  const SizedBox(height: 16),
                  MultiSelectSearchableDropdown<HolidayEmployeeOptionModel>(
                    label: 'Employees',
                    icon: Icons.badge_outlined,
                    isRequired: true,
                    hint: 'Select employees',
                    searchHint: 'Search by name or ID',
                    options: provider.formEmployees,
                    selectedItems: _selectedEmployees,
                    idOf: (item) => item.employeeId,
                    chipLabel: (item) =>
                        item.fullName.isEmpty ? item.employeeId : item.fullName,
                    optionBuilder: (context, item, selected) =>
                        _EmployeeOption(employee: item),
                    onChanged: (items) => setState(() {
                      _selectedEmployees
                        ..clear()
                        ..addAll(items);
                    }),
                    searchController: _employeeSearch,
                    onSearchChanged: (query) {},
                    isLoading: provider.formIsLoading(
                      HolidayFormEntity.employee,
                    ),
                    hasMore: provider.formHasMore(HolidayFormEntity.employee),
                    isLoadingMore: provider.formIsLoadingMore(
                      HolidayFormEntity.employee,
                    ),
                    onLoadMore: _companyId == null
                        ? null
                        : () => provider.loadMoreFormEntity(
                            entity: HolidayFormEntity.employee,
                            companyId: _companyId!,
                            locationId: _locationId,
                            departmentId: _departmentId,
                          ),
                  ),
                  const SizedBox(height: 20),
                  _WeekdaysField(
                    title: 'Holiday Days',
                    isRequired: true,
                    choices: provider.dayChoices,
                    selected: _days,
                    onToggle: (day) => setState(() {
                      _days.contains(day) ? _days.remove(day) : _days.add(day);
                    }),
                  ),
                  if (provider.bulkResult case final result?
                      when result.errors.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _BulkErrorCard(result: result),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: provider.isBulkUpdating ? null : _submit,
                    icon: provider.isBulkUpdating
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.done_all_rounded),
                    label: Text(
                      provider.isBulkUpdating
                          ? 'Updating...'
                          : 'Bulk Update (${_selectedEmployees.length})',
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

  Widget _field<T>(
    EmployeeSpecificHolidayProvider provider,
    HolidayFormEntity entity,
    String label,
    IconData icon,
    List<T> items,
    String Function(T) display,
    Object Function(T) idOf,
    Object? selectedId,
    TextEditingController controller,
    ValueChanged<Object?> onChanged,
  ) {
    return EntityFilterDropdown<T>(
      label: label,
      icon: icon,
      defaultValue: 'All $label',
      enabled: _companyId != null,
      items: items,
      displayText: display,
      idOf: idOf,
      selectedId: selectedId,
      searchController: controller,
      isLoading: provider.formIsLoading(entity),
      hasMore: provider.formHasMore(entity),
      isLoadingMore: provider.formIsLoadingMore(entity),
      onLoadMore: _companyId == null
          ? null
          : () => provider.loadMoreFormEntity(
              entity: entity,
              companyId: _companyId!,
              locationId: _locationId,
              departmentId: _departmentId,
            ),
      onChanged: onChanged,
    );
  }
}

class _HolidayTypeField extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _HolidayTypeField({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Holiday Type',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: value,
          onChanged: (selected) => onChanged(selected ?? 'none'),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _companyHolidayTypes.entries
                  .map(
                    (entry) => RadioListTile<String>(
                      dense: true,
                      value: entry.key,
                      title: Text(entry.value),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekdaysField extends StatelessWidget {
  final String title;
  final bool isRequired;
  final Map<String, String> choices;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const _WeekdaysField({
    required this.title,
    this.isRequired = false,
    required this.choices,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: title,
            children: [
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppTheme.dangerColor),
                ),
            ],
          ),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: choices.entries
                .map(
                  (entry) => CheckboxListTile(
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: selected.contains(entry.key),
                    title: Text(entry.value),
                    onChanged: (_) => onToggle(entry.key),
                  ),
                )
                .toList(growable: false),
          ),
        ),
      ],
    );
  }
}

class _EmployeeOption extends StatelessWidget {
  final HolidayEmployeeOptionModel employee;

  const _EmployeeOption({required this.employee});

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      employee.designation,
      employee.department,
    ].whereType<String>().where((item) => item.isNotEmpty).join(' • ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              employee.fullName.isEmpty
                  ? employee.employeeId
                  : employee.fullName,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            GenericChip(label: employee.employeeId, color: Colors.grey),
          ],
        ),
        if (subtitle.isNotEmpty)
          Text(subtitle, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

class _BulkErrorCard extends StatelessWidget {
  final EmployeeHolidayBulkResult result;

  const _BulkErrorCard({required this.result});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppTheme.dangerColor.withAlpha(25),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Text(
        '${result.failed} update(s) failed. '
        '${result.successful} of ${result.totalProcessed} succeeded. '
        'Review the selected employees and try again.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

List<String> _orderedDays(Map<String, String> choices, Set<String> selected) {
  final ordered = choices.keys.where(selected.contains).toList();
  ordered.addAll(selected.where((day) => !ordered.contains(day)));
  return ordered;
}

Widget _responsiveFields(Widget left, Widget right) {
  return LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth > 520) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 16),
            Expanded(child: right),
          ],
        );
      }
      return Column(children: [left, const SizedBox(height: 16), right]);
    },
  );
}
