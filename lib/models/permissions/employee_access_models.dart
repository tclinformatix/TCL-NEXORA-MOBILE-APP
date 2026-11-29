/// The employee directory with its filter options, what one person can do and
/// why, and bulk access of employees.
library;

import 'role_access_models.dart';

int _asInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse(v?.toString() ?? '') ?? fallback;

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : const {};

List<Map<String, dynamic>> _asMapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : const [];

/// A company, location or department someone listed belongs to.
class DirectoryOption {
  final int id;
  final String name;

  /// The companies a location or department appears under.
  final Set<int> companyIds;

  const DirectoryOption({
    required this.id,
    required this.name,
    this.companyIds = const {},
  });

  factory DirectoryOption.fromJson(Map<String, dynamic> json) {
    final companies = json['company_ids'];
    return DirectoryOption(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      companyIds: companies is List
          ? {for (final c in companies) _asInt(c)}
          : const {},
    );
  }
}

/// `permission/directory/`: everyone the caller may see, and filter options
/// derived from those same rows.
class PermissionDirectory {
  final List<DirectoryEmployee> employees;
  final List<DirectoryOption> companies;
  final List<DirectoryOption> locations;
  final List<DirectoryOption> departments;

  const PermissionDirectory({
    this.employees = const [],
    this.companies = const [],
    this.locations = const [],
    this.departments = const [],
  });

  factory PermissionDirectory.fromJson(Map<String, dynamic> json) {
    final filters = _asMap(json['filters']);
    List<DirectoryOption> options(String key) =>
        _asMapList(filters[key]).map(DirectoryOption.fromJson).toList();
    return PermissionDirectory(
      employees: _asMapList(
        json['employees'],
      ).map(DirectoryEmployee.fromJson).toList(),
      companies: options('companies'),
      locations: options('locations'),
      departments: options('departments'),
    );
  }
}

/// Where a permission someone has (or is refused) comes from.
enum AccessSource {
  role('Role'),
  directGrant('Direct grant'),
  directDeny('Denied');

  final String label;

  const AccessSource(this.label);

  static AccessSource parse(String? value) => switch (value) {
    'direct_grant' => directGrant,
    'direct_deny' => directDeny,
    _ => role,
  };
}

class EffectivePermission {
  final String feature;
  final String featureLabel;
  final String action;

  /// The feature's ancestors, the module first.
  final List<({String name, String label})> path;
  final bool allowed;
  final AccessSource source;
  final String sourceDetail;

  const EffectivePermission({
    required this.feature,
    required this.featureLabel,
    required this.action,
    this.path = const [],
    this.allowed = true,
    this.source = AccessSource.role,
    this.sourceDetail = '',
  });

  factory EffectivePermission.fromJson(Map<String, dynamic> json) {
    final feature = json['feature']?.toString() ?? '';
    return EffectivePermission(
      feature: feature,
      featureLabel: json['feature_label']?.toString() ?? feature,
      action: json['action']?.toString() ?? '',
      path: [
        for (final p in _asMapList(json['feature_path']))
          (
            name: p['name']?.toString() ?? '',
            label: p['label']?.toString() ?? p['name']?.toString() ?? '',
          ),
      ],
      allowed: json['allowed'] != false,
      source: AccessSource.parse(json['source']?.toString()),
      sourceDetail: json['source_detail']?.toString() ?? '',
    );
  }

  /// "View", "Grant all".
  String get actionLabel {
    final text = action.replaceAll(RegExp('[-_]+'), ' ');
    return text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
  }

  /// A match on a parent feature counts too: searching "dashboard" lists
  /// everything under it.
  bool matches(String term) =>
      feature.toLowerCase().contains(term) ||
      featureLabel.toLowerCase().contains(term) ||
      action.toLowerCase().contains(term) ||
      actionLabel.toLowerCase().contains(term) ||
      path.any(
        (p) =>
            p.name.toLowerCase().contains(term) ||
            p.label.toLowerCase().contains(term),
      );
}

/// Which part of someone's effective access to list.
enum EffectiveFilter {
  all('All sources'),
  allowed('Allowed only'),
  denied('Denied only'),
  fromRoles('From roles'),
  direct('Direct grants');

  final String label;

  const EffectiveFilter(this.label);

  bool test(EffectivePermission p) => switch (this) {
    all => true,
    allowed => p.allowed,
    denied => !p.allowed,
    fromRoles => p.source == AccessSource.role,
    direct => p.source == AccessSource.directGrant,
  };
}

class EffectiveFeature {
  final String name;
  final String label;
  final List<EffectivePermission> permissions;

  const EffectiveFeature({
    required this.name,
    required this.label,
    required this.permissions,
  });
}

class EffectiveModule {
  final String key;
  final String label;
  final List<EffectiveFeature> features;

  const EffectiveModule({
    required this.key,
    required this.label,
    required this.features,
  });

