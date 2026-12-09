import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_record_repository.dart';
import 'package:nexora/repositories/salaryRepositories/bonus_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_allowance_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_deduction_type_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_grade_repository.dart';
import 'package:nexora/repositories/salaryRepositories/salary_structure_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

void main() {
  group('BonusRecordRepository', () {
    testRepository<BonusRecordRepository>(
      (api) => BonusRecordRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.bonusRecordUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(
            companyId: 3,
            bonusTypes: true,
            bonusTypeSearch: 'eid',
          ),
          method: 'GET',
          path: ApiEndpoints.bonusRecordUtils,
          query: {
            'company_id': '3',
            'bonus_type': 'true',
            'bonus_type_search': 'eid',
          },
        ),
        ApiCase(
          'fetchBonusRecords',
          (r) => r.fetchBonusRecords(
            companyId: 3,
            status: 'PENDING',
            dateFrom: '2026-01-01',
            dateTo: '2026-12-31',
          ),
          method: 'GET',
          path: ApiEndpoints.bonusRecordFetch,
          query: {
            'company_id': '3',
            'status': 'PENDING',
            'bonus_date_from': '2026-01-01',
            'bonus_date_to': '2026-12-31',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: ApiEndpoints.bonusRecordDetails('4'),
        ),
        ApiCase(
          'calculateAmount',
          (r) => r.calculateAmount(employeeId: 'E1', bonusTypeId: 2),
          method: 'GET',
          path: ApiEndpoints.bonusRecordCalculateAmount,
          query: {'employee_id': 'E1', 'bonus_type_id': '2'},
        ),
        ApiCase(
          'createBonusRecord',
          (r) => r.createBonusRecord({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.bonusRecordCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'updateBonusRecord',
          (r) => r.updateBonusRecord(4, {'amount': '1'}),
          method: 'PATCH',
          path: ApiEndpoints.bonusRecordUpdate('4'),
          body: {'amount': '1'},
        ),
        ApiCase(
          'deleteBonusRecord',
          (r) => r.deleteBonusRecord(4),
          method: 'DELETE',
          path: ApiEndpoints.bonusRecordDelete('4'),
        ),
        ApiCase(
          'approve',
          (r) => r.approve(4, remarks: 'ok'),
          method: 'POST',
          path: ApiEndpoints.bonusRecordApprove('4'),
          body: {'remarks': 'ok'},
        ),
        ApiCase(
          'reject',
          (r) => r.reject(4),
          method: 'POST',
          path: ApiEndpoints.bonusRecordReject('4'),
          body: <String, dynamic>{},
        ),
        ApiCase(
          'markAsPaid',
          (r) => r.markAsPaid(4),
          method: 'POST',
          path: ApiEndpoints.bonusRecordMarkAsPaid('4'),
        ),
        ApiCase(
          'bulkDecide',
          (r) => r.bulkDecide(action: 'approve', bonusRecordIds: [4, 5]),
          method: 'POST',
          path: ApiEndpoints.bonusRecordBulkAction,
          body: {
            'action': 'approve',
            'bonus_record_ids': [4, 5],
          },
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.bonusRecordHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  // The four type registers share one shape: utils, list, detail, CRUD, history.
  group('BonusTypeRepository', () {
    testRepository<BonusTypeRepository>(
      (api) => BonusTypeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.bonusTypeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchBonusTypes',
          (r) => r.fetchBonusTypes(companyId: 3, isRecurring: true),
          method: 'GET',
          path: ApiEndpoints.bonusTypeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.bonusTypeDetails('2'),
        ),
        ApiCase(
          'createBonusType',
          (r) => r.createBonusType({'name': 'Eid'}),
          method: 'POST',
          path: ApiEndpoints.bonusTypeCreate,
          body: {'name': 'Eid'},
        ),
        ApiCase(
          'updateBonusType',
          (r) => r.updateBonusType(2, {'name': 'Eid'}),
          method: 'PATCH',
          path: ApiEndpoints.bonusTypeUpdate('2'),
        ),
        ApiCase(
          'deleteBonusType',
          (r) => r.deleteBonusType(2),
          method: 'DELETE',
          path: ApiEndpoints.bonusTypeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.bonusTypeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('SalaryAllowanceTypeRepository', () {
    testRepository<SalaryAllowanceTypeRepository>(
      (api) => SalaryAllowanceTypeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.salaryAllowanceTypeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchAllowanceTypes',
          (r) => r.fetchAllowanceTypes(companyId: 3, isTaxable: true),
          method: 'GET',
          path: ApiEndpoints.salaryAllowanceTypeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.salaryAllowanceTypeDetails('2'),
        ),
        ApiCase(
          'createAllowanceType',
          (r) => r.createAllowanceType({'name': 'House rent'}),
          method: 'POST',
          path: ApiEndpoints.salaryAllowanceTypeCreate,
          body: {'name': 'House rent'},
        ),
        ApiCase(
          'updateAllowanceType',
          (r) => r.updateAllowanceType(2, {'name': 'House rent'}),
          method: 'PATCH',
          path: ApiEndpoints.salaryAllowanceTypeUpdate('2'),
        ),
        ApiCase(
          'deleteAllowanceType',
          (r) => r.deleteAllowanceType(2),
          method: 'DELETE',
          path: ApiEndpoints.salaryAllowanceTypeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.salaryAllowanceTypeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('SalaryDeductionTypeRepository', () {
    testRepository<SalaryDeductionTypeRepository>(
      (api) => SalaryDeductionTypeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.salaryDeductionTypeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchDeductionTypes',
          (r) => r.fetchDeductionTypes(companyId: 3, category: 'TAX'),
          method: 'GET',
          path: ApiEndpoints.salaryDeductionTypeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.salaryDeductionTypeDetails('2'),
        ),
        ApiCase(
          'createDeductionType',
          (r) => r.createDeductionType({'name': 'PF'}),
          method: 'POST',
          path: ApiEndpoints.salaryDeductionTypeCreate,
          body: {'name': 'PF'},
        ),
        ApiCase(
          'updateDeductionType',
          (r) => r.updateDeductionType(2, {'name': 'PF'}),
          method: 'PATCH',
          path: ApiEndpoints.salaryDeductionTypeUpdate('2'),
        ),
        ApiCase(
          'deleteDeductionType',
          (r) => r.deleteDeductionType(2),
          method: 'DELETE',
          path: ApiEndpoints.salaryDeductionTypeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.salaryDeductionTypeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('SalaryGradeRepository', () {
    testRepository<SalaryGradeRepository>(
      (api) => SalaryGradeRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.salaryGradeUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchSalaryGrades',
          (r) => r.fetchSalaryGrades(companyId: 3, minSalary: '1000'),
          method: 'GET',
          path: ApiEndpoints.salaryGradeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'createSalaryGrade',
          (r) => r.createSalaryGrade({'name': 'G1'}),
          method: 'POST',
          path: ApiEndpoints.salaryGradeCreate,
          body: {'name': 'G1'},
        ),
        ApiCase(
          'updateSalaryGrade',
          (r) => r.updateSalaryGrade(2, {'name': 'G1'}),
          method: 'PATCH',
          path: ApiEndpoints.salaryGradeUpdate('2'),
        ),
        ApiCase(
          'cloneSalaryGrade',
          (r) => r.cloneSalaryGrade(2),
          method: 'POST',
          path: ApiEndpoints.salaryGradeClone('2'),
        ),
        ApiCase(
          'deleteSalaryGrade',
          (r) => r.deleteSalaryGrade(2),
          method: 'DELETE',
          path: ApiEndpoints.salaryGradeDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.salaryGradeHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('SalaryStructureRepository', () {
    testRepository<SalaryStructureRepository>(
      (api) => SalaryStructureRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.salaryStructureUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchScopedOptions',
          (r) => r.fetchScopedOptions(
            companyId: 3,
            grades: true,
            gradeSearch: 'G',
          ),
          method: 'GET',
          path: ApiEndpoints.salaryStructureUtils,
          query: {
            'company_id': '3',
            'salary_grade': 'true',
            'salary_grade_search': 'G',
          },
        ),
        ApiCase(
          'fetchStructures',
          (r) =>
              r.fetchStructures(companyId: 3, salaryGradeId: 2, isActive: true),
          method: 'GET',
          path: ApiEndpoints.salaryStructureFetch,
          query: {
            'company_id': '3',
            'salary_grade_id': '2',
            'is_active': 'true',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(6),
          method: 'GET',
          path: ApiEndpoints.salaryStructureDetails('6'),
        ),
        ApiCase(
          'createStructure',
          (r) => r.createStructure({'name': 'Staff'}),
          method: 'POST',
          path: ApiEndpoints.salaryStructureCreate,
          body: {'name': 'Staff'},
        ),
        ApiCase(
          'updateStructure',
          (r) => r.updateStructure(6, {'name': 'Staff'}),
          method: 'PATCH',
          path: ApiEndpoints.salaryStructureUpdate('6'),
        ),
        ApiCase(
          'deleteStructure',
          (r) => r.deleteStructure(6),
          method: 'DELETE',
          path: ApiEndpoints.salaryStructureDelete('6'),
        ),
        ApiCase(
          'cloneStructure',
          (r) => r.cloneStructure(6, {'name': 'Copy'}),
          method: 'POST',
          path: ApiEndpoints.salaryStructureClone('6'),
          body: {'name': 'Copy'},
        ),
        ApiCase(
          'fetchBreakdown',
          (r) => r.fetchBreakdown(6, baseSalary: '50000'),
          method: 'GET',
          path: ApiEndpoints.salaryStructureBreakdown('6'),
          query: {'base_salary': '50000'},
        ),
        ApiCase(
          'validateStructure',
          (r) => r.validateStructure(6),
          method: 'GET',
          path: ApiEndpoints.salaryStructureValidate('6'),
        ),
        ApiCase(
          'compareStructures',
          (r) => r.compareStructures(structureIds: [6, 7], baseSalary: '50000'),
          method: 'POST',
          path: ApiEndpoints.salaryStructureCompare,
          body: {
            'structures': [6, 7],
            'base_salary': '50000',
          },
        ),
        ApiCase(
          'fetchSummary',
          (r) => r.fetchSummary(companyId: 3, includeInactive: false),
          method: 'GET',
          path: ApiEndpoints.salaryStructureSummary,
          query: {'company_id': '3', 'include_inactive': 'false'},
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(6, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.salaryStructureEmployees('6'),
          query: {'search': 'ra'},
          ok: emptyPage,
        ),
        ApiCase(
          'assignEmployees',
          (r) => r.assignEmployees(6, {
            'employee_ids': ['E1'],
          }),
          method: 'POST',
          path: ApiEndpoints.salaryStructureAssignEmployees('6'),
          body: {
            'employee_ids': ['E1'],
          },
        ),
        ApiCase(
          'removeEmployees',
          (r) => r.removeEmployees(6, {
            'employee_ids': ['E1'],
          }),
          method: 'POST',
          path: ApiEndpoints.salaryStructureRemoveEmployees('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(6),
          method: 'GET',
          path: ApiEndpoints.salaryStructureHistoryById('6'),
          ok: historyOk,
        ),
      ],
    );
  });

  List<ApiCase<R>> appraisalShared<
    R extends SalaryAppraisalRecordRepositoryBase
  >(SalaryAppraisalRecordEndpoints e) => [
    ApiCase<R>(
      'fetchStaticUtils',
      (r) => r.fetchStaticUtils(),
      method: 'GET',
      path: e.utils,
      query: {'static': 'true'},
    ),
    ApiCase<R>(
      'fetchOptions',
      (r) =>
          r.fetchOptions(companyId: 3, employees: true, employeeSearch: 'ra'),
      method: 'GET',
      path: e.utils,
      query: {'company_id': '3', 'employee': 'true', 'employee_search': 'ra'},
    ),
    ApiCase<R>(
      'fetchRecords',
      (r) => r.fetchRecords(
        companyId: 3,
        status: 'true',
        appraisalType: 'PROMOTION',
      ),
      method: 'GET',
      path: e.fetch,
      query: {
        'company_id': '3',
        e.statusParam: 'true',
        'appraisal_type': 'PROMOTION',
      },
      ok: emptyPage,
    ),
    ApiCase<R>(
      'fetchDetail',
      (r) => r.fetchDetail(5),
      method: 'GET',
      path: e.detail('5'),
    ),
    ApiCase<R>(
      'deleteRecord',
      (r) => r.deleteRecord(5),
      method: 'DELETE',
      path: e.delete('5'),
    ),
    ApiCase<R>(
      'fetchHistoryById',
      (r) => r.fetchHistoryById(5),
      method: 'GET',
      path: e.historyById('5'),
      ok: historyOk,
    ),
  ];

  group('HrSalaryAppraisalRepository', () {
    testRepository<HrSalaryAppraisalRepository>(
      (api) => HrSalaryAppraisalRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ...appraisalShared(SalaryAppraisalRecordEndpoints.hr),
        ApiCase(
          'fetchCurrentSalary',
          (r) => r.fetchCurrentSalary(employeeId: 'E1'),
          method: 'GET',
          path: ApiEndpoints.hrSalaryAppraisalCurrentSalary,
          query: {'employee_id': 'E1'},
        ),
        ApiCase(
          'createRecord',
          (r) => r.createRecord({'employee': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.hrSalaryAppraisalCreate,
          body: {'employee': 'E1'},
        ),
        ApiCase(
          'updateRecord',
          (r) => r.updateRecord(5, {'new_salary': '1'}),
          method: 'PATCH',
          path: ApiEndpoints.hrSalaryAppraisalUpdate('5'),
        ),
      ],
    );
  });

  group('AutoSalaryAppraisalRepository', () {
    testRepository<AutoSalaryAppraisalRepository>(
      (api) => AutoSalaryAppraisalRepository(apiService: api),
      [
        ...appraisalShared(SalaryAppraisalRecordEndpoints.automated),
        ApiCase(
          'approveRecord',
          (r) => r.approveRecord(5, {'remarks': 'ok'}),
          method: 'PATCH',
          path: ApiEndpoints.autoSalaryAppraisalApprove('5'),
          body: {'remarks': 'ok'},
        ),
        ApiCase(
          'rejectRecord',
          (r) => r.rejectRecord(5),
          method: 'PATCH',
          path: ApiEndpoints.autoSalaryAppraisalReject('5'),
        ),
      ],
    );
  });

  group('SalaryAppraisalSettingRepository', () {
    testRepository<SalaryAppraisalSettingRepository>(
      (api) => SalaryAppraisalSettingRepository(apiService: api),
      [
        ApiCase(
          'fetchCompanies',
          (r) => r.fetchCompanies(),
          method: 'GET',
          path: ApiEndpoints.salaryAppraisalSettingUtils,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchEmployees',
          (r) => r.fetchEmployees(companyId: 3, search: 'ra'),
          method: 'GET',
          path: ApiEndpoints.salaryAppraisalSettingUtils,
          query: {
            'company_id': '3',
            'employee': 'true',
            'employee_search': 'ra',
          },
        ),
        ApiCase(
          'fetchSettings',
          (r) => r.fetchSettings(companyId: 3, page: 2),
          method: 'GET',
          path: ApiEndpoints.salaryAppraisalSettingFetch,
          query: {'company_id': '3', 'page': '2'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(2),
          method: 'GET',
          path: ApiEndpoints.salaryAppraisalSettingDetails('2'),
        ),
        ApiCase(
          'createSetting',
          (r) => r.createSetting({'company': 3}),
          method: 'POST',
          path: ApiEndpoints.salaryAppraisalSettingCreate,
          body: {'company': 3},
        ),
        ApiCase(
          'updateSetting',
          (r) => r.updateSetting(2, {'is_active': false}),
          method: 'PATCH',
          path: ApiEndpoints.salaryAppraisalSettingUpdate('2'),
        ),
        ApiCase(
          'deleteSetting',
          (r) => r.deleteSetting(2),
          method: 'DELETE',
          path: ApiEndpoints.salaryAppraisalSettingDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.salaryAppraisalSettingHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });

  List<ApiCase<R>> incrementShared<R extends SalaryIncrementRepositoryBase>(
    SalaryIncrementEndpoints e,
  ) => [
    ApiCase<R>(
      'fetchStaticUtils',
      (r) => r.fetchStaticUtils(),
      method: 'GET',
      path: e.utils,
      query: {'static': 'true'},
    ),
    ApiCase<R>(
      'fetchOptions',
      (r) => r.fetchOptions(companyId: 3, designations: true),
      method: 'GET',
      path: e.utils,
      query: {'company_id': '3', 'designation': 'true'},
    ),
    ApiCase<R>(
      'fetchCurrentSalary',
      (r) => r.fetchCurrentSalary(employeeId: 'E1'),
      method: 'GET',
      path: e.currentSalary,
      query: {'employee_id': 'E1'},
    ),
    ApiCase<R>(
      'fetchDetail',
      (r) => r.fetchDetail(5),
      method: 'GET',
      path: e.detail('5'),
    ),
    ApiCase<R>(
      'createRequest',
      (r) => r.createRequest({'reason': 'merit'}),
      method: 'POST',
      path: e.create,
      body: {'reason': 'merit'},
    ),
    ApiCase<R>(
      'updateRequest',
      (r) => r.updateRequest(5, {'reason': 'merit'}),
      method: 'PATCH',
      path: e.update('5'),
    ),
    ApiCase<R>(
      'cancelRequest',
      (r) => r.cancelRequest(5),
      method: 'PATCH',
      path: e.cancel('5'),
    ),
    ApiCase<R>(
      'submitRequest',
      (r) => r.submitRequest(5),
      method: 'POST',
      path: e.submit('5'),
    ),
  ];

  group('SalaryIncrementManagementRepository', () {
    const e = SalaryIncrementEndpoints.management;
    testRepository<SalaryIncrementManagementRepository>(
      (api) => SalaryIncrementManagementRepository(apiService: api),
      [
        ...incrementShared(e),
        ApiCase(
          'fetchRequests',
          (r) => r.fetchRequests(
            companyId: 3,
            status: 'PENDING',
            employeeId: 'E1',
          ),
          method: 'GET',
          path: e.fetch,
          query: {'company_id': '3', 'status': 'PENDING', 'employee_id': 'E1'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(5),
          method: 'GET',
          path: ApiEndpoints.salaryIncrementManagementHistoryById('5'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('MySalaryIncrementRepository', () {
    const e = SalaryIncrementEndpoints.self;
    testRepository<MySalaryIncrementRepository>(
      (api) => MySalaryIncrementRepository(apiService: api),
      [
        ...incrementShared(e),
        ApiCase(
          'fetchRequests',
          (r) => r.fetchRequests(status: 'PENDING', page: 2),
          method: 'GET',
          path: e.fetch,
          query: {'status': 'PENDING', 'page': '2'},
          ok: emptyPage,
        ),
      ],
    );
  });
}
