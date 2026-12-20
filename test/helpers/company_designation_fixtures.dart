import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/businessCompany/company_designation_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/repositories/businessCompanyRepositories/company_designation_repository.dart';
import 'package:nexora/utils/api_exception.dart';

ApiException desigApiError(String message, {int statusCode = 400}) =>
    ApiException(statusCode: statusCode, message: message);

const List<CompanyDesignationCompany> defaultDesignationCompanies = [
  CompanyDesignationCompany(
    id: 1,
    name: 'Tanvir Constructions',
    shortName: 'TCL',
  ),
  CompanyDesignationCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

CompanyDesignationListItem designationRow({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String title = 'Site Engineer',
  String code = '',
  int weight = 0,
  bool management = false,
  bool executive = false,
  String description = '',
  int employees = 0,
}) => CompanyDesignationListItem(
  id: id,
  title: title,
  designationCode: code,
  designationWeight: weight,
  isManagement: management,
  isExecutive: executive,
  description: description,
  companyId: companyId,
  companyName: companyName,
  employeeCount: employees,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 3, 14, 10, 30),
);

/// Company 1's three designations: an executive, a manager and a plain one.
List<CompanyDesignationListItem> defaultDesignations() => [
  designationRow(
    id: 3,
    title: 'Chief Executive',
    code: 'DSG-CEO-003',
    weight: 100,
    management: true,
    executive: true,
    employees: 1,
  ),
  designationRow(
    id: 2,
    title: 'Project Manager',
    code: 'DSG-PM-002',
    weight: 50,
    management: true,
    employees: 3,
  ),
  designationRow(
    id: 1,
    title: 'Site Engineer',
    code: 'DSG-SE-001',
    weight: 10,
    employees: 2,
  ),
];

DesignationEmployee employeeRow({
  required String id,
  String name = '',
  String status = 'Active',
  String department = '',
  String location = '',
  DateTime? joined,
}) => DesignationEmployee(
  employeeId: id,
  name: name,
  status: status,
  departmentName: department,
  workingLocationName: location,
  joiningDate: joined,
);

/// Three people holding designation 3.
List<DesignationEmployee> defaultDesignationEmployees() => [
  employeeRow(
    id: 'EMP-001',
    name: 'Rahim Uddin',
    department: 'Civil Engineering',
    location: 'Ashulia Plant',
    joined: DateTime(2021, 3, 1),
  ),
  employeeRow(
    id: 'EMP-002',
    name: 'Karim Ali',
    status: 'On Leave',
    department: 'Operations',
    location: 'Ashulia Plant',
    joined: DateTime(2022, 6, 15),
  ),
  employeeRow(
    id: 'EMP-003',
    name: 'Salma Khatun',
    department: 'Finance',
    location: 'Dhaka HQ',
    joined: DateTime(2023, 1, 10),
  ),
];

CompanyDesignationDetailModel designationDetails({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String title = 'Chief Executive',
  String code = '',
  int weight = 0,
  bool management = false,
  bool executive = false,
  String description = '',
  List<DesignationEmployee> employees = const [],
}) => CompanyDesignationDetailModel(
  id: id,
  title: title,
  designationCode: code,
  designationWeight: weight,
  isManagement: management,
  isExecutive: executive,
  description: description,
  companyId: companyId,
  companyName: companyName,
  employeeCount: employees.length,
  employees: employees,
  createdAt: DateTime(2025, 3, 14, 10, 30),
  updatedAt: DateTime(2025, 4, 2, 9, 5),
);

/// The record behind designation 3: an executive management role with three
/// people in it.
CompanyDesignationDetailModel defaultDesignationDetails({int id = 3}) =>
    designationDetails(
      id: id,
      title: 'Chief Executive',
      code: 'DSG-CEO-003',
      weight: 100,
      management: true,
      executive: true,
      description: 'Leads the company.',
      employees: defaultDesignationEmployees(),
    );

// ── Option lists (the company-scoped utils) ──────────────────────────────────

const List<DesignationDepartmentOption> defaultDepartmentOptions = [
  DesignationDepartmentOption(
    id: 3,
    name: 'Civil Engineering',
    departmentCode: 'DEP-CIV-003',
    locationName: 'Ashulia Plant',
  ),
  DesignationDepartmentOption(
    id: 2,
    name: 'Finance',
    departmentCode: 'DEP-FIN-002',
  ),
];

