import 'dart:convert';
import 'dart:io';

import 'package:nexora/models/employee/employee_pay_item_models.dart';

import 'bank_advice_fixtures.dart' show adviceJson;
import 'employee_fixtures.dart' show employeeRowJson;
import 'employee_pay_item_fixtures.dart' show payItemDetailJson, payItemJson;
import 'fake_emergency_advance_repository.dart'
    show EmergencyScenario, emergencyListRowJson, emergencyRecordJson;
import 'fake_server.dart';
import 'mess_fooding_fixtures.dart' show messFoodingConfigJson;
import 'salary_appraisal_record_fixtures.dart'
    show appraisalDetailJson, appraisalListJson;
import 'tax_management_fixtures.dart' show manualTaxJson, taxBracketJson;
import 'working_location_transfer_fixtures.dart'
    show transferDetailJson, transferListJson;

/// The fixture files' text by path, for a device, which has no copy of the
/// test folder: set it before [sampleAnswers] is first read.
Map<String, String>? fixtureTexts;

String _fixture(String path) =>
    fixtureTexts?[path] ?? File(path).readAsStringSync();

/// The answers the repository tests read, by endpoint (ids as `{id}`), from
/// test/fixtures/sample_backend.json (tool/build_sample_backend.dart).
final Map<String, Object?> sampleAnswers = () {
  final recorded =
      (jsonDecode(_fixture('test/fixtures/sample_backend.json')) as Map)
          .cast<String, Object?>();
  // Where a test answered with next to nothing, an answer built from the model the
  // app reads it into (tool/synthesize_samples.py).
  final synthesized =
      (jsonDecode(_fixture('test/fixtures/synthesized_backend.json')) as Map)
          .cast<String, Object?>();
  return {...recorded, ...synthesized, ..._byHand};
}();

const _company = {'id': 'c-1', 'name': 'TCL', 'short_name': 'TCL'};

/// HRM numbers its companies; ERP keys them by UUID.
const _hrmCompany = {
  'id': 1,
  'name': 'TCL',
  'short_name': 'TCL',
  'employee_id_prefix': 'TCL',
};

Map<String, Object?> _page(List<Object?> results) => {
  'count': results.length,
  'next': null,
  'previous': null,
  'results': results,
  'total_pages': 1,
  'current_page': 1,
  'page_size': 20,
};

/// Choices a page needs before it loads anything, for the `utils` answers
/// that have none.
const Map<String, Object?> _choices = {
  'companies': [_hrmCompany],
  'locations': [
    {
      'id': 1,
      'name': 'Head Office',
      'short_name': 'HO',
      'company': 1,
      'company_id': 1,
    },
  ],
  'departments': [
    {'id': 1, 'name': 'Civil', 'location': 1, 'company': 1},
  ],
};

Map<String, Object?> _account(
  String id,
  String code,
  String name, {
  String type = 'ASSET',
  String? parent,
  bool children = false,
}) => {
  'id': id,
  'code': code,
  'name': name,
  'account_type': type,
  'normal_balance': type == 'ASSET' || type == 'EXPENSE' ? 'DEBIT' : 'CREDIT',
  'parent': parent,
  'parent_name': null,
  'coa_entity_type': '',
  'coa_entity_id': '',
  'coa_entity_name': '',
  'reference_id': '',
  'description': '',
  'is_active': true,
  'is_header': children,
  'has_children': children,
  'is_match': false,
};

final List<Object?> _coaChildren = [
  _account('a-11', '1100', 'Cash and Bank', parent: 'a-1', children: true),
  _account('a-12', '1200', 'Accounts Receivable', parent: 'a-1'),
];

