import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/attendance_settings_models.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_record_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/attendance_settings_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/employee_regularization_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/manual_attendance_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/my_regularization_request_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/overtime_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/workshifts_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/utils/api_endpoints.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/repository_harness.dart';

DownloadManager _downloads(ApiService api) =>
    DownloadManager(dio: api.dio, notifications: QuietNotificationService());

void main() {
  group('AttendanceRecordRepository', () {
    testRepository<AttendanceRecordRepository>(
      (api) => AttendanceRecordRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(static_: true, companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsUtils,
        ),
        ApiCase(
          'fetchAttendanceRecords',
          (r) => r.fetchAttendanceRecords(
            companyId: 3,
            date: '2026-10-01',
            page: 2,
          ),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsFetch,
          query: {'date': '2026-10-01'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchAttendanceAnalytics',
          (r) => r.fetchAttendanceAnalytics(companyId: 3, date: '2026-10-01'),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsAnalytics,
          query: {'company_id': '3', 'date': '2026-10-01'},
        ),
        ApiCase(
          'lockAttendance',
          (r) => r.lockAttendance(
            companyId: 3,
            startDate: '2026-10-01',
            endDate: '2026-10-31',
          ),
          method: 'PATCH',
          path: ApiEndpoints.attendanceRecordsLock,
          body: {
            'company_id': '3',
            'start_date': '2026-10-01',
            'end_date': '2026-10-31',
          },
          ok: {'success': 'Locked'},
          expect: (v) => expect(v, 'Locked'),
        ),
        ApiCase(
          'unlockAttendance',
          (r) => r.unlockAttendance(
            companyId: 3,
            startDate: '2026-10-01',
            endDate: '2026-10-31',
          ),
          method: 'PATCH',
          path: ApiEndpoints.attendanceRecordsUnlock,
          ok: {'message': 'Unlocked'},
          expect: (v) => expect(v, 'Unlocked'),
        ),
        ApiCase(
          'syncBiotime',
          (r) => r.syncBiotime(
            companyId: 3,
            locationId: 4,
            startDate: '2026-10-01',
            endDate: '2026-10-02',
          ),
          method: 'POST',
          path: ApiEndpoints.attendanceRecordsSyncBiotime,
          body: {'company_id': '3', 'location_id': '4'},
        ),
        ApiCase(
          'fetchRecordDetail',
          (r) => r.fetchRecordDetail(9),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsDetail('9'),
        ),
        ApiCase(
          'fetchIngestHealth',
          (r) => r.fetchIngestHealth(),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsIngestHealth,
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(9),
          method: 'GET',
          path: ApiEndpoints.attendanceRecordsHistoryById('9'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('AttendanceSettingsRepository', () {
    testRepository<AttendanceSettingsRepository>(
      (api) => AttendanceSettingsRepository(
        apiService: api,
        backend: BackendSource.erp,
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(),
          method: 'GET',
          path: ApiEndpoints.attendanceSettingsUtils,
          backend: BackendSource.erp,
          query: {'static': 'true'},
        ),
        ApiCase(
          'fetchSettings',
          (r) => r.fetchSettings(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceSettingsFetch,
          query: {'company_id': '3'},
        ),
        ApiCase(
          'fetchSettings when none exist',
          (r) => r.fetchSettings(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceSettingsFetch,
          okStatus: 404,
          expect: (v) => expect(v, isNull),
          skipRefusal: true,
        ),
        ApiCase(
          'createSettings',
          (r) => r.createSettings(
            AttendanceSettingsModel.fromJson({'company': 3}),
          ),
          method: 'POST',
          path: ApiEndpoints.attendanceSettingsCreate,
        ),
        ApiCase(
          'updateSettings',
          (r) => r.updateSettings('5', {'grace': 10}),
          method: 'PATCH',
          path: ApiEndpoints.attendanceSettingsUpdate('5'),
          body: {'grace': 10},
        ),
        ApiCase(
          'deleteSettings',
          (r) => r.deleteSettings('5'),
          method: 'DELETE',
          path: ApiEndpoints.attendanceSettingsDelete('5'),
        ),
        ApiCase(
          'fetchLocationPunchWindows',
          (r) => r.fetchLocationPunchWindows(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceLocationSettingsList,
          query: {'company_id': '3'},
          ok: <dynamic>[],
          expect: (v) => expect(v, isEmpty),
        ),
        ApiCase(
          'createLocationPunchWindow',
          (r) => r.createLocationPunchWindow({'location': 4}),
          method: 'POST',
          path: ApiEndpoints.attendanceLocationSettingsCreate,
          body: {'location': 4},
        ),
        ApiCase(
          'updateLocationPunchWindow',
          (r) => r.updateLocationPunchWindow('6', {'location': 4}),
          method: 'PATCH',
          path: ApiEndpoints.attendanceLocationSettingsUpdate('6'),
        ),
        ApiCase(
          'deleteLocationPunchWindow',
          (r) => r.deleteLocationPunchWindow('6'),
          method: 'DELETE',
          path: ApiEndpoints.attendanceLocationSettingsDelete('6'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById('5'),
          method: 'GET',
          path: ApiEndpoints.attendanceSettingsHistoryById('5'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('EmployeeRegularizationRepository', () {
    testRepository<EmployeeRegularizationRepository>(
      (api) => EmployeeRegularizationRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(staticData: true, companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceEmployeeRegularizationUtils,
        ),
        ApiCase(
          'fetchRegularizations',
          (r) => r.fetchRegularizations(
            companyId: 3,
            employeeId: 'E1',
            startDate: DateTime(2026, 10, 1),
            endDate: DateTime(2026, 10, 31),
          ),
          method: 'GET',
          path: ApiEndpoints.attendanceEmployeeRegularizationFetch,
          query: {
            'employee_id': 'E1',
            'start_date': '2026-10-01',
            'end_date': '2026-10-31',
          },
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: ApiEndpoints.attendanceEmployeeRegularizationDetails('4'),
        ),
        ApiCase(
          'updateRegularization',
          (r) => r.updateRegularization(4, {'status': 'approved'}),
          method: 'PATCH',
          path: ApiEndpoints.attendanceEmployeeRegularizationUpdate('4'),
          body: {'status': 'approved'},
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.attendanceEmployeeRegularizationHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('ManualAttendanceRepository', () {
    testRepository<ManualAttendanceRepository>(
      (api) => ManualAttendanceRepository(
        apiService: api,
        downloadManager: _downloads(api),
      ),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, employee: true),
          method: 'GET',
          path: ApiEndpoints.manualAttendanceUtils,
        ),
        ApiCase(
          'fetchList',
          (r) => r.fetchList(companyId: 3, date: '2026-10-01'),
          method: 'GET',
          path: ApiEndpoints.manualAttendanceList,
          query: {'date': '2026-10-01'},
          ok: emptyPage,
        ),
        ApiCase(
          'createAttendance',
          (r) => r.createAttendance({'employee_id': 'E1'}),
          method: 'POST',
          path: ApiEndpoints.manualAttendanceCreate,
          body: {'employee_id': 'E1'},
        ),
        ApiCase(
          'updateAttendance',
          (r) => r.updateAttendance({'employee_id': 'E1'}),
          method: 'PATCH',
          path: ApiEndpoints.manualAttendanceUpdate,
          body: {'employee_id': 'E1'},
        ),
        ApiCase(
          'bulkUpdate',
          (r) => r.bulkUpdate({'rows': []}),
          method: 'PATCH',
          path: ApiEndpoints.manualAttendanceBulkUpdate,
        ),
        ApiCase(
          'employeeBulkSave',
          (r) => r.employeeBulkSave(
            employeeId: 'E1',
            companyId: 3,
            remarks: 'fix',
            rows: [
              {'date': '2026-10-01'},
            ],
          ),
          method: 'PATCH',
          path: ApiEndpoints.manualAttendanceEmployeeBulkSave,
          body: {'employee_id': 'E1', 'company_id': 3, 'remarks': 'fix'},
        ),
      ],
    );

    test('the template link carries the company', () async {
      final harness = RepositoryHarness();
      final repo = ManualAttendanceRepository(
        apiService: harness.api,
        downloadManager: _downloads(harness.api),
      );
      expect(
        repo.buildTemplateDownloadUrl(companyId: 3),
        allOf(
          contains(ApiEndpoints.manualAttendanceDownloadTemplate),
          endsWith('company_id=3'),
        ),
      );
      harness.dispose();
    });
  });

  group('MyRegularizationRequestRepository', () {
    testRepository<MyRegularizationRequestRepository>(
      (api) => MyRegularizationRequestRepository(apiService: api),
      [
        ApiCase(
          'fetchStaticUtils',
          (r) => r.fetchStaticUtils(),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestUtils,
        ),
        ApiCase(
          'fetchLeaveOptions',
          (r) => r.fetchLeaveOptions(companyId: 3, search: 'sick'),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestUtils,
          query: {'company_id': '3', 'leave_search': 'sick'},
        ),
        ApiCase(
          'fetchRequests',
          (r) => r.fetchRequests(companyId: 3, status: 'pending'),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestFetch,
          query: {'company_id': '3', 'status': 'pending'},
          ok: emptyPage,
        ),
        ApiCase(
          'fetchDetails',
          (r) => r.fetchDetails(4),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestDetails('4'),
        ),
        ApiCase(
          'fetchAttendance',
          (r) => r.fetchAttendance(companyId: 3, date: DateTime(2026, 10, 1)),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestFetchAttendance,
          query: {'company_id': '3', 'date': '2026-10-01'},
        ),
        ApiCase(
          'createRequest',
          (r) => r.createRequest({'reason': 'late bus'}),
          method: 'POST',
          path: ApiEndpoints.myRegularizationRequestCreate,
          body: {'reason': 'late bus'},
        ),
        ApiCase(
          'updateRequest',
          (r) => r.updateRequest(4, {'reason': 'late bus'}),
          method: 'PATCH',
          path: ApiEndpoints.myRegularizationRequestUpdate('4'),
        ),
        ApiCase(
          'deleteRequest',
          (r) => r.deleteRequest(4),
          method: 'DELETE',
          path: ApiEndpoints.myRegularizationRequestDelete('4'),
        ),
        ApiCase(
          'submitRequest',
          (r) => r.submitRequest(4),
          method: 'PATCH',
          path: ApiEndpoints.myRegularizationRequestSubmit('4'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(4),
          method: 'GET',
          path: ApiEndpoints.myRegularizationRequestHistoryById('4'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('OvertimeRepository', () {
    testRepository<OvertimeRepository>(
      (api) => OvertimeRepository(apiService: api),
      [
        ApiCase(
          'fetchOvertimeTypeUtils',
          (r) => r.fetchOvertimeTypeUtils(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.overtimeTypeUtils,
        ),
        ApiCase(
          'fetchOvertimeTypes',
          (r) => r.fetchOvertimeTypes(companyId: 3, search: 'night'),
          method: 'GET',
          path: ApiEndpoints.overtimeTypeFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'createOvertimeType',
          (r) => r.createOvertimeType({'name': 'Night'}),
          method: 'POST',
          path: ApiEndpoints.overtimeTypeCreate,
          body: {'name': 'Night'},
        ),
        ApiCase(
          'updateOvertimeType',
          (r) => r.updateOvertimeType(2, {'name': 'Night'}),
          method: 'PATCH',
          path: ApiEndpoints.overtimeTypeUpdate('2'),
        ),
        ApiCase(
          'deleteOvertimeType',
          (r) => r.deleteOvertimeType(2),
          method: 'DELETE',
          path: ApiEndpoints.overtimeTypeDelete('2'),
        ),
        ApiCase(
          'fetchOvertimeTypeHistoryById',
          (r) => r.fetchOvertimeTypeHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.overtimeTypeHistoryById('2'),
          ok: historyOk,
        ),
        ApiCase(
          'fetchOvertimeRecordUtils',
          (r) => r.fetchOvertimeRecordUtils(companyId: 3, overtimeType: true),
          method: 'GET',
          path: ApiEndpoints.overtimeRecordUtils,
        ),
        ApiCase(
          'fetchOvertimeRecords',
          (r) => r.fetchOvertimeRecords(companyId: 3, status: 'pending'),
          method: 'GET',
          path: ApiEndpoints.overtimeRecordFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchOvertimeRecordDetail',
          (r) => r.fetchOvertimeRecordDetail(8),
          method: 'GET',
          path: ApiEndpoints.overtimeRecordDetail('8'),
        ),
        ApiCase(
          'createOvertimeRecord',
          (r) => r.createOvertimeRecord({'hours': 2}),
          method: 'POST',
          path: ApiEndpoints.overtimeRecordCreate,
          body: {'hours': 2},
        ),
        ApiCase(
          'updateOvertimeRecord',
          (r) => r.updateOvertimeRecord(8, {'hours': 2}),
          method: 'PATCH',
          path: ApiEndpoints.overtimeRecordUpdate('8'),
        ),
        ApiCase(
          'deleteOvertimeRecord',
          (r) => r.deleteOvertimeRecord(8),
          method: 'DELETE',
          path: ApiEndpoints.overtimeRecordDelete('8'),
        ),
        ApiCase(
          'approveOrRejectOvertimeRecord',
          (r) => r.approveOrRejectOvertimeRecord(
            8,
            status: 'approved',
            remarks: 'ok',
          ),
          method: 'PATCH',
          path: ApiEndpoints.overtimeRecordApprove('8'),
          body: {'status': 'approved', 'remarks': 'ok'},
        ),
        ApiCase(
          'fetchOvertimeRecordHistoryById',
          (r) => r.fetchOvertimeRecordHistoryById(8),
          method: 'GET',
          path: ApiEndpoints.overtimeRecordHistoryById('8'),
          ok: historyOk,
        ),
      ],
    );
  });

  group('WorkshiftsRepository', () {
    testRepository<WorkshiftsRepository>(
      (api) => WorkshiftsRepository(apiService: api),
      [
        ApiCase(
          'fetchUtils',
          (r) => r.fetchUtils(companyId: 3, location: true),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsUtils,
        ),
        ApiCase(
          'fetchWorkshifts',
          (r) => r.fetchWorkshifts(companyId: 3),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsFetch,
          ok: emptyPage,
        ),
        ApiCase(
          'fetchWorkshiftDetail',
          (r) => r.fetchWorkshiftDetail(2),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsDetails('2'),
        ),
        ApiCase(
          'fetchWorkshiftEmployees',
          (r) => r.fetchWorkshiftEmployees(workshiftId: 2, search: 'a'),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsEmployees('2'),
          ok: emptyPage,
        ),
        ApiCase(
          'createWorkshift',
          (r) => r.createWorkshift({'name': 'Morning'}),
          method: 'POST',
          path: ApiEndpoints.attendanceWorkshiftsCreate,
          body: {'name': 'Morning'},
        ),
        ApiCase(
          'updateWorkshift',
          (r) => r.updateWorkshift(2, {'name': 'Morning'}),
          method: 'PATCH',
          path: ApiEndpoints.attendanceWorkshiftsUpdate('2'),
        ),
        ApiCase(
          'deleteWorkshift',
          (r) => r.deleteWorkshift(2),
          method: 'DELETE',
          path: ApiEndpoints.attendanceWorkshiftsDelete('2'),
        ),
        ApiCase(
          'fetchHistoryById',
          (r) => r.fetchHistoryById(2),
          method: 'GET',
          path: ApiEndpoints.attendanceWorkshiftsHistoryById('2'),
          ok: historyOk,
        ),
      ],
    );
  });
}
