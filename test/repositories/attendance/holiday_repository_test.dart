import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/repositories/attendanceRepositories/holiday_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/repository_harness.dart';

void main() {
  testRepository<HolidayRepository>(
    (api) => HolidayRepository(apiService: api, backend: BackendSource.erp),
    [
      ApiCase(
        'fetchCompanyHolidayUtils',
        (r) => r.fetchCompanyHolidayUtils(
          staticData: true,
          companyId: 3,
          location: true,
          locationSearch: 'HQ',
          locationPageParams: {'location_page': 2},
        ),
        method: 'GET',
        path: ApiEndpoints.companyHolidayUtils,
        backend: BackendSource.erp,
        query: {
          'static': 'true',
          'company_id': '3',
          'location': 'true',
          'location_search': 'HQ',
          'location_page': '2',
        },
      ),
      ApiCase(
        'fetchCompanyHolidays',
        (r) => r.fetchCompanyHolidays(
          companyId: 3,
          locationId: 4,
          page: 2,
          search: 'eid',
          pageSize: 25,
        ),
        method: 'GET',
        path: ApiEndpoints.companyHolidayFetch,
        backend: BackendSource.erp,
        query: {
          'company_id': '3',
          'location_id': '4',
          'page': '2',
          'search': 'eid',
          'page_size': '25',
        },
      ),
      ApiCase(
        'fetchCompanyHolidayDetails',
        (r) => r.fetchCompanyHolidayDetails(7),
        method: 'GET',
        path: ApiEndpoints.companyHolidayDetails('7'),
        backend: BackendSource.erp,
      ),
      ApiCase(
        'createCompanyHoliday',
        (r) => r.createCompanyHoliday({'name': 'Eid'}),
        method: 'POST',
        path: ApiEndpoints.companyHolidayCreate,
        body: {'name': 'Eid'},
      ),
      ApiCase(
        'updateCompanyHoliday',
        (r) => r.updateCompanyHoliday(7, {'name': 'Eid'}),
        method: 'PATCH',
        path: ApiEndpoints.companyHolidayUpdate('7'),
        body: {'name': 'Eid'},
      ),
      ApiCase(
        'deleteCompanyHoliday',
        (r) => r.deleteCompanyHoliday(7),
        method: 'DELETE',
        path: ApiEndpoints.companyHolidayDelete('7'),
        ok: {'success': 'Deleted'},
        expect: (v) => expect(v, 'Deleted'),
      ),
      ApiCase(
        'fetchCompanyHolidayHistory',
        (r) => r.fetchCompanyHolidayHistory(7),
        method: 'GET',
        path: ApiEndpoints.companyHolidayHistoryById('7'),
        ok: historyOk,
      ),
      ApiCase(
        'fetchEmployeeHolidayUtils',
        (r) => r.fetchEmployeeHolidayUtils(
          companyId: 3,
          location: true,
          employee: true,
        ),
        method: 'GET',
        path: ApiEndpoints.employeeSpecificHolidayUtils,
        query: {'company_id': '3', 'location': 'true', 'employee': 'true'},
      ),
      ApiCase(
        'fetchEmployeeHolidays',
        (r) => r.fetchEmployeeHolidays(companyId: 3, employeeId: 'E1', page: 1),
        method: 'GET',
        path: ApiEndpoints.employeeSpecificHolidayFetch,
        query: {'company_id': '3', 'employee_id': 'E1', 'page': '1'},
      ),
      ApiCase(
        'createEmployeeHoliday',
        (r) => r.createEmployeeHoliday({'employee': 1}),
        method: 'POST',
        path: ApiEndpoints.employeeSpecificHolidayCreate,
        body: {'employee': 1},
      ),
      ApiCase(
        'updateEmployeeHoliday',
        (r) => r.updateEmployeeHoliday(5, {'employee': 1}),
        method: 'PATCH',
        path: ApiEndpoints.employeeSpecificHolidayUpdate('5'),
        body: {'employee': 1},
      ),
      ApiCase(
        'deleteEmployeeHoliday',
        (r) => r.deleteEmployeeHoliday(5),
        method: 'DELETE',
        path: ApiEndpoints.employeeSpecificHolidayDelete('5'),
      ),
      ApiCase(
        'bulkUpdateEmployeeHolidays',
        (r) => r.bulkUpdateEmployeeHolidays({
          'ids': [1, 2],
        }),
        method: 'POST',
        path: ApiEndpoints.employeeSpecificHolidayBulkUpdate,
        body: {
          'ids': [1, 2],
        },
      ),
    ],
  );
}