/// Answers neither the tests nor the models give.
final Map<String, Object?> _byHand = {
  'GET /api/accounting/accounting-utils/account/utils/': {
    'companies': [
      {'id': 'c-1', 'company_name': 'TCL', 'company_short_name': 'TCL'},
    ],
    'account_types': ['Asset', 'Liability', 'Equity', 'Income', 'Expense'],
  },
  'GET /api/accounting/account/get-accounts/': {
    'mother_coa': [
      _account('a-1', '1000', 'Assets', children: true),
      _account('a-2', '2000', 'Liabilities', type: 'LIABILITY', children: true),
      _account('a-4', '4000', 'Income', type: 'INCOME'),
    ],
    'entity_coa': <String, Object?>{},
  },
  'GET /api/accounting/account/search-accounts/': [
    _account('a-1', '1000', 'Assets', children: true),
    {
      ..._account('a-11', '1100', 'Cash and Bank', parent: 'a-1'),
      'is_match': true,
    },
  ],
  'GET /api/requisition-management/requisition-management-utils/informations/utils/':
      {
        'companies': [_company],
        'requisition_status': {
          'DRAFT': 'Draft',
          'PENDING': 'Pending',
          'APPROVED': 'Approved',
        },
        'requisition_priority': {'LOW': 'Low', 'HIGH': 'High'},
      },
  'GET /api/service_permission/role/fetch-all/': {
    ..._page([
      for (final (i, name) in ['HR Manager', 'Accountant'].indexed)
        {
          'id': i + 1,
          'name': name,
          'description': 'Looks after $name work.',
          'is_active': true,
          'is_system_role': i == 1,
          'permissions_count': 12,
          'users_count': 3,
          'created_at': '2026-12-01T09:00:00Z',
          'updated_at': '2026-12-01T09:00:00Z',
        },
    ]),
    'summary': {
      'total': 2,
      'active': 2,
      'inactive': 0,
      'system': 1,
      'custom': 1,
      'members_assigned': 6,
    },
  },
  for (final unread in ['', '-unread'])
    'GET /api/service_notification/notification/fetch-user$unread-notifications/':
        _page([
          for (var i = 1; i <= 3; i++)
            {
              'id': i,
              'read': i == 2,
              'time_ago': '$i hours ago',
              'notification': {
                'id': 'n-$i',
                'notification_type': ['INFO', 'WARNING', 'ERROR'][i - 1],
                'title': 'Leave request $i',
                'description': 'Rahim Uddin asked for leave.',
                'link': '/leave-management/my-leave-requests/$i',
                'company_name': 'TCL',
                'created_at': '2026-12-0${i}T09:00:00Z',
              },
            },
        ]),
  'GET /api/service_permission/permission/directory/': {
    'employees': sampleDirectory,
    'filters': {
      for (final key in ['companies', 'locations', 'departments'])
        key: [
          {
            'id': 1,
            'name': 'TCL',
            'company_ids': [1],
          },
        ],
    },
  },
  for (final (path, kind) in [
    ('employee-allowances', EmployeePayItemKind.benefit),
    ('employee-deductions', EmployeePayItemKind.deduction),
  ]) ...{
    'GET /api/service_payroll/$path/fetch-all/': _page([
      payItemJson(kind, id: 1),
      payItemJson(
        kind,
        id: 2,
        isActive: false,
        calculationType: 'PERCENTAGE',
        effectiveTo: '2026-12-31',
      ),
    ]),
    'GET /api/service_payroll/$path/{id}/details/': payItemDetailJson(
      kind,
      id: 1,
    ),
  },
  'GET /api/service_payroll/payroll/bank-advice/{id}/': adviceJson(),
  'GET /api/service_payroll/tax-brackets/fetch-all/': _page([
    taxBracketJson(id: 1),
    taxBracketJson(
      id: 2,
      gender: 'female',
      max: null,
      rate: '10.00',
      isActive: false,
    ),
  ]),
  'GET /api/service_payroll/manual-tax/fetch-all/': _page([
    manualTaxJson(id: 1),
    manualTaxJson(id: 2),
  ]),
  for (final auto in [false, true])
    'GET /api/salary_appraisal/${auto ? 'company' : 'hr'}-salary-appraisal/fetch/':
        _page([
          appraisalListJson(auto: auto),
          appraisalListJson(
            id: 22,
            type: 'decrement',
            applied: true,
            auto: auto,
            approval: 'Approved',
          ),
        ]),
  for (final kind in ['hr', 'company'])
    'GET /api/salary_appraisal/$kind-salary-appraisal/{id}/details/':
        appraisalDetailJson(
          auto: kind == 'company',
          canApprove: true,
          canReject: true,
        ),
  'GET /api/mess-fooding/mess-fooding/list/': _page([
    messFoodingConfigJson(id: 1),
    messFoodingConfigJson(id: 2),
  ]),
  'GET /api/employee/employee/fetch-employees/': _page([
    employeeRowJson(),
    employeeRowJson(
      id: 'EMP-002',
      name: 'Rahim Uddin',
      status: 'Resigned',
      phone: null,
    ),
  ]),
  for (final kind in ['management', 'requests']) ...{
    'GET /api/employee/employee/employee-working-location-transfer-$kind/fetch/':
        _page([
          transferListJson(),
          transferListJson(
            id: 2,
            status: 'Approved',
            applied: true,
            initiatedById: 'EMP-009',
          ),
        ]),
    'GET /api/employee/employee/employee-working-location-transfer-$kind/{id}/details/':
        transferDetailJson(),
    'GET /api/service_leave_management/leave-encashment-$kind/fetch/': _page([
      _encashment(1, 'Draft'),
      _encashment(2, 'Approved'),
    ]),
    'GET /api/service_leave_management/leave-encashment-$kind/{id}/details/':
        _encashment(1, 'Draft'),
  },
  'GET /api/service_payroll/emergency-advance-payouts/fetch-all/': _page([
    for (final (i, scenario) in EmergencyScenario.values.indexed)
      emergencyListRowJson(id: i + 1, scenario: scenario),
  ]),
  'GET /api/service_payroll/emergency-advance-payouts/{id}/fetch/':
      emergencyRecordJson(),
};

