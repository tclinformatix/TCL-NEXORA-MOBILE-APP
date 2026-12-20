import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/feature_models.dart';

PrimaryFeatureModel _group(
  String key,
  String? label,
  Map<String, String?> children,
) => PrimaryFeatureModel.fromJsonWithKey(key, {
  'label': label,
  'has_permission': true,
  'children': [
    for (final child in children.entries)
      {'name': child.key, 'label': child.value, 'has_permission': true},
  ],
});

void main() {
  test('a marked feature keeps the app\'s name over the server\'s', () {
    final group = _group('dashboards', 'Server Dashboards', {
      'analytics': 'Analytics',
      'approval-reports': 'Server Approval Reports',
    });

    expect(group.label, 'Server Dashboards');
    expect(group.children!.map((child) => child.label), [
      'Employee Workspace',
      'Server Approval Reports',
    ]);
  });

  test('the app\'s name stands in when the server sends none', () {
    final group = _group('dashboards', null, {'approval-reports': ''});

    expect(group.label, 'Dashboards');
    expect(group.children!.single.label, 'Approval Reports');
  });

  test('the server\'s `employee` feature is the Employee List entry', () {
    final group = _group('employees', 'Employees', {
      'add-employee': 'Add Employee',
      'employee': 'Employee',
    });

    expect(
      group.children!.map((child) => child.label),
      containsAllInOrder(['Employee List', 'Add Employee']),
    );
  });

  test('one feature sent under two names is listed once', () {
    final group = _group('employees', 'Employees', {
      'employee': 'Employee',
      'employee-list': 'Employee List',
      'add-employee': 'Add Employee',
    });

    expect(group.children!, hasLength(2));
    expect(
      group.children!.where((child) => child.label == 'Employee List'),
      hasLength(1),
    );
  });

  test('of two names for one feature the permitted one is kept', () {
    final group = PrimaryFeatureModel.fromJsonWithKey('employees', {
      'has_permission': true,
      'children': [
        {'name': 'employee', 'has_permission': false},
        {'name': 'employee-list', 'has_permission': true},
      ],
    });

    expect(group.children!.single.name, 'employee-list');
    expect(group.children!.single.hasPermission, isTrue);
  });
}
