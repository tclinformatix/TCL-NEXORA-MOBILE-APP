import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/leaveManagement/my_leave_request_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/leaveManagementProviders/my_leave_requests_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/my_leave_request_repository.dart';
import 'package:nexora/utils/common_primitives.dart';

/// Records the list-fetch arguments and serves canned utils/list responses.
class _FakeMyLeaveRequestRepository implements MyLeaveRequestRepository {
  final List<Map<String, dynamic>> listCalls = [];
  final List<int?> policyCompanyIds = [];

  @override
  Future<MyLeaveRequestUtilsResponse> fetchUtils({
    bool staticData = false,
    int? companyId,
    bool leave = false,
    String? leaveSearch,
    Map<String, dynamic>? leavePageParams,
  }) async {
    if (staticData) {
      return const MyLeaveRequestUtilsResponse(
        companies: [
          EmployeeLeaveCompanyModel(id: 1, name: 'Alpha', shortName: 'A'),
          EmployeeLeaveCompanyModel(id: 2, name: 'Beta', shortName: 'B'),
        ],
        statuses: {'Pending': 'Pending', 'Approved': 'Approved'},
      );
    }
    policyCompanyIds.add(companyId);
    return MyLeaveRequestUtilsResponse(
      companies: const [],
      statuses: const {},
      leavePolicies: UtilsPaginatedList(
        count: 1,
        next: null,
        results: [
          EmployeeLeaveEligiblePolicyModel(
            id: companyId! * 10,
            leaveType: 'Casual Leave',
            termsAndConditions: '',
            leaveDaysPerYear: 10,
            allowDocumentUpload: false,
            allowPreviousDate: false,
          ),
        ],
      ),
    );
  }

  @override
  Future<EmployeeLeaveRequestListResponse> fetchLeaveRequests({
    int? leavePolicyId,
    String? status,
    String? startDate,
    String? endDate,
    int? page,
    int pageSize = 20,
    String? search,
  }) async {
    listCalls.add({
      'leavePolicyId': leavePolicyId,
      'status': status,
      'startDate': startDate,
      'endDate': endDate,
      'page': page,
      'pageSize': pageSize,
      'search': search,
    });
    return const EmployeeLeaveRequestListResponse(
      count: 0,
      totalPages: 1,
      currentPage: 1,
      pageSize: 20,
      next: null,
      previous: null,
      results: [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeMyLeaveRequestRepository repository;
  late MyLeaveRequestsProvider provider;

  setUp(() {
    repository = _FakeMyLeaveRequestRepository();
    provider = MyLeaveRequestsProvider(repository: repository);
  });

  test(
    'fetchUtils selects the first company, loads its policies and lists',
    () async {
      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 1);
      expect(provider.filterLeavePolicies.single.id, 10);
      expect(provider.statusOptions.map((s) => s.key), ['Pending', 'Approved']);
      // The list has no company scope; it loads once, on page 1.
      expect(repository.listCalls.single['page'], 1);
      expect(provider.listStatus, DataUiStatus.empty);
    },
  );

  test(
    'changing company clears the policy filter and reloads the list',
    () async {
      await provider.fetchUtils();
      await provider.selectLeavePolicy(10);
      expect(repository.listCalls.last['leavePolicyId'], 10);

      await provider.selectCompany(2);

      expect(provider.selectedLeavePolicyId, isNull);
      expect(repository.policyCompanyIds.last, 2);
      expect(provider.filterLeavePolicies.single.id, 20);
      expect(repository.listCalls.last['leavePolicyId'], isNull);
    },
  );

  test(
    'filters, search and page size are all sent on the next fetch',
    () async {
      await provider.fetchUtils();
      await provider.selectStatus('Approved');
      await provider.selectStartDate('2026-09-01');
      await provider.selectEndDate('2026-09-30');
      await provider.handleSearch('fever');
      await provider.changePageSize(50);

      expect(repository.listCalls.last, {
        'leavePolicyId': null,
        'status': 'Approved',
        'startDate': '2026-09-01',
        'endDate': '2026-09-30',
        'page': 1,
        'pageSize': 50,
        'search': 'fever',
      });
      expect(provider.hasActiveFilters, isTrue);

      await provider.resetFilters();

      expect(provider.hasActiveFilters, isFalse);
      expect(repository.listCalls.last['status'], isNull);
      expect(repository.listCalls.last['search'], isNull);
      // Reset keeps the user's chosen page size.
      expect(repository.listCalls.last['pageSize'], 50);
    },
  );
}
