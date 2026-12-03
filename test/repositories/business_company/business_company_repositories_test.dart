import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/businessCompany/company_department_models.dart';
import 'package:nexora/models/businessCompany/company_department_type_models.dart';
import 'package:nexora/models/businessCompany/company_group_models.dart';
import 'package:nexora/models/businessCompany/company_location_models.dart';
import 'package:nexora/models/businessCompany/company_models.dart';
import 'package:nexora/models/businessCompany/company_relationship_models.dart';
import 'package:nexora/models/businessCompany/employee_id_settings_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/business_company_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_department_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_department_type_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_group_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_location_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_relationship_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/employee_id_settings_repository.dart';
import 'package:nexora/repositories/businessCompanyRepositories/industry_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';

const _department = CompanyDepartmentFormData(
  companyId: 3,
  name: 'Store',
  departmentTypeIds: [1],
);
const _location = CompanyLocationFormData(
  companyId: 3,
  name: 'Head Office',
  locationType: 'OFFICE',
  locationIdPrefix: '101',
  country: 'Bangladesh',
  city: 'Dhaka',
  addressLine1: 'Road 1',
);
const _idSettings = EmployeeIdSettingsFormData(
  companyId: 3,
  useCompanyPrefix: true,
  useLocationPrefix: false,
  useDepartmentPrefix: false,
  idFormat: '{company_prefix}{id_number}',
  idLength: 4,
  paddingType: '0',
  startingNumber: 1,
  separator: '',
  caseFormat: 'upper',
);

