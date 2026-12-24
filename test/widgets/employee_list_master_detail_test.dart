import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_details_screen.dart';
import 'package:nexora/screens/employees/employee_list_screen.dart';
import 'package:nexora/screens/employees/utils/employee_widgets.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';

import '../helpers/employee_app.dart';
import '../helpers/form_factors.dart';

/// The employee list with its details beside it on a wide window (3.4).
Future<EmployeeFakes> _openList(WidgetTester tester, FormFactor size) async {
  size.apply(tester);
  final fakes = EmployeeFakes();
  await tester.pumpWidget(employeeApp(fakes, home: const EmployeeListScreen()));
  await tester.pumpAndSettle();
  return fakes;
}

Finder _card(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(EmployeeListCard));

Finder get _pane => find.byType(DetailsPaneScope);

bool _isSelected(WidgetTester tester, String name) =>
    tester.widget<EmployeeListCard>(_card(name).first).selected;

Future<void> _tapCard(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: _card(name).first, matching: find.text(name)).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(AppShortcutTargets.resetForTest);

  for (final size in [
    FormFactor.phone,
    FormFactor.tablet,
    FormFactor.narrowDesktop,
  ]) {
    testWidgets('${size.name}: a card opens the details page', (tester) async {
      final fakes = await _openList(tester, size);
      await _tapCard(tester, 'Jane Doe');
      expect(fakes.pushed.map((s) => s.name), [
        AppRoutes.employeesEmployeeDetails,
      ]);
      expect(fakes.pushed.single.arguments, 'EMP-001');
      expect(_pane, findsNothing);
      await settleEmployeeToasts(tester);
    });
  }

  group('desktop', () {
    testWidgets('a card opens its details beside the list', (tester) async {
      final fakes = await _openList(tester, FormFactor.desktop);
      expect(find.text('Select an item to see its details'), findsOneWidget);

      await _tapCard(tester, 'Jane Doe');
      expect(fakes.pushed, isEmpty);
      expect(
        find.descendant(
          of: _pane,
          matching: find.byType(EmployeeDetailsScreen),
        ),
        findsOneWidget,
      );
      expect(fakes.details.detailRequests, ['EMP-001']);
      expect(_isSelected(tester, 'Jane Doe'), isTrue);
      expect(_isSelected(tester, 'John Smith'), isFalse);
      // The pane leads with its close button, not the page's back arrow.
      expect(
        find.descendant(of: _pane, matching: find.byType(CloseButton)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _pane, matching: find.byTooltip('Back')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await settleEmployeeToasts(tester);
    });

    testWidgets('another card starts the details afresh', (tester) async {
      final fakes = await _openList(tester, FormFactor.desktop);
      await _tapCard(tester, 'Jane Doe');
      final first = tester.state(find.byType(EmployeeDetailsScreen));
      await _tapCard(tester, 'John Smith');
      expect(fakes.details.detailRequests, ['EMP-001', 'EMP-002']);
      expect(
        tester.state(find.byType(EmployeeDetailsScreen)),
        isNot(same(first)),
      );
      expect(_isSelected(tester, 'John Smith'), isTrue);
      expect(_isSelected(tester, 'Jane Doe'), isFalse);
      await settleEmployeeToasts(tester);
    });

    testWidgets('Esc closes the pane and the list is read again', (
      tester,
    ) async {
      final fakes = await _openList(tester, FormFactor.desktop);
      await _tapCard(tester, 'Jane Doe');
      final reads = fakes.employees.listQueries.length;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_pane, findsNothing);
      expect(find.text('Select an item to see its details'), findsOneWidget);
      expect(_isSelected(tester, 'Jane Doe'), isFalse);
      expect(fakes.employees.listQueries.length, reads + 1);
      await settleEmployeeToasts(tester);
    });

    testWidgets(
      'the list button sits in the list pane, clear of the details one',
      (tester) async {
        await _openList(tester, FormFactor.desktop);
        await _tapCard(tester, 'Jane Doe');
        final listWidth = MasterDetailLayout.listWidth(
          FormFactor.desktop.size.width - _sidebar(tester),
        );
        final fabs = find.byType(FloatingActionButton);
        final rects = [
          for (final e in fabs.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        final inPane = find.descendant(
          of: _pane,
          matching: find.byType(FloatingActionButton),
        );
        final paneRect = tester.getRect(_pane);
        final listButtons = rects
            .where((r) => r.right <= paneRect.left)
            .toList();
        expect(
          listButtons,
          hasLength(1),
          reason:
              'one list button left of the pane (list pane ~$listWidth wide)',
        );
        expect(inPane, findsOneWidget);
        expect(listButtons.single.overlaps(tester.getRect(inPane)), isFalse);
        await settleEmployeeToasts(tester);
      },
    );

    testWidgets('deleting in the pane closes it and the card goes', (
      tester,
    ) async {
      final fakes = await _openList(tester, FormFactor.desktop);
      await _tapCard(tester, 'Jane Doe');
      await tester.tap(
        find.descendant(of: _pane, matching: find.byType(FloatingActionButton)),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ExpandableFab).last,
          matching: find.byTooltip('Delete Employee'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(fakes.details.deleted, ['EMP-001']);
      expect(_pane, findsNothing);
      expect(fakes.pushed, isEmpty);
      await settleEmployeeToasts(tester);
    });

    testWidgets('the selection outlives a narrow window', (tester) async {
      final fakes = await _openList(tester, FormFactor.desktop);
      await _tapCard(tester, 'Jane Doe');
      FormFactor.narrowDesktop.apply(tester);
      await tester.pumpAndSettle();
      expect(_pane, findsNothing);
      FormFactor.desktop.apply(tester);
      await tester.pumpAndSettle();
      expect(_pane, findsOneWidget);
      expect(_isSelected(tester, 'Jane Doe'), isTrue);
      expect(fakes.pushed, isEmpty);
      await settleEmployeeToasts(tester);
    });
  });
}

/// The width the shell's sidebar takes on the desktop size.
double _sidebar(WidgetTester tester) =>
    FormFactor.desktop.size.width -
    tester.getSize(find.byType(MasterDetailLayout<String>)).width;
