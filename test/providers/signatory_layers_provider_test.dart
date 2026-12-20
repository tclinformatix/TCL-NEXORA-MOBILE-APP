import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/signatory_layer_models.dart';
import 'package:nexora/providers/leaveManagementProviders/signatory_layers_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/fake_signatory_layer_repository.dart';

void main() {
  late FakeSignatoryLayerRepository repository;
  late SignatoryLayersProvider provider;

  setUp(() {
    repository = FakeSignatoryLayerRepository();
    provider = SignatoryLayersProvider(repository: repository);
  });

  Future<void> walkToLayers() async {
    await provider.fetchStep();
    await provider.selectCompany(kTestCompany);
    await provider.selectLocation(kTestLocation);
    await provider.selectLeaveType(kTestLeaveType);
  }

  test('starts on the company step and loads its list', () async {
    await provider.fetchStep();

    expect(provider.step, SignatoryLayerStep.company);
    expect(provider.listStatus, DataUiStatus.loaded);
    expect(provider.companies, [kTestCompany]);
    expect(provider.labelFor(SignatoryLayerStep.company), 'Company');
  });

  test('picking through the steps relabels the breadcrumb', () async {
    await walkToLayers();

    expect(provider.step, SignatoryLayerStep.layers);
    expect(
      provider.labelFor(SignatoryLayerStep.company),
      'Tanvir Constructions Limited',
    );
    expect(provider.labelFor(SignatoryLayerStep.location), 'Head Office');
    expect(provider.labelFor(SignatoryLayerStep.leaveType), 'Casual Leave');
    expect(
      provider.labelFor(SignatoryLayerStep.layers),
      SignatoryLayerStep.layers.label,
    );
  });

  test('the layer list is fetched with all three mandatory ids', () async {
    await walkToLayers();

    expect(repository.layerCalls.single, {
      'companyId': 1,
      'locationId': 20,
      'policyId': 3,
      'departmentId': null,
      'search': null,
      'page': 1,
    });
    expect(provider.layers.single.id, 1);
  });

  test('going back forgets the selections made from that step on', () async {
    await walkToLayers();
    final locationCallsBefore = repository.locationCalls;

    await provider.goToStep(SignatoryLayerStep.location);

    expect(provider.step, SignatoryLayerStep.location);
    expect(provider.selectedCompany, kTestCompany);
    expect(provider.selectedLocation, isNull);
    expect(provider.selectedLeaveType, isNull);
    expect(provider.labelFor(SignatoryLayerStep.location), 'Location');
    expect(provider.labelFor(SignatoryLayerStep.leaveType), 'Leave Type');
    expect(
      provider.labelFor(SignatoryLayerStep.company),
      'Tanvir Constructions Limited',
    );
    expect(repository.locationCalls, locationCallsBefore + 1);
    expect(provider.layers, isEmpty);
  });

  test('going back to the first step clears everything', () async {
    await walkToLayers();

    await provider.goToStep(SignatoryLayerStep.company);

    expect(provider.selectedCompany, isNull);
    expect(provider.labelFor(SignatoryLayerStep.company), 'Company');
    expect(provider.companies, [kTestCompany]);
  });

  test('only earlier steps can be jumped to', () async {
    await provider.fetchStep();
    await provider.selectCompany(kTestCompany);
    final locationCalls = repository.locationCalls;

    await provider.goToStep(SignatoryLayerStep.location);
    await provider.goToStep(SignatoryLayerStep.layers);

    expect(provider.step, SignatoryLayerStep.location);
    expect(provider.selectedCompany, kTestCompany);
    expect(repository.locationCalls, locationCalls);
  });

  test('a late response from an abandoned step is ignored', () async {
    await provider.fetchStep();
    final slowLocations =
        Completer<SignatoryLayerPageModel<SignatoryLayerLocationModel>>();
    repository.locations = () => slowLocations.future;

    final selecting = provider.selectCompany(kTestCompany);
    await provider.goToStep(SignatoryLayerStep.company);
    slowLocations.complete(pageOf([kTestLocation]));
    await selecting;

    expect(provider.step, SignatoryLayerStep.company);
    expect(provider.locations, isEmpty);
    expect(provider.companies, [kTestCompany]);
    expect(provider.listStatus, DataUiStatus.loaded);
  });

  test('the department filter is sent to the layer list', () async {
    await walkToLayers();
    expect(provider.filterStatus, DataUiStatus.loaded);
    expect(provider.filterDepartments, [kTestDepartment]);

    await provider.selectDepartment(7);

    expect(repository.layerCalls.last['departmentId'], 7);
    expect(provider.selectedDepartmentId, 7);
    expect(provider.filterDepartments, [kTestDepartment]);
  });

  test('leaving the layer step drops the department filter', () async {
    await walkToLayers();
    await provider.selectDepartment(7);

    await provider.goToStep(SignatoryLayerStep.leaveType);
    await provider.selectLeaveType(kTestLeaveType);

    expect(provider.selectedDepartmentId, isNull);
    expect(repository.layerCalls.last['departmentId'], isNull);
  });

  test('resetting filters refetches without the department', () async {
    await walkToLayers();
    await provider.selectDepartment(7);

    await provider.resetFilters();

    expect(provider.selectedDepartmentId, isNull);
    expect(repository.layerCalls.last['departmentId'], isNull);
  });

  test('an empty page is reported as empty', () async {
    repository.companies = () async => pageOf(<SignatoryLayerCompanyModel>[]);

    await provider.fetchStep();

    expect(provider.listStatus, DataUiStatus.empty);
    expect(provider.currentItemCount, 0);
  });

  test('a failed fetch surfaces the API message', () async {
    repository.companies = () async =>
        throw ApiException(statusCode: 403, message: 'Not allowed');

    await provider.fetchStep();

    expect(provider.listStatus, DataUiStatus.error);
    expect(provider.listError, 'Not allowed');
  });

  test('the next page of the step on screen keeps its filters', () async {
    repository.layers = () async => SignatoryLayerPageModel(
      count: 2,
      totalPages: 2,
      currentPage: 1,
      pageSize: 1,
      next: null,
      previous: null,
      results: [testLayer(repository.layerCalls.last['page'] == 2 ? 2 : 1)],
    );
    await walkToLayers();
    await provider.selectDepartment(7);

    await provider.list.loadMore();

    expect(repository.layerCalls.last['page'], 2);
    expect(repository.layerCalls.last['departmentId'], 7);
    expect(provider.layers.map((layer) => layer.id), [1, 2]);
    expect(provider.list.hasMore, isFalse);
  });

  test('search is scoped to the step and cleared when it changes', () async {
    await walkToLayers();
    await provider.handleSearch('  jahid ');
    expect(repository.layerCalls.last['search'], 'jahid');

    await provider.goToStep(SignatoryLayerStep.leaveType);

    expect(provider.searchQuery, isNull);
  });
}
