import '../../models/employee/add_employee_models.dart';
import '../../models/employee/employee_details_models.dart';
import '../../models/employee/employee_edit_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_details_repository.dart';
import '../../repositories/employeeRepositories/employee_form_repository.dart';
import '../../repositories/employeeRepositories/employee_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'add_employee_provider.dart';
import 'employee_provider_mixins.dart';

/// How a save of one step ended.
enum EmployeeStepSave {
  /// The step was written to the server.
  saved,

  /// There was nothing to write.
  unchanged,

  /// The step has a problem, which was toasted.
  invalid,

  /// The step was emptied and the employee has the record: it can only be
  /// removed, which the screen confirms first.
  wantsRemoval,

  /// The server refused (toasted) or the user may not.
  failed,
}

/// State of the Edit Employee form. It is the Add Employee form over an
/// employee that exists: the same draft, steps and lookups, loaded from the
/// employee's records, with each step saved on its own (a `PATCH` of that
/// record, or a `POST` when the employee did not have it yet) instead of one
/// create at the end.
class EditEmployeeProvider extends AddEmployeeProvider {
  final EmployeeDetailsRepository _details;

  EditEmployeeProvider({
    required EmployeeDetailsRepository detailsRepository,
    required EmployeeFormRepository formRepository,
    required EmployeeRepository employeeRepository,
  }) : _details = detailsRepository,
       super(
         formRepository: formRepository,
         employeeRepository: employeeRepository,
       );

