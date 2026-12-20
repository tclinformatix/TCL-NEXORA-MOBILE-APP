import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_department_type_models.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_department_type_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException typeApiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<DepartmentTypeCompany> defaultTypeCompanies = [
  DepartmentTypeCompany(id: 1, name: 'Tanvir Constructions', shortName: 'TCL'),
  DepartmentTypeCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

DepartmentTypeModel typeRow({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Engineering',
  String description = '',
}) => DepartmentTypeModel(
  id: id,
  companyId: companyId,
  companyName: companyName,
  departmentType: name,
  description: description,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Company 1's three types: one with a description, two without.
List<DepartmentTypeModel> defaultDepartmentTypes() => [
  typeRow(
    id: 3,
    name: 'Engineering',
    description: 'Design, build and site engineering teams.',
  ),
  typeRow(id: 2, name: 'Finance & Accounts'),
  typeRow(id: 1, name: 'HR & Admin'),
];

/// Serves the utils and the list per company; records what it was asked. A name
/// search is applied to the list so a test can see results narrow.
class FakeDepartmentTypeRepository extends Fake
    implements CompanyDepartmentTypeRepository {
  final Map<int, List<DepartmentTypeModel>> typesByCompany;
  List<DepartmentTypeCompany> companies;

  FakeDepartmentTypeRepository({
    Map<int, List<DepartmentTypeModel>>? typesByCompany,
    List<DepartmentTypeCompany>? companies,
  }) : typesByCompany =
           typesByCompany ??
           {
             1: defaultDepartmentTypes(),
             2: [
               typeRow(
                 id: 9,
                 companyId: 2,
                 companyName: 'Apex Textiles',
                 name: 'Weaving',
               ),
             ],
           },
       companies = companies ?? defaultTypeCompanies;

  /// One map per `fetchDepartmentTypes` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  int utilsCalls = 0;
  final List<DepartmentTypeFormData> created = [];
  final List<({int id, DepartmentTypeFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> historyRequests = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;

  /// When true, `fetchDepartmentTypes` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<DepartmentTypeListResponseModel>> pendingLists = [];

  DepartmentTypeListResponseModel page(
    List<DepartmentTypeModel> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <DepartmentTypeModel>[]
        : all.skip(start).take(pageSize).toList();
    return DepartmentTypeListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<DepartmentTypeUtilsResponse> fetchUtils() async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return DepartmentTypeUtilsResponse(companies: companies);
  }

  @override
  Future<DepartmentTypeListResponseModel> fetchDepartmentTypes({
    required int companyId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <DepartmentTypeModel>[
      for (final item
          in typesByCompany[companyId] ?? const <DepartmentTypeModel>[])
        if (search == null ||
            item.departmentType.toLowerCase().contains(search.toLowerCase()))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<DepartmentTypeListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<DepartmentTypeModel> createDepartmentType(
    DepartmentTypeFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return typeRow(id: 100 + created.length, name: data.departmentType);
  }

  @override
  Future<DepartmentTypeModel> updateDepartmentType(
    int pk,
    DepartmentTypeFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    return typeRow(id: pk, name: data.departmentType);
  }

  @override
  Future<void> deleteDepartmentType(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<AuditHistoryByIdResponse<DepartmentTypeHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'DepartmentType',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: DepartmentTypeHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingDepartmentTypeRepository extends Fake
    implements CompanyDepartmentTypeRepository {
  @override
  Future<DepartmentTypeUtilsResponse> fetchUtils() =>
      Future.error(StateError('offline'));

  @override
  Future<DepartmentTypeListResponseModel> fetchDepartmentTypes({
    required int companyId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<DepartmentTypeModel> createDepartmentType(
    DepartmentTypeFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<DepartmentTypeModel> updateDepartmentType(
    int pk,
    DepartmentTypeFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteDepartmentType(int pk) =>
      Future.error(StateError('offline'));
}