  Iterable<EffectivePermission> get _all =>
      features.expand((f) => f.permissions);
  int get allowedCount => _all.where((p) => p.allowed).length;
  int get deniedCount => _all.where((p) => !p.allowed).length;
}

/// `permission-check/effective/<user>/`: what this person can actually do, and
/// why.
class EffectiveAccess {
  final List<String> roles;
  final int allowed;
  final int denied;
  final int fromRoles;
  final int direct;
  final List<EffectivePermission> permissions;

  const EffectiveAccess({
    this.roles = const [],
    this.allowed = 0,
    this.denied = 0,
    this.fromRoles = 0,
    this.direct = 0,
    this.permissions = const [],
  });

  factory EffectiveAccess.fromJson(Map<String, dynamic> json) {
    final totals = _asMap(json['totals']);
    final roles = json['roles'];
    return EffectiveAccess(
      roles: roles is List ? roles.map((e) => e.toString()).toList() : const [],
      allowed: _asInt(totals['allowed']),
      denied: _asInt(totals['denied']),
      fromRoles: _asInt(totals['from_roles']),
      direct: _asInt(totals['direct']),
      permissions: _asMapList(
        json['permissions'],
      ).map(EffectivePermission.fromJson).toList(),
    );
  }

  /// Module → feature → actions. A feature's module is its top ancestor; a
  /// root feature is its own module.
  List<EffectiveModule> modules({
    String query = '',
    EffectiveFilter filter = EffectiveFilter.all,
  }) {
    final term = query.trim().toLowerCase();
    final labels = <String, String>{};
    final grouped = <String, Map<String, List<EffectivePermission>>>{};
    for (final p in permissions) {
      if (!filter.test(p) || (term.isNotEmpty && !p.matches(term))) continue;
      final root = p.path.isEmpty
          ? (name: p.feature, label: p.featureLabel)
          : p.path.first;
      labels[root.name] = root.label;
      grouped
          .putIfAbsent(root.name, () => {})
          .putIfAbsent(p.feature, () => [])
          .add(p);
    }
    return [
      for (final module in grouped.entries)
        EffectiveModule(
          key: module.key,
          label: labels[module.key]!,
          features: [
            for (final feature in module.value.entries)
              EffectiveFeature(
                name: feature.key,
                label: feature.value.first.featureLabel,
                permissions: feature.value,
              ),
          ],
        ),
    ]..sort((a, b) => a.label.compareTo(b.label));
  }
}

/// The body of `user-permission/grant-all|revoke-all/`.
class UserBulkRequest {
  final List<String> userIds;
  final bool allEmployees;

  /// Granting: also remove explicit denies.
  final bool liftDenies;

  /// Revoking: also remove role assignments, and the default role with them.
  final bool includeRoles;
  final bool includeDefaults;

  const UserBulkRequest({
    this.userIds = const [],
    this.allEmployees = false,
    this.liftDenies = false,
    this.includeRoles = true,
    this.includeDefaults = false,
  });

  Map<String, dynamic> toJson(BulkAccessMode mode) => {
    'user_ids': allEmployees ? const <String>[] : userIds,
    'all_employees': allEmployees,
    'options': mode == BulkAccessMode.revoke
        ? {
            'include_roles': includeRoles,
            'include_defaults': includeRoles && includeDefaults,
          }
        : {'lift_denies': liftDenies},
  };
}

class UserBulkPreview implements BulkPreview {
  @override
  final int subjects;
  final int permissionsTotal;
  final int toGrant;
  final int denies;
  final int grantsToRemove;
  final int rolesToRemove;
  final int defaultRoleHolders;
  final int deniesKept;
  @override
  final List<String> subjectNames;
  @override
  final List<BulkSkipped> skipped;
  @override
  final int skippedCount;
  @override
  final String? confirmationPhrase;

  const UserBulkPreview({
    this.subjects = 0,
    this.permissionsTotal = 0,
    this.toGrant = 0,
    this.denies = 0,
    this.grantsToRemove = 0,
    this.rolesToRemove = 0,
    this.defaultRoleHolders = 0,
    this.deniesKept = 0,
    this.subjectNames = const [],
    this.skipped = const [],
    this.skippedCount = 0,
    this.confirmationPhrase,
  });

  factory UserBulkPreview.fromJson(Map<String, dynamic> json) {
    final impact = _asMap(json['impact']);
    final phrase = json['confirmation_phrase']?.toString();
    return UserBulkPreview(
      subjects: _asInt(impact['subjects']),
      permissionsTotal: _asInt(impact['permissions_total']),
      toGrant: _asInt(impact['to_grant']),
      denies: _asInt(impact['denies']),
      grantsToRemove: _asInt(impact['grants_to_remove']),
      rolesToRemove: _asInt(impact['roles_to_remove']),
      defaultRoleHolders: _asInt(impact['default_role_holders']),
      deniesKept: _asInt(impact['denies_kept']),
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
