// Manual attendance and employee holidays, through the app's own providers
// and repositories, on sample data and on a failing server.
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/attendance/holiday_models.dart';
import 'package:nexora/providers/attendanceProviders/employee_specific_holiday_provider.dart';
import 'package:nexora/providers/attendanceProviders/manual_attendance_provider.dart';

import '../helpers/provider_world.dart';

void main() {
  providerTest('manual attendance: filters, pages, forms and bulk work', (
    w,
    backend,
  ) async {
    final p = w.read<ManualAttendanceProvider>();
    await w.run(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.run(() => p.fetchUtils(force: true));
    await w.run(() => p.selectCompany(1));
    await w.run(() => p.selectLocation(1));
    await w.run(() => p.searchFilterLocations('Dhaka'));
    await w.run(p.loadMoreFilterLocations);
    await w.run(() => p.selectDepartment(1));
    await w.run(() => p.searchFilterDepartments('Eng'));
    await w.run(p.loadMoreFilterDepartments);
    await w.run(() => p.selectEmployee('TCL-0001'));
    await w.run(() => p.searchFilterEmployees('Rahim'));
    await w.run(p.loadMoreFilterEmployees);
    await w.run(() => p.selectStatus('present'));
    await w.run(() => p.selectDate(DateTime(2026, 12, 1)));
    await w.run(() => p.handleSearch('Rahim'));
    await w.run(p.clearSearch);
    await w.run(() => p.fetchList(page: 1));
    await w.run(p.goToNextPage);
    await w.run(p.goToLastPage);
    await w.run(p.goToPreviousPage);
    await w.run(p.goToFirstPage);
    await w.run(() => p.jumpToPage(2));
    await w.run(() => p.changePageSize(50));

    final data = {
      'employee_id': 'TCL-0001',
      'date': '2026-12-01',
      'status': 'present',
      'company_id': 1,
    };
    final created = await w.run(() => p.createAttendance(data));
    final updated = await w.run(() => p.updateAttendance({...data, 'id': 1}));
    expect(created, backend == Backend.sampleData);
    expect(updated, backend == Backend.sampleData);

    await w.run(p.loadFormEntities);
    await w.run(() => p.searchFormEmployees('Rahim'));
    await w.run(p.loadMoreFormEmployees);
    await w.run(p.loadMoreFormLeavePolicies);

    await w.run(() => p.loadBulkForm(companyId: 1, date: '2026-12-01'));
    await w.run(
      () => p.reloadBulkFormForLocation(
        companyId: 1,
        locationId: 1,
        date: '2026-12-01',
      ),
    );
    await w.run(
      () => p.reloadBulkFormEmployees(
        companyId: 1,
        locationId: 1,
        departmentId: 1,
        date: '2026-12-01',
        search: 'R',
      ),
    );
    await w.run(
      () => p.loadMoreBulkFormEmployees(
        companyId: 1,
        locationId: 1,
        departmentId: 1,
        date: '2026-12-01',
      ),
    );
    final bulk = await w.run(
      () => p.submitBulkUpdate({
        'company_id': 1,
        'date': '2026-12-01',
        'employees': [],
      }),
    );
    if (backend == Backend.failing) expect(bulk, isNull);
    p.resetBulkUpdateState();

    final uploaded = await w.run(p.uploadBulkFile);
    expect(uploaded, isNull, reason: 'no file was picked');
    p.clearBulkFile();
    p.resetBulkUploadState();

    await w.run(p.resetFilters);
    p.restoreNavigationState(const {'page': 2, 'search': 'R'});
    p.resetDataAndState();
  });

  providerTest('employee holidays: filters, pages, forms and bulk update', (
    w,
    backend,
  ) async {
    final p = w.read<EmployeeSpecificHolidayProvider>();
    await w.run(
      () => p.checkActionPermissions(context: w.context, forceRefresh: true),
    );
    await w.run(() => p.fetchUtils(force: true));
    await w.run(() => p.selectCompany(1));
    await w.run(() => p.selectLocation(1));
    await w.run(() => p.selectDepartment(1));
    await w.run(() => p.selectDesignation(1));
    await w.run(() => p.selectEmployee('TCL-0001'));
    for (final entity in HolidayFormEntity.values) {
      await w.run(() => p.searchFilterEntity(entity, 'a'));
      await w.run(() => p.loadMoreFilterEntity(entity));
      p.filterIsLoadingMore(entity);
      p.formIsLoadingMore(entity);
      await w.run(
        () => p.searchFormEntity(
          entity: entity,
          companyId: 1,
          locationId: 1,
          departmentId: 1,
          query: 'a',
        ),
      );
      await w.run(
        () => p.loadMoreFormEntity(
          entity: entity,
          companyId: 1,
          locationId: 1,
          departmentId: 1,
        ),
      );
    }
    await w.run(() => p.handleSearch('Eid'));
    await w.run(() => p.fetchHolidays(page: 1, force: true));
    await w.run(p.goToNextPage);
    await w.run(p.goToPreviousPage);
    await w.run(p.goToFirstPage);
    await w.run(() => p.jumpToPage(2));
    await w.run(() => p.changePageSize(50));

    final updated = await w.run(
      () => p.updateHoliday(1, {
        'days': ['2026-12-16'],
      }),
    );
    expect(updated, backend == Backend.sampleData);
    await w.run(() => p.fetchHistory(1, force: true));

    await w.run(
      () => p.loadFormOptions(companyId: 1, locationId: 1, departmentId: 1),
    );
    await w.run(
      () => p.reloadFormDependents(
        companyId: 1,
        locationId: 1,
        departmentId: 1,
        includeDepartment: true,
      ),
    );
    final employee = HolidayEmployeeOptionModel.fromJson(const {
      'employee_id': 'TCL-0001',
      'first_name': 'Rahim',
      'middle_name': '',
      'last_name': 'Uddin',
    });
    final result = await w.run(
      () => p.submitBulkUpdate([employee], ['2026-12-16']),
    );
    if (backend == Backend.failing) expect(result, isNull);

    await w.run(p.resetFilters);
    p.restoreNavigationState(const {'page': 2, 'search': 'Eid'});
    p.resetDataAndState();
  });
}
