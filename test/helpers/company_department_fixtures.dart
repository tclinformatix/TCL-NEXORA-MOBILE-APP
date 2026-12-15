import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_department_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_department_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException deptApiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<CompanyDepartmentCompany> defaultDepartmentCompanies = [
  CompanyDepartmentCompany(
    id: 1,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  CompanyDepartmentCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

CompanyDepartmentListItem departmentRow({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Civil Engineering',
  String code = '',
  String prefix = '101',
  int? locationId,
  String location = '',
  int? parentId,
  String parent = '',
  List<int> typeIds = const [],
  List<String> types = const [],
}) => CompanyDepartmentListItem(
  id: id,
  name: name,
  departmentCode: code,
  departmentIdPrefix: prefix,
  companyId: companyId,
  companyName: companyName,
  locationId: locationId,
  locationName: location,
  parentDepartmentId: parentId,
  parentDepartmentName: parent,
  departmentTypeIds: typeIds,
  departmentTypeNames: types,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Company 1's three departments: a full one, one with no location, and one
/// under a parent.
List<CompanyDepartmentListItem> defaultDepartments() => [
  departmentRow(
    id: 3,
    name: 'Civil Engineering',
    code: 'DEP-CIV-003',
    prefix: '101',
    locationId: 1,
    location: 'Ashulia Plant',
    typeIds: [3],
    types: ['Engineering'],
  ),
  departmentRow(
    id: 2,
    name: 'Finance',
    code: 'DEP-FIN-002',
    prefix: '0',
    typeIds: [2],
    types: ['Finance & Accounts'],
  ),
  departmentRow(
    id: 1,
    name: 'Store',
    code: 'DEP-STO-001',
    prefix: '7',
    locationId: 2,
    location: 'Dhaka HQ',
    parentId: 3,
    parent: 'Civil Engineering',
    typeIds: [1, 2],
    types: ['HR & Admin', 'Finance & Accounts'],
  ),
];

DepartmentEmployee employeeRow({
  required String id,
  String name = '',
  String status = 'Active',
  String designation = '',
  String location = '',
  DateTime? joined,
}) => DepartmentEmployee(
  employeeId: id,
  name: name,
  status: status,
  designationTitle: designation,
  workingLocationName: location,
  joiningDate: joined,
);

/// Three people in department 3.
List<DepartmentEmployee> defaultDepartmentEmployees() => [
  employeeRow(
    id: 'EMP-001',
    name: 'Rahim Uddin',
    designation: 'Site Engineer',
    location: 'Ashulia Plant',
    joined: DateTime(2021, 3, 1),
  ),
  employeeRow(
    id: 'EMP-002',
    name: 'Karim Ali',
    status: 'On Leave',
    designation: 'Foreman',
    location: 'Ashulia Plant',
    joined: DateTime(2022, 6, 15),
  ),
  employeeRow(
    id: 'EMP-003',
    name: 'Salma Khatun',
    designation: 'Surveyor',
    location: 'Dhaka HQ',
    joined: DateTime(2023, 1, 10),
  ),
];

CompanyDepartmentDetailModel departmentDetails({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Civil Engineering',
  String code = '',
  String prefix = '101',
  int? locationId,
  String location = '',
  int? parentId,
  String parent = '',
  List<int> typeIds = const [],
  List<String> types = const [],
  String description = '',
  List<DepartmentEmployee> employees = const [],
}) => CompanyDepartmentDetailModel(
  id: id,
  name: name,
  departmentCode: code,
  departmentIdPrefix: prefix,
  companyId: companyId,
  companyName: companyName,
  locationId: locationId,
  locationName: location,
  parentDepartmentId: parentId,
  parentDepartmentName: parent,
  departmentTypeIds: typeIds,
  departmentTypeNames: types,
  description: description,
  employeeCount: employees.length,
  employees: employees,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// The record behind department 3: a full one with three people in it.
CompanyDepartmentDetailModel defaultDepartmentDetails({int id = 3}) =>
    departmentDetails(
      id: id,
      name: 'Civil Engineering',
      code: 'DEP-CIV-003',
      prefix: '101',
      locationId: 1,
      location: 'Ashulia Plant',
      typeIds: [3],
      types: ['Engineering'],
      description: 'Plans, builds and inspects the civil works.',
      employees: defaultDepartmentEmployees(),
    );

// ── Option lists (the company-scoped utils) ──────────────────────────────────

const List<DepartmentLocationOption> defaultLocationOptions = [
  DepartmentLocationOption(id: 1, name: 'Ashulia Plant', locationCode: 'TCL-A'),
  DepartmentLocationOption(id: 2, name: 'Dhaka HQ', locationCode: 'TCL-D'),
];

const List<DepartmentParentOption> defaultParentOptions = [
  DepartmentParentOption(
    id: 3,
    name: 'Civil Engineering',
    departmentCode: 'DEP-CIV-003',
    locationName: 'Ashulia Plant',
  ),
  DepartmentParentOption(id: 2, name: 'Finance', departmentCode: 'DEP-FIN-002'),
];

const List<DepartmentTypeChoice> defaultTypeChoices = [
  DepartmentTypeChoice(id: 3, name: 'Engineering'),
  DepartmentTypeChoice(id: 2, name: 'Finance & Accounts'),
  DepartmentTypeChoice(id: 1, name: 'HR & Admin'),
];

const List<DepartmentEmployeeOption> defaultEmployeeOptions = [
  DepartmentEmployeeOption(
    employeeId: 'EMP-010',
    firstName: 'Nasrin',
    lastName: 'Akter',
    departmentName: 'Finance',
    designationTitle: 'Accountant',
  ),
  DepartmentEmployeeOption(
    employeeId: 'EMP-011',
    firstName: 'Jamal',
    lastName: 'Hossain',
    designationTitle: 'Clerk',
  ),
  DepartmentEmployeeOption(
    employeeId: 'EMP-012',
    firstName: 'Tania',
    middleName: 'Rahman',
    lastName: 'Sultana',
    departmentName: 'Store',
  ),
];

const List<DepartmentDesignationOption> defaultDesignationOptions = [
  DepartmentDesignationOption(
    id: 5,
    title: 'Senior Engineer',
    designationCode: 'SE',
  ),
  DepartmentDesignationOption(id: 6, title: 'Foreman'),
];

/// One request of `fetchOptions`, recorded.
class OptionsQuery {
  final int companyId;
  final Set<DepartmentOptionList> lists;
  final Map<DepartmentOptionList, String> search;
  final Map<String, dynamic>? pageParams;

  OptionsQuery(this.companyId, this.lists, this.search, this.pageParams);
}

/// Serves the utils, the lists per company, the options (paged and searched on
/// the label, like the server), and the details; records what it was asked.
class FakeCompanyDepartmentRepository extends Fake
    implements CompanyDepartmentRepository {
  final Map<int, List<CompanyDepartmentListItem>> departmentsByCompany;
  final Map<int, CompanyDepartmentDetailModel> detailsById;
  List<CompanyDepartmentCompany> companies;

  List<DepartmentLocationOption> locationOptions;
  List<DepartmentParentOption> parentOptions;
  List<DepartmentTypeChoice> typeChoices;
  List<DepartmentEmployeeOption> employeeOptions;
  List<DepartmentDesignationOption> designationOptions;

  /// How many options a page of any list holds.
  int optionPageSize;

  FakeCompanyDepartmentRepository({
    Map<int, List<CompanyDepartmentListItem>>? departmentsByCompany,
    Map<int, CompanyDepartmentDetailModel>? detailsById,
    List<CompanyDepartmentCompany>? companies,
    List<DepartmentLocationOption>? locationOptions,
    List<DepartmentParentOption>? parentOptions,
    List<DepartmentTypeChoice>? typeChoices,
    List<DepartmentEmployeeOption>? employeeOptions,
    List<DepartmentDesignationOption>? designationOptions,
    this.optionPageSize = 20,
  }) : departmentsByCompany =
           departmentsByCompany ??
           {
             1: defaultDepartments(),
             2: [
               departmentRow(
                 id: 9,
                 companyId: 2,
                 companyName: 'Apex Textiles',
                 name: 'Weaving',
                 code: 'DEP-WEA-009',
               ),
             ],
           },
       detailsById = detailsById ?? {3: defaultDepartmentDetails()},
       companies = companies ?? defaultDepartmentCompanies,
       locationOptions = locationOptions ?? [...defaultLocationOptions],
       parentOptions = parentOptions ?? [...defaultParentOptions],
       typeChoices = typeChoices ?? [...defaultTypeChoices],
       employeeOptions = employeeOptions ?? [...defaultEmployeeOptions],
       designationOptions =
           designationOptions ?? [...defaultDesignationOptions];

  /// One map per `fetchDepartments` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<OptionsQuery> optionQueries = [];
  int utilsCalls = 0;
  final List<CompanyDepartmentFormData> created = [];
  final List<List<CompanyDepartmentFormData>> bulkCreated = [];
  final List<({int id, CompanyDepartmentFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];
  final List<
    ({
      int companyId,
      int departmentId,
      List<String> employeeIds,
      int? designationId,
    })
  >
  assigned = [];
  final List<({int departmentId, List<String> employeeIds})> removed = [];

  /// Employees `assignEmployees` / `removeEmployees` leave alone, with a reason.
  final Set<String> skipOnAction = {};

  /// Thrown by the next create / update / delete / assign / remove when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? optionsError;

  /// When true, `fetchDepartments` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<CompanyDepartmentListResponseModel>> pendingLists = [];

  CompanyDepartmentListResponseModel page(
    List<CompanyDepartmentListItem> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <CompanyDepartmentListItem>[]
        : all.skip(start).take(pageSize).toList();
    return CompanyDepartmentListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<CompanyDepartmentUtilsResponse> fetchUtils() async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return CompanyDepartmentUtilsResponse(companies: companies);
  }

  /// One page of [all] for [list], searched on [label], as the server would.
  UtilsPaginatedList<T> _optionPage<T>(
    DepartmentOptionList list,
    List<T> all,
    String Function(T) label,
    OptionsQuery query,
  ) {
    final search = query.search[list]?.toLowerCase();
    final matching = [
      for (final item in all)
        if (search == null || label(item).toLowerCase().contains(search)) item,
    ];
    final page = int.tryParse('${query.pageParams?[list.pageKey] ?? 1}') ?? 1;
    final start = (page - 1) * optionPageSize;
    final results = matching.skip(start).take(optionPageSize).toList();
    final hasNext = start + optionPageSize < matching.length;
    return UtilsPaginatedList<T>(
      count: matching.length,
      next: hasNext
          ? 'https://api.test/utils/?company_id=${query.companyId}'
                '&${list.flag}=true&${list.pageKey}=${page + 1}'
          : null,
      results: results,
    );
  }

  @override
  Future<CompanyDepartmentOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DepartmentOptionList> lists,
    Map<DepartmentOptionList, String>? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final query = OptionsQuery(companyId, lists, search ?? {}, pageParams);
    optionQueries.add(query);
    final error = optionsError;
    if (error != null) throw error;
    return CompanyDepartmentOptionsResponse(
      locations: lists.contains(DepartmentOptionList.locations)
          ? _optionPage(
              DepartmentOptionList.locations,
              locationOptions,
              (o) => o.label,
              query,
            )
          : null,
      parentDepartments: lists.contains(DepartmentOptionList.parentDepartments)
          ? _optionPage(
              DepartmentOptionList.parentDepartments,
              parentOptions,
              (o) => o.label,
              query,
            )
          : null,
      departmentTypes: lists.contains(DepartmentOptionList.departmentTypes)
          ? _optionPage(
              DepartmentOptionList.departmentTypes,
              typeChoices,
              (o) => o.name,
              query,
            )
          : null,
      employees: lists.contains(DepartmentOptionList.employees)
          ? _optionPage(
              DepartmentOptionList.employees,
              employeeOptions,
              (o) => '${o.fullName} ${o.employeeId}',
              query,
            )
          : null,
      designations: lists.contains(DepartmentOptionList.designations)
          ? _optionPage(
              DepartmentOptionList.designations,
              designationOptions,
              (o) => o.label,
              query,
            )
          : null,
    );
  }

  @override
  Future<CompanyDepartmentListResponseModel> fetchDepartments({
    required int companyId,
    int? locationId,
    int? departmentTypeId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'location_id': locationId,
      'department_type_id': departmentTypeId,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <CompanyDepartmentListItem>[
      for (final item
          in departmentsByCompany[companyId] ??
              const <CompanyDepartmentListItem>[])
        if ((locationId == null || item.locationId == locationId) &&
            (departmentTypeId == null ||
                item.departmentTypeIds.contains(departmentTypeId)) &&
            (search == null ||
                item.name.toLowerCase().contains(search.toLowerCase())))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<CompanyDepartmentListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<CompanyDepartmentDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ??
        departmentDetails(id: pk, name: 'Department $pk', code: 'DEP-$pk');
  }

  @override
  Future<CompanyDepartmentDetailModel> createDepartment(
    CompanyDepartmentFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return departmentDetails(id: 100 + created.length, name: data.name);
  }

  @override
  Future<int> bulkCreateDepartments(
    List<CompanyDepartmentFormData> departments,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    bulkCreated.add(departments);
    return departments.length;
  }

  @override
  Future<CompanyDepartmentDetailModel> updateDepartment(
    int pk,
    CompanyDepartmentFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk];
    detailsById[pk] = departmentDetails(
      id: pk,
      companyId: previous?.companyId ?? data.companyId,
      companyName: previous?.companyName ?? '',
      name: data.name,
      code: previous?.departmentCode ?? '',
      prefix: data.departmentIdPrefix,
      locationId: data.locationId,
      parentId: data.parentDepartmentId,
      typeIds: data.departmentTypeIds,
      types: [
        for (final id in data.departmentTypeIds)
          typeChoices.where((t) => t.id == id).firstOrNull?.name ?? 'Type $id',
      ],
      description: data.description,
      employees: previous?.employees ?? const [],
    );
    return detailsById[pk]!;
  }

  @override
  Future<void> deleteDepartment(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<DepartmentEmployeeActionResult> assignEmployees({
    required int companyId,
    required int departmentId,
    required List<String> employeeIds,
    int? designationId,
  }) async {
    final error = mutationError;
    if (error != null) throw error;
    assigned.add((
      companyId: companyId,
      departmentId: departmentId,
      employeeIds: employeeIds,
      designationId: designationId,
    ));
    final done = [
      for (final id in employeeIds)
        if (!skipOnAction.contains(id)) id,
    ];
    // The department's page lists whoever is now in it.
    final details = detailsById[departmentId];
    if (details != null) {
      detailsById[departmentId] = departmentDetails(
        id: details.id,
        name: details.name,
        code: details.departmentCode,
        companyName: details.companyName,
        employees: [
          ...details.employees,
          for (final id in done)
            employeeRow(
              id: id,
              name: 'Assigned $id',
              designation: 'New joiner',
            ),
        ],
      );
    }
    return DepartmentEmployeeActionResult(
      message: 'Successfully assigned ${done.length} employee(s).',
      totalRequested: employeeIds.length,
      succeeded: done.length,
      skipped: [
        for (final id in employeeIds)
          if (skipOnAction.contains(id))
            DepartmentSkippedEmployee(
              employeeId: id,
              name: 'Skipped $id',
              reason: 'Employee and department belong to different companies',
            ),
      ],
    );
  }

  @override
  Future<DepartmentEmployeeActionResult> removeEmployees({
    required int departmentId,
    required List<String> employeeIds,
  }) async {
    final error = mutationError;
    if (error != null) throw error;
    removed.add((departmentId: departmentId, employeeIds: employeeIds));
    final done = [
      for (final id in employeeIds)
        if (!skipOnAction.contains(id)) id,
    ];
    final details = detailsById[departmentId];
    if (details != null) {
      detailsById[departmentId] = departmentDetails(
        id: details.id,
        name: details.name,
        code: details.departmentCode,
        companyName: details.companyName,
        description: details.description,
        locationId: details.locationId,
        location: details.locationName,
        typeIds: details.departmentTypeIds,
        types: details.departmentTypeNames,
        employees: [
          for (final e in details.employees)
            if (!done.contains(e.employeeId)) e,
        ],
      );
    }
    return DepartmentEmployeeActionResult(
      message: 'Successfully removed ${done.length} employee(s).',
      totalRequested: employeeIds.length,
      succeeded: done.length,
      skipped: [
        for (final id in employeeIds)
          if (skipOnAction.contains(id))
            DepartmentSkippedEmployee(
              employeeId: id,
              reason: 'Employee is not assigned to this department',
            ),
      ],
    );
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyDepartmentHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'CompanyDepartment',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyDepartmentHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingDepartmentRepository extends Fake
    implements CompanyDepartmentRepository {
  @override
  Future<CompanyDepartmentUtilsResponse> fetchUtils() =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyDepartmentOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DepartmentOptionList> lists,
    Map<DepartmentOptionList, String>? search,
    Map<String, dynamic>? pageParams,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyDepartmentListResponseModel> fetchDepartments({
    required int companyId,
    int? locationId,
    int? departmentTypeId,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyDepartmentDetailModel> fetchDetails(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyDepartmentDetailModel> createDepartment(
    CompanyDepartmentFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<int> bulkCreateDepartments(
    List<CompanyDepartmentFormData> departments,
  ) => Future.error(StateError('offline'));

  @override
  Future<CompanyDepartmentDetailModel> updateDepartment(
    int pk,
    CompanyDepartmentFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteDepartment(int pk) => Future.error(StateError('offline'));

  @override
  Future<DepartmentEmployeeActionResult> assignEmployees({
    required int companyId,
    required int departmentId,
    required List<String> employeeIds,
    int? designationId,
  }) => Future.error(StateError('offline'));

  @override
  Future<DepartmentEmployeeActionResult> removeEmployees({
    required int departmentId,
    required List<String> employeeIds,
  }) => Future.error(StateError('offline'));
}