const List<DesignationEmployeeOption> defaultEmployeeOptions = [
  DesignationEmployeeOption(
    employeeId: 'EMP-010',
    firstName: 'Nasrin',
    lastName: 'Akter',
    departmentName: 'Finance',
    designationTitle: 'Accountant',
  ),
  DesignationEmployeeOption(
    employeeId: 'EMP-011',
    firstName: 'Jamal',
    lastName: 'Hossain',
    departmentName: 'Stores',
  ),
  DesignationEmployeeOption(
    employeeId: 'EMP-012',
    firstName: 'Tania',
    middleName: 'Rahman',
    lastName: 'Sultana',
    designationTitle: 'Clerk',
  ),
];

/// One request of `fetchOptions`, recorded.
class DesignationOptionsQuery {
  final int companyId;
  final Set<DesignationOptionList> lists;
  final Map<DesignationOptionList, String> search;
  final Map<String, dynamic>? pageParams;

  DesignationOptionsQuery(
    this.companyId,
    this.lists,
    this.search,
    this.pageParams,
  );
}

/// Serves the utils, the lists per company, the options (paged and searched on
/// the label, like the server), and the details; records what it was asked.
class FakeCompanyDesignationRepository extends Fake
    implements CompanyDesignationRepository {
  final Map<int, List<CompanyDesignationListItem>> designationsByCompany;
  final Map<int, CompanyDesignationDetailModel> detailsById;
  List<CompanyDesignationCompany> companies;

  List<DesignationDepartmentOption> departmentOptions;
  List<DesignationEmployeeOption> employeeOptions;

  /// How many options a page of any `utils` list holds.
  int optionPageSize;

  FakeCompanyDesignationRepository({
    Map<int, List<CompanyDesignationListItem>>? designationsByCompany,
    Map<int, CompanyDesignationDetailModel>? detailsById,
    List<CompanyDesignationCompany>? companies,
    List<DesignationDepartmentOption>? departmentOptions,
    List<DesignationEmployeeOption>? employeeOptions,
    this.optionPageSize = 20,
  }) : designationsByCompany =
           designationsByCompany ??
           {
             1: defaultDesignations(),
             2: [
               designationRow(
                 id: 9,
                 companyId: 2,
                 companyName: 'Apex Textiles',
                 title: 'Loom Operator',
                 code: 'DSG-LO-009',
               ),
             ],
           },
       detailsById = detailsById ?? {3: defaultDesignationDetails()},
       companies = companies ?? defaultDesignationCompanies,
       departmentOptions = departmentOptions ?? [...defaultDepartmentOptions],
       employeeOptions = employeeOptions ?? [...defaultEmployeeOptions];

  /// One map per `fetchDesignations` call, in order.
  final List<Map<String, dynamic>> listQueries = [];
  final List<DesignationOptionsQuery> optionQueries = [];
  int utilsCalls = 0;
  final List<CompanyDesignationFormData> created = [];
  final List<List<CompanyDesignationFormData>> bulkCreated = [];
  final List<({int id, CompanyDesignationFormData data})> updated = [];
  final List<int> deleted = [];
  final List<int> detailRequests = [];
  final List<int> historyRequests = [];
  final List<({int designationId, List<String> employeeIds})> assigned = [];

  /// One entry per `removeEmployees` call.
  final List<({int designationId, List<String> employeeIds})> removed = [];

  /// Employees `assignEmployees` / `removeEmployees` leave alone, with a reason.
  final Set<String> skipOnAction = {};

  /// Thrown by the next create / update / delete / assign when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? utilsError;
  ApiException? detailsError;
  ApiException? optionsError;

  /// When true, `fetchDesignations` waits for the test to complete it.
  bool deferList = false;
  final List<Completer<CompanyDesignationListResponseModel>> pendingLists = [];

  CompanyDesignationListResponseModel page(
    List<CompanyDesignationListItem> all,
    int page,
    int pageSize,
  ) {
    final totalPages = all.isEmpty ? 1 : (all.length / pageSize).ceil();
    final start = (page - 1) * pageSize;
    final results = start >= all.length
        ? <CompanyDesignationListItem>[]
        : all.skip(start).take(pageSize).toList();
    return CompanyDesignationListResponseModel(
      count: all.length,
      totalPages: totalPages,
      currentPage: page,
      pageSize: pageSize,
      results: results,
    );
  }

  @override
  Future<CompanyDesignationUtilsResponse> fetchUtils() async {
    utilsCalls++;
    final error = utilsError;
    if (error != null) throw error;
    return CompanyDesignationUtilsResponse(companies: companies);
  }

  /// One page of [all] for [list], searched on [label], as the server would.
  UtilsPaginatedList<T> _optionPage<T>(
    DesignationOptionList list,
    List<T> all,
    String Function(T) label,
    DesignationOptionsQuery query,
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
  Future<CompanyDesignationOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DesignationOptionList> lists,
    Map<DesignationOptionList, String>? search,
    Map<String, dynamic>? pageParams,
  }) async {
    final query = DesignationOptionsQuery(
      companyId,
      lists,
      search ?? {},
      pageParams,
    );
    optionQueries.add(query);
    final error = optionsError;
    if (error != null) throw error;
    return CompanyDesignationOptionsResponse(
      departments: lists.contains(DesignationOptionList.departments)
          ? _optionPage(
              DesignationOptionList.departments,
              departmentOptions,
              (o) => o.label,
              query,
            )
          : null,
      employees: lists.contains(DesignationOptionList.employees)
          ? _optionPage(
              DesignationOptionList.employees,
              employeeOptions,
              (o) => '${o.fullName} ${o.employeeId}',
              query,
            )
          : null,
    );
  }

  @override
  Future<CompanyDesignationListResponseModel> fetchDesignations({
    required int companyId,
    int? departmentId,
    bool? isManagement,
    bool? isExecutive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'department_id': departmentId,
      'is_management': isManagement,
      'is_executive': isExecutive,
      'search': search,
      'page': page,
      'page_size': pageSize,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final all = <CompanyDesignationListItem>[
      for (final item
          in designationsByCompany[companyId] ??
              const <CompanyDesignationListItem>[])
        if ((isManagement == null || item.isManagement == isManagement) &&
            (isExecutive == null || item.isExecutive == isExecutive) &&
            (search == null ||
                item.title.toLowerCase().contains(search.toLowerCase())))
          item,
    ];
    final response = this.page(all, page ?? 1, pageSize);
    if (deferList) {
      final completer = Completer<CompanyDesignationListResponseModel>();
      pendingLists.add(completer);
      completer.future.ignore();
      // The test answers it; until then the call hangs.
      return completer.future;
    }
    return Future.value(response);
  }

  @override
  Future<CompanyDesignationDetailModel> fetchDetails(int pk) async {
    detailRequests.add(pk);
    final error = detailsError;
    if (error != null) throw error;
    return detailsById[pk] ??
        designationDetails(id: pk, title: 'Designation $pk', code: 'DSG-$pk');
  }

  @override
  Future<CompanyDesignationDetailModel> createDesignation(
    CompanyDesignationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    created.add(data);
    return designationDetails(id: 100 + created.length, title: data.title);
  }

  @override
  Future<int> bulkCreateDesignations(
    List<CompanyDesignationFormData> designations,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    bulkCreated.add(designations);
    return designations.length;
  }

  @override
  Future<CompanyDesignationDetailModel> updateDesignation(
    int pk,
    CompanyDesignationFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    updated.add((id: pk, data: data));
    final previous = detailsById[pk];
    detailsById[pk] = designationDetails(
      id: pk,
      companyId: previous?.companyId ?? data.companyId,
      companyName: previous?.companyName ?? '',
      title: data.title,
      code: previous?.designationCode ?? '',
      weight: data.designationWeight,
      management: data.isManagement,
      executive: data.isExecutive,
      description: data.description,
      employees: previous?.employees ?? const [],
    );
    return detailsById[pk]!;
  }

  @override
  Future<void> deleteDesignation(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
  }

  @override
  Future<DesignationEmployeeActionResult> assignEmployees({
    required int designationId,
    required List<String> employeeIds,
  }) async {
    final error = mutationError;
    if (error != null) throw error;
    assigned.add((designationId: designationId, employeeIds: employeeIds));
    final done = [
      for (final id in employeeIds)
        if (!skipOnAction.contains(id)) id,
    ];
    // The designation's page lists whoever now holds it.
    final details = detailsById[designationId];
    if (details != null) {
      detailsById[designationId] = designationDetails(
        id: details.id,
        title: details.title,
        code: details.designationCode,
        companyName: details.companyName,
        weight: details.designationWeight,
        management: details.isManagement,
        executive: details.isExecutive,
        description: details.description,
        employees: [
          ...details.employees,
          for (final id in done)
            employeeRow(id: id, name: 'Assigned $id', department: 'Stores'),
        ],
      );
    }
    return DesignationEmployeeActionResult(
      message: 'Successfully assigned ${done.length} employees',
      totalRequested: employeeIds.length,
      succeeded: done.length,
      skipped: [
        for (final id in employeeIds)
          if (skipOnAction.contains(id))
            DesignationSkippedEmployee(
              employeeId: id,
              name: 'Skipped $id',
              reason: 'Employee and designation belong to different companies',
            ),
      ],
    );
  }

  @override
  Future<DesignationEmployeeActionResult> removeEmployees({
    required int designationId,
    required List<DesignationEmployee> employees,
  }) async {
    removed.add((
      designationId: designationId,
      employeeIds: [for (final e in employees) e.employeeId],
    ));
    final refused = mutationError;
    final done = <DesignationEmployee>[];
    final skipped = <DesignationSkippedEmployee>[];
    for (final e in employees) {
      if (refused != null || skipOnAction.contains(e.employeeId)) {
        skipped.add(
          DesignationSkippedEmployee(
            employeeId: e.employeeId,
            name: e.displayName,
            reason:
                refused?.message ?? 'Designation does not belong to company',
          ),
        );
      } else {
        done.add(e);
      }
    }
    final details = detailsById[designationId];
    if (details != null) {
      final gone = {for (final e in done) e.employeeId};
      detailsById[designationId] = designationDetails(
        id: details.id,
        title: details.title,
        code: details.designationCode,
        companyName: details.companyName,
        weight: details.designationWeight,
        management: details.isManagement,
        executive: details.isExecutive,
        description: details.description,
        employees: [
          for (final e in details.employees)
            if (!gone.contains(e.employeeId)) e,
        ],
      );
    }
    return DesignationEmployeeActionResult(
      totalRequested: employees.length,
      succeeded: done.length,
      skipped: skipped,
    );
  }

  @override
  Future<AuditHistoryByIdResponse<CompanyDesignationHistoryByIdData>>
  fetchHistoryById(int pk) async {
    historyRequests.add(pk);
    return AuditHistoryByIdResponse.fromJson(
      json: {
        'model_name': 'Designation',
        'record_id': '$pk',
        'total_changes': 0,
        'history': <dynamic>[],
      },
      moduleDataParser: CompanyDesignationHistoryByIdData.fromJson,
    );
  }
}

