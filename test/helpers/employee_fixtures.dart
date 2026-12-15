import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/employee/add_employee_models.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_common_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/models/employee/employee_export_models.dart';
import 'package:nexora/models/employee/employee_list_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/employeeRepositories/employee_bulk_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_details_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_form_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_repository.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException employeeError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

// ── Files ────────────────────────────────────────────────────────────────────

/// A picked file that exists only in memory (a `.pdf` name keeps the document
/// tile from trying to draw it as an image).
base class TestEmployeeFile extends PlatformFile {
  TestEmployeeFile(this.name, {this.size = 2048});

  @override
  final String name;
  final int size;

  @override
  Uri get uri => Uri.parse('file:///tmp/$name');

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => size;

  @override
  Future<int?> length() async => size;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(size);

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(Uint8List(size));
}

// ── JSON, in the shapes the serializers send ─────────────────────────────────

Map<String, dynamic> employeeRowJson({
  String id = 'EMP-001',
  String name = 'Jane Doe',
  String status = 'Active',
  String department = 'Kitchen',
  String designation = 'Cook',
  String location = 'Head Office',
  String? phone = '01711111111',
  String joined = '2024-03-01',
  String? photo,
}) => {
  'employee_id': id,
  'employee_full_name': name,
  'employee_photo_url': photo,
  'employee_contact_number': phone,
  'employee_department_name': department,
  'employee_designation_name': designation,
  'employee_working_location_name': location,
  'employee_status': status,
  'employee_joining_date': joined,
};

EmployeeListItem employeeItem({
  String id = 'EMP-001',
  String name = 'Jane Doe',
  String status = 'Active',
  String department = 'Kitchen',
  String designation = 'Cook',
  String location = 'Head Office',
  String? phone = '01711111111',
  String joined = '2024-03-01',
}) => EmployeeListItem.fromJson(
  employeeRowJson(
    id: id,
    name: name,
    status: status,
    department: department,
    designation: designation,
    location: location,
    phone: phone,
    joined: joined,
  ),
);

final List<EmployeeListItem> defaultEmployees = [
  employeeItem(),
  employeeItem(
    id: 'EMP-002',
    name: 'John Smith',
    designation: 'Manager',
    department: 'HR',
    joined: '2023-01-15',
  ),
  employeeItem(
    id: 'EMP-003',
    name: 'Mary Major',
    status: 'Resigned',
    designation: 'Cleaner',
    phone: null,
  ),
];

Map<String, dynamic> employeeDetailJson({
  String id = 'EMP-001',
  String name = 'Jane Doe',
  String status = 'Active',
  List<Map<String, dynamic>>? contacts,
  String? resignedDate,
}) => {
  'employee_id': id,
  'employee_full_name': name,
  'employee_first_name': name.split(' ').first,
  'employee_last_name': name.split(' ').last,
  'employee_status': status,
  'employee_company': 7,
  'employee_department': 1,
  'employee_designation': 1,
  'employee_appointment_location': 1,
  'employee_working_location': 2,
  'employee_salary_location': 1,
  'employee_company_name': 'Acme Ltd',
  'employee_department_name': 'Kitchen',
  'employee_designation_name': 'Cook',
  'employee_appointment_location_name': 'Head Office',
  'employee_working_location_name': 'Factory',
  'employee_salary_location_name': 'Head Office',
  'employee_contact_number': '01711111111',
  'employee_email': 'jane@acme.test',
  'employee_hiring_date': '2024-02-01',
  'employee_joining_date': '2024-03-01',
  'employee_resigned_date': resignedDate,
  'employee_emergency_contacts':
      contacts ??
      [
        {
          'id': 1,
          'employee_emergency_contact_name': 'Rahim Doe',
          'employee_emergency_contact_relationship': 'Father',
          'employee_emergency_contact_no': '01822222222',
        },
      ],
};

