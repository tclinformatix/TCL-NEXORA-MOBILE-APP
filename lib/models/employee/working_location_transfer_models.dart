import '../signatory_details_model.dart';
import '../utils_paginated_list_model.dart';
import 'employee_common_models.dart';

// Employee Working Location Transfer Management (HR) and My Working Location
// Transfer Requests (self-service) answer with the same list / detail / create /
// update / cancel / submit shapes, so one set of models serves both. Only the
// employee lookup is HR's.

/// The most characters the backend accepts as a transfer reason.
const int workingLocationTransferMaxReasonLength = 2000;

/// The request statuses. Unlike the offboarding requests the keys are
/// capitalised (`Draft`), and so is the `status` the list filters on.
const String workingLocationTransferDraft = 'Draft';
const String workingLocationTransferPending = 'Pending';
const String workingLocationTransferApproved = 'Approved';
const String workingLocationTransferRejected = 'Rejected';
const String workingLocationTransferCancelled = 'Cancelled';

/// The statuses `utils/?static=true` lists, used until (or when) a screen has no
/// utils answer of its own.
const Map<String, String> workingLocationTransferDefaultStatuses = {
  workingLocationTransferDraft: 'Draft',
  workingLocationTransferPending: 'Pending',
  workingLocationTransferApproved: 'Approved',
  workingLocationTransferRejected: 'Rejected',
  workingLocationTransferCancelled: 'Cancelled',
};

/// A status key's label; [labels] (the utils map) wins when it has the key.
String workingLocationTransferStatusLabel(
  String status, [
  Map<String, String>? labels,
]) {
  final fromUtils = labels?[status];
  if (fromUtils != null && fromUtils.isNotEmpty) return fromUtils;
  return workingLocationTransferDefaultStatuses[status] ??
      (status.isEmpty ? '—' : status);
}

// ── Locations and employees ─────────────────────────────────────────────────

/// A company location: one option of `utils/?location=true` and the
/// `current_location_details` / `transferred_location_details` of a record
/// (`{id, name, location_code}`).
class WorkingLocationTransferLocation {
  final int id;
  final String name;
  final String? code;

  const WorkingLocationTransferLocation({
    required this.id,
    required this.name,
    this.code,
  });

  factory WorkingLocationTransferLocation.fromJson(Map<String, dynamic> json) {
    return WorkingLocationTransferLocation(
      id: employeeInt(json['id']),
      name: json['name']?.toString() ?? '',
      code: employeeNullableString(json['location_code']),
    );
  }

  /// `"Head Office (HQ-01)"` — the web's label.
  String get label {
    final title = name.isEmpty ? 'Location #$id' : name;
    return code == null ? title : '$title ($code)';
  }
}

/// One employee of the HR lookup (`utils/?company_id=…&employee=true`).
class WorkingLocationTransferEmployeeOption {
  final String employeeId;
  final String firstName;
  final String middleName;
  final String lastName;
  final String departmentName;
  final String designationTitle;

  const WorkingLocationTransferEmployeeOption({
    required this.employeeId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.departmentName = '',
    this.designationTitle = '',
  });

  factory WorkingLocationTransferEmployeeOption.fromJson(
    Map<String, dynamic> json,
  ) {
    return WorkingLocationTransferEmployeeOption(
      employeeId: json['employee_id']?.toString() ?? '',
      firstName: json['employee_first_name']?.toString() ?? '',
      middleName: json['employee_middle_name']?.toString() ?? '',
      lastName: json['employee_last_name']?.toString() ?? '',
      departmentName: json['employee_department__name']?.toString() ?? '',
      designationTitle: json['employee_designation__title']?.toString() ?? '',
    );
  }

  String get fullName => [
    firstName,
    middleName,
    lastName,
  ].where((part) => part.trim().isNotEmpty).join(' ');

  /// `"Jane Doe (EMP-001)"`.
  String get label => fullName.isEmpty ? employeeId : '$fullName ($employeeId)';
}

