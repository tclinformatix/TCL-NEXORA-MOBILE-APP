// A payroll run, end to end: HR calculates a draft run and finalizes it, the
// signatory approves it through HRM's bridge, and the run can be disbursed. A
// fake HRM keeps the run's state between the steps.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/services/api_service.dart';

import '../../test/helpers/fake_server.dart';
import '../../test/helpers/payroll_run_fixtures.dart';
import 'app_flows.dart';

const _runs = '/service_payroll/payroll-runs';

class PayrollBackend {
  String status = 'DRAFT';
  final calculated = <Map>[];

  Map<String, dynamic> _detail() => {
    ...payrollRunDetailJson(status: status),
    if (status == 'FINALIZED' || status == 'APPROVED')
      'signatory_details': {
        'overall_status': status == 'APPROVED' ? 'approved' : 'pending',
        'task_type': 'payroll_run',
        'task_object_id': '5',
        'data': {
          '1': [
            {
              'pk': 901,
              'sequence_no': 1,
              'layer_final_status': status == 'APPROVED'
                  ? 'approved'
                  : 'pending',
              'status': status == 'APPROVED' ? 'approved' : 'pending',
              'role': 'Finance Head',
              'can_approve': status == 'FINALIZED',
              'can_reject': status == 'FINALIZED',
              'sequence_approver_information': {
                'id': 'TCL-0009',
                'full_name': 'Nusrat Jahan',
              },
            },
          ],
        },
      },
  };

  void install(FakeServer server) {
    server
      ..on('GET', '$_runs/5/detail/', (_) => FakeResponse(200, _detail()))
      ..on(
        'GET',
        '$_runs/5/recovery-preview/',
        (_) => FakeResponse(200, recoveryPreviewJson()),
      )
      ..on(
        'GET',
        '$_runs/payroll-employees/',
        (_) => const FakeResponse(200, <dynamic>[]),
      )
      ..on('POST', '$_runs/5/calculate/', (r) {
        calculated.add(r.body as Map);
        status = 'CALCULATED';
        return const FakeResponse(200, {
          'message': 'Payroll calculated for 2 employees',
        });
      })
      ..on('POST', '$_runs/5/finalize/', (_) {
        if (status != 'CALCULATED') {
          return const FakeResponse(400, {'error': 'Calculate first'});
        }
        status = 'FINALIZED';
        return const FakeResponse(200, {'message': 'Sent for approval'});
      })
      ..on('POST', '/signatory/901/approve/', (_) {
        status = 'APPROVED';
        return const FakeResponse(200, {'message': 'Approved'});
      });
  }
}

Future<void> _openMenu(WidgetTester tester) async {
  // A toast from the last step sits over the app bar on desktop.
  await clearToasts(tester);
  await tester.tap(find.byTooltip('More actions'));
  await settle(tester);
}

Future<void> _menu(WidgetTester tester, String action) async {
  await _openMenu(tester);
  await tester.tap(find.text(action).last);
  await settle(tester);
}

void payrollFlows() {
  testWidgets(
    'a draft run is calculated, finalized, approved and ready to disburse',
    (tester) async {
      final payroll = PayrollBackend();
      final server = await startApp(
        tester,
        signedIn: true,
        configure: payroll.install,
      );

      AppRoutes.navigatorKey.currentState!.pushNamed(
        AppRoutes.payrollRunDetails,
        arguments: 5,
      );
      await settle(tester);
      expect(find.text('Run profile'), findsOneWidget);

      // ── Calculate ───────────────────────────────────────────────────────────
      await _menu(tester, 'Calculate');
      final runButton = find.text('Run Calculation');
      await tester.scrollUntilVisible(
        runButton,
        300,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(runButton);
      await settle(tester);
      expect(payroll.calculated, hasLength(1));
      expect(payroll.status, 'CALCULATED');

      // ── Finalize ────────────────────────────────────────────────────────────
      await _menu(tester, 'Finalize');
      await tester.tap(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.bySubtype<ElevatedButton>(),
            )
            .last,
      );
      await settle(tester);
      expect(payroll.status, 'FINALIZED');
      expect(
        server.requests.where((r) => r.path.endsWith('$_runs/5/finalize/')),
        hasLength(1),
      );

      // ── The signatory approves ──────────────────────────────────────────────
      await clearToasts(tester);
      await tester.tap(find.byTooltip('Signatories'));
      await settle(tester);
      expect(find.text('Payroll Run Signatories'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Approve').last);
      await settle(tester);
      await tester.tap(
        find
            .descendant(of: find.byType(Dialog), matching: find.text('Approve'))
            .last,
      );
      await settle(tester);

      final approve = server.requests.lastWhere(
        (r) => r.path.endsWith('/signatory/901/approve/'),
      );
      final hrm = Uri.parse(BackendConfig.apiBaseUrl(BackendSource.hrm));
      expect(
        approve.uri.authority,
        hrm.authority,
        reason: 'HRM relays the decision; the ERP host does not serve it',
      );
      expect(payroll.status, 'APPROVED');

      // ── Approved: it can be disbursed, and no longer finalized ──────────────
      await _openMenu(tester);
      expect(find.text('Disburse'), findsOneWidget);
      expect(find.text('Finalize'), findsNothing);
      await clearToasts(tester);
    },
  );
}
