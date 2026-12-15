import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/audit_history_models.dart';
import 'package:nexora/models/payroll/payroll_group_models.dart';
import 'package:nexora/repositories/payrollRepositories/payroll_group_repository.dart';
import 'package:nexora/utils/api_exception.dart';

const List<PayrollGroupCompany> defaultGroupCompanies = [
  PayrollGroupCompany(id: 1, name: 'Tanvir Constructions', shortName: 'TCL'),
  PayrollGroupCompany(id: 2, name: 'Apex Textiles', shortName: 'APX'),
];

PayrollGroupModel groupRow({
  required int id,
  int companyId = 1,
  String companyName = 'Tanvir Constructions',
  String name = 'Operators',
  String description = '',
  bool isActive = true,
  int memberCount = 2,
  List<PayrollGroupMember>? members,
}) => PayrollGroupModel(
  id: id,
  companyId: companyId,
  companyName: companyName,
  name: name,
  description: description,
  isActive: isActive,
  memberCount: memberCount,
  members: members,
  createdAt: DateTime(2026, 11, 22, 10, 30),
  updatedAt: DateTime(2026, 11, 22, 10, 30),
);

const List<PayrollGroupMember> operatorsMembers = [
  PayrollGroupMember(id: 'E1', employeeId: 'TCL001', name: 'Amina Rahman'),
  PayrollGroupMember(id: 'E2', employeeId: 'TCL002', name: 'Bilal Hossain'),
];

/// Company 1's two groups: Operators (with a description) and an inactive
/// Drivers.
List<PayrollGroupModel> defaultGroups() => [
  groupRow(
    id: 2,
    name: 'Operators',
    description: 'Plant operators on shift pay.',
  ),
  groupRow(id: 1, name: 'Drivers', isActive: false, memberCount: 1),
];

/// The company's active employees. Dana is in Drivers (group 1), so picking her
/// for another group moves her.
List<PayrollGroupEmployeeOption> defaultGroupEmployees() => const [
  PayrollGroupEmployeeOption(
    id: 'E1',
    employeeId: 'TCL001',
    name: 'Amina Rahman',
    location: 'Dhaka',
    department: 'Civil',
  ),
  PayrollGroupEmployeeOption(
    id: 'E2',
    employeeId: 'TCL002',
    name: 'Bilal Hossain',
    location: 'Dhaka',
    department: 'Civil',
  ),
  PayrollGroupEmployeeOption(
    id: 'E3',
    employeeId: 'TCL003',
    name: 'Dana Karim',
    location: 'Chattogram',
    department: 'Store',
    groupId: 1,
    groupName: 'Drivers',
  ),
];

/// Serves the utils, the list, one group and the picker; records what it was
/// asked and what was saved. A save with `moveExisting: false` is refused with a
/// conflict while [conflictForNextSave] is set, as the server does for someone
/// already in another group.
class FakePayrollGroupRepository extends Fake
    implements PayrollGroupRepository {
  List<PayrollGroupCompany> companies;
  List<PayrollGroupModel> groups;
  List<PayrollGroupEmployeeOption> employees;

  FakePayrollGroupRepository({
    List<PayrollGroupCompany>? companies,
    List<PayrollGroupModel>? groups,
    List<PayrollGroupEmployeeOption>? employees,
  }) : companies = companies ?? defaultGroupCompanies,
       groups = groups ?? defaultGroups(),
       employees = employees ?? defaultGroupEmployees();

  final List<Map<String, dynamic>> listQueries = [];
  final List<int> detailRequests = [];
  final List<int> employeeRequests = [];
  final List<PayrollGroupFormData> created = [];
  final List<({int id, PayrollGroupFormData data})> updated = [];
  final List<int> deleted = [];

  /// Thrown by the next create / update / delete when set.
  ApiException? mutationError;
  ApiException? listError;
  ApiException? detailError;

  /// While set, a save that does not carry `moveExisting` is refused with these.
  List<PayrollGroupConflict>? conflictForNextSave;

  /// The members `fetchGroup` answers, by group id.
  Map<int, List<PayrollGroupMember>> membersByGroup = {2: operatorsMembers};

  @override
  Future<PayrollGroupUtilsResponse> fetchUtils() async =>
      PayrollGroupUtilsResponse(companies: companies);

  @override
  Future<PayrollGroupListResponseModel> fetchGroups({
    required int companyId,
    String? search,
    bool? isActive,
    int? page,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) {
    listQueries.add({
      'company_id': companyId,
      'search': search,
      'is_active': isActive,
      'page': page,
    });
    final error = listError;
    if (error != null) return Future.error(error);
    final rows = [
      for (final g in groups)
        if (g.companyId == companyId &&
            (isActive == null || g.isActive == isActive) &&
            (search == null ||
                g.name.toLowerCase().contains(search.toLowerCase())))
          g,
    ];
    return Future.value(
      PayrollGroupListResponseModel(
        count: rows.length,
        totalPages: 1,
        currentPage: page ?? 1,
        pageSize: pageSize,
        results: rows,
      ),
    );
  }

  @override
  Future<PayrollGroupModel> fetchGroup(int pk) async {
    detailRequests.add(pk);
    final error = detailError;
    if (error != null) throw error;
    final base = groups.firstWhere((g) => g.id == pk);
    return groupRow(
      id: base.id,
      companyId: base.companyId,
      name: base.name,
      description: base.description,
      isActive: base.isActive,
      memberCount: (membersByGroup[pk] ?? const []).length,
      members: membersByGroup[pk] ?? const [],
    );
  }

  @override
  Future<List<PayrollGroupEmployeeOption>> fetchEmployees(int companyId) async {
    employeeRequests.add(companyId);
    return employees;
  }

  Never _refuseWithConflict() => throw PayrollGroupConflictException(
    message: 'Some employees already belong to another group.',
    conflicts: conflictForNextSave!,
  );

  @override
  Future<PayrollGroupModel> createGroup(PayrollGroupFormData data) async {
    final error = mutationError;
    if (error != null) throw error;
    if (conflictForNextSave != null && !data.moveExisting) {
      _refuseWithConflict();
    }
    created.add(data);
    return groupRow(
      id: 100 + created.length,
      name: data.name,
      memberCount: data.employeeIds.length,
    );
  }

  @override
  Future<PayrollGroupModel> updateGroup(
    int pk,
    PayrollGroupFormData data,
  ) async {
    final error = mutationError;
    if (error != null) throw error;
    if (conflictForNextSave != null && !data.moveExisting) {
      _refuseWithConflict();
    }
    updated.add((id: pk, data: data));
    return groupRow(
      id: pk,
      name: data.name,
      memberCount: data.employeeIds.length,
    );
  }

  @override
  Future<void> deleteGroup(int pk) async {
    final error = mutationError;
    if (error != null) throw error;
    deleted.add(pk);
    groups = [
      for (final g in groups)
        if (g.id != pk) g,
    ];
  }

  @override
  Future<AuditHistoryByIdResponse<PayrollGroupHistoryByIdData>>
  fetchHistoryById(int pk) async => AuditHistoryByIdResponse.fromJson(
    json: {
      'model_name': 'PayrollGroup',
      'record_id': '$pk',
      'total_changes': 0,
      'history': <dynamic>[],
    },
    moduleDataParser: PayrollGroupHistoryByIdData.fromJson,
  );
}
