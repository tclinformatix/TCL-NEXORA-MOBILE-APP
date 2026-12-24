import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/providers/offboardingProviders/employee_terminations_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/offboarding/employee_resignation_details_screen.dart';
import 'package:nexora/screens/offboarding/employee_resignation_management_screen.dart';
import 'package:nexora/screens/offboarding/employee_termination_details_screen.dart';
import 'package:nexora/screens/offboarding/employee_termination_management_screen.dart';
import 'package:nexora/screens/offboarding/my_resignation_request_details_screen.dart';
import 'package:nexora/screens/offboarding/my_resignation_requests_screen.dart';
import 'package:nexora/screens/offboarding/utils/resignation_widgets.dart';
import 'package:nexora/screens/offboarding/utils/termination_widgets.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';
import 'package:provider/provider.dart';

import '../helpers/form_factors.dart';
import '../helpers/offboarding_app.dart';
import '../helpers/offboarding_fixtures.dart';

/// Resignation and termination details beside the list on a wide window (3.4).
Future<OffboardingFakes> _open(
  WidgetTester tester,
  FormFactor size,
  Widget home, {
  OffboardingFakes? fakes,
  Set<String> denied = const {},
  bool tall = false,
}) async {
  size.apply(tester);
  // Tall enough for a whole create form (a lazy list: what is off screen is
  // not built, and cannot be tapped).
  if (tall) tester.view.physicalSize = Size(size.size.width, 3000);
  final f = fakes ?? _records();
  await tester.pumpWidget(offboardingApp(f, home: home, denied: denied));
  await tester.pumpAndSettle();
  return f;
}

/// Every record answers with its own id.
OffboardingFakes _records() {
  final fakes = OffboardingFakes();
  for (final id in [1, 2, 101]) {
    fakes.my.detailsById[id] = resignationDetail(id: id);
    fakes.employee.detailsById[id] = resignationDetail(id: id);
    fakes.termination.detailsById[id] = terminationDetail(id: id);
  }
  return fakes;
}

Finder _resignation(int id) => find.byWidgetPredicate(
  (w) => w is ResignationListCard && w.resignation.id == id,
);

Finder _termination(int id) => find.byWidgetPredicate(
  (w) => w is TerminationListCard && w.termination.id == id,
);

Finder get _pane => find.byType(DetailsPaneScope);

Finder _inPane(Finder finder) => find.descendant(of: _pane, matching: finder);

Future<void> _tap(WidgetTester tester, Finder card) async {
  await tester.tap(card);
  await tester.pumpAndSettle();
}

