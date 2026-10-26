import 'package:file_picker/file_picker.dart';

import '../../models/employee/add_employee_models.dart';
import '../../models/employee/employee_common_models.dart';
import '../../models/utils_paginated_list_model.dart';
import '../../utils/api_endpoints.dart';
import 'employee_repository_base.dart';

/// HTTP client for the Add Employee form (`/api/employee/employee/…`, HRM
/// backend): the id generator, the lookups each step lists from, and the one
/// call that creates the employee with everything in it.
class EmployeeFormRepository extends EmployeeRepositoryBase {
  EmployeeFormRepository({required super.apiService, super.backend});

  /// `auto-generate-id/` — the next employee id for the company's id settings,
  /// from the location (and department, when it is part of the pattern).
  Future<String> fetchNextEmployeeId({
    required int companyId,
    required int locationId,
    int? departmentId,
  }) async {
    final json = await getJson(
      ApiEndpoints.employeeAutoGenerateId,
      queryParams: {
        'company_id': companyId,
        'location_id': locationId,
        if (departmentId != null) 'department_id': departmentId,
      },
      failureMessage: 'Failed to generate the employee ID',
    );
    return employeeString(json['employee_id']);
  }

  /// `salary-structure/utils/?company_id=…&salary_structure=true` — one page of
  /// the company's active salary structures.
  Future<UtilsPaginatedList<EmployeeSalaryStructureOption>>
  fetchSalaryStructures({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final json = await getJson(
      ApiEndpoints.employeeSalaryStructureUtils,
      queryParams: {
        ...?pageParams,
        'company_id': companyId,
        'salary_structure': true,
        if (search != null && search.isNotEmpty)
          'salary_structure_search': search,
      },
      failureMessage: 'Failed to fetch salary structures',
    );
    return UtilsPaginatedList.fromJson(
      json['salary_structure'],
      EmployeeSalaryStructureOption.fromJson,
    );
  }

  /// `workshifts/get-workshifts/` — every work shift of the user's companies; the
  /// form narrows them to the employee's company, location and department.
  Future<List<EmployeeWorkShiftOption>> fetchWorkShifts() async {
    final raw = await getList(
      ApiEndpoints.attendanceWorkshiftsForAssignment,
      failureMessage: 'Failed to fetch work shifts',
    );
    return raw
        .whereType<Map<String, dynamic>>()
        .map(EmployeeWorkShiftOption.fromJson)
        .toList(growable: false);
  }

  /// The choice lists of the form. Each comes from its own `utils/?static=true`;
  /// one that fails keeps the built-in list, so the form never waits on them.
  Future<AddEmployeeChoices> fetchChoices() async {
    Future<Map<String, dynamic>> staticUtils(String endpoint) async {
      try {
        return await getJson(
          endpoint,
          queryParams: const {'static': true},
          failureMessage: 'Failed to fetch choices',
        );
      } catch (_) {
        return const {};
      }
    }

    final results = await Future.wait([
      staticUtils(ApiEndpoints.employeePersonalUtils),
      staticUtils(ApiEndpoints.employeeEducationalUtils),
      staticUtils(ApiEndpoints.employeeNationalityUtils),
      staticUtils(ApiEndpoints.employeeBankUtils),
      staticUtils(ApiEndpoints.employeeEmergencyContactUtils),
    ]);
    final personal = results[0];
    return AddEmployeeChoices.defaults.copyWith(
      genders: employeeLabelMap(personal['gender_choice_list']),
      maritalStatuses: employeeLabelMap(personal['marital_choice']),
      religions: employeeLabelMap(personal['religion_choice']),
      bloodGroups: employeeLabelMap(personal['blood_group_choice']),
      qualifications: employeeLabelMap(
        results[1]['educational_qualification_choice'],
      ),
      nationalities: employeeLabelMap(results[2]['nationality_choice']),
      accountTypes: employeeLabelMap(results[3]['account_type_choice']),
      relationships: employeeLabelMap(
        results[4]['emergency_contact_relationship_choice'],
      ),
    );
  }

  /// `create-employee/` — creates the employee with every section in one
  /// transaction (all or nothing) and returns the new employee id.
  Future<String> createEmployee(
    Map<String, String> fields,
    Map<String, PlatformFile> files,
  ) async {
    final json = await postMultipart(
      ApiEndpoints.employeeCreate,
      fields: fields,
      files: files,
      failureMessage: 'Failed to create employee',
    );
    final created = employeeString(json['employee_id']);
    return created.isEmpty ? (fields['employee_id'] ?? '') : created;
  }

  /// `emergency-contact-information/create/` — files one more emergency contact
  /// for an employee that already exists.
  Future<void> createEmergencyContact(Map<String, String> fields) async {
    await postJson(
      ApiEndpoints.employeeEmergencyContactCreate,
      data: fields,
      failureMessage: 'Failed to add the emergency contact',
    );
  }
}
