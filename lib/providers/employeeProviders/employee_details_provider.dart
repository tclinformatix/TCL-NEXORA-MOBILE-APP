import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/audit_history_models.dart';
import '../../models/employee/add_employee_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/employee/employee_details_models.dart';
import '../../models/employee/employee_list_models.dart';
import '../../models/permission_models.dart';
import '../../repositories/employeeRepositories/employee_details_repository.dart';
import '../../utils/api_exception.dart';
import '../../utils/common_primitives.dart';
import '../../utils/permission_registry.dart';
import '../../widgets/general/show_toast_message.dart';
import 'employee_provider_mixins.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

/// Where one record of the employee stands: not asked for yet, being read, read,
/// absent (an optional record nobody filed) or refused.
class EmployeeRecordState<T> {
  final DataUiStatus status;
  final T? data;
  final String? error;

  const EmployeeRecordState({
    this.status = DataUiStatus.initial,
    this.data,
    this.error,
  });

  bool get isLoading => status == DataUiStatus.loading;
  bool get isMissing => status == DataUiStatus.empty;
  bool get hasFailed => status == DataUiStatus.error;
  bool get isReady => status == DataUiStatus.loaded;
}

/// State of the Employee Details page: the permissions, the employee's own
/// record, and each section's records (read the first time the section is
/// opened, as the web does), the status changes, the audit trail of a record,
/// and the actions the page offers — emergency contacts, delete and the payroll
/// statement.
class EmployeeDetailsProvider extends SafeChangeNotifier
    with EmployeePermissionsMixin, EmployeeHistoryMixin {
  final EmployeeDetailsRepository _repository;

  EmployeeDetailsProvider({required EmployeeDetailsRepository repository})
    : _repository = repository;

  // ── Permissions ───────────────────────────────────────────────────────────

  @override
  List<PermissionCheckRequest> get permissionRequests => [
    for (final action in const [
      PermissionAction.view,
      PermissionAction.create,
      PermissionAction.update,
      PermissionAction.delete,
      PermissionAction.export,
      PermissionAction.excelExport,
      PermissionAction.auditView,
      PermissionAction.auditViewModel,
    ])
      PermissionCheckRequest(PermissionFeature.employee, action),
    // The Reporting tab is the org chart, which has a permission of its own.
    PermissionCheckRequest(
      PermissionFeature.employeeHierarchy,
      PermissionAction.view,
    ),
  ];

  bool get hasViewPermission => hasPermission(PermissionAction.view);
  bool get hasCreatePermission => hasPermission(PermissionAction.create);
  bool get hasUpdatePermission => hasPermission(PermissionAction.update);
  bool get hasDeletePermission => hasPermission(PermissionAction.delete);
  bool get hasPdfExportPermission => hasPermission(PermissionAction.export);
  bool get hasExcelExportPermission =>
      hasPermission(PermissionAction.excelExport);
  bool get hasExportPermission =>
      hasPdfExportPermission || hasExcelExportPermission;
  bool get hasAuditViewPermission => hasPermission(PermissionAction.auditView);
  bool get hasAuditViewModelPermission =>
      hasPermission(PermissionAction.auditViewModel);

  /// Whether the Reporting tab (the employee's org chart) is offered.
  bool get hasReportingPermission =>
      isGranted(PermissionFeature.employeeHierarchy, PermissionAction.view);

  Future<void> checkActionPermissions({
    required BuildContext context,
    bool forceRefresh = false,
  }) => checkPermissions(context: context, forceRefresh: forceRefresh);

  // ── The employee ──────────────────────────────────────────────────────────

  String? _employeeId;
  DataUiStatus _detailStatus = DataUiStatus.initial;
  String? _detailError;
  EmployeeDetail? _detail;
  int _serial = 0;

  String? get employeeId => _employeeId;
  DataUiStatus get detailStatus => _detailStatus;
  String? get detailError => _detailError;
  EmployeeDetail? get detail => _detail;

  /// Reads the employee's own record, which the header and Employment show.
  Future<void> load(String employeeId, {bool force = false}) async {
    if (!force &&
        _employeeId == employeeId &&
        (_detailStatus == DataUiStatus.loading ||
            _detailStatus == DataUiStatus.loaded)) {
      return;
    }
    final serial = ++_serial;
    _employeeId = employeeId;
    _detailStatus = DataUiStatus.loading;
    _detailError = null;
    notifyListeners();
    try {
      final detail = await _repository.fetchEmployee(employeeId);
      if (serial != _serial) return;
      _detail = detail;
      _detailStatus = DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (serial != _serial) return;
      _detailStatus = DataUiStatus.error;
      _detailError = e.message ?? 'Failed to load the employee';
    } catch (_) {
      if (serial != _serial) return;
      _detailStatus = DataUiStatus.error;
      _detailError = employeeNetworkError;
    }
    notifyListeners();
  }

  // ── Photo ─────────────────────────────────────────────────────────────────

  bool _uploadingPhoto = false;

  bool get isUploadingPhoto => _uploadingPhoto;

  /// Replaces the employee's photo, and reads the employee again for its new
  /// address without sending the page back to its skeleton. True when the photo
  /// was saved; a refusal is toasted.
  Future<bool> uploadPhoto(PlatformFile file) async {
    final id = _employeeId;
    if (id == null || _uploadingPhoto || !hasUpdatePermission) return false;
    _uploadingPhoto = true;
    notifyListeners();
    var uploaded = false;
    try {
      await _repository.updateEmployee(
        id,
        const {},
        files: {employeePhotoField: file},
      );
      uploaded = true;
      CustomToast.showToast('Profile picture updated', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to update profile picture',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    if (uploaded) {
      try {
        final detail = await _repository.fetchEmployee(id);
        // The page may have moved on to another employee meanwhile.
        if (_employeeId == id) _detail = detail;
      } catch (_) {
        // The photo is saved; a pull to refresh will show it.
      }
    }
    _uploadingPhoto = false;
    notifyListeners();
    return uploaded;
  }

  // ── Records ───────────────────────────────────────────────────────────────

  final Map<EmployeeSubsection, EmployeeRecordState<Object>> _records = {};
  final Set<EmployeeSection> _openedSections = {};

  EmployeeRecordState<T> _record<T extends Object>(EmployeeSubsection s) {
    final state = _records[s];
    if (state == null) return const EmployeeRecordState();
    return EmployeeRecordState<T>(
      status: state.status,
      data: state.data is T ? state.data as T : null,
      error: state.error,
    );
  }

  EmployeeRecordState<EmployeePersonalInfo> get personal =>
      _record(EmployeeSubsection.personal);
  EmployeeRecordState<EmployeeNationalityInfo> get nationality =>
      _record(EmployeeSubsection.nationality);
  EmployeeRecordState<EmployeeContactInfo> get contact =>
      _record(EmployeeSubsection.contact);
  EmployeeRecordState<List<EmployeeEmergencyContact>> get emergencyContacts =>
      _record(EmployeeSubsection.emergency);
  EmployeeRecordState<EmployeeEducationInfo> get education =>
      _record(EmployeeSubsection.education);
  EmployeeRecordState<EmployeeExperienceInfo> get experience =>
      _record(EmployeeSubsection.experience);
  EmployeeRecordState<EmployeeBankInfo> get bank =>
      _record(EmployeeSubsection.bank);
  EmployeeRecordState<EmployeeSalaryAssignment> get salary =>
      _record(EmployeeSubsection.salary);
  EmployeeRecordState<EmployeeScheduleInfo> get schedule =>
      _record(EmployeeSubsection.schedule);
  EmployeeRecordState<EmployeeMedicalInfo> get medical =>
      _record(EmployeeSubsection.medical);
  EmployeeRecordState<EmployeePoliceCaseInfo> get police =>
      _record(EmployeeSubsection.police);

  /// Reads what [section] shows the first time it is opened; [force] reads it
  /// again. The employment status changes come with the first section.
  Future<void> openSection(
    EmployeeSection section, {
    bool force = false,
  }) async {
    final id = _employeeId;
    if (id == null) return;
    if (!force && !_openedSections.add(section)) return;
    _openedSections.add(section);
    await Future.wait([
      for (final subsection in section.subsections)
        if (subsection != EmployeeSubsection.employment)
          _loadRecord(subsection, id),
      if (section == EmployeeSection.basic) loadStatusChanges(),
    ]);
  }

  /// Reads one record again, after it was changed.
  Future<void> reloadRecord(EmployeeSubsection subsection) async {
    final id = _employeeId;
    if (id == null) return;
    if (subsection == EmployeeSubsection.employment) {
      await load(id, force: true);
      await loadStatusChanges();
      return;
    }
    await _loadRecord(subsection, id);
  }

  /// Reads the employee and every section that was opened again.
  Future<void> refresh() async {
    final id = _employeeId;
    if (id == null) return;
    final opened = _openedSections.toList();
    await Future.wait([
      load(id, force: true),
      for (final section in opened) openSection(section, force: true),
    ]);
  }

  Future<void> _loadRecord(EmployeeSubsection subsection, String id) async {
    _records[subsection] = const EmployeeRecordState(
      status: DataUiStatus.loading,
    );
    notifyListeners();
    try {
      if (subsection == EmployeeSubsection.emergency) {
        final contacts = await _repository.fetchEmergencyContacts(id);
        _records[subsection] = EmployeeRecordState<Object>(
          status: contacts.isEmpty ? DataUiStatus.empty : DataUiStatus.loaded,
          data: contacts,
        );
      } else {
        final json = await _repository.fetchRecord(subsection, id);
        _records[subsection] = json == null
            ? const EmployeeRecordState(status: DataUiStatus.empty)
            : EmployeeRecordState<Object>(
                status: DataUiStatus.loaded,
                data: parseEmployeeRecord(subsection, json),
              );
      }
    } on ApiException catch (e) {
      _records[subsection] = EmployeeRecordState(
        status: DataUiStatus.error,
        error: e.message ?? 'Failed to load ${subsection.label.toLowerCase()}',
      );
    } catch (_) {
      _records[subsection] = const EmployeeRecordState(
        status: DataUiStatus.error,
        error: employeeNetworkError,
      );
    }
    notifyListeners();
  }

  // ── Status changes ────────────────────────────────────────────────────────

  static const int _statusPageSize = 10;

  DataUiStatus _statusChangesStatus = DataUiStatus.initial;
  String? _statusChangesError;
  List<EmployeeStatusChange> _statusChanges = const [];
  int _statusChangesPage = 0;
  bool _hasMoreStatusChanges = false;
  bool _loadingMoreStatusChanges = false;

  DataUiStatus get statusChangesStatus => _statusChangesStatus;
  String? get statusChangesError => _statusChangesError;
  List<EmployeeStatusChange> get statusChanges => _statusChanges;
  bool get hasMoreStatusChanges => _hasMoreStatusChanges;
  bool get isLoadingMoreStatusChanges => _loadingMoreStatusChanges;

  /// The first page of the status changes, or the next when [more].
  Future<void> loadStatusChanges({bool more = false}) async {
    final id = _employeeId;
    if (id == null) return;
    if (more && (_loadingMoreStatusChanges || !_hasMoreStatusChanges)) return;
    if (more) {
      _loadingMoreStatusChanges = true;
    } else {
      _statusChangesStatus = DataUiStatus.loading;
      _statusChangesError = null;
    }
    notifyListeners();
    try {
      final page = await _repository.fetchStatusChanges(
        id,
        page: more ? _statusChangesPage + 1 : null,
        pageSize: _statusPageSize,
      );
      _statusChanges = more
          ? [..._statusChanges, ...page.results]
          : page.results;
      _statusChangesPage = page.page.currentPage;
      _hasMoreStatusChanges = page.page.currentPage < page.page.totalPages;
      _statusChangesStatus = _statusChanges.isEmpty
          ? DataUiStatus.empty
          : DataUiStatus.loaded;
    } on ApiException catch (e) {
      if (!more) {
        _statusChangesStatus = DataUiStatus.error;
        _statusChangesError = e.message ?? 'Failed to load the status changes';
      } else {
        CustomToast.showToast(
          e.message ?? 'Failed to load more status changes',
          type: ToastType.error,
        );
      }
    } catch (_) {
      if (!more) {
        _statusChangesStatus = DataUiStatus.error;
        _statusChangesError = employeeNetworkError;
      }
    }
    _loadingMoreStatusChanges = false;
    notifyListeners();
  }

  // ── Audit history ─────────────────────────────────────────────────────────

  EmployeeSubsection _historyOf = EmployeeSubsection.employment;

  /// Reads the audit trail of [subsection]'s record: [recordId] is the
  /// employee's, except for an emergency contact and the work schedule.
  Future<void> fetchSectionHistory(
    EmployeeSubsection subsection,
    String recordId,
  ) {
    _historyOf = subsection;
    return fetchHistoryById(recordId, force: true);
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> requestHistoryById(
    String id,
  ) => _repository.fetchHistory(_historyOf, id);

  // ── Emergency contacts ────────────────────────────────────────────────────

  bool _savingContact = false;

  bool get isSavingContact => _savingContact;

  /// Files a new emergency contact ([contactId] null) or changes one. True when
  /// it was saved; a refusal is toasted.
  Future<bool> saveEmergencyContact({
    int? contactId,
    required Map<String, Object?> fields,
  }) async {
    final employee = _employeeId;
    if (employee == null) return false;
    _savingContact = true;
    notifyListeners();
    var saved = false;
    try {
      if (contactId == null) {
        await _repository.createRecord(EmployeeSubsection.emergency, {
          'employee_id': employee,
          ...fields,
        });
      } else {
        await _repository.updateRecord(
          EmployeeSubsection.emergency,
          '$contactId',
          fields,
        );
      }
      saved = true;
      CustomToast.showToast(
        contactId == null
            ? 'Emergency contact added'
            : 'Emergency contact updated',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to save the emergency contact',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _savingContact = false;
    notifyListeners();
    if (saved) await _loadRecord(EmployeeSubsection.emergency, employee);
    return saved;
  }

  Future<bool> deleteEmergencyContact(EmployeeEmergencyContact contact) async {
    final employee = _employeeId;
    if (employee == null) return false;
    try {
      await _repository.deleteSection(
        EmployeeSubsection.emergency,
        '${contact.id}',
      );
      CustomToast.showToast(
        'Emergency contact removed',
        type: ToastType.success,
      );
      await _loadRecord(EmployeeSubsection.emergency, employee);
      return true;
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to remove the emergency contact',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    return false;
  }

  // ── Delete the employee ───────────────────────────────────────────────────

  bool _deleting = false;

  bool get isDeleting => _deleting;

  /// Deletes the employee and everything filed under them. True when gone.
  Future<bool> deleteEmployee() async {
    final employee = _employeeId;
    if (employee == null || _deleting) return false;
    _deleting = true;
    notifyListeners();
    var deleted = false;
    try {
      await _repository.deleteEmployee(employee);
      deleted = true;
      CustomToast.showToast('Employee deleted', type: ToastType.success);
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to delete the employee',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _deleting = false;
    notifyListeners();
    return deleted;
  }

  // ── Payroll statement ─────────────────────────────────────────────────────

  bool _exportingPayroll = false;

  bool get isExportingPayroll => _exportingPayroll;

  /// Saves one month's payroll statement of the employee to Downloads. True
  /// when it was saved.
  Future<bool> exportPayroll(EmployeePayrollExportRequest request) async {
    final employee = _employeeId;
    final company = _detail?.companyId;
    if (employee == null || company == null) {
      CustomToast.showToast(
        'The employee\'s company is needed for the export',
        type: ToastType.error,
      );
      return false;
    }
    final canExport = request.format == EmployeePayrollFormat.excel
        ? hasExcelExportPermission
        : hasPdfExportPermission;
    if (!canExport) {
      CustomToast.showToast(
        'You do not have permission to export this format',
        type: ToastType.error,
      );
      return false;
    }
    _exportingPayroll = true;
    notifyListeners();
    var saved = false;
    try {
      final result = await _repository.exportPayroll(
        employeeId: employee,
        companyId: company,
        request: request,
      );
      saved = true;
      CustomToast.showToast(
        'Payroll statement saved:\n${result.fileName}',
        type: ToastType.success,
      );
    } on ApiException catch (e) {
      CustomToast.showToast(
        e.message ?? 'Failed to export the payroll statement',
        type: ToastType.error,
      );
    } catch (_) {
      CustomToast.showToast(employeeNetworkError, type: ToastType.error);
    }
    _exportingPayroll = false;
    notifyListeners();
    return saved;
  }

  // ── Reset ─────────────────────────────────────────────────────────────────

  void resetDataAndState() {
    resetPermissions();
    resetHistory();
    _serial++;
    _employeeId = null;
    _detailStatus = DataUiStatus.initial;
    _detailError = null;
    _detail = null;
    _records.clear();
    _openedSections.clear();
    _statusChangesStatus = DataUiStatus.initial;
    _statusChangesError = null;
    _statusChanges = const [];
    _statusChangesPage = 0;
    _hasMoreStatusChanges = false;
    _loadingMoreStatusChanges = false;
    _savingContact = false;
    _deleting = false;
    _exportingPayroll = false;
    _uploadingPhoto = false;
    notifyListeners();
  }
}
