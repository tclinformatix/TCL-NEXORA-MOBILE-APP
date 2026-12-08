import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/models/payroll/payroll_run_models.dart';
import 'package:nexora/screens/payroll/utils/payroll_export_selection.dart';

// Web `exportEmployeeSelection.test.js` (b123f3ba7), in the app's terms.
const _employees = [
  PayrollRunRosterEmployee(employeeId: 'E1', designation: 'Driver'),
  PayrollRunRosterEmployee(employeeId: 'E2', designation: 'Operator'),
  PayrollRunRosterEmployee(employeeId: 'E3', designation: 'Driver'),
  PayrollRunRosterEmployee(employeeId: 'E4'),
];

const _groups = [
  PayrollGroupOption(
    id: 1,
    name: 'Night shift',
    memberCount: 2,
    employeeIds: {'E2', 'E3'},
  ),
  PayrollGroupOption(id: 2, name: 'Yard', memberCount: 1, employeeIds: {'E4'}),
];

void main() {
  test('designations are sorted, counted, and name the missing one', () {
    expect(
      [
        for (final d in payrollExportDesignations(_employees))
          '${d.title}:${d.count}',
      ],
      ['Driver:2', 'No Designation:1', 'Operator:1'],
    );
  });

  test('with no filter everyone is ticked', () {
    expect(payrollExportSelectedEmployees(employees: _employees), [
      'E1',
      'E2',
      'E3',
      'E4',
    ]);
  });

  test('an unticked designation unticks its people', () {
    expect(
      payrollExportSelectedEmployees(
        employees: _employees,
        excludedDesignations: {'Driver', payrollExportNoDesignation},
      ),
      ['E2'],
    );
  });

  test('picked groups tick only their members', () {
    expect(
      payrollExportSelectedEmployees(
        employees: _employees,
        groups: _groups,
        selectedGroupIds: {'1', '2'},
      ),
      ['E2', 'E3', 'E4'],
    );
    expect(payrollExportGroupMembers(_groups, const {}), isNull);
  });

  test('designations and groups both have to agree', () {
    expect(
      payrollExportSelectedEmployees(
        employees: _employees,
        excludedDesignations: {'Driver'},
        groups: _groups,
        selectedGroupIds: {'1'},
      ),
      ['E2'],
    );
  });

  test('a manual tick wins over both filters', () {
    expect(
      payrollExportSelectedEmployees(
        employees: _employees,
        excludedDesignations: {'Operator'},
        groups: _groups,
        selectedGroupIds: {'1'},
        overrides: {'E1': true, 'E3': false, 'E2': true},
      ),
      ['E1', 'E2'],
    );
  });
}
