import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_leave_request_models.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_balance_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/utils/common_primitives.dart';

/// The documented sample response (Casual + Medical leave, year 2026).
final _sample = MyLeaveBalanceModel.listFromJson([
  {
    'id': 2859,
    'year': 2026,
    'policy_name': 'Casual Leave',
    'total_used_days': 1,
    'annual_leave_entitlement': 10,
    'carry_forward_balance': 0,
    'leave_balance': 9,
    'pending_leave_days': 9,
    'usable_leave_days': 0,
  },
  {
    'id': 2860,
    'year': 2026,
    'policy_name': 'Medical Leave',
    'total_used_days': 1,
    'annual_leave_entitlement': 14,
    'carry_forward_balance': 0,
    'leave_balance': 13,
    'pending_leave_days': 9,
    'usable_leave_days': 4,
  },
]);

class _FakeRepository implements MyLeaveRequestRepository {
  final List<Map<String, int?>> balanceCalls = [];
  List<MyLeaveBalanceModel> response = _sample;

  @override
  Future<MyLeaveRequestUtilsResponse> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
  }) async => const MyLeaveRequestUtilsResponse(
    companies: [
      EmployeeLeaveCompanyModel(id: 1, name: 'Alpha', shortName: 'A'),
      EmployeeLeaveCompanyModel(id: 2, name: 'Beta', shortName: 'B'),
    ],
    statuses: {},
  );

  @override
  Future<List<MyLeaveBalanceModel>> fetchLeaveBalances({
    int? year,
    int? companyId,
  }) async {
    balanceCalls.add({'year': year, 'companyId': companyId});
    return response;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late MyLeaveBalanceProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = MyLeaveBalanceProvider(repository: repository);
  });

  test('model parses the documented response', () {
    final casual = _sample.first;
    expect(casual.policyName, 'Casual Leave');
    expect(casual.usableLeaveDays, 0);
    expect(casual.bookableFraction, 0);
    expect(casual.utilizedFraction, closeTo(0.1, 1e-9));
    expect(_sample.last.bookableFraction, closeTo(4 / 14, 1e-9));
    // A non-list payload is treated as "no balances".
    expect(MyLeaveBalanceModel.listFromJson({'error': 'x'}), isEmpty);
  });

  test('fetchUtils picks the first company and the current year', () async {
    await provider.fetchUtils();

    expect(provider.selectedCompanyId, 1);
    expect(provider.selectedYear, DateTime.now().year);
    expect(provider.balanceStatus, DataUiStatus.loaded);
    expect(repository.balanceCalls.single, {
      'year': DateTime.now().year,
      'companyId': 1,
    });
  });

  test(
    'dashboard totals match the web dashboard for the sample data',
    () async {
      await provider.fetchUtils();

      expect(provider.totalUsable, 4);
      expect(provider.totalUtilized, 2);
      expect(provider.totalPending, 18);
      expect(provider.totalBalance, 22);
      expect(provider.totalEntitlement, 24);
      expect(provider.utilizationPercent.toStringAsFixed(1), '8.3');
    },
  );

  test('year and company changes refetch; reset restores defaults', () async {
    await provider.fetchUtils();
    await provider.selectYear(2025);
    await provider.selectCompany(2);

    expect(repository.balanceCalls.last, {'year': 2025, 'companyId': 2});
    expect(provider.years, hasLength(6));

    await provider.resetFilters();
    expect(repository.balanceCalls.last, {
      'year': DateTime.now().year,
      'companyId': 1,
    });
  });

  test('an empty response is the empty state, not an error', () async {
    repository.response = const [];
    await provider.fetchUtils();

    expect(provider.balanceStatus, DataUiStatus.empty);
    expect(provider.utilizationPercent, 0);
  });
}
