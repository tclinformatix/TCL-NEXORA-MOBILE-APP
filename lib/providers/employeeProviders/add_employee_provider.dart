import 'package:material_ui/material_ui.dart';

import '../../models/employee/add_employee_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_form_repository.dart';
import '../../repositories/employeeRepositories/employee_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import '../leaveManagementProviders/paged_option_list.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// What a successful create leaves behind.
class AddEmployeeResult {
  final String employeeId;
  final String name;

  /// Emergency contacts after the first that could not be filed once the
  /// employee existed (each as "name: reason"). The employee is created anyway.
  final List<String> failedContacts;

  const AddEmployeeResult({
    required this.employeeId,
    required this.name,
    this.failedContacts = const [],
  });
}

/// State of the Add Employee form: permissions, the lookups the steps list from
/// (companies, the company's locations / departments / designations / salary
/// structures, work shifts, the choice lists), the [AddEmployeeDraft] being
/// filled in, the generated employee id, the current step and the create.
///
/// The employee id is generated, not typed: it follows the company's id settings
/// from the appointment (or working) location and the department, and is asked
/// for again whenever one of those changes.
class AddEmployeeProvider extends SafeChangeNotifier with EmployeePermissionsMixin {
  final EmployeeFormRepository _form;
  final EmployeeRepository _employees;

  AddEmployeeProvider({
    required EmployeeFormRepository formRepository,
    required EmployeeRepository employeeRepository,
  }) : _form = formRepository,
       _employees = employeeRepository;

