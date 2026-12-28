// Leave, end to end: an employee applies, their line manager approves, and the
// employee sees it approved. A fake HRM keeps the requests between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/fake_server.dart';
import 'app_flows.dart';

const _base = '/service_leave_management';
const _company = {'id': 1, 'name': 'Tanvir Constructions', 'short_name': 'TC'};
const _policy = {
  'id': 4,
  'leave_type': 'Casual Leave',
  'leave_days_per_year': 10,
  'terms_and_conditions': '1. Apply a day ahead.',
  'include_holidays': false,
  'is_special_leave': false,
  'allow_document_upload': false,
  'allow_previous_date': true,
};
const _employee = {
  'employee_id': 'TCL-0001',
  'employee_full_name': 'Rahim Uddin',
  'employee_designation': 'Site Engineer',
  'employee_department': 'Engineering',
  'employee_working_location': 'Dhaka',
};

/// What the HRM keeps: the leave requests, and the line manager's decision.
class LeaveBackend {
  final requests = <Map<String, dynamic>>[];

  Map<String, dynamic> _detail(
    Map<String, dynamic> r, {
    required bool asApprover,
  }) => {
    ...r,
    'leave_policy': _policy,
    'leave_days': 1,
    'documents': <dynamic>[],
    'can_update': r['status'] == 'pending' && !asApprover,
    'can_cancel': r['status'] == 'pending' && !asApprover,
    'approvals': [
      {
        'layer_number': 1,
        'layer_type': 'line_manager',
        'layer_name': 'Line Manager',
        'layer_status': r['status'],
        'all_signatories': [
          {
            'approval_id': 501,
            'employee_id': 'TCL-0002',
            'employee_name': 'Karim Ahmed',
            'designation': 'Project Manager',
            'status': r['status'],
            'comments': r['comments'] ?? '',
            'can_approve': asApprover && r['status'] == 'pending',
            'can_reject': asApprover && r['status'] == 'pending',
          },
        ],
      },
    ],
  };

  Map<String, dynamic> _page() => {
    'count': requests.length,
    'next': null,
    'previous': null,
    'results': [
      for (final r in requests)
        {
          ...r,
          'leave_policy': {'id': 4, 'leave_type': 'Casual Leave'},
          'leave_days': 1,
        },
    ],
  };