EmployeeDetail employeeDetail({
  String id = 'EMP-001',
  String name = 'Jane Doe',
  String status = 'Active',
  List<Map<String, dynamic>>? contacts,
  String? resignedDate,
}) => EmployeeDetail.fromJson(
  employeeDetailJson(
    id: id,
    name: name,
    status: status,
    contacts: contacts,
    resignedDate: resignedDate,
  ),
);

const List<EmployeeLocationOption> defaultLocations = [
  EmployeeLocationOption(id: 1, name: 'Head Office', code: 'HO'),
  EmployeeLocationOption(id: 2, name: 'Factory', code: 'FAC'),
  EmployeeLocationOption(id: 3, name: 'Depot', code: 'DEP'),
];

const List<EmployeeDepartmentOption> defaultDepartments = [
  EmployeeDepartmentOption(id: 1, name: 'Kitchen', code: 'KIT'),
  EmployeeDepartmentOption(id: 2, name: 'HR', code: 'HR'),
];

const List<EmployeeDesignationOption> defaultDesignations = [
  EmployeeDesignationOption(id: 1, title: 'Cook', code: 'CK'),
  EmployeeDesignationOption(id: 2, title: 'Manager', code: 'MGR'),
];

const List<EmployeeSalaryStructureOption> defaultStructures = [
  EmployeeSalaryStructureOption(
    id: 11,
    name: 'Grade A',
    baseSalaryText: '25000.00',
  ),
  EmployeeSalaryStructureOption(
    id: 12,
    name: 'Hourly Crew',
    hourlyRateText: '150.00',
  ),
];

const List<EmployeeWorkShiftOption> defaultShifts = [
  EmployeeWorkShiftOption(
    id: 21,
    name: 'Day Shift',
    startTime: '09:00',
    endTime: '17:00',
  ),
  EmployeeWorkShiftOption(
    id: 22,
    name: 'Night Crew',
    startTime: '22:00',
    endTime: '06:00',
    isNightShift: true,
    companyIds: [7],
  ),
];

const EmployeeExportOptions defaultExportOptions = EmployeeExportOptions(
  reportTypes: {
    'employee_summary': 'Employee Summary',
    'employee_custom': 'Custom Report',
  },
  customColumns: EmployeeCustomColumnOptions(
    maxColumns: 2,
    fixedColumns: ['Employee ID', 'Full Name'],
    groups: [
      EmployeeCustomColumnGroup(
        key: 'employee_bank_information',
        label: 'Employee Bank Information',
        columns: [
          EmployeeCustomColumn(
            key: 'employee_bank_information.bank_name',
            label: 'Bank Name',
          ),
          EmployeeCustomColumn(
            key: 'employee_bank_information.account_number',
            label: 'Account Number',
          ),
          EmployeeCustomColumn(
            key: 'employee_bank_information.branch_name',
            label: 'Branch Name',
          ),
        ],
      ),
    ],
  ),
);

AuditHistoryByIdResponse<EmployeeHistoryByIdData> _emptyHistory(String id) =>
    AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'EmployeeBasicInformation',
        'record_id': id,
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: EmployeeHistoryByIdData.fromJson,
    );

// ── Bulk ─────────────────────────────────────────────────────────────────────

EmployeeBulkJob bulkJob({
  String id = 'job-1',
  String status = 'QUEUED',
  String? statusDisplay,
  String message = '',
  int progress = 0,
  int total = 0,
  int valid = 0,
  int invalid = 0,
  int committed = 0,
  int skipped = 0,
  int failed = 0,
  bool strict = false,
  bool stale = false,
  String? filename,
  String? createdBy,
  String createdAt = '2026-10-20T09:30:00',
  bool? hasErrorReport,
}) => EmployeeBulkJob.fromJson({
  'id': id,
  'status': status,
  'status_display': statusDisplay ?? status,
  'status_message': message,
  'progress_percent': progress,
  'total_rows': total,
  'valid_rows': valid,
  'invalid_rows': invalid,
  'committed_rows': committed,
  'skipped_rows': skipped,
  'failed_rows': failed,
  'strict_mode': strict,
  'is_stale': stale,
  'created_at': createdAt,
  'original_filename': ?filename,
  'created_by_name': ?createdBy,
  'has_error_report': ?hasErrorReport,
});