  /// The form edits an employee that exists (Edit Employee builds on this
  /// provider): their id is fixed, not generated, and their company stays.
  bool get isEditing => false;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    PermissionCheckRequest(
      PermissionFeature.addEmployee,
      PermissionAction.view,
    ),
    PermissionCheckRequest(
      PermissionFeature.addEmployee,
      PermissionAction.create,
    ),
  ];

  bool get hasViewPermission =>
      isGranted(PermissionFeature.addEmployee, PermissionAction.view);
  bool get hasCreatePermission =>
      isGranted(PermissionFeature.addEmployee, PermissionAction.create);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── Load ──────────────────────────────────────────────────────────────────

  DataUiStatus _loadStatus = DataUiStatus.initial;
  String? _loadError;

  List<EmployeeCompanyOption> _companies = const [];
  Map<String, String> _statuses = employeeDefaultStatuses;
  AddEmployeeChoices _choices = AddEmployeeChoices.defaults;
  List<EmployeeWorkShiftOption> _allShifts = const [];
  bool _shiftsFailed = false;

  DataUiStatus get loadStatus => _loadStatus;
  String? get loadError => _loadError;
  List<EmployeeCompanyOption> get companies => _companies;
  Map<String, String> get statuses => _statuses;
  AddEmployeeChoices get choices => _choices;

  /// The work shift list could not be read; the step says so.
  bool get workShiftsFailed => _shiftsFailed;

  // ── The draft and the step ────────────────────────────────────────────────

  AddEmployeeDraft _draft = AddEmployeeDraft();
  AddEmployeeStep _step = AddEmployeeStep.basic;

  AddEmployeeDraft get draft => _draft;
  AddEmployeeStep get step => _step;
  int get stepIndex => AddEmployeeStep.values.indexOf(_step);
  bool get isFirstStep => stepIndex == 0;
  bool get isLastStep => stepIndex == AddEmployeeStep.values.length - 1;

  // ── Company-scoped lookups ────────────────────────────────────────────────

  final PagedOptionList<EmployeeLocationOption> _locations = PagedOptionList();
  final PagedOptionList<EmployeeDepartmentOption> _departments =
      PagedOptionList();
  final PagedOptionList<EmployeeDesignationOption> _designations =
      PagedOptionList();
  final PagedOptionList<EmployeeSalaryStructureOption> _structures =
      PagedOptionList();

  // Everything a lookup ever returned, so a picked option keeps its label after
  // a search replaces the loaded page.
  final Map<int, EmployeeLocationOption> _knownLocations = {};
  final Map<int, EmployeeDepartmentOption> _knownDepartments = {};
  final Map<int, EmployeeDesignationOption> _knownDesignations = {};
  final Map<int, EmployeeSalaryStructureOption> _knownStructures = {};

  List<EmployeeLocationOption> get locations =>
      _withSelected(_locations.items, _knownLocations, [
        _draft.appointmentLocationId,
        _draft.workingLocationId,
        _draft.salaryLocationId,
      ], (l) => l.id);
  bool get locationsHasMore => _locations.hasMore;
  bool get locationsLoadingMore => _locations.isLoadingMore;

  List<EmployeeDepartmentOption> get departments => _withSelected(
    _departments.items,
    _knownDepartments,
    [_draft.departmentId],
    (d) => d.id,
  );
  bool get departmentsHasMore => _departments.hasMore;
  bool get departmentsLoadingMore => _departments.isLoadingMore;

  List<EmployeeDesignationOption> get designations => _withSelected(
    _designations.items,
    _knownDesignations,
    [_draft.designationId],
    (d) => d.id,
  );
  bool get designationsHasMore => _designations.hasMore;
  bool get designationsLoadingMore => _designations.isLoadingMore;

  List<EmployeeSalaryStructureOption> get salaryStructures => _withSelected(
    _structures.items,
    _knownStructures,
    [_draft.salaryStructureId],
    (s) => s.id,
  );
  bool get salaryStructuresHasMore => _structures.hasMore;
  bool get salaryStructuresLoadingMore => _structures.isLoadingMore;

  /// The shifts to offer: the ones that fit the employee's company, location and
  /// department, as the web narrows them.
  List<EmployeeWorkShiftOption> get workShifts =>
      EmployeeWorkShiftOption.forContext(
        _allShifts,
        companyId: _draft.companyId,
        locationId: _draft.workingLocationId,
        departmentId: _draft.departmentId,
      );

  EmployeeSalaryStructureOption? get selectedSalaryStructure {
    final id = _draft.salaryStructureId;
    return id == null ? null : _knownStructures[id];
  }

  EmployeeWorkShiftOption? get selectedWorkShift {
    final id = _draft.workShiftId;
    if (id == null) return null;
    for (final shift in _allShifts) {
      if (shift.id == id) return shift;
    }
    return null;
  }

  /// [loaded] with any picked option that is not on the loaded page put first.
  List<T> _withSelected<T>(
    List<T> loaded,
    Map<int, T> known,
    List<int?> selectedIds,
    int Function(T) idOf,
  ) {
    final present = loaded.map(idOf).toSet();
    final extra = <T>[];
    for (final id in selectedIds.toSet()) {
      if (id == null || present.contains(id)) continue;
      final option = known[id];
      if (option != null) extra.add(option);
    }
    return extra.isEmpty ? loaded : [...extra, ...loaded];
  }

  // ── Employee id ───────────────────────────────────────────────────────────

  DataUiStatus _idStatus = DataUiStatus.initial;
  String? _idError;
  int _idSerial = 0;

  DataUiStatus get idStatus => _idStatus;
  String? get idError => _idError;
  bool get isGeneratingId => _idStatus == DataUiStatus.loading;

  /// Whether enough is chosen to ask for an id: the company and a location.
  bool get canGenerateId =>
      _draft.companyId != null &&
      (_draft.appointmentLocationId ?? _draft.workingLocationId) != null;

  // ── Submit ────────────────────────────────────────────────────────────────

  DataUiStatus _submitStatus = DataUiStatus.initial;

  DataUiStatus get submitStatus => _submitStatus;
  bool get isSubmitting => _submitStatus == DataUiStatus.loading;

  // ── Load ──────────────────────────────────────────────────────────────────

  /// Reads the companies, the choice lists and the work shifts, picks the first
  /// company (as the web does) and loads its lookups.
  Future<void> load({bool force = false}) async {
    if (!force &&
        (_loadStatus == DataUiStatus.loading ||
            _loadStatus == DataUiStatus.loaded)) {
      return;
    }
    _loadStatus = DataUiStatus.loading;
    _loadError = null;
    notifyListeners();

    try {
      final utils = await _employees.fetchStaticUtils();
      _companies = utils.companies;
      _statuses = utils.statuses;
    } on ApiException catch (e) {
      _loadStatus = DataUiStatus.error;
      _loadError = e.message ?? 'Failed to load the form';
      notifyListeners();
      return;
    } catch (_) {
      _loadStatus = DataUiStatus.error;
      _loadError = employeeNetworkError;
      notifyListeners();
      return;
    }

    final results = await Future.wait([_form.fetchChoices(), _readShifts()]);
    _choices = results[0] as AddEmployeeChoices;
    _allShifts = results[1] as List<EmployeeWorkShiftOption>;
    _alignDraftWithChoices();

    if (_draft.companyId == null && _companies.isNotEmpty) {
      _draft.companyId = _companies.first.id;
    }
    _loadStatus = DataUiStatus.loaded;
    notifyListeners();
    await _loadCompanyScope();
  }

  /// The draft starts on the web's defaults. One the server's lists do not offer
  /// is replaced by their first entry (or dropped, when optional), so the form
  /// never holds a value its dropdown cannot show.
  void _alignDraftWithChoices() {
    String pick(String current, Map<String, String> options) =>
        options.containsKey(current) ? current : options.keys.first;
    String? pickOptional(String? current, Map<String, String> options) =>
        current != null && options.containsKey(current) ? current : null;

    _draft
      ..gender = pick(_draft.gender, _choices.genders)
      ..maritalStatus = pick(_draft.maritalStatus, _choices.maritalStatuses)
      ..degree = pick(_draft.degree, _choices.qualifications)
      ..nationality = pick(_draft.nationality, _choices.nationalities)
      ..accountType = pick(_draft.accountType, _choices.accountTypes)
      ..religion = pickOptional(_draft.religion, _choices.religions)
      ..bloodGroup = pickOptional(_draft.bloodGroup, _choices.bloodGroups);
  }

  Future<List<EmployeeWorkShiftOption>> _readShifts() async {
    try {
      _shiftsFailed = false;
      return await _form.fetchWorkShifts();
    } catch (_) {
      _shiftsFailed = true;
      return const [];
    }
  }

  Future<void> _loadCompanyScope() async {
    final companyId = _draft.companyId;
    if (companyId == null) return;
    await Future.wait([
      _locations.search('', _locationFetcher(companyId), notifyListeners),
      _departments.search('', _departmentFetcher(companyId), notifyListeners),
      _designations.search('', _designationFetcher(companyId), notifyListeners),
      _structures.search('', _structureFetcher(companyId), notifyListeners),
    ]);
  }

  // Option loading is non-fatal: a failed fetch returns null and the dropdown
  // keeps what it has.

  PagedOptionFetcher<EmployeeLocationOption> _locationFetcher(int companyId) {
    return (search, pageParams) async {
      try {
        final page = await _employees.fetchLocations(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
        for (final option in page.results) {
          _knownLocations[option.id] = option;
        }
        return page;
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<EmployeeDepartmentOption> _departmentFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final page = await _employees.fetchDepartments(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
        for (final option in page.results) {
          _knownDepartments[option.id] = option;
        }
        return page;
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<EmployeeDesignationOption> _designationFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final page = await _employees.fetchDesignations(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
        for (final option in page.results) {
          _knownDesignations[option.id] = option;
        }
        return page;
      } catch (_) {
        return null;
      }
    };
  }

  PagedOptionFetcher<EmployeeSalaryStructureOption> _structureFetcher(
    int companyId,
  ) {
    return (search, pageParams) async {
      try {
        final page = await _form.fetchSalaryStructures(
          companyId: companyId,
          search: search,
          pageParams: pageParams,
        );
        for (final option in page.results) {
          _knownStructures[option.id] = option;
        }
        return page;
      } catch (_) {
        return null;
      }
    };
  }

  Future<void> searchLocations(String query) async {
    final id = _draft.companyId;
    if (id != null) {
      await _locations.search(query, _locationFetcher(id), notifyListeners);
    }
  }

  Future<void> loadMoreLocations() async {
    final id = _draft.companyId;
    if (id != null) {
      await _locations.loadMore(_locationFetcher(id), notifyListeners);
    }
  }

  Future<void> searchDepartments(String query) async {
    final id = _draft.companyId;
    if (id != null) {
      await _departments.search(query, _departmentFetcher(id), notifyListeners);
    }
  }

  Future<void> loadMoreDepartments() async {
    final id = _draft.companyId;
    if (id != null) {
      await _departments.loadMore(_departmentFetcher(id), notifyListeners);
    }
  }

  Future<void> searchDesignations(String query) async {
    final id = _draft.companyId;
    if (id != null) {
      await _designations.search(
        query,
        _designationFetcher(id),
        notifyListeners,
      );
    }
  }

  Future<void> loadMoreDesignations() async {
    final id = _draft.companyId;
    if (id != null) {
      await _designations.loadMore(_designationFetcher(id), notifyListeners);
    }
  }

  Future<void> searchSalaryStructures(String query) async {
    final id = _draft.companyId;
    if (id != null) {
      await _structures.search(query, _structureFetcher(id), notifyListeners);
    }
  }

  Future<void> loadMoreSalaryStructures() async {
    final id = _draft.companyId;
    if (id != null) {
      await _structures.loadMore(_structureFetcher(id), notifyListeners);
    }
  }

  // ── Hooks for Edit Employee ───────────────────────────────────────────────

  /// Starts a form on [draft] (the records of an employee that exists).
  @protected
  void startFrom(AddEmployeeDraft draft) {
    _draft = draft;
    _step = AddEmployeeStep.basic;
    _submitStatus = DataUiStatus.initial;
    _idSerial++;
    _idStatus = DataUiStatus.initial;
    _idError = null;
  }

  /// Makes a lookup option known, so it shows its label before (or without) the
  /// lookup's page that holds it being loaded.
  @protected
  void rememberSalaryStructure(EmployeeSalaryStructureOption option) =>
      _knownStructures[option.id] = option;

  /// Ends the load as failed.
  @protected
  void failLoad(String message) {
    _loadStatus = DataUiStatus.error;
    _loadError = message;
    notifyListeners();
  }

  // ── Editing the draft ─────────────────────────────────────────────────────

  /// Applies [change] to the draft and tells the screen. Most fields go through
  /// here; the ones that move something else have their own method below.
  void edit(void Function(AddEmployeeDraft draft) change) {
    change(_draft);
    notifyListeners();
  }

  /// A new company empties everything that belongs to the old one: its
  /// locations, department, designation, salary structure, the work shift and
  /// the employee id.
  Future<void> setCompany(int? id) async {
    if (id == _draft.companyId) return;
    _draft
      ..companyId = id
      ..appointmentLocationId = null
      ..workingLocationId = null
      ..salaryLocationId = null
      ..departmentId = null
      ..designationId = null
      ..salaryStructureId = null
      ..workShiftId = null
      ..employeeId = '';
    _idSerial++;
    _idStatus = DataUiStatus.initial;
    _idError = null;
    _locations.reset();
    _departments.reset();
    _designations.reset();
    _structures.reset();
    _knownLocations.clear();
    _knownDepartments.clear();
    _knownDesignations.clear();
    _knownStructures.clear();
    notifyListeners();
    await _loadCompanyScope();
  }

  Future<void> setAppointmentLocation(int? id) {
    _draft.appointmentLocationId = id;
    return _placementChanged();
  }

  Future<void> setWorkingLocation(int? id) {
    _draft.workingLocationId = id;
    return _placementChanged();
  }

  Future<void> setDepartment(int? id) {
    _draft.departmentId = id;
    return _placementChanged();
  }

  void setSalaryLocation(int? id) => edit((d) => d.salaryLocationId = id);

  void setDesignation(int? id) => edit((d) => d.designationId = id);

  /// A pay override has to be of the structure's own kind, so the one the new
  /// structure cannot take is dropped.
  void setSalaryStructure(int? id) {
    edit((d) {
      d.salaryStructureId = id;
      final structure = id == null ? null : _knownStructures[id];
      if (structure == null) return;
      if (structure.isHourlyRate && !structure.isBaseSalary) {
        d.customBaseSalary = '';
      }
      if (structure.isBaseSalary && !structure.isHourlyRate) {
        d.customHourlyRate = '';
      }
    });
  }

  Future<void> _placementChanged() async {
    _pruneWorkShift();
    notifyListeners();
    // An employee that exists keeps the id they have.
    if (!isEditing) await _refreshEmployeeId();
  }

  /// A shift that no longer fits the employee's placement is dropped.
  void _pruneWorkShift() {
    final id = _draft.workShiftId;
    if (id != null && !workShifts.any((s) => s.id == id)) {
      _draft.workShiftId = null;
    }
  }

  /// A new status drops the exit date of the old one.
  void setStatus(String status) {
    if (status == _draft.status) return;
    edit((d) {
      d.status = status;
      d.exitDate = null;
    });
  }

  /// The salary and the schedule start the day the employee joins unless told
  /// otherwise, so the joining date fills an empty "effective from".
  void setJoiningDate(DateTime? date) {
    edit((d) {
      d.joiningDate = date;
      d.effectiveFrom ??= date;
    });
  }

  void setPresentAddress(String value) {
    edit((d) {
      d.presentAddress = value;
      if (d.permanentSameAsPresent) d.permanentAddress = value;
    });
  }

  void setPermanentSameAsPresent(bool same) {
    edit((d) {
      d.permanentSameAsPresent = same;
      if (same) d.permanentAddress = d.presentAddress;
    });
  }

  void setMaritalStatus(String status) {
    edit((d) {
      d.maritalStatus = status;
      if (!d.hasSpouse) d.spouseName = '';
    });
  }

  /// Adds an emergency contact card; false (and a warning) at the limit.
  bool addEmergencyContact() {
    if (_draft.emergencyContacts.length >= employeeMaxEmergencyContacts) {
      CustomToast.showToast(
        'An employee can have at most $employeeMaxEmergencyContacts emergency contacts',
        type: ToastType.warning,
      );
      return false;
    }
    edit((d) => d.addEmergencyContact());
    return true;
  }

  void removeEmergencyContact(int key) {
    if (_draft.emergencyContacts.length <= 1) {
      CustomToast.showToast(
        'At least one emergency contact is required',
        type: ToastType.warning,
      );
      return;
    }
    edit((d) => d.removeEmergencyContact(key));
  }

  // ── Employee id ───────────────────────────────────────────────────────────

  /// Asks the server for the next id. [manual] is the refresh button: it also
  /// says why nothing happened when the company or location is missing.
  Future<void> regenerateEmployeeId() => _refreshEmployeeId(manual: true);

  Future<void> _refreshEmployeeId({bool manual = false}) async {
    final companyId = _draft.companyId;
    final locationId = _draft.appointmentLocationId ?? _draft.workingLocationId;
    if (companyId == null || locationId == null) {
      _idSerial++;
      _draft.employeeId = '';
      _idStatus = DataUiStatus.initial;
      _idError = null;
      if (manual) {
        CustomToast.showToast(
          'Please select a company and a location first',
          type: ToastType.warning,
        );
      }
      notifyListeners();
      return;
    }

    final serial = ++_idSerial;
    _idStatus = DataUiStatus.loading;
    _idError = null;
    notifyListeners();
    try {
      final id = await _form.fetchNextEmployeeId(
        companyId: companyId,
        locationId: locationId,
        departmentId: _draft.departmentId,
      );
      if (serial != _idSerial) return;
      _draft.employeeId = id;
      _idStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _idSerial) return;
      _draft.employeeId = '';
      _idStatus = DataUiStatus.error;
      _idError = e.message ?? 'Failed to generate the employee ID';
    } catch (_) {
      if (serial != _idSerial) return;
      _draft.employeeId = '';
      _idStatus = DataUiStatus.error;
      _idError = employeeNetworkError;
    }
    notifyListeners();
  }

  // ── Steps ─────────────────────────────────────────────────────────────────

  AddEmployeeStepState stateOf(AddEmployeeStep step) =>
      _draft.stateOf(step, structure: selectedSalaryStructure);

  String? problemIn(AddEmployeeStep step) =>
      _draft.problemIn(step, structure: selectedSalaryStructure);

  /// How many of the required steps are done.
  int get completedRequiredSteps => AddEmployeeStep.values
      .where((s) => s.isRequired && problemIn(s) == null)
      .length;

  int get requiredStepCount =>
      AddEmployeeStep.values.where((s) => s.isRequired).length;

  /// What enables Create Employee: permission and every required step in order.
  bool get canCreate =>
      hasCreatePermission &&
      _draft.allRequiredComplete(structure: selectedSalaryStructure);

  void goToStep(AddEmployeeStep step) {
    if (step == _step) return;
    _step = step;
    notifyListeners();
  }

  void goBack() {
    if (isFirstStep) return;
    _step = AddEmployeeStep.values[stepIndex - 1];
    notifyListeners();
  }

  /// Moves on once the current step is in order; otherwise says what is wrong
  /// and stays. True when it moved.
  bool goNext() {
    final problem = problemIn(_step);
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return false;
    }
    if (isLastStep) return false;
    _step = AddEmployeeStep.values[stepIndex + 1];
    notifyListeners();
    return true;
  }

  /// Empties the current optional step and moves on.
  void skipStep() {
    if (_step.isRequired) return;
    _draft.clearStep(_step);
    if (!isLastStep) _step = AddEmployeeStep.values[stepIndex + 1];
    notifyListeners();
  }

  // ── Create ────────────────────────────────────────────────────────────────

  /// Creates the employee. Checks every step first (jumping to the first one
  /// with a problem), sends the one `create-employee/` call, then files the
  /// emergency contacts after the first, which that call does not read. Null
  /// when nothing was created; a refusal is toasted and, when the backend names
  /// the section, the form jumps to its step.
  Future<AddEmployeeResult?> submit() async {
    if (!hasCreatePermission) {
      CustomToast.showToast(
        'You do not have permission to create employees',
        type: ToastType.error,
      );
      return null;
    }
    for (final step in AddEmployeeStep.values) {
      final problem = problemIn(step);
      if (problem != null) {
        _step = step;
        CustomToast.showToast(problem, type: ToastType.warning);
        notifyListeners();
        return null;
      }
    }

    _submitStatus = DataUiStatus.loading;
    notifyListeners();
    try {
      final employeeId = await _form.createEmployee(
        _draft.toFields(),
        _draft.toFiles(),
      );
      final failed = <String>[];
      for (final contact in _draft.extraEmergencyContacts) {
        try {
          await _form.createEmergencyContact(
            contact.toFields(employeeId: employeeId),
          );
        } on ApiException catch (e) {
          failed.add('${contact.name}: ${e.message ?? 'could not be added'}');
        } catch (_) {
          failed.add('${contact.name}: $employeeNetworkError');
        }
      }
      _submitStatus = DataUiStatus.loaded;
      final result = AddEmployeeResult(
        employeeId: employeeId,
        name: _fullName(),
        failedContacts: failed,
      );
      CustomToast.showToast(
        'Employee created successfully',
        type: ToastType.success,
      );
      if (failed.isNotEmpty) {
        CustomToast.showToast(
          '${failed.length} emergency contact${failed.length == 1 ? ' was' : 's were'} '
          'not added: ${failed.join('; ')}',
          type: ToastType.warning,
        );
      }
      notifyListeners();
      return result;
    } on ApiException catch (e) {
      final failure = parseEmployeeCreateFailure(
        e.message ?? 'Failed to create employee',
      );
      _submitStatus = DataUiStatus.error;
      final step = failure.step;
      if (step != null) _step = step;
      CustomToast.showToast(failure.message, type: ToastType.error);
    } catch (_) {
      _submitStatus = DataUiStatus.error;
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    notifyListeners();
    return null;
  }

  String _fullName() => [
    _draft.firstName,
    _draft.middleName,
    _draft.lastName,
  ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');

  // ── Reset ─────────────────────────────────────────────────────────────────

  /// A blank form for another employee, kept on the same company.
  void startAnother() {
    final companyId = _draft.companyId;
    _draft = AddEmployeeDraft()..companyId = companyId;
    _step = AddEmployeeStep.basic;
    _submitStatus = DataUiStatus.initial;
    _idSerial++;
    _idStatus = DataUiStatus.initial;
    _idError = null;
    notifyListeners();
  }

  void resetDataAndState() {
    resetPermissions();
    _loadStatus = DataUiStatus.initial;
    _loadError = null;
    _companies = const [];
    _statuses = employeeDefaultStatuses;
    _choices = AddEmployeeChoices.defaults;
    _allShifts = const [];
    _shiftsFailed = false;

    _draft = AddEmployeeDraft();
    _step = AddEmployeeStep.basic;
    _submitStatus = DataUiStatus.initial;
    _idSerial++;
    _idStatus = DataUiStatus.initial;
    _idError = null;

    _locations.reset();
    _departments.reset();
    _designations.reset();
    _structures.reset();
    _knownLocations.clear();
    _knownDepartments.clear();
    _knownDesignations.clear();
    _knownStructures.clear();
    notifyListeners();
  }
}