  void install(FakeServer server) {
    const utils = {
      'companies': [_company],
      'status': {
        'pending': 'Pending',
        'approved': 'Approved',
        'rejected': 'Rejected',
      },
      'leave': {
        'count': 1,
        'next': null,
        'results': [_policy],
      },
    };
    for (final side in ['employee-leave-request', 'leave-management']) {
      final asApprover = side == 'leave-management';
      server
        ..on(
          'GET',
          '$_base/$side/utils/',
          (_) => const FakeResponse(200, utils),
        )
        ..on('GET', '$_base/$side/fetch/', (_) => FakeResponse(200, _page()))
        ..on(
          'GET',
          '$_base/$side/leave-policy-breakdown/',
          (_) => const FakeResponse(200, {
            'annual_leave_entitlement': 10,
            'carry_forward_balance': 0,
            'total_used_days': 2,
            'current_leave_balance': 8,
            'pending_leave_days': 0,
            'year': 2026,
            'usable_leave_days': 8,
          }),
        )
        ..on(
          'GET',
          '$_base/$side/leave-request-preview/',
          (r) => FakeResponse(200, {
            'leave_days': 1,
            'leave_start_date': r.uri.queryParameters['leave_start_date'],
            'leave_end_date': r.uri.queryParameters['leave_end_date'],
            'spans_multiple_years': false,
            'can_submit': true,
            'years': [
              {
                'year': 2026,
                'days_in_year': 1,
                'annual_leave_entitlement': 10,
                'usable_leave_days': 8,
                'fits': true,
              },
            ],
          }),
        )
        ..handle((r) {
          final m = RegExp('$_base/$side/(\\d+)/detail/\$').firstMatch(r.path);
          if (r.method != 'GET' || m == null) return null;
          final id = int.parse(m.group(1)!);
          final found = requests.where((x) => x['id'] == id).firstOrNull;
          return found == null
              ? const FakeResponse(404, {'detail': 'Not found.'})
              : FakeResponse(200, _detail(found, asApprover: asApprover));
        });
    }
    server
      ..on(
        'GET',
        '$_base/employee-leave-request/leave-balance/',
        (_) => const FakeResponse(200, <dynamic>[]),
      )
      ..on('POST', '$_base/employee-leave-request/create/', (r) {
        final body = r.body as Map;
        final created = {
          'id': 100 + requests.length,
          'employee': _employee,
          'created_by': _employee,
          'leave_start_date': body['leave_start_date'],
          'leave_end_date': body['leave_end_date'],
          'leave_reason': body['leave_reason'],
          'status': 'pending',
          'created_at': '2026-12-06T09:00:00Z',
        };
        requests.add(created);
        return FakeResponse(201, _detail(created, asApprover: false));
      })
      ..on('POST', '$_base/leave-management/501/approve/', (r) {
        final pending = requests
            .where((x) => x['status'] == 'pending')
            .firstOrNull;
        if (pending == null) {
          return const FakeResponse(400, {'error': 'Already decided'});
        }
        pending['status'] = 'approved';
        pending['comments'] = (r.body as Map)['comments'];
        return const FakeResponse(200, {'message': 'Leave request approved'});
      });
  }
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _tap(
  WidgetTester tester,
  Finder finder, {
  bool scroll = true,
}) async {
  // Not for a page's own buttons: ensureVisible also scrolls the tabs' page
  // view sideways, onto the next tab.
  if (scroll) await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

/// Presses [button] through its own callback: on the host the test font
/// pushes the form's button row past the sheet's edge, where a tap would land
/// on the barrier instead. On a phone the row fits.
Future<void> _press(WidgetTester tester, Finder button) async {
  tester.widget<ButtonStyleButton>(button).onPressed!();
  await settle(tester);
}

void leaveFlows() {
  testWidgets('an employee applies for leave and their manager approves it', (
    tester,
  ) async {
    final leave = LeaveBackend();
    final server = await startApp(
      tester,
      signedIn: true,
      configure: leave.install,
    );

    // ── The employee applies ────────────────────────────────────────────────
    AppNavigation.switchTo(AppRoutes.myLeaveRequests);
    await settle(tester);
    await _tap(tester, find.byTooltip('Apply for Leave'), scroll: false);
    expect(find.text('Create Leave Request'), findsWidgets);

    Finder sheet(Finder f) =>
        find.descendant(of: find.byType(BottomSheet), matching: f);
    await _tap(tester, sheet(find.text('Select Leave Policy')));
    await _tap(tester, find.text('Casual Leave').last);
    await _tap(tester, sheet(_field('Start Date')));
    await _tap(tester, find.text('OK'));
    await _tap(tester, sheet(_field('End Date')));
    await _tap(tester, find.text('OK'));
    await tester.enterText(
      sheet(_field('Reason for Leave')),
      'Family event in Sylhet',
    );
    await _press(
      tester,
      sheet(find.widgetWithText(ElevatedButton, 'Create Leave Request')),
    );

    final create = server.requests.lastWhere(
      (r) => r.path.endsWith('/employee-leave-request/create/'),
    );
    expect((create.body as Map)['leave_policy'], 4);
    expect((create.body as Map)['leave_reason'], 'Family event in Sylhet');
    expect(
      (create.body as Map)['leave_start_date'],
      (create.body as Map)['leave_end_date'],
    );
    expect(leave.requests.single['status'], 'pending');
    expect(
      find.textContaining('Casual Leave', findRichText: true),
      findsWidgets,
    );

    // ── The manager approves ────────────────────────────────────────────────
    AppNavigation.switchTo(AppRoutes.employeeLeaveManagement);
    await settle(tester);
    await _tap(tester, find.text('Rahim Uddin').last);
    expect(find.text('Leave Request Details'), findsOneWidget);

    await _tap(tester, find.byTooltip('Approval Workflow'));
    expect(find.text('Leave Approval Workflow'), findsOneWidget);
    await _tap(tester, find.widgetWithText(ElevatedButton, 'Approve').last);
    // The confirmation dialog: its own Approve button.
    await _tap(
      tester,
      find
          .descendant(of: find.byType(Dialog), matching: find.text('Approve'))
          .last,
    );

    expect(
      server.requests.where(
        (r) => r.path.endsWith('/leave-management/501/approve/'),
      ),
      hasLength(1),
    );
    expect(leave.requests.single['status'], 'approved');
    expect(leave.requests.single['comments'], 'Approved');

    // ── The employee sees it approved ───────────────────────────────────────
    AppNavigation.switchTo(AppRoutes.myLeaveRequests);
    await settle(tester);
    expect(
      find.textContaining(
        RegExp('approved', caseSensitive: false),
        findRichText: true,
      ),
      findsWidgets,
    );
    expect(
      find.textContaining(
        RegExp('pending', caseSensitive: false),
        findRichText: true,
      ),
      findsNothing,
    );
    await clearToasts(tester);
  });
}
