/// The directory, data scope and bulk access, shared by the role and employee
/// permission features.
library;

int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : const {};

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : const [];

Set<int> _asIdSet(dynamic v) => v is List
    ? {
        for (final e in v)
          if (int.tryParse(e.toString()) != null) int.parse(e.toString()),
      }
    : <int>{};

/// One row of `permission/directory/`.
class DirectoryEmployee {
  /// The login's username (the employee id when there is no login). This is
  /// what every user permission endpoint resolves.
  final String id;
  final String employeeId;
  final String name;
  final String status;
  final int? companyId;
  final String company;
  final int? locationId;
  final String location;
  final int? departmentId;
  final String department;
  final String designation;
  final List<String> roleNames;
  final Set<int> roleIds;
  final int directGrants;
  final int directDenies;

  /// Without a login nobody can be given a role.
  final bool hasLogin;
  final bool isSuperuser;

  const DirectoryEmployee({
    required this.id,
    required this.employeeId,
    required this.name,
    this.status = '',
    this.companyId,
    this.company = '',
    this.locationId,
    this.location = '',
    this.departmentId,
    this.department = '',
    this.designation = '',
    this.roleNames = const [],
    this.roleIds = const {},
    this.directGrants = 0,
    this.directDenies = 0,
    this.hasLogin = true,
    this.isSuperuser = false,
  });

  factory DirectoryEmployee.fromJson(Map<String, dynamic> json) {
    int? id(dynamic v) => v == null ? null : int.tryParse(v.toString());
    final roles = json['roles'];
    return DirectoryEmployee(
      id: json['id']?.toString() ?? '',
      employeeId: json['employee_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      companyId: id(json['company_id']),
      company: json['company']?.toString() ?? '',
      locationId: id(json['location_id']),
      location: json['location']?.toString() ?? '',
      departmentId: id(json['department_id']),
      department: json['department']?.toString() ?? '',
      designation: json['designation']?.toString() ?? '',
      roleNames: roles is List
          ? roles.map((e) => e.toString()).toList()
          : const [],
      roleIds: _asIdSet(json['role_ids']),
      directGrants: _asInt(json['direct_grants']),
      directDenies: _asInt(json['direct_denies']),
      hasLogin: json['has_login'] != false,
      isSuperuser: json['is_superuser'] == true,
    );
  }

  bool matches(String term) =>
      name.toLowerCase().contains(term) ||
      employeeId.toLowerCase().contains(term) ||
      department.toLowerCase().contains(term) ||
      designation.toLowerCase().contains(term);
}

/// An employee the server could not add to or remove from a role.
class MembershipFailure {
  final String userId;
  final String error;

  const MembershipFailure({required this.userId, required this.error});

  factory MembershipFailure.fromJson(Map<String, dynamic> json) =>
      MembershipFailure(
        userId: json['user_id']?.toString() ?? '',
        error: json['error']?.toString() ?? 'Could not be updated',
      );
}

class ScopeCompany {
  final int id;
  final String name;

  const ScopeCompany({required this.id, required this.name});

  factory ScopeCompany.fromJson(Map<String, dynamic> json) => ScopeCompany(
    id: _asInt(json['id']),
    name: json['name']?.toString() ?? '',
  );
}

class ScopeLocation {
  final int id;
  final String name;
  final int companyId;
  final String companyName;

  const ScopeLocation({
    required this.id,
    required this.name,
    required this.companyId,
    this.companyName = '',
  });

  factory ScopeLocation.fromJson(Map<String, dynamic> json) => ScopeLocation(
    id: _asInt(json['id']),
    name: json['name']?.toString() ?? '',
    companyId: _asInt(json['company_id']),
    companyName: json['company_name']?.toString() ?? '',
  );
}

/// `permission/scope-options/`: every company and location a scope can name.
class ScopeOptions {
  final List<ScopeCompany> companies;
  final List<ScopeLocation> locations;

  const ScopeOptions({this.companies = const [], this.locations = const []});

  factory ScopeOptions.fromJson(Map<String, dynamic> json) => ScopeOptions(
    companies: _asMapList(
      json['companies'],
    ).map(ScopeCompany.fromJson).toList(),
    locations: _asMapList(
      json['locations'],
    ).map(ScopeLocation.fromJson).toList(),
  );
}

/// What a role's data scope names now, across all of its scope rows.
class RoleScope {
  final Set<int> companyIds;
  final Set<int> locationIds;

  const RoleScope({this.companyIds = const {}, this.locationIds = const {}});

  factory RoleScope.fromRows(dynamic json) {
    final rows = _asMapList(json is Map ? json['results'] : json);
    return RoleScope(
      companyIds: {for (final row in rows) ..._asIdSet(row['companies'])},
      locationIds: {for (final row in rows) ..._asIdSet(row['locations'])},
    );
  }
}

enum BulkAccessMode {
  grant,
  revoke;

  String get label => this == grant ? 'Grant all' : 'Revoke all';
}

/// The body of `role-permission/grant-all|revoke-all/`.
class RoleBulkRequest {
  final List<int> roleIds;
  final bool allRoles;
  final bool includeSystemRoles;