EmployeeBulkRow bulkRow({
  int id = 1,
  int rowNumber = 2,
  String? key = 'EMP-010',
  List<String> errors = const ['Department not found'],
  String? commitError,
}) => EmployeeBulkRow.fromJson({
  'id': id,
  'row_number': rowNumber,
  'document_key': key,
  'is_valid': errors.isEmpty,
  'errors_list': errors,
  'commit_error': commitError,
});

// ── Fakes ────────────────────────────────────────────────────────────────────

/// A lookup page the way `employee-basic-utils/` answers: [lookupPageSize] to a
/// page, with the next page's query in `next`.
UtilsPaginatedList<T> _lookupPage<T>(
  List<T> all,
  String pageKey,
  Map<String, dynamic>? pageParams,
  String search,
  String Function(T) label,
  int pageSize,
) {
  final matches = all
      .where((o) => label(o).toLowerCase().contains(search.toLowerCase()))
      .toList();
  final page = int.tryParse('${pageParams?[pageKey] ?? 1}') ?? 1;
  final start = (page - 1) * pageSize;
  final slice = matches.skip(start).take(pageSize).toList();
  final hasNext = start + pageSize < matches.length;
  return UtilsPaginatedList(
    count: matches.length,
    next: hasNext ? 'https://api.test/utils/?$pageKey=${page + 1}' : null,
    results: slice,
  );
}

class FakeEmployeeRepository extends Fake implements EmployeeRepository {
  EmployeeListUtils utils = const EmployeeListUtils(
    companies: [
      EmployeeCompanyOption(id: 7, name: 'Acme Ltd'),
      EmployeeCompanyOption(id: 8, name: 'Beta Corp'),
    ],
    statuses: employeeDefaultStatuses,
  );
  List<EmployeeListItem> employees = defaultEmployees;
  List<EmployeeLocationOption> locations = defaultLocations;
  List<EmployeeDepartmentOption> departments = defaultDepartments;
  List<EmployeeDesignationOption> designations = defaultDesignations;
  EmployeeExportOptions exportOptions = defaultExportOptions;
  EmployeeDetail? detail;

  /// How many options a lookup answers with at a time.
  int lookupPageSize = 20;

  ApiException? utilsError;
  ApiException? listError;

  /// Fails the next list call only; the one after succeeds.
  ApiException? nextListError;
  ApiException? detailError;
  ApiException? deleteError;
  ApiException? exportError;

  final List<Map<String, dynamic>> listQueries = [];
  final List<Map<String, dynamic>> locationQueries = [];
  final List<Map<String, dynamic>> departmentQueries = [];
  final List<Map<String, dynamic>> designationQueries = [];
  final List<String> detailRequests = [];
  final List<String> deleted = [];
  final List<String> historyRequests = [];
  final List<int> exportOptionRequests = [];
  final List<EmployeeExportRequest> exports = [];

  @override
  Future<EmployeeListUtils> fetchStaticUtils() async {
    if (utilsError != null) throw utilsError!;
    return utils;
  }

