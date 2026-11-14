import 'payroll_run_models.dart';

// Employee cost centres for payroll (ERP `payroll_accounting`). Every payroll
// journal line carries a cost centre, derived from the employee's payroll
// location; where that yields nothing the employee is flagged, and an
// assignment made here is the fallback used only while the location has none.

String _asString(dynamic v) => v?.toString() ?? '';

int _asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

List<Map<String, dynamic>> _maps(dynamic v) {
  if (v is! List) return const [];
  return [
    for (final e in v)
      if (e is Map) e.cast<String, dynamic>(),
  ];
}

class PayrollCostCenter {
  final String id;
  final String name;
  final String locationName;

  const PayrollCostCenter({
    required this.id,
    this.name = '',
    this.locationName = '',
  });

  factory PayrollCostCenter.fromJson(Map<String, dynamic> json) {
    return PayrollCostCenter(
      id: _asString(json['id']),
      name: _asString(json['cost_center_name']),
      locationName: _asString(json['cost_center_location__location_name']),
    );
  }

  String get label => locationName.isEmpty ? name : '$name — $locationName';
}

/// `unassigned-employees/`: who needs a cost centre, and what may be assigned.
class PayrollCostCenterUnassigned {
  /// The ERP company uuid the writes are keyed on.
  final String erpCompanyId;
  final int count;
  final List<PayrollCoverageEmployee> employees;
  final List<PayrollCostCenter> costCenters;

  const PayrollCostCenterUnassigned({
    this.erpCompanyId = '',
    this.count = 0,
    this.employees = const [],
    this.costCenters = const [],
  });

  factory PayrollCostCenterUnassigned.fromJson(Map<String, dynamic> json) {
    final employees = _maps(
      json['employees'],
    ).map(PayrollCoverageEmployee.fromJson).toList(growable: false);
    return PayrollCostCenterUnassigned(
      erpCompanyId: _asString(json['company_id']),
      count: json['count'] == null ? employees.length : _asInt(json['count']),
      employees: employees,
      costCenters: _maps(
        json['cost_centers'],
      ).map(PayrollCostCenter.fromJson).toList(growable: false),
    );
  }
}

/// An employee charged to a cost centre directly.
class PayrollCostCenterAssignment {
  final String id;
  final String employeeId;
  final String employeeName;
  final String reasonDisplay;
  final String costCenterId;
  final String costCenterName;

  const PayrollCostCenterAssignment({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.reasonDisplay = '',
    this.costCenterId = '',
    this.costCenterName = '',
  });

  factory PayrollCostCenterAssignment.fromJson(Map<String, dynamic> json) {
    return PayrollCostCenterAssignment(
      id: _asString(json['id']),
      employeeId: _asString(json['employee']),
      employeeName: _asString(json['employee_name']),
      reasonDisplay: _asString(json['assignment_reason_display']),
      costCenterId: _asString(json['cost_center']),
      costCenterName: _asString(json['cost_center_name']),
    );
  }

  static List<PayrollCostCenterAssignment> listOf(dynamic json) {
    final raw = json is Map ? (json['data'] ?? json['results']) : json;
    return _maps(
      raw,
    ).map(PayrollCostCenterAssignment.fromJson).toList(growable: false);
  }

  String get displayName => employeeName.isEmpty ? employeeId : employeeName;

  bool matches(String search) {
    final term = search.trim().toLowerCase();
    return term.isEmpty ||
        '$employeeId $employeeName $costCenterName'.toLowerCase().contains(
          term,
        );
  }
}