  const RoleBulkRequest({
    this.roleIds = const [],
    this.allRoles = false,
    this.includeSystemRoles = false,
  });

  Map<String, dynamic> toJson() => {
    'role_ids': allRoles ? const <int>[] : roleIds,
    'all_roles': allRoles,
    'options': {'include_system_roles': includeSystemRoles},
  };
}

class BulkSkipped {
  final String name;
  final String reason;

  const BulkSkipped({required this.name, required this.reason});

  factory BulkSkipped.fromJson(Map<String, dynamic> json) => BulkSkipped(
    name: json['name']?.toString() ?? json['id']?.toString() ?? '',
    reason: json['reason']?.toString() ?? '',
  );
}

/// The answer to a `dry_run`: what the change would do. Nothing was written.
abstract class BulkPreview {
  /// How many would be changed.
  int get subjects;
  List<String> get subjectNames;
  List<BulkSkipped> get skipped;
  int get skippedCount;

  /// Must be typed back when everyone is targeted.
  String? get confirmationPhrase;
}

class RoleBulkPreview implements BulkPreview {
  @override
  final int subjects;
  final int permissionsTotal;
  final int toGrant;
  final int toRemove;
  @override
  final List<String> subjectNames;
  @override
  final List<BulkSkipped> skipped;
  @override
  final int skippedCount;
  @override
  final String? confirmationPhrase;

  const RoleBulkPreview({
    this.subjects = 0,
    this.permissionsTotal = 0,
    this.toGrant = 0,
    this.toRemove = 0,
    this.subjectNames = const [],
    this.skipped = const [],
    this.skippedCount = 0,
    this.confirmationPhrase,
  });

  factory RoleBulkPreview.fromJson(Map<String, dynamic> json) {
    final impact = _asMap(json['impact']);
    final phrase = json['confirmation_phrase']?.toString();
    return RoleBulkPreview(
      subjects: _asInt(impact['subjects']),
      permissionsTotal: _asInt(impact['permissions_total']),
      toGrant: _asInt(impact['to_grant']),
      toRemove: _asInt(impact['permissions_to_remove']),
      subjectNames: [
        for (final s in _asMapList(json['subjects']))
          s['name']?.toString() ?? '',
      ],
      skipped: _asMapList(json['skipped']).map(BulkSkipped.fromJson).toList(),
      skippedCount: _asInt(json['skipped_count']),
      confirmationPhrase: phrase == null || phrase.isEmpty ? null : phrase,
    );
  }
}

/// A restore point left by a bulk change.
class BulkOperation {
  final int id;
  final String operation;
  final String label;
  final String targetType;
  final bool targetAll;
  final int subjects;
  final List<String> subjectNames;
  final String reason;
  final String? performedBy;
  final DateTime? createdAt;
  final int? undoOf;
  final String? undidOperation;
  final bool canUndo;

  const BulkOperation({
    required this.id,
    required this.operation,
    required this.label,
    this.targetType = 'ROLE',
    this.targetAll = false,
    this.subjects = 0,
    this.subjectNames = const [],
    this.reason = '',
    this.performedBy,
    this.createdAt,
    this.undoOf,
    this.undidOperation,
    this.canUndo = false,
  });

  factory BulkOperation.fromJson(Map<String, dynamic> json) {
    final summary = _asMap(json['summary']);
    final names = summary['subject_names'];
    return BulkOperation(
      id: _asInt(json['id']),
      operation: json['operation']?.toString() ?? '',
      label:
          json['operation_label']?.toString() ??
          json['operation']?.toString() ??
          '',
      targetType: json['target_type']?.toString() ?? 'ROLE',
      targetAll: json['target_all'] == true,
      subjects: _asInt(summary['subjects']),
      subjectNames: names is List
          ? names.map((e) => e.toString()).toList()
          : const [],
      reason: json['reason']?.toString() ?? '',
      performedBy: json['performed_by']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      undoOf: json['undo_of'] == null ? null : _asInt(json['undo_of']),
      undidOperation: _asMap(json['options'])['undid_operation']?.toString(),
      canUndo: json['can_undo'] == true,
    );
  }

  /// The kind whose permission an undo needs: undoing an undo needs the one
  /// of what it undid.
  String get permissionKind =>
      operation == 'UNDO' ? (undidOperation ?? operation) : operation;
}

class BulkOperationPage {
  final List<BulkOperation> results;
  final int count;

  const BulkOperationPage({this.results = const [], this.count = 0});

  factory BulkOperationPage.fromJson(Map<String, dynamic> json) =>
      BulkOperationPage(
        results: _asMapList(
          json['results'],
        ).map(BulkOperation.fromJson).toList(),
        count: _asInt(json['count']),
      );
}

/// A later operation that an undo would also discard.
class BulkConflict {
  final int id;
  final String operation;
  final DateTime? createdAt;

  const BulkConflict({
    required this.id,
    required this.operation,
    this.createdAt,
  });

  factory BulkConflict.fromJson(Map<String, dynamic> json) => BulkConflict(
    id: _asInt(json['id']),
    operation: json['operation']?.toString() ?? '',
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
  );
}