  @override
  Future<UtilsPaginatedList<EmployeeLocationOption>> fetchLocations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    locationQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _lookupPage(
      locations,
      'location_page',
      pageParams,
      search ?? '',
      (o) => o.name,
      lookupPageSize,
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeDepartmentOption>> fetchDepartments({
    required int companyId,
    List<int> locationIds = const [],
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    departmentQueries.add({
      'company_id': companyId,
      'location_ids': locationIds,
      'search': search,
      'page_params': pageParams,
    });
    return _lookupPage(
      departments,
      'department_page',
      pageParams,
      search ?? '',
      (o) => o.name,
      lookupPageSize,
    );
  }

  @override
  Future<UtilsPaginatedList<EmployeeDesignationOption>> fetchDesignations({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    designationQueries.add({
      'company_id': companyId,
      'search': search,
      'page_params': pageParams,
    });
    return _lookupPage(
      designations,
      'designation_page',
      pageParams,
      search ?? '',
      (o) => o.title,
      lookupPageSize,
    );
  }

  @override
  Future<EmployeeExportOptions> fetchExportOptions({
    required int companyId,
  }) async {
    exportOptionRequests.add(companyId);
    return exportOptions;
  }

  @override
  Future<EmployeePage<EmployeeListItem>> fetchEmployees({
    required int companyId,
    int? locationId,
    int? departmentId,
    int? designationId,
    String? status,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'department_id': departmentId,
      'designation_id': designationId,
      'status': status,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final once = nextListError;
    if (once != null) {
      nextListError = null;
      throw once;
    }
    if (listError != null) throw listError!;
    final needle = (search ?? '').toLowerCase();
    final rows = employees
        .where(
          (e) =>
              (status == null || e.status == status) &&
              (needle.isEmpty ||
                  e.fullName.toLowerCase().contains(needle) ||
                  e.employeeId.toLowerCase().contains(needle)),
        )
        .toList();
    final totalPages = math.max(1, (rows.length / pageSize).ceil());
    final current = (page ?? 1).clamp(1, totalPages);
    return EmployeePage(
      results: rows.skip((current - 1) * pageSize).take(pageSize).toList(),
      page: EmployeePageInfo(
        count: rows.length,
        totalPages: totalPages,
        currentPage: current,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<EmployeeDetail> fetchDetail(String employeeId) async {
    detailRequests.add(employeeId);
    if (detailError != null) throw detailError!;
    return detail ?? employeeDetail(id: employeeId);
  }

  @override
  Future<void> deleteEmployee(String employeeId) async {
    if (deleteError != null) throw deleteError!;
    deleted.add(employeeId);
    employees = employees.where((e) => e.employeeId != employeeId).toList();
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistoryById(
    String employeeId,
  ) async {
    historyRequests.add(employeeId);
    return _emptyHistory(employeeId);
  }

  @override
  Future<DownloadResult> exportReport(EmployeeExportRequest request) async {
    if (exportError != null) throw exportError!;
    exports.add(request);
    return DownloadResult(
      fileName: request.fileName(DateTime(2026, 10, 26)),
      savedPath: null,
    );
  }
}

/// What the create call was handed.
class CreatedEmployee {
  final Map<String, String> fields;
  final Map<String, PlatformFile> files;

  const CreatedEmployee(this.fields, this.files);
}

class FakeEmployeeFormRepository extends Fake
    implements EmployeeFormRepository {
  String nextId = 'TCL-0001';
  List<EmployeeSalaryStructureOption> structures = defaultStructures;
  List<EmployeeWorkShiftOption> shifts = defaultShifts;
  AddEmployeeChoices choices = AddEmployeeChoices.defaults;
  ApiException? idError;
  ApiException? createError;
  ApiException? shiftsError;

  /// Emergency contacts that are refused, by name.
  final Map<String, ApiException> contactErrors = {};

  final List<Map<String, dynamic>> idQueries = [];
  final List<Map<String, dynamic>> structureQueries = [];
  final List<CreatedEmployee> created = [];
  final List<Map<String, String>> contacts = [];

  @override
  Future<String> fetchNextEmployeeId({
    required int companyId,
    required int locationId,
    int? departmentId,
  }) async {
    idQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'department_id': departmentId,
    });
    if (idError != null) throw idError!;
    return nextId;
  }

  @override
  Future<UtilsPaginatedList<EmployeeSalaryStructureOption>>
  fetchSalaryStructures({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    structureQueries.add({'company_id': companyId, 'search': search});
    return _lookupPage(
      structures,
      'salary_structure_page',
      pageParams,
      search ?? '',
      (o) => o.name,
      20,
    );
  }

  @override
  Future<List<EmployeeWorkShiftOption>> fetchWorkShifts() async {
    if (shiftsError != null) throw shiftsError!;
    return shifts;
  }

  @override
  Future<AddEmployeeChoices> fetchChoices() async => choices;

  @override
  Future<String> createEmployee(
    Map<String, String> fields,
    Map<String, PlatformFile> files,
  ) async {
    if (createError != null) throw createError!;
    created.add(CreatedEmployee(fields, files));
    return fields['employee_id'] ?? '';
  }

  @override
  Future<void> createEmergencyContact(Map<String, String> fields) async {
    final failure = contactErrors[fields['employee_emergency_contact_name']];
    if (failure != null) throw failure;
    contacts.add(fields);
  }
}

class FakeEmployeeBulkRepository extends Fake
    implements EmployeeBulkRepository {
  List<EmployeeBulkSpec> specs = const [
    EmployeeBulkSpec(
      key: 'employee_create',
      label: 'Employees',
      instructions: [
        'Fill in one row per employee.',
        'Do not change the column headings.',
      ],
    ),
  ];
  EmployeeBulkJob uploadResult = bulkJob();

  /// What successive `status/` polls answer; the last one repeats.
  List<EmployeeBulkJob> statuses = [];
  EmployeeBulkJob commitResult = bulkJob(status: 'COMMITTING');
  EmployeeBulkJob cancelResult = bulkJob(status: 'CANCELLED');
  List<EmployeeBulkRow> rows = [];
  List<EmployeeBulkJob> history = [];

  ApiException? optionsError;
  ApiException? uploadError;
  ApiException? commitError;
  ApiException? statusError;

  final List<int> optionRequests = [];
  final List<({String? specKey, bool strict, String fileName})> uploads = [];
  final List<({String jobId, bool skipInvalid})> commits = [];
  final List<String> cancelled = [];
  final List<String> rowRequests = [];
  final List<Map<String, int>> historyRequests = [];
  int templateDownloads = 0;
  final List<EmployeeBulkFormat> templateFormats = [];
  final List<EmployeeBulkFormat> uploadFormats = [];
  final List<Map<String, String>> templateParams = [];
  final List<Map<String, String>> uploadParams = [];
  final List<String> errorReports = [];
  int statusCalls = 0;

  @override
  Future<List<EmployeeBulkSpec>> fetchOptions({required int companyId}) async {
    optionRequests.add(companyId);
    if (optionsError != null) throw optionsError!;
    return specs;
  }

  @override
  Future<DownloadResult> downloadTemplate({
    required int companyId,
    String? specKey,
    EmployeeBulkFormat format = EmployeeBulkFormat.xlsx,
    Map<String, String> params = const {},
  }) async {
    templateDownloads++;
    templateFormats.add(format);
    templateParams.add(params);
    return const DownloadResult(
      fileName: 'employee_bulk_upload_template.xlsx',
      savedPath: null,
    );
  }

  @override
  Future<EmployeeBulkJob> upload({
    required int companyId,
    required PlatformFile file,
    String? specKey,
    bool strictMode = false,
    EmployeeBulkFormat format = EmployeeBulkFormat.xlsx,
    Map<String, String> params = const {},
  }) async {
    if (uploadError != null) throw uploadError!;
    uploadParams.add(params);
    uploads.add((specKey: specKey, strict: strictMode, fileName: file.name));
    uploadFormats.add(format);
    return uploadResult;
  }

  @override
  Future<EmployeeBulkJob> fetchStatus(String jobId) async {
    statusCalls++;
    if (statusError != null) throw statusError!;
    if (statuses.isEmpty) return uploadResult;
    final index = math.min(statusCalls - 1, statuses.length - 1);
    return statuses[index];
  }

  @override
  Future<EmployeeBulkPage<EmployeeBulkRow>> fetchRows(
    String jobId, {
    String state = 'invalid',
    int page = 1,
    int pageSize = 25,
    String? search,
  }) async {
    rowRequests.add('$jobId:$state:$page');
    final totalPages = math.max(1, (rows.length / pageSize).ceil());
    return EmployeeBulkPage(
      items: rows.skip((page - 1) * pageSize).take(pageSize).toList(),
      currentPage: page,
      totalPages: totalPages,
      totalCount: rows.length,
    );
  }

  @override
  Future<EmployeeBulkJob> commit(
    String jobId, {
    bool skipInvalid = true,
  }) async {
    if (commitError != null) throw commitError!;
    commits.add((jobId: jobId, skipInvalid: skipInvalid));
    return commitResult;
  }

  @override
  Future<EmployeeBulkJob> cancel(String jobId) async {
    cancelled.add(jobId);
    return cancelResult;
  }

  @override
  Future<DownloadResult> downloadErrorReport(String jobId) async {
    errorReports.add(jobId);
    return const DownloadResult(
      fileName: 'employee_bulk_upload_errors.xlsx',
      savedPath: null,
    );
  }

  @override
  Future<EmployeeBulkPage<EmployeeBulkJob>> fetchHistory({
    required int companyId,
    int page = 1,
    int pageSize = 10,
  }) async {
    historyRequests.add({'company_id': companyId, 'page': page});
    final totalPages = math.max(1, (history.length / pageSize).ceil());
    return EmployeeBulkPage(
      items: history.skip((page - 1) * pageSize).take(pageSize).toList(),
      currentPage: page,
      totalPages: totalPages,
      totalCount: history.length,
    );
  }
}

// ── A form that is ready to create ───────────────────────────────────────────

/// Fills every required step of [d] with valid values (the optional ones stay
/// empty), the way a finished form looks.
void fillValidEmployee(AddEmployeeDraft d) {
  d
    ..employeeId = 'TCL-0001'
    ..firstName = 'Rahim'
    ..lastName = 'Uddin'
    ..companyId = 7
    ..appointmentLocationId = 1
    ..workingLocationId = 2
    ..departmentId = 1
    ..designationId = 1
    ..hiringDate = DateTime(2026, 1, 1)
    ..joiningDate = DateTime(2026, 2, 1)
    ..gender = 'male'
    ..fathersName = 'Karim Uddin'
    ..mothersName = 'Amina Begum'
    ..maritalStatus = 'Single'
    ..dateOfBirth = DateTime(1995, 5, 20)
    ..personalContact = '01712345678'
    ..personalEmail = 'rahim@example.com'
    ..presentAddress = 'House 1, Road 2, Dhaka'
    ..permanentAddress = 'Village, Comilla'
    ..degree = 'Bachelor'
    ..institution = 'Dhaka University'
    ..nationality = 'Bangladeshi'
    ..nationalId = '1234567890'
    ..salaryStructureId = 11
    ..effectiveFrom = DateTime(2026, 2, 1)
    ..workShiftId = 21;
  d.emergencyContacts.first
    ..name = 'Karim Uddin'
    ..relationship = 'Father'
    ..number = '01898765432';
}

// ── Employee details ─────────────────────────────────────────────────────────

/// The records the details fake answers with, by subsection. Experience, bank,
/// medical history and the police case are left out: the employee has none.
Map<EmployeeSubsection, Map<String, dynamic>?> defaultEmployeeRecords() => {
  EmployeeSubsection.personal: {
    'employee_gender': 'female',
    'employee_gender_display': 'Female',
    'employee_fathers_name': 'Rahim Doe',
    'employee_mothers_name': 'Amina Doe',
    'employee_marital_status': 'Single',
    'employee_marital_status_display': 'Single',
    'employee_blood_group': 'A+',
    'employee_religion': 'Islam',
    'employee_date_of_birth': '1995-05-20',
    'employee_age': 31,
  },
  EmployeeSubsection.contact: {
    'employee_personal_contact_no': '01711111111',
    'employee_personal_email': 'jane@home.test',
    'employee_present_address': 'House 1, Dhaka',
    'employee_permanent_address': 'Village, Comilla',
  },
  EmployeeSubsection.education: {
    'employee_highest_achieved_degree': 'Bachelor',
    'employee_highest_achieving_institution_name': 'Dhaka University',
    'employee_ssc_certificate_url': 'https://files.test/ssc.pdf',
  },
  EmployeeSubsection.nationality: {
    'employee_nationality': 'Bangladeshi',
    'employee_national_id': '1234567890',
    'employee_national_id_scanned_copy_url': 'https://files.test/nid.pdf',
  },
  EmployeeSubsection.salary: {
    'id': 5,
    'salary_structure': 11,
    'salary_structure_details': {
      'structure_name': 'Grade A',
      'company_name': 'Acme Ltd',
      'salary_grade': 'G1',
      'base_salary': '25000.00',
    },
    'salary_type': 'MONTHLY_SALARY',
    'base_salary': '25000.00',
    'effective_from': '2026-02-01',
    'is_active': true,
  },
  EmployeeSubsection.schedule: {
    'id': 9,
    'workshift': 21,
    'workshift_details': {
      'name': 'Day Shift',
      'start_time': '09:00:00',
      'end_time': '17:00:00',
      'break_duration_minutes': 60,
      'grace_period_minutes': 10,
    },
    'effective_from': '2026-02-01',
    'is_current': true,
  },
};

Map<String, dynamic> emergencyContactJson({
  int id = 1,
  String name = 'Rahim Doe',
  String relationship = 'Father',
  String number = '01822222222',
  String? address,
}) => {
  'id': id,
  'employee_emergency_contact_name': name,
  'employee_emergency_contact_relationship': relationship,
  'employee_emergency_contact_no': number,
  'employee_emergency_contact_address': address,
};

Map<String, dynamic> statusChangeJson({
  int id = 1,
  String? oldStatus = 'Active',
  String newStatus = 'Resigned',
  String effective = '2026-09-30',
}) => {
  'id': id,
  'old_status': oldStatus,
  'new_status': newStatus,
  'new_status_date': effective,
  'changed_by_display': 'Admin User',
  'changed_at': '2026-09-29T10:00:00Z',
};

/// What a write to [EmployeeDetailsRepository] was handed.
class EmployeeWrite {
  final String kind;
  final EmployeeSubsection? subsection;
  final String? id;
  final Map<String, Object?> fields;
  final Map<String, PlatformFile> files;

  const EmployeeWrite(
    this.kind,
    this.subsection,
    this.id,
    this.fields,
    this.files,
  );
}

class FakeEmployeeDetailsRepository extends Fake
    implements EmployeeDetailsRepository {
  Map<String, dynamic> detailJson = employeeDetailJson();
  Map<EmployeeSubsection, Map<String, dynamic>?> records =
      defaultEmployeeRecords();
  List<Map<String, dynamic>> emergency = [emergencyContactJson()];
  List<Map<String, dynamic>> statusChanges = [statusChangeJson()];

  ApiException? detailError;
  ApiException? deleteError;
  ApiException? writeError;
  ApiException? exportError;

  /// Reads of a subsection that are refused (not as a missing record).
  final Map<EmployeeSubsection, ApiException> recordErrors = {};

  final List<String> detailRequests = [];
  final List<String> recordRequests = [];
  final List<String> historyRequests = [];
  final List<String> deleted = [];
  final List<EmployeeWrite> writes = [];
  final List<({int companyId, String employeeId, Map<String, String> query})>
  exports = [];

  @override
  Future<EmployeeDetail> fetchEmployee(String employeeId) async {
    detailRequests.add(employeeId);
    if (detailError != null) throw detailError!;
    return EmployeeDetail.fromJson(detailJson);
  }

  @override
  Future<Map<String, dynamic>?> fetchRecord(
    EmployeeSubsection subsection,
    String employeeId,
  ) async {
    recordRequests.add('${subsection.name}:$employeeId');
    final failure = recordErrors[subsection];
    if (failure != null) throw failure;
    return records[subsection];
  }

  @override
  Future<List<EmployeeEmergencyContact>> fetchEmergencyContacts(
    String employeeId,
  ) async {
    recordRequests.add('emergency:$employeeId');
    final failure = recordErrors[EmployeeSubsection.emergency];
    if (failure != null) throw failure;
    return emergency.map(EmployeeEmergencyContact.fromJson).toList();
  }

  @override
  Future<EmployeePage<EmployeeStatusChange>> fetchStatusChanges(
    String employeeId, {
    int? page,
    int pageSize = 10,
  }) async {
    final totalPages = math.max(1, (statusChanges.length / pageSize).ceil());
    final current = (page ?? 1).clamp(1, totalPages);
    return EmployeePage(
      results: statusChanges
          .skip((current - 1) * pageSize)
          .take(pageSize)
          .map(EmployeeStatusChange.fromJson)
          .toList(),
      page: EmployeePageInfo(
        count: statusChanges.length,
        totalPages: totalPages,
        currentPage: current,
        pageSize: pageSize,
      ),
    );
  }

  @override
  Future<AuditHistoryByIdResponse<EmployeeHistoryByIdData>> fetchHistory(
    EmployeeSubsection subsection,
    String recordId,
  ) async {
    historyRequests.add('${subsection.name}:$recordId');
    return _emptyHistory(recordId);
  }

  @override
  Future<void> deleteEmployee(String employeeId) async {
    if (deleteError != null) throw deleteError!;
    deleted.add(employeeId);
  }

  @override
  Future<void> updateEmployee(
    String employeeId,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) async {
    if (writeError != null) throw writeError!;
    writes.add(EmployeeWrite('update', null, employeeId, fields, files));
    detailJson = {...detailJson, ..._present(fields)};
    detailJson['employee_full_name'] = [
      detailJson['employee_first_name'],
      detailJson['employee_middle_name'],
      detailJson['employee_last_name'],
    ].where((part) => part != null && '$part'.isNotEmpty).join(' ');
  }

  @override
  Future<void> updateRecord(
    EmployeeSubsection subsection,
    String id,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) async {
    if (writeError != null) throw writeError!;
    writes.add(EmployeeWrite('update', subsection, id, fields, files));
    if (subsection == EmployeeSubsection.emergency) {
      emergency = [
        for (final contact in emergency)
          '${contact['id']}' == id
              ? {...contact, ..._present(fields)}
              : contact,
      ];
    } else {
      records[subsection] = {...?records[subsection], ..._present(fields)};
    }
  }

  @override
  Future<void> createRecord(
    EmployeeSubsection subsection,
    Map<String, Object?> fields, {
    Map<String, PlatformFile> files = const {},
  }) async {
    if (writeError != null) throw writeError!;
    writes.add(EmployeeWrite('create', subsection, null, fields, files));
    if (subsection == EmployeeSubsection.emergency) {
      emergency = [
        ...emergency,
        {'id': 100 + emergency.length, ..._present(fields)},
      ];
    } else {
      records[subsection] = {'id': 50, ..._present(fields)};
    }
  }

  @override
  Future<void> deleteSection(EmployeeSubsection subsection, String id) async {
    if (writeError != null) throw writeError!;
    writes.add(EmployeeWrite('delete', subsection, id, const {}, const {}));
    if (subsection == EmployeeSubsection.emergency) {
      emergency = emergency.where((c) => '${c['id']}' != id).toList();
    } else {
      records[subsection] = null;
    }
  }

  @override
  Future<DownloadResult> exportPayroll({
    required String employeeId,
    required int companyId,
    required EmployeePayrollExportRequest request,
  }) async {
    if (exportError != null) throw exportError!;
    exports.add((
      companyId: companyId,
      employeeId: employeeId,
      query: request.toQuery(companyId: companyId, employeeId: employeeId),
    ));
    return DownloadResult(
      fileName: request.fileName(employeeId),
      savedPath: null,
    );
  }

  Map<String, Object?> _present(Map<String, Object?> fields) => {
    for (final entry in fields.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}
