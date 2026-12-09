import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_details_models.dart';
import 'package:nexora/models/employee/working_location_transfer_models.dart';
import 'package:nexora/repositories/employeeRepositories/employee_bulk_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_details_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_form_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_hierarchy_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_pay_item_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_salary_structure_repository.dart';
import 'package:nexora/repositories/employeeRepositories/working_location_transfer_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

/// The job-based bulk upload, run for every feature that has one: each must
/// talk to its own endpoint family.
void _bulk<R extends EmployeeBulkRepository>(
  String name,
  R Function(ApiService) create,
  EmployeeBulkEndpoints endpoints,
) {
  group(name, () {
    testRepository<R>(create, [
      ApiCase(
        'fetchOptions',
        (r) => r.fetchOptions(companyId: 3),
        method: 'GET',
        path: endpoints.options,
        query: {'company_id': '3'},
        ok: {'data': <dynamic>[]},
      ),
      ApiCase(
        'upload',
        (r) => r.upload(
          companyId: 3,
          file: tempUpload('rows.xlsx'),
          specKey: 'default',
          strictMode: true,
        ),
        method: 'POST',
        path: endpoints.upload(EmployeeBulkFormat.xlsx),
        body: allOf(contains('rows.xlsx'), contains('strict_mode')),
        ok: {'data': <String, dynamic>{}},
      ),
      ApiCase(
        'fetchStatus',
        (r) => r.fetchStatus('0f8fad5b-d9cb-469f-a165-70867728950e'),
        method: 'GET',
        path: endpoints.status('0f8fad5b-d9cb-469f-a165-70867728950e'),
        ok: {'data': <String, dynamic>{}},
      ),
      ApiCase(
        'fetchRows',
        (r) => r.fetchRows(
          '0f8fad5b-d9cb-469f-a165-70867728950e',
          state: 'valid',
          search: 'x',
        ),
        method: 'GET',
        path: endpoints.rows('0f8fad5b-d9cb-469f-a165-70867728950e'),
        query: {'state': 'valid', 'search': 'x', 'page': '1'},
        ok: {'data': emptyPage},
      ),
      ApiCase(
        'commit',
        (r) => r.commit(
          '0f8fad5b-d9cb-469f-a165-70867728950e',
          skipInvalid: false,
        ),
        method: 'POST',
        path: endpoints.commit('0f8fad5b-d9cb-469f-a165-70867728950e'),
        body: {'skip_invalid': false},
        ok: {'data': <String, dynamic>{}},
      ),
      ApiCase(
        'cancel',
        (r) => r.cancel('0f8fad5b-d9cb-469f-a165-70867728950e'),
        method: 'POST',
        path: endpoints.cancel('0f8fad5b-d9cb-469f-a165-70867728950e'),
        ok: {'data': <String, dynamic>{}},
      ),
      ApiCase(
        'fetchHistory',
        (r) => r.fetchHistory(companyId: 3, page: 2),
        method: 'GET',
        path: endpoints.history,
        query: {'company_id': '3', 'page': '2'},
        ok: {'data': emptyPage},
      ),
    ]);
  });
}

