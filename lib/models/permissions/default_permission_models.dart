/// `default-permission/summary/`: the role every employee holds from their first
/// day, and who still lacks it.
library;

int _asInt(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;

class DefaultRole {
  final int id;
  final String name;
  final String description;
  final bool isSystemRole;

  /// An inactive default role is not given to new employees.
  final bool isActive;

  const DefaultRole({
    required this.id,
    required this.name,
    this.description = '',
    this.isSystemRole = true,
    this.isActive = true,
  });

  factory DefaultRole.fromJson(Map<String, dynamic> json) => DefaultRole(
    id: _asInt(json['id']),
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    isSystemRole: json['is_system_role'] != false,
    isActive: json['is_active'] != false,
  );
}

/// An active employee who does not hold the default role.
class MissingEmployee {
  final String id;
  final String employeeId;
  final String name;
  final String department;
  final String company;

  const MissingEmployee({
    required this.id,
    required this.employeeId,
    required this.name,
    this.department = '',
    this.company = '',
  });

  factory MissingEmployee.fromJson(Map<String, dynamic> json) =>
      MissingEmployee(
        id: json['id']?.toString() ?? '',
        employeeId: json['employee_id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        department: json['department']?.toString() ?? '',
        company: json['company']?.toString() ?? '',
      );

  bool matches(String term) =>
      name.toLowerCase().contains(term) ||
      employeeId.toLowerCase().contains(term) ||
      department.toLowerCase().contains(term);
}

class DefaultCoverage {
  /// Null until the server has been seeded with the role.
  final DefaultRole? role;
  final int permissionsCount;
  final int employees;
  final int covered;
  final int missing;

  /// The server lists at most 500 of the [missing].
  final List<MissingEmployee> missingEmployees;

  const DefaultCoverage({
    this.role,
    this.permissionsCount = 0,
    this.employees = 0,
    this.covered = 0,
    this.missing = 0,
    this.missingEmployees = const [],
  });

  factory DefaultCoverage.fromJson(Map<String, dynamic> json) {
    final role = json['role'];
    final rows = json['missing_employees'];
    return DefaultCoverage(
      role: role is Map
          ? DefaultRole.fromJson(role.cast<String, dynamic>())
          : null,
      permissionsCount: _asInt(json['permissions_count']),
      employees: _asInt(json['employees']),
      covered: _asInt(json['covered']),
      missing: _asInt(json['missing']),
      missingEmployees: rows is List
          ? [
              for (final row in rows.whereType<Map>())
                MissingEmployee.fromJson(row.cast<String, dynamic>()),
            ]
          : const [],
    );
  }
}