/// A repository whose every call throws something that is not an
/// [ApiException] — the "no network" case.
class ThrowingDesignationRepository extends Fake
    implements CompanyDesignationRepository {
  @override
  Future<CompanyDesignationUtilsResponse> fetchUtils() =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyDesignationOptionsResponse> fetchOptions({
    required int companyId,
    required Set<DesignationOptionList> lists,
    Map<DesignationOptionList, String>? search,
    Map<String, dynamic>? pageParams,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyDesignationListResponseModel> fetchDesignations({
    required int companyId,
    int? departmentId,
    bool? isManagement,
    bool? isExecutive,
    String? search,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) => Future.error(StateError('offline'));

  @override
  Future<CompanyDesignationDetailModel> fetchDetails(int pk) =>
      Future.error(StateError('offline'));

  @override
  Future<CompanyDesignationDetailModel> createDesignation(
    CompanyDesignationFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<int> bulkCreateDesignations(
    List<CompanyDesignationFormData> designations,
  ) => Future.error(StateError('offline'));

  @override
  Future<CompanyDesignationDetailModel> updateDesignation(
    int pk,
    CompanyDesignationFormData data,
  ) => Future.error(StateError('offline'));

  @override
  Future<void> deleteDesignation(int pk) => Future.error(StateError('offline'));

  @override
  Future<DesignationEmployeeActionResult> assignEmployees({
    required int designationId,
    required List<String> employeeIds,
  }) => Future.error(StateError('offline'));
}