  @override
  bool get isEditing => true;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
    ])
      PermissionCheckRequest(PermissionFeature.employee, action),
  ];

  @override
  bool get hasViewPermission => hasPermission(PermissionAction.view);
  @override
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);

  // ── The employee ──────────────────────────────────────────────────────────

  String? _employeeId;
  String _name = '';
  int? _scheduleId;
  final Map<AddEmployeeStep, bool> _exists = {};
  final Map<AddEmployeeStep, String> _baseline = {};
  final Map<AddEmployeeStep, Object> _records = {};
  bool _saving = false;

  String? get employeeId => _employeeId;
  String get employeeName => _name;
  bool get isSaving => _saving;

  /// Whether the employee has the record [step] writes.
  bool exists(AddEmployeeStep step) => _exists[step] ?? false;

  /// The step has changes that are not saved. Until the employee has been read
  /// there is nothing to compare with, so nothing is modified.
  bool isModified(AddEmployeeStep step) {
    final baseline = _baseline[step];
    return baseline != null && draft.editSignature(step) != baseline;
  }

  bool get hasUnsavedChanges => AddEmployeeStep.values.any(isModified);

  int get unsavedStepCount => AddEmployeeStep.values.where(isModified).length;

  @override
  AddEmployeeStepState stateOf(AddEmployeeStep step) {
    if (problemIn(step) != null) return AddEmployeeStepState.incomplete;
    if (isModified(step)) return AddEmployeeStepState.modified;
    if (exists(step)) return AddEmployeeStepState.complete;
    return step.isRequired
        ? AddEmployeeStepState.incomplete
        : AddEmployeeStepState.empty;
  }

  /// Every step is open to the user: an unsaved step keeps its changes while
  /// another is on show.
  @override
  bool goNext() {
    if (isLastStep) return false;
    goToStep(AddEmployeeStep.values[stepIndex + 1]);
    return true;
  }

  /// Without the shift the schedule already has the list would not show it.
  @override
  List<EmployeeWorkShiftOption> get workShifts {
    final shifts = super.workShifts;
    final current = selectedWorkShift;
    if (current == null || shifts.any((shift) => shift.id == current.id)) {
      return shifts;
    }
    return [current, ...shifts];
  }

  // ── Load ──────────────────────────────────────────────────────────────────

  /// Reads the employee and every record they have, pours them into the draft
  /// and loads the lookups the steps list from.
  Future<void> loadEmployee(String employeeId) async {
    _employeeId = employeeId;
    _step0();
    try {
      final employee = await _details.fetchEmployee(employeeId);
      final records = await Future.wait([
        for (final subsection in _recordSubsections)
          _details.fetchRecord(subsection, employeeId),
      ]);
      final draft = AddEmployeeDraft()
        ..separateSchedulePeriod = true
        ..validatesEmergencyContacts = false
        ..applyEmployee(employee);
      _name = employee.displayName;
      for (var i = 0; i < _recordSubsections.length; i++) {
        final json = records[i];
        final subsection = _recordSubsections[i];
        final step = _stepOf(subsection)!;
        _exists[step] = json != null;
        if (json == null) continue;
        final record = parseEmployeeRecord(subsection, json);
        _records[step] = record;
        _apply(draft, step, record);
      }
      _exists[AddEmployeeStep.basic] = true;
      _records[AddEmployeeStep.basic] = employee;
      startFrom(draft);
      _rememberStructure();
      _snapshotAll();
    } on ApiException catch (e) {
      failLoad(e.message ?? 'Failed to load the employee');
      return;
    } catch (_) {
      failLoad(employeeNetworkError);
      return;
    }
    await load(force: true);
    _snapshotAll();
    notifyListeners();
  }

  /// The subsections read besides the employee's own record. The emergency
  /// contacts are kept by the details page, one by one.
  static const List<EmployeeSubsection> _recordSubsections = [
    EmployeeSubsection.personal,
    EmployeeSubsection.contact,
    EmployeeSubsection.education,
    EmployeeSubsection.experience,
    EmployeeSubsection.nationality,
    EmployeeSubsection.bank,
    EmployeeSubsection.salary,
    EmployeeSubsection.schedule,
    EmployeeSubsection.medical,
    EmployeeSubsection.police,
  ];

  static AddEmployeeStep? _stepOf(EmployeeSubsection subsection) =>
      switch (subsection) {
        EmployeeSubsection.employment => AddEmployeeStep.basic,
        EmployeeSubsection.personal => AddEmployeeStep.personal,
        EmployeeSubsection.contact => AddEmployeeStep.contact,
        EmployeeSubsection.education => AddEmployeeStep.education,
        EmployeeSubsection.experience => AddEmployeeStep.experience,
        EmployeeSubsection.nationality => AddEmployeeStep.nationality,
        EmployeeSubsection.bank => AddEmployeeStep.bank,
        EmployeeSubsection.salary => AddEmployeeStep.salary,
        EmployeeSubsection.schedule => AddEmployeeStep.schedule,
        EmployeeSubsection.medical => AddEmployeeStep.medical,
        EmployeeSubsection.police => AddEmployeeStep.police,
        EmployeeSubsection.emergency => null,
      };

  static EmployeeSubsection _subsectionOf(AddEmployeeStep step) =>
      EmployeeSubsection.values.firstWhere((s) => _stepOf(s) == step);

  void _apply(AddEmployeeDraft draft, AddEmployeeStep step, Object record) {
    switch (record) {
      case EmployeePersonalInfo():
        draft.applyPersonal(record);
      case EmployeeContactInfo():
        draft.applyContact(record);
      case EmployeeEducationInfo():
        draft.applyEducation(record);
      case EmployeeExperienceInfo():
        draft.applyExperience(record);
      case EmployeeNationalityInfo():
        draft.applyNationality(record);
      case EmployeeBankInfo():
        draft.applyBank(record);
      case EmployeeMedicalInfo():
        draft.applyMedical(record);
      case EmployeePoliceCaseInfo():
        draft.applyPolice(record);
      case EmployeeSalaryAssignment():
        draft.applySalary(record);
      case EmployeeScheduleInfo():
        _scheduleId = record.id;
        draft.applySchedule(record);
      case EmployeeDetail():
        draft.applyEmployee(record);
    }
  }

  void _rememberStructure() {
    final salary = _records[AddEmployeeStep.salary];
    if (salary is! EmployeeSalaryAssignment || salary.structureId == null) {
      return;
    }
    rememberSalaryStructure(
      EmployeeSalaryStructureOption(
        id: salary.structureId!,
        name: salary.structureName,
        baseSalaryText: salary.structureBaseSalaryText,
        hourlyRateText: salary.structureHourlyRateText,
      ),
    );
  }

  void _snapshotAll() {
    for (final step in AddEmployeeStep.values) {
      _baseline[step] = draft.editSignature(step);
    }
  }

  void _step0() {
    _exists.clear();
    _baseline.clear();
    _records.clear();
    _scheduleId = null;
  }

  // ── Save a step ───────────────────────────────────────────────────────────

  /// Writes [step]: checks it first, then updates the employee's record, or
  /// files it when the employee did not have it. Reads it back, so the form
  /// shows what was stored.
  Future<EmployeeStepSave> saveStep(AddEmployeeStep step) async {
    final id = _employeeId;
    if (id == null || _saving) return EmployeeStepSave.failed;
    final existed = exists(step);
    if (!(existed ? hasUpdatePermission : hasCreatePermission)) {
      CustomToast.showToast(
        existed
            ? 'You do not have permission to update employees'
            : 'You do not have permission to add this record',
        type: ToastType.error,
      );
      return EmployeeStepSave.failed;
    }
    final problem = problemIn(step);
    if (problem != null) {
      CustomToast.showToast(problem, type: ToastType.warning);
      return EmployeeStepSave.invalid;
    }
    if (!draft.isFilled(step)) {
      return existed
          ? EmployeeStepSave.wantsRemoval
          : EmployeeStepSave.unchanged;
    }
    if (existed && !isModified(step)) {
      CustomToast.showToast(
        'There is nothing to save in ${step.label}',
        type: ToastType.info,
      );
      return EmployeeStepSave.unchanged;
    }

    _saving = true;
    notifyListeners();
    var outcome = EmployeeStepSave.failed;
    try {
      final subsection = _subsectionOf(step);
      final files = draft.editFiles(step);
      if (step == AddEmployeeStep.basic) {
        await _details.updateEmployee(id, draft.editFields(step), files: files);
      } else if (existed) {
        await _details.updateRecord(
          subsection,
          step == AddEmployeeStep.schedule ? '$_scheduleId' : id,
          draft.editFields(step),
          files: files,
        );
      } else {
        await _details.createRecord(
          subsection,
          draft.editFields(step, employee: id),
          files: files,
        );
      }
      outcome = EmployeeStepSave.saved;
      CustomToast.showToast('${step.label} saved', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save ${step.label.toLowerCase()}',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (outcome == EmployeeStepSave.saved) await _readBack(step);
    _saving = false;
    notifyListeners();
    return outcome;
  }

  /// Reads [step]'s record again after a write and makes it the new baseline.
  Future<void> _readBack(AddEmployeeStep step) async {
    final id = _employeeId;
    if (id == null) return;
    try {
      if (step == AddEmployeeStep.basic) {
        final employee = await _details.fetchEmployee(id);
        _name = employee.displayName;
        _records[step] = employee;
        draft.applyEmployee(employee);
      } else {
        final subsection = _subsectionOf(step);
        final json = await _details.fetchRecord(subsection, id);
        _exists[step] = json != null;
        if (json != null) {
          final record = parseEmployeeRecord(subsection, json);
          _records[step] = record;
          _apply(draft, step, record);
          if (record is EmployeeSalaryAssignment) _rememberStructure();
        }
      }
    } catch (_) {
      // The write went through; the form just keeps what was typed.
    }
    _baseline[step] = draft.editSignature(step);
  }

  /// Removes the record of an optional [step] the user emptied.
  Future<bool> removeStep(AddEmployeeStep step) async {
    final id = _employeeId;
    if (id == null || !step.isOptionalRecord || _saving) return false;
    if (!hasDeletePermission) {
      CustomToast.showToast(
        'You do not have permission to remove this record',
        type: ToastType.error,
      );
      return false;
    }
    _saving = true;
    notifyListeners();
    var removed = false;
    try {
      await _details.deleteSection(_subsectionOf(step), id);
      removed = true;
      _exists[step] = false;
      _records.remove(step);
      draft.clearStep(step);
      draft.existingDocuments.removeWhere(
        (field, _) => switch (step) {
          AddEmployeeStep.experience =>
            field == employeeExperienceCertificateField,
          _ => false,
        },
      );
      _baseline[step] = draft.editSignature(step);
      CustomToast.showToast('${step.label} removed', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to remove ${step.label.toLowerCase()}',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _saving = false;
    notifyListeners();
    return removed;
  }

  /// Puts [step] back to what the server last said.
  void discardStep(AddEmployeeStep step) {
    final record = _records[step];
    if (record == null) {
      draft.clearStep(step);
    } else {
      _apply(draft, step, record);
    }
    notifyListeners();
  }

  /// Creating is not what this form does.
  @override
  Future<AddEmployeeResult?> submit() async => null;

  @override
  void resetDataAndState() {
    super.resetDataAndState();
    _employeeId = null;
    _name = '';
    _saving = false;
    _step0();
  }
}

extension on AddEmployeeStep {
  /// A step whose record an employee can do without.
  bool get isOptionalRecord => !isRequired;
}
