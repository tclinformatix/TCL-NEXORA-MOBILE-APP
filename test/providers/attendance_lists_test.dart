// The attendance lists as the user scrolls them: a new record takes the list to
// the top, an edit or delete keeps the rows on screen.
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/attendance/holiday_models.dart';
import 'package:nexora/models/attendance/workshifts_models.dart';
import 'package:nexora/providers/attendanceProviders/company_holiday_provider.dart';
import 'package:nexora/providers/attendanceProviders/workshift_details_provider.dart';
import 'package:nexora/repositories/attendanceRepositories/holiday_repository.dart';
import 'package:nexora/repositories/attendanceRepositories/workshifts_repository.dart';
import 'package:toastification/toastification.dart';

/// [total] rows cut into pages, as the server does it.
Map<String, dynamic> _page(
  Map<String, dynamic> Function(int n) row,
  int page,
  int pageSize, {
  int total = 75,
}) => {
  'count': total,
  'total_pages': (total / pageSize).ceil(),
  'current_page': page,
  'results': [
    for (var i = (page - 1) * pageSize; i < page * pageSize && i < total; i++)
      row(i + 1),
  ],
};

class _Workshifts extends Fake implements WorkshiftsRepository {
  final calls = <(int, int, String?)>[];

  @override
  Future<WorkshiftEmployeesResponseModel> fetchWorkshiftEmployees({
    required int workshiftId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((workshiftId, page!, search));
    return WorkshiftEmployeesResponseModel.fromJson(
      _page((n) => {'employee_id': 'E-$n'}, page, pageSize),
    );
  }
}

class _Holidays extends Fake implements HolidayRepository {
  final sizes = <int>[];

  @override
  Future<CompanyHolidayListResponseModel> fetchCompanyHolidays({
    required int companyId,
    int? locationId,
    int? page,
    String? search,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    sizes.add(pageSize);
    return CompanyHolidayListResponseModel.fromJson(
      _page((n) => {'id': n}, page!, pageSize),
    );
  }

  @override
  Future<CompanyHolidayDetailModel> createCompanyHoliday(
    Map<String, dynamic> data,
  ) async => CompanyHolidayDetailModel.fromJson(const {'id': 76});

  @override
  Future<CompanyHolidayDetailModel> updateCompanyHoliday(
    int id,
    Map<String, dynamic> data,
  ) async => CompanyHolidayDetailModel.fromJson({'id': id});
}

void main() {
  test(
    'the employees of a workshift keep their search while scrolling',
    () async {
      final repository = _Workshifts();
      final provider = WorkshiftDetailsProvider(repository: repository);

      await provider.fetchEmployees(7);
      await provider.searchEmployees(7, 'rahim');
      await provider.employeesList.loadMore();

      expect(repository.calls, [
        (7, 1, null),
        (7, 1, 'rahim'),
        (7, 2, 'rahim'),
      ]);
      expect(provider.employees, hasLength(60));
    },
  );

  testWidgets('a new holiday shows the top, an edit keeps the place', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
    final repository = _Holidays();
    final provider = CompanyHolidayProvider(repository: repository)
      ..restoreNavigationState({'company': 1});
    await provider.fetchHolidays();
    await provider.list.loadMore();

    expect(await provider.updateHoliday(40, const {}), isTrue);
    expect(provider.holidays, hasLength(60));

    expect(await provider.createHoliday(const {}), isTrue);
    expect(provider.holidays, hasLength(30));
    expect(repository.sizes, [30, 30, 60, 30]);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });
}