void main() {
  group('BusinessCompanyRepository', () {
    testRepository<BusinessCompanyRepository>(
      (api) => BusinessCompanyRepository(
        apiService: api,
        backend: BackendSource.erp,
      ),
      [
        for (final (name, call, path) in [
          (
            'fetchAllCompanies',
            (BusinessCompanyRepository r) => r.fetchAllCompanies(),
            ApiEndpoints.fetchAllCompanies,
          ),
          (
            'fetchAllLocations',
            (BusinessCompanyRepository r) => r.fetchAllLocations(),
            ApiEndpoints.fetchAllLocations,
          ),
          (
            'fetchAllDepartments',
            (BusinessCompanyRepository r) => r.fetchAllDepartments(),
            ApiEndpoints.fetchAllDepartments,
          ),
          (
            'fetchAllDesignations',
            (BusinessCompanyRepository r) => r.fetchAllDesignations(),
            ApiEndpoints.fetchAllDesignations,
          ),
        ])
          ApiCase(
            name,
            call,
            method: 'GET',
            path: path,
            backend: BackendSource.erp,
            ok: <dynamic>[],
            expect: (v) => expect(v, isEmpty),
          ),
      ],
    );
  });

  group('CompanyDepartmentRepository', () {
    testRepository<CompanyDepartmentRepository>(
      (api) => CompanyDepartmentRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchOptions',
          (r) => r.fetchOptions(
            companyId: 3,
            lists: {DepartmentOptionList.locations},
            search: {DepartmentOptionList.locations: 'HQ'},
          ),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentUtils,
          query: {
            'company_id': '3',
            'location': 'true',
            'location_search': 'HQ',
          },
        ),
        ApiCase(
          'fetchDepartments',
          (r) => r.fetchDepartments(companyId: 3, locationId: 4, search: 'st'),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentFetch,
          query: {'company_id': '3', 'search': 'st'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(5),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentDetails('5'),
        ),
        ApiCase(
          'createDepartment',
          (r) => r.createDepartment(_department),
          method: 'POST',
          path: ApiEndpoints.companyDepartmentCreate,
          body: {'name': 'Store'},
        ),
        ApiCase(
          'bulkCreateDepartments',
          (r) => r.bulkCreateDepartments([_department, _department]),
          method: 'POST',
          path: ApiEndpoints.companyDepartmentBulkCreate,
        ),
        ApiCase(
          'updateDepartment',
          (r) => r.updateDepartment(5, _department),
          method: 'PATCH',
          path: ApiEndpoints.companyDepartmentUpdate('5'),
          body: {'name': 'Store'},
        ),
        ApiCase(
          'deleteDepartment',
          (r) => r.deleteDepartment(5),
          method: 'DELETE',
          path: ApiEndpoints.companyDepartmentDelete('5'),
        ),
        ApiCase(
          'assignEmployees',
          (r) => r.assignEmployees(
            companyId: 3,
            departmentId: 5,
            employeeIds: ['E1', 'E2'],
            designationId: 7,
          ),
          method: 'POST',
          path: ApiEndpoints.companyDepartmentBulkAssign,
          body: {
            'company_id': 3,
            'department_id': 5,
            'employee_ids': ['E1', 'E2'],
            'designation_id': 7,
          },
        ),
        ApiCase(
          'removeEmployees',
          (r) => r.removeEmployees(departmentId: 5, employeeIds: ['E1']),
          method: 'POST',
          path: ApiEndpoints.companyDepartmentRemoveEmployees,
          body: {
            'department_id': 5,
            'employee_ids': ['E1'],
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(5),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentHistoryById('5'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('CompanyDepartmentTypeRepository', () {
    const form = DepartmentTypeFormData(
      companyId: 3,
      departmentType: 'Operations',
    );
    testRepository<CompanyDepartmentTypeRepository>(
      (api) => CompanyDepartmentTypeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentTypeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchDepartmentTypes',
          (r) => r.fetchDepartmentTypes(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentTypeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'createDepartmentType',
          (r) => r.createDepartmentType(form),
          method: 'POST',
          path: ApiEndpoints.companyDepartmentTypeCreate,
        ),
        ApiCase(
          'updateDepartmentType',
          (r) => r.updateDepartmentType(2, form),
          method: 'PATCH',
          path: ApiEndpoints.companyDepartmentTypeUpdate('2'),
        ),
        ApiCase(
          'deleteDepartmentType',
          (r) => r.deleteDepartmentType(2),
          method: 'DELETE',
          path: ApiEndpoints.companyDepartmentTypeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.companyDepartmentTypeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('CompanyGroupRepository', () {
    const form = CompanyGroupFormData(name: 'Tanvir Group');
    testRepository<CompanyGroupRepository>(
      (api) => CompanyGroupRepository(apiService: api),
      [
        ApiCase(
          'fetchCompanyGroups',
          (r) => r.fetchCompanyGroups(search: 'tan'),
          method: 'GET',
          path: ApiEndpoints.companyGroupFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.companyGroupDetails('2'),
        ),
        ApiCase(
          'createCompanyGroup',
          (r) => r.createCompanyGroup(form),
          method: 'POST',
          path: ApiEndpoints.companyGroupCreate,
          body: contains('Tanvir Group'),
        ),
        ApiCase(
          'updateCompanyGroup',
          (r) => r.updateCompanyGroup(2, form),
          method: 'PATCH',
          path: ApiEndpoints.companyGroupUpdate('2'),
          body: contains('Tanvir Group'),
        ),
        ApiCase(
          'deleteCompanyGroup',
          (r) => r.deleteCompanyGroup(2),
          method: 'DELETE',
          path: ApiEndpoints.companyGroupDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.companyGroupHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('CompanyLocationRepository', () {
    testRepository<CompanyLocationRepository>(
      (api) => CompanyLocationRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.companyLocationUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchLocations',
          (r) => r.fetchLocations(companyId: 3, locationType: 'OFFICE'),
          method: 'GET',
          path: ApiEndpoints.companyLocationFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: ApiEndpoints.companyLocationDetails('4'),
        ),
        ApiCase(
          'createLocation',
          (r) => r.createLocation(_location),
          method: 'POST',
          path: ApiEndpoints.companyLocationCreate,
          body: {'name': 'Head Office'},
        ),
        ApiCase(
          'updateLocation',
          (r) => r.updateLocation(4, _location),
          method: 'PATCH',
          path: ApiEndpoints.companyLocationUpdate('4'),
          body: {'name': 'Head Office'},
        ),
        ApiCase(
          'deleteLocation',
          (r) => r.deleteLocation(4),
          method: 'DELETE',
          path: ApiEndpoints.companyLocationDelete('4'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.companyLocationHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('CompanyRelationshipRepository', () {
    const form = CompanyRelationshipFormData(
      fromCompanyId: 1,
      toCompanyId: 2,
      relationshipType: 'SUBSIDIARY',
    );
    testRepository<CompanyRelationshipRepository>(
      (api) => CompanyRelationshipRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.companyRelationshipUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchRelationships',
          (r) => r.fetchRelationships(companyId: 1, isActive: true),
          method: 'GET',
          path: ApiEndpoints.companyRelationshipFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(6),
          method: 'GET',
          path: ApiEndpoints.companyRelationshipDetails('6'),
        ),
        ApiCase(
          'fetchHierarchy',
          (r) => r.fetchHierarchy(1),
          method: 'GET',
          path: ApiEndpoints.companyRelationshipHierarchy('1'),
        ),
        ApiCase(
          'createRelationship',
          (r) => r.createRelationship(form),
          method: 'POST',
          path: ApiEndpoints.companyRelationshipCreate,
        ),
        ApiCase(
          'updateRelationship',
          (r) => r.updateRelationship(6, form),
          method: 'PATCH',
          path: ApiEndpoints.companyRelationshipUpdate('6'),
        ),
        ApiCase(
          'deleteRelationship',
          (r) => r.deleteRelationship(6),
          method: 'DELETE',
          path: ApiEndpoints.companyRelationshipDelete('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(6),
          method: 'GET',
          path: ApiEndpoints.companyRelationshipHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('CompanyRepository', () {
    const form = CompanyFormData(
      name: 'Tanvir Constructions',
      companyType: 'PRIVATE',
    );
    testRepository<CompanyRepository>(
      (api) => CompanyRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyGroup: true, companyGroupSearch: 'tan'),
          method: 'GET',
          path: ApiEndpoints.companyUtils,
        ),
        ApiCase(
          'fetchCompanyGroupOptions',
          (r) => r.fetchCompanyGroupOptions(search: 'tan'),
          method: 'GET',
          path: ApiEndpoints.companyUtils,
          // A failed picker page leaves what is shown alone.
          refused: completion(isNull),
        ),
        ApiCase(
          'fetchIndustryOptions',
          (r) => r.fetchIndustryOptions(search: 'build'),
          method: 'GET',
          path: ApiEndpoints.companyUtils,
          // A failed picker page leaves what is shown alone.
          refused: completion(isNull),
        ),
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(status: 'ACTIVE'),
          method: 'GET',
          path: ApiEndpoints.companyFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(1),
          method: 'GET',
          path: ApiEndpoints.companyDetails('1'),
        ),
        ApiCase(
          'createCompany',
          (r) => r.createCompany(form),
          method: 'POST',
          path: ApiEndpoints.companyCreate,
          body: contains('Tanvir Constructions'),
        ),
        ApiCase(
          'updateCompany',
          (r) => r.updateCompany(1, form),
          method: 'PATCH',
          path: ApiEndpoints.companyUpdate('1'),
          body: contains('Tanvir Constructions'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(1),
          method: 'GET',
          path: ApiEndpoints.companyHistoryById('1'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('EmployeeIdSettingsRepository', () {
    testRepository<EmployeeIdSettingsRepository>(
      (api) => EmployeeIdSettingsRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopeOptions',
          (r) => r.fetchScopeOptions(companyId: 3, locations: true),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsUtils,
        ),
        ApiCase(
          'fetchLocationOptions',
          (r) => r.fetchLocationOptions(companyId: 3, search: 'HQ'),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsUtils,
          // A failed picker page leaves what is shown alone.
          refused: completion(isNull),
        ),
        ApiCase(
          'fetchDepartmentOptions',
          (r) => r.fetchDepartmentOptions(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsUtils,
          // A failed picker page leaves what is shown alone.
          refused: completion(isNull),
        ),
        ApiCase(
          'fetchSettings',
          (r) => r.fetchSettings(companyId: 3, isActive: true),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(5),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsDetails('5'),
        ),
        ApiCase(
          'createSettings',
          (r) => r.createSettings(_idSettings),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsCreate,
          body: _idSettings.toJson(),
        ),
        ApiCase(
          'updateSettings',
          (r) => r.updateSettings(5, _idSettings),
          method: 'PATCH',
          path: ApiEndpoints.employeeIdSettingsUpdate('5'),
        ),
        ApiCase(
          'deleteSettings',
          (r) => r.deleteSettings(5),
          method: 'DELETE',
          path: ApiEndpoints.employeeIdSettingsDelete('5'),
        ),
        ApiCase(
          'preview',
          (r) => r.preview(
            locationId: 4,
            departmentId: 6,
            companyId: 3,
            settingId: 5,
          ),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsPreview,
          body: {
            'location_id': 4,
            'department_id': 6,
            'company_id': 3,
            'setting_id': 5,
          },
        ),
        ApiCase(
          'generate',
          (r) => r.generate(locationId: 4),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsGenerate,
          body: {'location_id': 4},
        ),
        ApiCase(
          'analyze',
          (r) => r.analyze(5),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsAnalyze('5'),
        ),
        ApiCase(
          'analyzeSpecific',
          (r) => r.analyzeSpecific(locationId: 4, departmentId: 6),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsAnalyzeSpecific,
          body: {'location_id': 4, 'department_id': 6},
        ),
        ApiCase(
          'validate',
          (r) => r.validate(5),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsValidate('5'),
        ),
        ApiCase(
          'sync',
          (r) => r.sync(5),
          method: 'POST',
          path: ApiEndpoints.employeeIdSettingsSync('5'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(5),
          method: 'GET',
          path: ApiEndpoints.employeeIdSettingsHistoryById('5'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('IndustryRepository', () {
    testRepository<IndustryRepository>(
      (api) => IndustryRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.industryUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchIndustries',
          (r) => r.fetchIndustries(industryType: 'CONSTRUCTION'),
          method: 'GET',
          path: ApiEndpoints.industryFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'createIndustry',
          (r) => r.createIndustry({'name': 'Steel'}),
          method: 'POST',
          path: ApiEndpoints.industryCreate,
          body: {'name': 'Steel'},
        ),
        ApiCase(
          'updateIndustry',
          (r) => r.updateIndustry(2, {'name': 'Steel'}),
          method: 'PATCH',
          path: ApiEndpoints.industryUpdate('2'),
        ),
        ApiCase(
          'deleteIndustry',
          (r) => r.deleteIndustry(2),
          method: 'DELETE',
          path: ApiEndpoints.industryDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.industryHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });
}
