int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : const {};

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : const [];

/// One role, as `role/fetch-all/`, `create/` and `update/` return it.
class RoleModel {
  final int id;
  final String name;
  final String description;
  final bool isActive;

  /// System roles (the default employee role among them) can't be edited or
  /// deleted.
  final bool isSystemRole;
  final int permissionsCount;
  final int usersCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RoleModel({
    required this.id,
    required this.name,
    this.description = '',
    this.isActive = true,
    this.isSystemRole = false,
    this.permissionsCount = 0,
    this.usersCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory RoleModel.fromJson(Map<String, dynamic> json) => RoleModel(
    id: _asInt(json['id']),
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    isActive: json['is_active'] != false,
    isSystemRole: json['is_system_role'] == true,
    permissionsCount: _asInt(json['permissions_count']),
    usersCount: _asInt(json['users_count']),
    createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
  );
}

/// Totals across every role, whatever the search, filter or page.
class RoleSummary {
  final int total;
  final int active;
  final int inactive;
  final int system;
  final int custom;
  final int membersAssigned;

  const RoleSummary({
    this.total = 0,
    this.active = 0,
    this.inactive = 0,
    this.system = 0,
    this.custom = 0,
    this.membersAssigned = 0,
  });

  factory RoleSummary.fromJson(Map<String, dynamic> json) => RoleSummary(
    total: _asInt(json['total']),
    active: _asInt(json['active']),
    inactive: _asInt(json['inactive']),
    system: _asInt(json['system']),
    custom: _asInt(json['custom']),
    membersAssigned: _asInt(json['members_assigned']),
  );
}

/// One page of the management list. The server clamps a page past the end, so
/// [page] is the page that was actually answered.
class RolePage {
  final List<RoleModel> results;
  final int count;
  final int page;
  final int totalPages;
  final RoleSummary summary;

  const RolePage({
    required this.results,
    this.count = 0,
    this.page = 1,
    this.totalPages = 1,
    this.summary = const RoleSummary(),
  });

  factory RolePage.fromJson(Map<String, dynamic> json) => RolePage(
    results: _asMapList(json['results']).map(RoleModel.fromJson).toList(),
    count: _asInt(json['count']),
    page: _asInt(json['page'], 1),
    totalPages: _asInt(json['total_pages'], 1),
    summary: RoleSummary.fromJson(_asMap(json['summary'])),
  );
}

/// The create / update body.
class RoleFormData {
  final String name;
  final String description;
  final bool isActive;

  const RoleFormData({
    required this.name,
    this.description = '',
    this.isActive = true,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'is_active': isActive,
  };
}

/// What one member loses under one feature if the role is deleted.
class RoleLostFeature {
  final String feature;
  final String label;
  final List<String> actions;

  const RoleLostFeature({
    required this.feature,
    required this.label,
    required this.actions,
  });

  factory RoleLostFeature.fromJson(Map<String, dynamic> json) =>
      RoleLostFeature(
        feature: json['feature']?.toString() ?? '',
        label: json['label']?.toString() ?? json['feature']?.toString() ?? '',
        actions: json['actions'] is List
            ? (json['actions'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

class RoleImpactMember {
  final String id;
  final String employeeId;
  final String name;
  final bool isSuperuser;
  final int lostCount;
  final int keptCount;
  final List<RoleLostFeature> lost;

  const RoleImpactMember({
    required this.id,
    required this.employeeId,
    required this.name,
    this.isSuperuser = false,
    this.lostCount = 0,
    this.keptCount = 0,
    this.lost = const [],
  });

  factory RoleImpactMember.fromJson(Map<String, dynamic> json) =>
      RoleImpactMember(
        id: json['id']?.toString() ?? '',
        employeeId: json['employee_id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        isSuperuser: json['is_superuser'] == true,
        lostCount: _asInt(json['lost_count']),
        keptCount: _asInt(json['kept_count']),
        lost: _asMapList(json['lost']).map(RoleLostFeature.fromJson).toList(),
      );
}

/// `role/{pk}/delete-impact/`: who would lose what. Read before a delete can be
/// confirmed.
class RoleDeleteImpact {
  final String roleName;
  final bool roleIsActive;
  final bool canDelete;
  final String? blockedReason;
  final int permissionsCount;
  final int membersCount;
  final int dormantMembersCount;
  final int affectedCount;
  final int unaffectedCount;
  final int permissionsLostTotal;
  final int hiddenMembersCount;
  final bool membersTruncated;
  final List<RoleImpactMember> members;

  const RoleDeleteImpact({
    required this.roleName,
    this.roleIsActive = true,
    this.canDelete = false,
    this.blockedReason,
    this.permissionsCount = 0,
    this.membersCount = 0,
    this.dormantMembersCount = 0,
    this.affectedCount = 0,
    this.unaffectedCount = 0,
    this.permissionsLostTotal = 0,
    this.hiddenMembersCount = 0,
    this.membersTruncated = false,
    this.members = const [],
  });

  factory RoleDeleteImpact.fromJson(Map<String, dynamic> json) {
    final role = _asMap(json['role']);
    return RoleDeleteImpact(
      roleName: role['name']?.toString() ?? '',
      roleIsActive: role['is_active'] != false,
      canDelete: json['can_delete'] == true,
      blockedReason: json['blocked_reason']?.toString(),
      permissionsCount: _asInt(json['permissions_count']),
      membersCount: _asInt(json['members_count']),
      dormantMembersCount: _asInt(json['dormant_members_count']),
      affectedCount: _asInt(json['affected_count']),
      unaffectedCount: _asInt(json['unaffected_count']),
      permissionsLostTotal: _asInt(json['permissions_lost_total']),
      hiddenMembersCount: _asInt(json['hidden_members_count']),
      membersTruncated: json['members_truncated'] == true,
      members: _asMapList(
        json['members'],
      ).map(RoleImpactMember.fromJson).toList(),
    );
  }
}

/// The module block of a role's history response.
class RoleHistoryModuleData {
  final String name;

  const RoleHistoryModuleData({this.name = ''});

  factory RoleHistoryModuleData.fromJson(Map<String, dynamic> json) =>
      RoleHistoryModuleData(name: json['name']?.toString() ?? '');
}