void main() {
  _bulk(
    'EmployeeBulkRepository',
    (api) => EmployeeBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.employees,
  );
  _bulk(
    'EmployeeBenefitBulkRepository',
    (api) => EmployeeBenefitBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.benefits,
  );
  _bulk(
    'EmployeeDeductionBulkRepository',
    (api) => EmployeeDeductionBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.deductions,
  );
  _bulk(
    'CompanyDepartmentBulkRepository',
    (api) => CompanyDepartmentBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.companyDepartments,
  );
  _bulk(
    'CompanyDesignationBulkRepository',
    (api) => CompanyDesignationBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.companyDesignations,
  );
  _bulk(
    'PayrollRecordBulkRepository',
    (api) => PayrollRecordBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.payrollRecords,
  );
  _bulk(
    'MessFoodingCollectionBulkRepository',
    (api) => MessFoodingCollectionBulkRepository(
      apiService: api,
      downloadManager: _downloads(api),
    ),
    EmployeeBulkEndpoints.messFoodingCollections,
  );

  group('EmployeeDetailsRepository', () {
    testRepository<EmployeeDetailsRepository>(
      (api) => EmployeeDetailsRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchEmployee',
          (r) => r.fetchEmployee('E1'),
          method: 'GET',
          path: ApiEndpoints.employeeDetail('E1'),
        ),
        ApiCase(
          'fetchRecord',
          (r) => r.fetchRecord(EmployeeSubsection.personal, 'E1'),
          method: 'GET',
          path: ApiEndpoints.employeeSectionDetail(
            EmployeeSubsection.personal.slug!,
            'E1',
          ),
        ),
        ApiCase(
          'fetchEmergencyContacts',
          (r) => r.fetchEmergencyContacts('E1'),
          method: 'GET',
          path: ApiEndpoints.employeeEmergencyContactList('E1'),
          ok: <dynamic>[],
        ),
        ApiCase(
          'fetchStatusChanges',
          (r) => r.fetchStatusChanges('E1', page: 2),
          method: 'GET',
          path: ApiEndpoints.employeeStatusChangeHistory('E1'),
          query: {'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchHistory',
          (r) => r.fetchHistory(EmployeeSubsection.personal, '9'),
          method: 'GET',
          path: EmployeeSubsection.personal.historyEndpoint('9'),
          ok: historyOk,
        ),
        ApiCase(
          'deleteEmployee',
          (r) => r.deleteEmployee('E1'),
          method: 'DELETE',
          path: ApiEndpoints.employeeDelete('E1'),
        ),
        ApiCase(
          'updateEmployee',
          (r) => r.updateEmployee('E1', {'first_name': 'Rafi'}),
          method: 'PATCH',
          path: ApiEndpoints.employeeUpdate('E1'),
        ),
        ApiCase(
          'updateEmployee with a photo',
          (r) => r.updateEmployee(
            'E1',
            {'first_name': 'Rafi'},
            files: {'photo': tempUpload('me.png')},
          ),
          method: 'PATCH',
          path: ApiEndpoints.employeeUpdate('E1'),
          body: contains('me.png'),
        ),
        ApiCase(
          'updateRecord',
          (r) => r.updateRecord(EmployeeSubsection.bank, '4', {
            'bank_name': 'City',
          }),
          method: 'PATCH',
          path: ApiEndpoints.employeeSectionUpdate(
            EmployeeSubsection.bank.slug!,
            '4',
          ),
        ),
        ApiCase(
          'createRecord',
          (r) => r.createRecord(EmployeeSubsection.bank, {
            'employee': 'E1',
            'bank_name': 'City',
          }),
          method: 'POST',
          path: ApiEndpoints.employeeSectionCreate(
            EmployeeSubsection.bank.slug!,
          ),
        ),
        ApiCase(
          'deleteSection',
          (r) => r.deleteSection(EmployeeSubsection.bank, '4'),
          method: 'DELETE',
          path: ApiEndpoints.employeeSectionDelete(
            EmployeeSubsection.bank.slug!,
            '4',
          ),
        ),
      ],
    );
  });

  group('EmployeeFormRepository', () {
    testRepository<EmployeeFormRepository>(
      (api) => EmployeeFormRepository(apiService: api),
      [
        ApiCase(
          'fetchNextEmployeeId',
          (r) => r.fetchNextEmployeeId(
            companyId: 3,
            locationId: 4,
            departmentId: 5,
          ),
          method: 'GET',
          path: ApiEndpoints.employeeAutoGenerateId,
          query: {'company_id': '3', 'location_id': '4', 'department_id': '5'},
        ),
        ApiCase(
          'fetchSalaryStructures',
          (r) => r.fetchSalaryStructures(companyId: 3, search: 'basic'),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureUtils,
          query: {
            'company_id': '3',
            'salary_structure': 'true',
            'salary_structure_search': 'basic',
          },
        ),
        ApiCase(
          'fetchWorkShifts',
          (r) => r.fetchWorkShifts(),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsForAssignment,
          ok: <dynamic>[],
        ),
        ApiCase(
          'createEmployee',
          (r) => r.createEmployee({'first_name': 'Rafi'}, {}),
          method: 'POST',
          path: ApiEndpoints.employeeCreate,
          body: contains('Rafi'),
        ),
        ApiCase(
          'createEmergencyContact',
          (r) => r.createEmergencyContact({'name': 'Mina'}),
          method: 'POST',
          path: ApiEndpoints.employeeEmergencyContactCreate,
          body: {'name': 'Mina'},
        ),
      ],
    );
  });

  group('EmployeeHierarchyRepository', () {
    testRepository<EmployeeHierarchyRepository>(
      (api) => EmployeeHierarchyRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedUtils',
          (r) => r.fetchScopedUtils(companyId: 3, locationIds: [1, 2]),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyUtils,
          query: {'company_id': '3', 'location_id': '1,2'},
        ),
        ApiCase(
          'fetchLines',
          (r) => r.fetchLines(companyId: 3, employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyFetch,
          query: {'company_id': '3'},
          ok: emptyPage,
        ),
        ApiCase(
          'createLine',
          (r) => r.createLine({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.employeeHierarchyCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'updateLine',
          (r) => r.updateLine(2, {'employee': 'E1'}),
          method: 'PATCH',
          path: ApiEndpoints.employeeHierarchyUpdate('2'),
        ),
        ApiCase(
          'deleteLine',
          (r) => r.deleteLine(2),
          method: 'DELETE',
          path: ApiEndpoints.employeeHierarchyDelete('2'),
        ),
        ApiCase(
          'deactivateLine',
          (r) => r.deactivateLine(2),
          method: 'POST',
          path: ApiEndpoints.employeeHierarchyDeactivate('2'),
        ),
        ApiCase(
          'bulkAssign',
          (r) => r.bulkAssign([
            {'employee': 'E1'},
          ]),
          method: 'POST',
          path: ApiEndpoints.employeeHierarchyBulkAssign,
          body: {
            'assignments': [
              {'employee': 'E1'},
            ],
          },
        ),
        ApiCase(
          'reassignManager',
          (r) => r.reassignManager(fromManagerId: 'M1', toManagerId: 'M2'),
          method: 'POST',
          path: ApiEndpoints.employeeHierarchyReassignManager,
          body: {'from_manager_id': 'M1', 'to_manager_id': 'M2'},
        ),
        ApiCase(
          'fetchGraph',
          (r) => r.fetchGraph(companyId: 3, employeeId: 'E1', depth: 2),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyGraph,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchAnalytics',
          (r) => r.fetchAnalytics(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyAnalytics,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchIntegrity',
          (r) => r.fetchIntegrity(companyId: 3, pageSize: 5),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyIntegrity,
          query: {'company_id': '3', 'issue_page_size': '5'},
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('2'),
          method: 'GET',
          path: ApiEndpoints.employeeHierarchyHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  for (final (name, create, endpoints) in [
    (
      'EmployeeBenefitRepository',
      (ApiService api) => EmployeeBenefitRepository(apiService: api),
      EmployeePayItemEndpoints.benefits,
    ),
    (
      'EmployeeDeductionRepository',
      (ApiService api) => EmployeeDeductionRepository(apiService: api),
      EmployeePayItemEndpoints.deductions,
    ),
  ]) {
    group(name, () {
      testRepository<EmployeePayItemRepository>(create, [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: endpoints.utils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(
            companyId: 3,
            employees: true,
            employeeSearch: 'ra',
          ),
          method: 'GET',
          path: endpoints.utils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchItems',
          (r) => r.fetchItems(companyId: 3, isActive: true),
          method: 'GET',
          path: endpoints.fetch,
          query: {'company_id': '3', 'is_active': 'true'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: endpoints.details('4'),
        ),
        ApiCase(
          'create',
          (r) => r.create({'employee': 'E1', 'amount': 500}),
          method: 'POST',
          path: endpoints.create,
          body: {'employee': 'E1', 'amount': 500},
        ),
        ApiCase(
          'bulkCreate',
          (r) => r.bulkCreate([
            {'employee': 'E1'},
          ]),
          method: 'POST',
          path: endpoints.bulkCreate,
        ),
        ApiCase(
          'update',
          (r) => r.update(4, {'amount': 600}),
          method: 'PATCH',
          path: endpoints.update('4'),
          body: {'amount': 600},
        ),
        ApiCase(
          'delete',
          (r) => r.delete(4),
          method: 'DELETE',
          path: endpoints.delete('4'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('4'),
          method: 'GET',
          path: endpoints.historyById('4'),
          ok: historyOk,
        ),
      ]);
    });
  }

  group('EmployeeRepository', () {
    testRepository<EmployeeRepository>(
      (api) =>
          EmployeeRepository(apiService: api, downloadManager: _downloads(api)),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.employeesUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLocations',
          (r) => r.fetchLocations(companyId: 3, search: 'HQ'),
          method: 'GET',
          path: ApiEndpoints.employeesUtils,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchDepartments',
          (r) => r.fetchDepartments(companyId: 3, locationIds: [1]),
          method: 'GET',
          path: ApiEndpoints.employeesUtils,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchDesignations',
          (r) => r.fetchDesignations(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.employeesUtils,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchExportOptions',
          (r) => r.fetchExportOptions(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.employeesUtils,
          query: {'company_id': '3', 'export_type': 'true'},
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, status: 'ACTIVE', search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.employeesFetch,
          query: {'company_id': '3', 'search': 'ra'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail('E1'),
          method: 'GET',
          path: ApiEndpoints.employeeDetail('E1'),
        ),
        ApiCase(
          'deleteEmployee',
          (r) => r.deleteEmployee('E1'),
          method: 'DELETE',
          path: ApiEndpoints.employeeDelete('E1'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('E1'),
          method: 'GET',
          path: ApiEndpoints.employeeHistoryById('E1'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('EmployeeSalaryStructureRepository', () {
    testRepository<EmployeeSalaryStructureRepository>(
      (api) => EmployeeSalaryStructureRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureAssignmentUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(companyId: 3, structures: true),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureAssignmentUtils,
          query: {'company_id': '3', 'salary_structure': 'true'},
        ),
        ApiCase(
          'fetchAssignments',
          (r) => r.fetchAssignments(
            companyId: 3,
            employeeId: 'E1',
            structureId: 2,
          ),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureAssignmentFetch,
          query: {
            'company_id': '3',
            'employee_id': 'E1',
            'salary_structure_id': '2',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(6),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureAssignmentDetails('6'),
        ),
        ApiCase(
          'createAssignment',
          (r) => r.createAssignment({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.employeeSalaryStructureAssignmentCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'updateAssignment',
          (r) => r.updateAssignment(6, {'is_active': false}),
          method: 'PATCH',
          path: ApiEndpoints.employeeSalaryStructureAssignmentUpdate('6'),
          body: {'is_active': false},
        ),
        ApiCase(
          'deleteAssignment',
          (r) => r.deleteAssignment(6),
          method: 'DELETE',
          path: ApiEndpoints.employeeSalaryStructureAssignmentDelete('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('6'),
          method: 'GET',
          path: ApiEndpoints.employeeSalaryStructureAssignmentHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  final transfer = WorkingLocationTransferFormData(
    employeeId: 'E1',
    transferredLocationId: 4,
    transferDate: DateTime(2026, 12, 1),
    reason: 'New site',
  );
  for (final (name, create, endpoints) in [
    (
      'MyWorkingLocationTransferRepository',
      (ApiService api) => MyWorkingLocationTransferRepository(apiService: api),
      WorkingLocationTransferEndpoints.self,
    ),
    (
      'EmployeeWorkingLocationTransferRepository',
      (ApiService api) =>
          EmployeeWorkingLocationTransferRepository(apiService: api),
      WorkingLocationTransferEndpoints.management,
    ),
  ]) {
    group(name, () {
      testRepository<WorkingLocationTransferRepositoryBase>(create, [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: endpoints.utils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLocations',
          (r) => r.fetchLocations(companyId: 3, search: 'HQ'),
          method: 'GET',
          path: endpoints.utils,
          query: {
            'company_id': '3',
            'location': 'true',
            'location_search': 'HQ',
          },
        ),
        ApiCase(
          'fetchTransfers',
          (r) => r.fetchTransfers(companyId: 3, status: 'DRAFT'),
          method: 'GET',
          path: endpoints.fetch,
          query: {'company_id': '3'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetail',
          (r) => r.fetchDetail(8),
          method: 'GET',
          path: endpoints.detail('8'),
        ),
        ApiCase(
          'createTransfer',
          (r) => r.createTransfer(transfer),
          method: 'POST',
          path: endpoints.create,
          body: transfer.toJson(isUpdate: false),
        ),
        ApiCase(
          'updateTransfer',
          (r) => r.updateTransfer(8, transfer),
          method: 'PATCH',
          path: endpoints.update('8'),
          body: transfer.toJson(isUpdate: true),
        ),
        ApiCase(
          'cancelTransfer',
          (r) => r.cancelTransfer(8),
          method: 'PATCH',
          path: endpoints.cancel('8'),
        ),
        ApiCase(
          'submitTransfer',
          (r) => r.submitTransfer(8),
          method: 'POST',
          path: endpoints.submit('8'),
        ),
      ]);
    });
  }

  group('EmployeeWorkingLocationTransferRepository (HR only)', () {
    testRepository<EmployeeWorkingLocationTransferRepository>(
      (api) => EmployeeWorkingLocationTransferRepository(apiService: api),
      [
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.employeeWorkingLocationTransferUtils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('8'),
          method: 'GET',
          path: ApiEndpoints.employeeWorkingLocationTransferHistoryById('8'),
          ok: historyOk,
        ),
      ],
    );
  });
}