/// `employee_details` / `initiated_by_details` of a row or the details response.
class WorkingLocationTransferEmployee {
  final String employeeId;
  final String fullName;
  final String status;
  final String department;
  final String designation;

  const WorkingLocationTransferEmployee({
    required this.employeeId,
    required this.fullName,
    required this.status,
    required this.department,
    required this.designation,
  });

  factory WorkingLocationTransferEmployee.fromJson(Map<String, dynamic> json) {
    return WorkingLocationTransferEmployee(
      employeeId: json['employee_id']?.toString() ?? '',
      fullName: json['employee_full_name']?.toString() ?? '',
      status: json['employee_status']?.toString() ?? '',
      department: json['employee_department_name']?.toString() ?? '',
      designation: json['employee_designation_name']?.toString() ?? '',
    );
  }

  /// "Name (ID)", or whichever of the two is known.
  String get displayName {
    if (fullName.isEmpty) return employeeId;
    return employeeId.isEmpty ? fullName : '$fullName ($employeeId)';
  }
}

WorkingLocationTransferLocation? _location(dynamic raw) =>
    raw is Map<String, dynamic>
    ? WorkingLocationTransferLocation.fromJson(raw)
    : null;

// ── Utils ───────────────────────────────────────────────────────────────────

/// Response of `utils/`. `static=true` fills [companies] and [statuses];
/// `company_id` + `location=true` fills [locations]; HR's `employee=true` fills
/// [employees].
class WorkingLocationTransferUtilsResponse {
  final List<EmployeeCompanyOption> companies;

  /// Request status key → label.
  final Map<String, String> statuses;
  final UtilsPaginatedList<WorkingLocationTransferLocation>? locations;
  final UtilsPaginatedList<WorkingLocationTransferEmployeeOption>? employees;

  const WorkingLocationTransferUtilsResponse({
    required this.companies,
    required this.statuses,
    this.locations,
    this.employees,
  });

  factory WorkingLocationTransferUtilsResponse.fromJson(
    Map<String, dynamic> json,
  ) {
    return WorkingLocationTransferUtilsResponse(
      companies: employeeCompanies(json['companies']),
      statuses: employeeLabelMap(json['status']),
      locations: json['locations'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['locations'],
              WorkingLocationTransferLocation.fromJson,
            )
          : null,
      employees: json['employees'] is Map<String, dynamic>
          ? UtilsPaginatedList.fromJson(
              json['employees'],
              WorkingLocationTransferEmployeeOption.fromJson,
            )
          : null,
    );
  }
}

// ── List ────────────────────────────────────────────────────────────────────

/// One row of `fetch/`.
class WorkingLocationTransferListItem {
  final int id;
  final WorkingLocationTransferEmployee employee;
  final WorkingLocationTransferEmployee initiatedBy;
  final WorkingLocationTransferLocation? currentLocation;
  final WorkingLocationTransferLocation? transferredLocation;
  final DateTime? transferDate;
  final String status;
  final String statusDisplay;
  final bool transferApplied;
  final DateTime? createdAt;
  final bool canEdit;

  const WorkingLocationTransferListItem({
    required this.id,
    required this.employee,
    required this.initiatedBy,
    required this.currentLocation,
    required this.transferredLocation,
    required this.transferDate,
    required this.status,
    required this.statusDisplay,
    required this.transferApplied,
    required this.createdAt,
    required this.canEdit,
  });

  factory WorkingLocationTransferListItem.fromJson(Map<String, dynamic> json) {
    return WorkingLocationTransferListItem(
      id: employeeInt(json['id']),
      employee: WorkingLocationTransferEmployee.fromJson(
        employeeMap(json['employee_details']),
      ),
      initiatedBy: WorkingLocationTransferEmployee.fromJson(
        employeeMap(json['initiated_by_details']),
      ),
      currentLocation: _location(json['current_location_details']),
      transferredLocation: _location(json['transferred_location_details']),
      transferDate: employeeDate(json['transfer_date']),
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      transferApplied: employeeBool(json['transfer_applied']),
      createdAt: employeeDate(json['created_at']),
      canEdit: employeeBool(json['can_edit']),
    );
  }