Map<String, Object?> _encashment(int id, String status) => {
  'id': id,
  'employee_details': {
    'employee_id': 'TCL-0001',
    'employee_full_name': 'Rahim Uddin',
    'employee_status': 'Active',
    'employee_department_name': 'Civil',
    'employee_designation_name': 'Engineer',
  },
  'number_of_days_requested': '5.00',
  'total_amount_encashed': '5000.00',
  'employee_comments': 'Unused leave',
  'status': status,
  'status_display': status,
  'created_by_hr': id == 2,
  'created_at': '2026-12-01T09:00:00Z',
  'updated_at': '2026-12-01T09:00:00Z',
  'can_edit': status == 'Draft',
  'can_cancel': status == 'Draft',
  'can_submit': status == 'Draft',
};

final List<Map<String, Object?>> sampleDirectory = [
  for (var i = 1; i <= 2; i++)
    {
      'id': '$i',
      'employee_id': 'TCL-000$i',
      'name': 'Rahim Uddin $i',
      'status': i == 1 ? 'Active' : 'Resigned',
      'company_id': 1,
      'company': 'TCL',
      'location_id': 1,
      'location': 'Head Office',
      'department_id': 1,
      'department': 'Civil',
      'designation': 'Engineer',
      'roles': ['HR Manager'],
      'role_ids': [1],
      'direct_grants': 2,
      'direct_denies': 1,
      'has_login': i == 1,
      'is_superuser': false,
    },
];

/// The reports every module lists in one shape.
Object? _report(String path) {
  if (path.endsWith('/catalogue/list/')) {
    return {
      'report_count': 1,
      'groups': [
        {
          'key': 'summary',
          'label': 'Summary',
          'description': 'What happened.',
          'icon': 'chart',
          'reports': [
            {
              'slug': 'summary',
              'group': 'summary',
              'title': 'Summary',
              'subtitle': 'By department',
              'description': 'Everything, by department.',
              'icon': 'chart',
              'orientation': 'landscape',
              'filters': _reportFilters,
            },
          ],
        },
      ],
    };
  }
  if (path.endsWith('/catalogue/utils/')) {
    const options = [
      {'id': 1, 'name': 'Civil', 'code': 'CIV'},
      {'id': 2, 'name': 'Accounts', 'code': 'ACC'},
    ];
    return {
      ..._choices,
      'departments': options,
      'department': options,
      'options': {'departments': options},
      'results': options,
    };
  }
  if (path.endsWith('/preview/')) {
    const columns = [
      {'key': 'name', 'label': 'Name', 'fmt': 'text', 'align': 'left'},
      {'key': 'joined', 'label': 'Joined', 'fmt': 'date', 'align': 'left'},
      {'key': 'days', 'label': 'Days', 'fmt': 'int', 'align': 'right'},
      {'key': 'amount', 'label': 'Amount', 'fmt': 'money', 'align': 'right'},
      {'key': 'share', 'label': 'Share', 'fmt': 'percent', 'align': 'right'},
      {'key': 'paid', 'label': 'Paid', 'fmt': 'bool', 'align': 'left'},
    ];
    const rows = [
      {
        'name': 'Civil',
        'joined': '2026-12-01',
        'days': 20,
        'amount': 1000.5,
        'share': 60,
        'paid': true,
      },
      {
        'name': 'Accounts',
        'joined': '2026-12-02',
        'days': 10,
        'amount': 500,
        'share': 40,
        'paid': false,
      },
    ];
    return {
      'report': 'Summary',
      'company_name': 'TCL',
      'sub_title': 'December 2026',
      'file_name': 'summary',
      'page': 1,
      'page_size': 20,
      'total_count': 2,
      'total_pages': 1,
      'has_next': false,
      'sections': [
        for (final kind in ['cards', 'info', 'note', 'unheard-of'])
          {
            'kind': kind,
            'header': 'Section $kind',
            'text': 'A note.',
            'items': [
              {'label': 'People', 'value': 30, 'color': 'green', 'fmt': 'int'},
              {
                'label': 'Paid',
                'value': 1500.5,
                'color': 'red',
                'fmt': 'money',
              },
            ],
            'data': {'From': '2026-12-01', 'To': '2026-12-31'},
          },
        for (final chart in ['bar', 'line', 'pie'])
          for (final kind in ['table', 'breakdown'])
            {
              'kind': kind,
              'header': 'By department',
              'columns': columns,
              'rows': rows,
              'totals': {'days': 'sum', 'amount': 1500.5},
              'serial': true,
              'share_column': 'amount',
              'grouped': chart == 'pie',
              'chart': {
                'kind': chart,
                'label_column': 'name',
                'value_column': 'amount',
                'title': 'Amount',
                'series': ['days', 'amount'],
              },
            },
      ],
    };
  }
  return null;
}