void main() {
  tearDown(AppShortcutTargets.resetForTest);

  const my = MyResignationRequestsScreen();
  const hr = EmployeeResignationManagementScreen();
  const terminations = EmployeeTerminationManagementScreen();

  for (final size in [
    FormFactor.phone,
    FormFactor.tablet,
    FormFactor.narrowDesktop,
  ]) {
    testWidgets('${size.name}: a resignation opens the details page', (
      tester,
    ) async {
      final fakes = await _open(tester, size, my);
      await _tap(tester, _resignation(2));
      expect(fakes.pushed.single.name, AppRoutes.myResignationRequestDetails);
      expect(fakes.pushed.single.arguments, 2);
      expect(_pane, findsNothing);
    });

    testWidgets('${size.name}: a termination opens the details page', (
      tester,
    ) async {
      final fakes = await _open(tester, size, terminations);
      await _tap(tester, _termination(2));
      expect(fakes.pushed.single.name, AppRoutes.employeeTerminationDetails);
      expect(_pane, findsNothing);
    });
  }

  group('desktop resignations', () {
    testWidgets('a card opens its details beside the list', (tester) async {
      final fakes = await _open(tester, FormFactor.desktop, my);
      await _tap(tester, _resignation(2));

      expect(fakes.pushed, isEmpty);
      expect(
        _inPane(find.byType(MyResignationRequestDetailsScreen)),
        findsOneWidget,
      );
      expect(fakes.my.detailRequests, [2]);
      expect(_inPane(find.text('Resignation #2')), findsOneWidget);
      expect(
        tester.widget<ResignationListCard>(_resignation(2)).selected,
        isTrue,
      );
      expect(
        tester.widget<ResignationListCard>(_resignation(1)).selected,
        isFalse,
      );
      expect(_inPane(find.byType(CloseButton)), findsOneWidget);
      expect(_inPane(find.byTooltip('Back')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a slow reply for the first card does not replace the second', (
      tester,
    ) async {
      final fakes = _records();
      final gate = Completer<void>();
      fakes.employee.detailGates[1] = gate;
      await _open(tester, FormFactor.desktop, hr, fakes: fakes);

      await tester.tap(_resignation(1));
      await tester.pump();
      await tester.pump();
      await _tap(tester, _resignation(2));
      gate.complete();
      await tester.pumpAndSettle();

      expect(fakes.employee.detailRequests, [1, 2]);
      expect(
        _inPane(find.byType(EmployeeResignationDetailsScreen)),
        findsOneWidget,
      );
      expect(_inPane(find.text('Resignation #2')), findsOneWidget);
      expect(_inPane(find.text('Resignation #1')), findsNothing);
    });

    testWidgets('Esc closes the pane', (tester) async {
      final fakes = await _open(tester, FormFactor.desktop, my);
      await _tap(tester, _resignation(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_pane, findsNothing);
      expect(
        tester.widget<ResignationListCard>(_resignation(1)).selected,
        isFalse,
      );
      expect(fakes.pushed, isEmpty);
    });

    testWidgets('a new request opens beside the list', (tester) async {
      final fakes = await _open(tester, FormFactor.desktop, my, tall: true);
      await tester.tap(find.byTooltip('New Resignation Request'));
      await tester.pumpAndSettle();
      await pickOffboarding(tester, 'Select Reason', 'Better Opportunity');
      await tester.tap(find.text('Create Request'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(fakes.my.created, hasLength(1));
      expect(fakes.pushed, isEmpty);
      expect(_inPane(find.text('Resignation #101')), findsOneWidget);
      await settleOffboardingToasts(tester);
    });
  });

  group('desktop terminations', () {
    testWidgets('a card opens its details with the company', (tester) async {
      final fakes = await _open(tester, FormFactor.desktop, terminations);
      await _tap(tester, _termination(2));

      expect(fakes.pushed, isEmpty);
      final page = tester.widget<EmployeeTerminationDetailsScreen>(
        _inPane(find.byType(EmployeeTerminationDetailsScreen)),
      );
      expect(page.terminationId, 2);
      expect(page.companyId, 7);
      expect(_inPane(find.text('Termination #2')), findsOneWidget);
      expect(
        tester.widget<TerminationListCard>(_termination(2)).selected,
        isTrue,
      );
      expect(_inPane(find.byTooltip('Back')), findsNothing);
    });

    testWidgets('the list button sits in the list pane, clear of the pane', (
      tester,
    ) async {
      await _open(tester, FormFactor.desktop, terminations);
      await _tap(tester, _termination(1));

      final paneRect = tester.getRect(_pane);
      final listButtons = [
        for (final e in find.byType(FloatingActionButton).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ].where((r) => r.right <= paneRect.left);
      expect(listButtons, hasLength(1));
      expect(_inPane(find.byType(FloatingActionButton)), findsOneWidget);
    });

    testWidgets('a new termination opens beside the list', (tester) async {
      final fakes = await _open(
        tester,
        FormFactor.desktop,
        terminations,
        denied: const {'audit-view-model'},
        tall: true,
      );
      await tester.tap(find.byTooltip('New Termination'));
      await tester.pumpAndSettle();
      await pickOffboarding(tester, 'Select Employee', 'Jane Doe (EMP-001)');
      await tester.tap(find.text('Create Termination'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(fakes.termination.created, hasLength(1));
      expect(fakes.pushed, isEmpty);
      expect(_inPane(find.text('Termination #101')), findsOneWidget);
      await settleOffboardingToasts(tester);
    });

    testWidgets('another company closes the pane', (tester) async {
      await _open(tester, FormFactor.desktop, terminations);
      await _tap(tester, _termination(1));
      expect(_pane, findsOneWidget);

      final context = tester.element(
        find.byType(EmployeeTerminationManagementScreen),
      );
      await context.read<EmployeeTerminationsProvider>().selectCompany(8);
      await tester.pumpAndSettle();

      expect(_pane, findsNothing);
    });
  });
}
