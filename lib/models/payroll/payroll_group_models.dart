int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

String _asString(dynamic v) => v?.toString() ?? '';

DateTime? _asDateTime(dynamic v) => DateTime.tryParse(v?.toString() ?? '');

// ── Utils ───────────────────────────────────────────────────────────────────

/// A company the user may scope the list to (`companies` in the static utils).
class PayrollGroupCompany {
  final int id;
  final String name;
  final String shortName;

  const PayrollGroupCompany({
    required this.id,
    required this.name,
    this.shortName = '',
  });

  factory PayrollGroupCompany.fromJson(Map<String, dynamic> json) {
    return PayrollGroupCompany(
      id: _asInt(json['id']),
      name: _asString(json['name']),
      shortName: _asString(json['short_name']),
    );
  }
}

/// `?static=true`: the companies the user can see. Nothing else is offered.
class PayrollGroupUtilsResponse {
  final List<PayrollGroupCompany> companies;

  const PayrollGroupUtilsResponse({this.companies = const []});

  factory PayrollGroupUtilsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['companies'];
    return PayrollGroupUtilsResponse(
      companies: raw is List
          ? List.unmodifiable(
              raw
                  .whereType<Map<String, dynamic>>()
                  .map(PayrollGroupCompany.fromJson)
                  .where((c) => c.id != 0),
            )
          : const [],
    );
  }
}

// ── Group ───────────────────────────────────────────────────────────────────

/// One member of a group, as the detail answer lists them
/// (`{id, employee_id, name}`; [id] is the employee's primary key, which is what
/// the write endpoints take back as `employee_ids`).
class PayrollGroupMember {
  final String id;
  final String employeeId;
  final String name;

  const PayrollGroupMember({
    required this.id,
    required this.employeeId,
    required this.name,
  });

  factory PayrollGroupMember.fromJson(Map<String, dynamic> json) {
    return PayrollGroupMember(
      id: _asString(json['id']),
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
    );
  }
}

/// A payroll group: a named set of employees ("Operators", "Drivers") that the
/// payroll records sheet and the disbursement lists can be filtered by. A
/// working aid only: nothing in calculation, accounting or reports reads it.
///
/// The list rows carry [memberCount] and no [members]; the detail answer
/// carries both.
class PayrollGroupModel {
  final int id;
  final int companyId;
  final String companyName;
  final String name;
  final String description;
  final bool isActive;
  final int memberCount;

  /// Null on a list row; the group's people on the detail answer.
  final List<PayrollGroupMember>? members;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PayrollGroupModel({
    required this.id,
    required this.companyId,
    required this.companyName,
    required this.name,
    this.description = '',
    this.isActive = true,
    this.memberCount = 0,
    this.members,
    this.createdAt,
    this.updatedAt,
  });

  factory PayrollGroupModel.fromJson(Map<String, dynamic> json) {
    final company = json['company_details'];
    final rawMembers = json['members'];
    final members = rawMembers is List
        ? List<PayrollGroupMember>.unmodifiable(
            rawMembers.whereType<Map<String, dynamic>>().map(
              PayrollGroupMember.fromJson,
            ),
          )
        : null;
    return PayrollGroupModel(
      id: _asInt(json['id']),
      companyId: _asInt(json['company']),
      companyName: company is Map<String, dynamic>
          ? _asString(company['name'])
          : '',
      name: _asString(json['name']),
      description: _asString(json['description']),
      isActive: json['is_active'] as bool? ?? true,
      memberCount: json['member_count'] == null
          ? (members?.length ?? 0)
          : _asInt(json['member_count']),
      members: members,
      createdAt: _asDateTime(json['created_at']),
      updatedAt: _asDateTime(json['updated_at']),
    );
  }
}

class PayrollGroupListResponseModel {
  final int count;
  final int totalPages;
  final int currentPage;
  final int pageSize;
  final List<PayrollGroupModel> results;

  const PayrollGroupListResponseModel({
    required this.count,
    required this.totalPages,
    required this.currentPage,
    required this.pageSize,
    required this.results,
  });

  factory PayrollGroupListResponseModel.fromJson(Map<String, dynamic> json) {
    final resultsRaw = json['results'] as List<dynamic>? ?? const [];
    return PayrollGroupListResponseModel(
      count: _asInt(json['count']),
      totalPages: _asInt(json['total_pages'], 1),
      currentPage: _asInt(json['current_page'], 1),
      pageSize: _asInt(json['page_size'], 20),
      results: resultsRaw
          .whereType<Map<String, dynamic>>()
          .map(PayrollGroupModel.fromJson)
          .toList(growable: false),
    );
  }
}

