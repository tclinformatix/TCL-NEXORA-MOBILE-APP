import '../../../models/payroll/payroll_disbursement_models.dart'
    show PayrollGroupOption;
import '../../../models/payroll/payroll_run_models.dart'
    show PayrollRunRosterEmployee;

// Who the run's Payroll Report export ticks, from its sheet's filters (web
// `exportEmployeeSelection.js`, b123f3ba7 / aab00970b).
//
// Locations decide who is listed; designations and payroll groups decide who
// starts ticked; the user's own ticks in the Employees list (overrides) win
// over both. The report only ever receives the resulting employee ids.

/// The designation of an employee who has none.
const String payrollExportNoDesignation = 'No Designation';

String _designationOf(PayrollRunRosterEmployee e) =>
    e.designation.isEmpty ? payrollExportNoDesignation : e.designation;

/// The designations among [employees], sorted, with how many hold each.
List<({String title, int count})> payrollExportDesignations(
  Iterable<PayrollRunRosterEmployee> employees,
) {
  final counts = <String, int>{};
  for (final e in employees) {
    final title = _designationOf(e);
    counts[title] = (counts[title] ?? 0) + 1;
  }
  final titles = counts.keys.toList()..sort();
  return [for (final t in titles) (title: t, count: counts[t]!)];
}

/// The members of any of [selectedGroupIds], or null when no group is picked
/// (no group filter).
Set<String>? payrollExportGroupMembers(
  List<PayrollGroupOption> groups,
  Set<String> selectedGroupIds,
) {
  if (selectedGroupIds.isEmpty) return null;
  return {
    for (final g in groups)
      if (selectedGroupIds.contains('${g.id}')) ...g.employeeIds,
  };
}

/// Ids of the ticked employees, in [employees]' order.
///
/// - [excludedDesignations]: designation titles the user unticked.
/// - [groups] / [selectedGroupIds]: when any group is picked, only its members
///   start ticked.
/// - [overrides]: `{employeeId: ticked}` — manual ticks, applied last.
List<String> payrollExportSelectedEmployees({
  required List<PayrollRunRosterEmployee> employees,
  Set<String> excludedDesignations = const {},
  List<PayrollGroupOption> groups = const [],
  Set<String> selectedGroupIds = const {},
  Map<String, bool> overrides = const {},
}) {
  final members = payrollExportGroupMembers(groups, selectedGroupIds);
  return [
    for (final e in employees)
      if (overrides[e.employeeId] ??
          (!excludedDesignations.contains(_designationOf(e)) &&
              (members == null || members.contains(e.employeeId))))
        e.employeeId,
  ];
}