const _reportFilters = [
  {'key': 'search', 'label': 'Search', 'type': 'text', 'placeholder': 'Search'},
  {
    'key': 'department',
    'label': 'Department',
    'type': 'select',
    'source': 'departments',
  },
  {'key': 'from', 'label': 'From', 'type': 'date', 'required': true},
  {'key': 'paid', 'label': 'Paid only', 'type': 'boolean', 'default': true},
];

/// A fixture's answer by the end of its path.
Object? _known(String end) =>
    sampleAnswers.entries.firstWhere((e) => e.key.endsWith(end)).value;

/// Rounds off [answer] where it leaves a page with nothing to show.
Object? _completed(String key, Object? answer) {
  if (key.startsWith('GET ') &&
      (key.contains('/utils/') || key.endsWith('-utils/')) &&
      !key.contains('/project-management/')) {
    final known = answer is Map ? answer : const {};
    return {
      ..._choices,
      for (final e in known.entries)
        if (!(_choices.containsKey(e.key) &&
            (e.value is List && (e.value as List).isEmpty)))
          '${e.key}':
              e.value is Map &&
                  (e.value as Map).isEmpty &&
                  key.contains('/asset-management/')
              ? {'FIRST': 'First', 'SECOND': 'Second'}
              : e.value,
    };
  }
  if (RegExp(r'^GET .*/asset/[^/]+/detail/$').hasMatch(key) && answer is Map) {
    return {
      ...answer,
      'requires_meter_log': true,
      'requires_fuel_log': true,
      'requires_work_log': true,
    };
  }
  if (key.endsWith('/company-designation/fetch-all/') && answer is List) {
    return _page(answer);
  }
  // Budget lines come grouped: by item type, then by category.
  if (key.endsWith('-boq-budgeting-line/') && key.contains('/fetch-')) {
    const total = {'total_cost': 1000.5, 'total_quantity': 12};
    return {
      ..._page(const []),
      'count': 1,
      'results': {
        'item_types': [
          {
            'Material': [
              {
                'Cement': {
                  'data': [_known('/get-boq-budgeting-line/')],
                  ...total,
                },
              },
            ],
            ...total,
          },
        ],
        'grand_total': total,
        'page_total': total,
      },
    };
  }
  // The same record in each of the lists a portfolio is made of.
  if (key.endsWith('/my-portfolio/') &&
      answer is Map &&
      !answer.containsKey('active')) {
    Map<String, Object?> record(int id, String status) => {
      'id': id,
      'loan_type': 'Personal Loan',
      'loan_type_name': 'Personal Loan',
      'status': status,
      'status_display': status,
      'amount': '12000.00',
      'loan_amount': '12000.00',
      'advance_amount': '12000.00',
      'total_paid': '1000.00',
      'total_recovered': '1000.00',
      'remaining_balance': '11000.00',
      'outstanding': '11000.00',
      'reason': 'Family',
      'request_date': '2026-11-01',
      'loan_date': '2026-11-01',
      'created_at': '2026-11-01T09:00:00Z',
      'can_edit': status != 'ACTIVE',
      'can_submit': status == 'DRAFT',
      'can_delete': status == 'DRAFT',
      'period_breakdown': [
        for (final (i, time) in ['past', 'current', 'future'].indexed)
          {
            'pay_period_id': i + 1,
            'pay_period_name': 'Period ${i + 1}',
            'status': time,
            'due': '1000.00',
            'amount_due': '1000.00',
            'recovered': i == 0 ? '1000.00' : '0.00',
            'start_date': '2026-1$i-01',
            'end_date': '2026-1$i-28',
          },
      ],
    };
    return {
      ...answer,
      'active': [record(1, 'ACTIVE')],
      'pending': [record(2, 'DRAFT'), record(3, 'PENDING')],
      'history': [record(4, 'COMPLETED'), record(5, 'REJECTED')],
    };
  }
  // The generator takes an appraisal's status for its employee.
  if (key.contains('/salary_appraisal/')) return _statusAsText(answer);
  return answer;
}