// ── Member picker ───────────────────────────────────────────────────────────

/// An employee in the member picker (`employees/`): who they are and the group
/// they are in now, if any. An employee is in one group at a time, so picking
/// one from another group asks before it moves them.
class PayrollGroupEmployeeOption {
  final String id;
  final String employeeId;
  final String name;
  final String location;
  final String department;
  final int? groupId;
  final String? groupName;

  const PayrollGroupEmployeeOption({
    required this.id,
    required this.employeeId,
    required this.name,
    this.location = '',
    this.department = '',
    this.groupId,
    this.groupName,
  });

  factory PayrollGroupEmployeeOption.fromJson(Map<String, dynamic> json) {
    final group = json['group'];
    return PayrollGroupEmployeeOption(
      id: _asString(json['id']),
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      location: _asString(json['location']),
      department: _asString(json['department']),
      groupId: group is Map<String, dynamic> ? _asInt(group['id']) : null,
      groupName: group is Map<String, dynamic>
          ? _asString(group['name'])
          : null,
    );
  }

  /// "Dhaka · Civil", or empty.
  String get subtitle =>
      [location, department].where((p) => p.isNotEmpty).join(' · ');

  /// Whether [groupId] (the group being edited; null for a new one) is not the
  /// group this employee is in.
  bool inAnotherGroup(int? editingGroupId) =>
      groupId != null && groupId != editingGroupId;
}

/// A refusal of a save because some picked employees are already in another
/// group (HTTP 409, `code: members_in_other_groups`): who, and in which group.
/// The form lists them and saves again with `move_existing`.
class PayrollGroupConflict {
  final String id;
  final String employeeId;
  final String name;
  final int? groupId;
  final String groupName;

  const PayrollGroupConflict({
    required this.id,
    required this.employeeId,
    required this.name,
    this.groupId,
    this.groupName = '',
  });

  factory PayrollGroupConflict.fromJson(Map<String, dynamic> json) {
    return PayrollGroupConflict(
      id: _asString(json['id']),
      employeeId: _asString(json['employee_id']),
      name: _asString(json['name']),
      groupId: json['group_id'] == null ? null : _asInt(json['group_id']),
      groupName: _asString(json['group']),
    );
  }

  /// The conflicts a refusal body carries, or empty when it is another error.
  static List<PayrollGroupConflict> listFrom(Object? body) {
    if (body is! Map<String, dynamic>) return const [];
    if (body['code']?.toString() != 'members_in_other_groups') return const [];
    final raw = body['conflicts'];
    if (raw is! List) return const [];
    return List.unmodifiable(
      raw.whereType<Map<String, dynamic>>().map(PayrollGroupConflict.fromJson),
    );
  }
}

// ── Form payload ────────────────────────────────────────────────────────────

/// What the create / edit form sends. Create carries the company; an update
/// never does (a group does not move to another company).
class PayrollGroupFormData {
  final int companyId;
  final String name;
  final String description;
  final bool isActive;
  final List<String> employeeIds;

  /// Set on the second attempt, after the user agreed to move the employees
  /// listed as conflicts out of their other groups.
  final bool moveExisting;

  const PayrollGroupFormData({
    required this.companyId,
    required this.name,
    this.description = '',
    this.isActive = true,
    this.employeeIds = const [],
    this.moveExisting = false,
  });

  Map<String, dynamic> toJson({bool forUpdate = false}) => {
    if (!forUpdate) 'company': companyId,
    'name': name,
    'description': description,
    'is_active': isActive,
    'employee_ids': employeeIds,
    'move_existing': moveExisting,
  };
}

// ── Audit history module data ───────────────────────────────────────────────

/// What `{pk}/history/` says about the record itself: the model name and id.
class PayrollGroupHistoryByIdData {
  final String? modelName;
  final String? recordId;

  const PayrollGroupHistoryByIdData({this.modelName, this.recordId});

  factory PayrollGroupHistoryByIdData.fromJson(Map<String, dynamic> json) {
    return PayrollGroupHistoryByIdData(
      modelName: json['model_name']?.toString(),
      recordId: json['record_id']?.toString(),
    );
  }
}
