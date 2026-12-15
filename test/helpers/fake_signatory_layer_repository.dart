import 'package:dio/dio.dart' show CancelToken;
import 'package:nexora/models/leaveManagement/signatory_layer_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/leaveManagementRepositories/signatory_layer_repository.dart';
import 'package:nexora/services/api_service.dart';

SignatoryLayerPageModel<T> pageOf<T>(List<T> items) {
  return SignatoryLayerPageModel<T>(
    count: items.length,
    totalPages: 1,
    currentPage: 1,
    pageSize: 20,
    next: null,
    previous: null,
    results: items,
  );
}

const kTestCompany = SignatoryLayerCompanyModel(
  id: 1,
  name: 'Tanvir Constructions Limited',
  shortName: 'TCL',
);
const kTestLocation = SignatoryLayerLocationModel(id: 20, name: 'Head Office');
const kTestLeaveType = SignatoryLayerLeaveTypeModel(
  id: 3,
  leaveType: 'Casual Leave',
);
const kTestMedicalLeave = SignatoryLayerLeaveTypeModel(
  id: 4,
  leaveType: 'Medical Leave',
);
const kTestDepartment = SignatoryLayerDepartmentModel(
  id: 7,
  name: 'HR & Admin',
);
const kTestAlice = SignatoryLayerEmployeeModel(
  employeeId: 'E1',
  name: 'Alice Smith',
  designation: 'Manager',
  department: 'HR',
);
const kTestBob = SignatoryLayerEmployeeModel(
  employeeId: 'E2',
  name: 'Bob Jones',
  designation: 'Engineer',
  department: 'IT',
);

SignatoryLayerListItemModel testLayer(int id) => SignatoryLayerListItemModel(
  id: id,
  leavePolicy: kTestLeaveType,
  layer: id,
  location: kTestLocation,
  department: null,
  signatoryCount: 0,
  signatories: const [],
);

UtilsPaginatedList<T> _utilsPage<T>(List<T> items) =>
    UtilsPaginatedList<T>(count: items.length, next: null, results: items);

/// Serves canned pages; each main list can be swapped per test to delay or
/// fail it. `fetchUtils` answers whichever flags are requested.
class FakeSignatoryLayerRepository implements SignatoryLayerRepository {
  @override
  BackendSource get backend => BackendSource.hrm;

  int companyCalls = 0;
  int locationCalls = 0;
  final layerCalls = <Map<String, Object?>>[];

  Future<SignatoryLayerPageModel<SignatoryLayerCompanyModel>> Function()
  companies = () async => pageOf([kTestCompany]);
  Future<SignatoryLayerPageModel<SignatoryLayerLocationModel>> Function()
  locations = () async => pageOf([kTestLocation]);
  Future<SignatoryLayerPageModel<SignatoryLayerLeaveTypeModel>> Function()
  leaveTypes = () async => pageOf([kTestLeaveType]);
  Future<SignatoryLayerPageModel<SignatoryLayerListItemModel>> Function()
  layers = () async => pageOf([testLayer(1)]);

  @override
  Future<SignatoryLayerPageModel<SignatoryLayerCompanyModel>> fetchCompanies({
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    companyCalls++;
    return companies();
  }

  @override
  Future<SignatoryLayerPageModel<SignatoryLayerLocationModel>> fetchLocations({
    required int companyId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    locationCalls++;
    return locations();
  }

  @override
  Future<SignatoryLayerPageModel<SignatoryLayerLeaveTypeModel>>
  fetchLeaveTypes({
    required int companyId,
    required int locationId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => leaveTypes();

  @override
  Future<SignatoryLayerPageModel<SignatoryLayerListItemModel>> fetchLayers({
    required int companyId,
    required int locationId,
    required int policyId,
    int? departmentId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    layerCalls.add({
      'companyId': companyId,
      'locationId': locationId,
      'policyId': policyId,
      'departmentId': departmentId,
      'search': search,
      'page': page,
    });
    return layers();
  }

  @override
  Future<SignatoryLayerUtilsModel> fetchUtils({
    bool staticData = false,
    int? companyId,
    int? locationId,
    bool leave = false,
    String? leaveSearch,
    bool location = false,
    String? locationSearch,
    bool department = false,
    String? departmentSearch,
    bool employee = false,
    String? employeeSearch,
    Map<String, dynamic>? pageParams,
  }) async {
    return SignatoryLayerUtilsModel(
      companies: staticData ? const [kTestCompany] : const [],
      leaveTypes: leave
          ? _utilsPage(const [kTestLeaveType, kTestMedicalLeave])
          : null,
      locations: location ? _utilsPage(const [kTestLocation]) : null,
      departments: department ? _utilsPage(const [kTestDepartment]) : null,
      employees: employee ? _utilsPage(const [kTestAlice, kTestBob]) : null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