Object? _statusAsText(Object? v) => switch (v) {
  final Map m => {
    for (final e in m.entries)
      '${e.key}': e.key == 'status' && e.value is Map
          ? 'draft'
          : _statusAsText(e.value),
  },
  final List l => [for (final x in l) _statusAsText(x)],
  _ => v,
};

String sampleKey(String method, String path) =>
    '$method ${path.replaceAllMapped(RegExp(r'/(\d+|[0-9a-fA-F]{8}-[0-9a-fA-F-]{27,})(?=/|$)'), (_) => '/{id}')}';

/// Requests that got a sample answer, and those that did not.
final sampleHits = <String>{};
final sampleMisses = <String>{};

/// Answers every request the repository tests know with their sample answer,
/// and anything else with an empty success.
///
/// [change], when given, is put over every answer: a status, a flag.
void serveSampleData(
  FakeServer server, {
  Object? Function(Object? answer)? change,
}) {
  Object? changed(Object? answer) => change == null ? answer : change(answer);
  server.handle((r) {
    final key = sampleKey(r.method, r.path);
    if (_report(r.path) case final report?) {
      return FakeResponse(200, changed(report));
    }
    // Asked for without a page, the roles come as a plain list.
    if (r.path.endsWith('/role/fetch-all/') &&
        !r.uri.queryParameters.containsKey('page')) {
      return FakeResponse(200, changed((sampleAnswers[key] as Map)['results']));
    }
    // A node's children come as a plain list; the roots, grouped.
    if (r.path.endsWith('/accounting/account/get-accounts/') &&
        r.uri.queryParameters.containsKey('parent_id')) {
      return FakeResponse(
        200,
        changed(
          r.uri.queryParameters['parent_id'] == 'a-1'
              ? _coaChildren
              : [
                  _account(
                    '${r.uri.queryParameters['parent_id']}-1',
                    '9999',
                    'Petty Cash',
                    parent: r.uri.queryParameters['parent_id'],
                  ),
                ],
        ),
      );
    }
    if (sampleAnswers.containsKey(key)) {
      sampleHits.add(key);
      return FakeResponse(200, changed(_completed(key, sampleAnswers[key])));
    }
    // Fixture paths keep the ids the tests used ("K1", "P1"): match on the
    // rest of the path.
    for (final e in sampleAnswers.entries) {
      if (_sameShape(e.key, key)) {
        sampleHits.add(key);
        return FakeResponse(200, changed(_completed(key, e.value)));
      }
    }
    sampleMisses.add(key);
    return FakeResponse(200, changed(_completed(key, <String, dynamic>{})));
  });
}

bool _sameShape(String known, String asked) {
  final a = known.split(RegExp(r'[ /]'));
  final b = asked.split(RegExp(r'[ /]'));
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] == b[i] || a[i] == '{id}' || b[i] == '{id}') continue;
    // A test's made-up key, such as K1 or Y1.
    if (RegExp(r'^[A-Z]\d+$').hasMatch(a[i])) continue;
    return false;
  }
  return true;
}