  /// Whether someone other than the employee filed it (HR, on their behalf).
  bool get filedByHr =>
      initiatedBy.employeeId.isNotEmpty &&
      initiatedBy.employeeId != employee.employeeId;
}

// ── Details ─────────────────────────────────────────────────────────────────

/// `{id}/details/` response; create, update and submit return the same shape.
class WorkingLocationTransferDetail {
  final int id;
  final WorkingLocationTransferEmployee employee;
  final WorkingLocationTransferEmployee initiatedBy;
  final WorkingLocationTransferLocation? currentLocation;
  final WorkingLocationTransferLocation? transferredLocation;
  final String reason;
  final DateTime? transferDate;
  final String status;
  final String statusDisplay;
  final bool transferApplied;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final HrmSignatoryDetails? signatoryDetails;
  final SignatoryHistory? signatoryHistory;
  final bool canEdit;
  final bool canCancel;
  final bool canSubmit;

  const WorkingLocationTransferDetail({
    required this.id,
    required this.employee,
    required this.initiatedBy,
    required this.currentLocation,
    required this.transferredLocation,
    required this.reason,
    required this.transferDate,
    required this.status,
    required this.statusDisplay,
    required this.transferApplied,
    required this.createdAt,
    required this.updatedAt,
    required this.signatoryDetails,
    required this.signatoryHistory,
    required this.canEdit,
    required this.canCancel,
    required this.canSubmit,
  });

  factory WorkingLocationTransferDetail.fromJson(Map<String, dynamic> json) {
    final signatories = json['signatory_details'];
    return WorkingLocationTransferDetail(
      id: employeeInt(json['id']),
      employee: WorkingLocationTransferEmployee.fromJson(
        employeeMap(json['employee_details']),
      ),
      initiatedBy: WorkingLocationTransferEmployee.fromJson(
        employeeMap(json['initiated_by_details']),
      ),
      currentLocation: _location(json['current_location_details']),
      transferredLocation: _location(json['transferred_location_details']),
      reason: json['reason']?.toString() ?? '',
      transferDate: employeeDate(json['transfer_date']),
      status: json['status']?.toString() ?? '',
      statusDisplay: json['status_display']?.toString() ?? '',
      transferApplied: employeeBool(json['transfer_applied']),
      createdAt: employeeDate(json['created_at']),
      updatedAt: employeeDate(json['updated_at']),
      signatoryDetails: signatories is Map<String, dynamic>
          ? HrmSignatoryDetails.fromJson(signatories)
          : null,
      signatoryHistory: SignatoryHistory.tryParse(json['signatory_history']),
      canEdit: employeeBool(json['can_edit']),
      canCancel: employeeBool(json['can_cancel']),
      canSubmit: employeeBool(json['can_submit']),
    );
  }

  bool get filedByHr =>
      initiatedBy.employeeId.isNotEmpty &&
      initiatedBy.employeeId != employee.employeeId;
}

// ── Form ────────────────────────────────────────────────────────────────────

/// What the create / edit form hands back: the caller does the API call.
///
/// [employeeId] is only set when HR files a transfer for an employee (the one
/// field the self-service payload leaves out, and one an edit never changes).
class WorkingLocationTransferFormData {
  final String? employeeId;
  final int transferredLocationId;
  final DateTime transferDate;
  final String reason;

  const WorkingLocationTransferFormData({
    this.employeeId,
    required this.transferredLocationId,
    required this.transferDate,
    required this.reason,
  });

  /// The JSON body. The current location, the status and the initiator are the
  /// server's to set, so none of them is sent.
  Map<String, dynamic> toJson({required bool isUpdate}) => {
    if (!isUpdate && employeeId != null && employeeId!.isNotEmpty)
      'employee': employeeId,
    'transferred_location': transferredLocationId,
    'transfer_date': employeeApiDate(transferDate),
    'reason': reason,
  };
}
