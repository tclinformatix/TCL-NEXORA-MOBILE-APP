import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:nexora/providers/employeeProviders/employee_working_location_transfers_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_working_location_transfer_details_screen.dart';
import 'package:nexora/screens/employees/employee_working_location_transfer_management_screen.dart';
import 'package:nexora/screens/employees/my_working_location_transfer_request_details_screen.dart';
import 'package:nexora/screens/employees/my_working_location_transfer_requests_screen.dart';
import 'package:nexora/screens/employees/utils/working_location_transfer_widgets.dart';
import 'package:nexora/widgets/layout/master_detail_layout.dart';
import 'package:provider/provider.dart';

import '../helpers/form_factors.dart';
import '../helpers/working_location_transfer_fixtures.dart';

/// Transfer details beside the list on a wide window (3.4).
Future<TransferFakes> _open(
  WidgetTester tester,
  FormFactor size,
  Widget home, {
  TransferFakes? fakes,
}) async {
  size.apply(tester);
  final f = fakes ?? TransferFakes();
  await tester.pumpWidget(transferApp(f, home: home));
  await tester.pumpAndSettle();
  return f;
}

Finder _card(int id) => find.byWidgetPredicate(
  (w) => w is WorkingLocationTransferListCard && w.transfer.id == id,
);

bool _isSelected(WidgetTester tester, int id) =>
    tester.widget<WorkingLocationTransferListCard>(_card(id)).selected;

Finder get _pane => find.byType(DetailsPaneScope);

Finder _inPane(Finder finder) => find.descendant(of: _pane, matching: finder);

Future<void> _tapCard(WidgetTester tester, int id) async {
  await tester.tap(_card(id));
  await tester.pumpAndSettle();
}

/// Both transfers answer with their own record.
TransferFakes _twoRecords() {
  final fakes = TransferFakes();
  for (final FakeTransferApi api in [fakes.my, fakes.employee]) {
    api.detailsById[1] = transferDetail(id: 1);
    api.detailsById[2] = transferDetail(id: 2, status: 'Pending');
    api.detailsById[99] = transferDetail(id: 99);
  }
  return fakes;
}

void main() {
  tearDown(AppShortcutTargets.resetForTest);

  const my = MyWorkingLocationTransferRequestsScreen();
  const hr = EmployeeWorkingLocationTransferManagementScreen();

  for (final size in [
    FormFactor.phone,
    FormFactor.tablet,
    FormFactor.narrowDesktop,
  ]) {
    testWidgets('${size.name}: a card opens the details page', (tester) async {
      final fakes = await _open(tester, size, my);
      await _tapCard(tester, 2);
      expect(
        fakes.pushed.single.name,
        AppRoutes.myWorkingLocationTransferRequestDetails,
      );
      expect(fakes.pushed.single.arguments, 2);
      expect(_pane, findsNothing);
    });
  }

  group('desktop, my transfers', () {
    testWidgets('a card opens its details beside the list', (tester) async {
      final fakes = await _open(
        tester,
        FormFactor.desktop,
        my,
        fakes: _twoRecords(),
      );
      await _tapCard(tester, 2);

      expect(fakes.pushed, isEmpty);
      expect(
        _inPane(find.byType(MyWorkingLocationTransferRequestDetailsScreen)),
        findsOneWidget,
      );
      expect(fakes.my.detailRequests, [2]);
      expect(_inPane(find.text('Transfer #2')), findsOneWidget);
      expect(_isSelected(tester, 2), isTrue);
      expect(_isSelected(tester, 1), isFalse);
      expect(_inPane(find.byType(CloseButton)), findsOneWidget);
      expect(_inPane(find.byTooltip('Back')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a slow reply for the first card does not replace the second', (
      tester,
    ) async {
      final fakes = _twoRecords();
      final gate = Completer<void>();
      fakes.my.detailGates[1] = gate;
      await _open(tester, FormFactor.desktop, my, fakes: fakes);

      await tester.tap(_card(1));
      await tester.pump();
      await tester.pump();
      await _tapCard(tester, 2);
      gate.complete();
      await tester.pumpAndSettle();

      expect(fakes.my.detailRequests, [1, 2]);
      expect(_inPane(find.text('Transfer #2')), findsOneWidget);
      expect(_inPane(find.text('Transfer #1')), findsNothing);
    });

    testWidgets('Esc closes the pane', (tester) async {
      final fakes = await _open(
        tester,
        FormFactor.desktop,
        my,
        fakes: _twoRecords(),
      );
      await _tapCard(tester, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_pane, findsNothing);
      expect(find.text('Select an item to see its details'), findsOneWidget);
      expect(_isSelected(tester, 1), isFalse);
      expect(fakes.pushed, isEmpty);
    });

    testWidgets('a new transfer opens beside the list', (tester) async {
      final fakes = await _open(
        tester,
        FormFactor.desktop,
        my,
        fakes: _twoRecords(),
      );
      await tester.tap(find.byTooltip('New Transfer Request'));
      await tester.pumpAndSettle();
      await pickTransfer(
        tester,
        'Select Destination Location',
        'Annex (AN-02)',
      );
      await tester.enterText(
        transferField('Reason & Justification'),
        'Closer to the project site',
      );
      await tester.tap(find.text('Create Transfer'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(fakes.my.created, hasLength(1));
      expect(fakes.pushed, isEmpty);
      expect(fakes.my.detailRequests.last, 99);
      expect(_inPane(find.text('Transfer #99')), findsOneWidget);
      await settleTransferToasts(tester);
    });
  });

  group('desktop, HR', () {
    testWidgets('a card opens its details with the company', (tester) async {
      final fakes = await _open(
        tester,
        FormFactor.desktop,
        hr,
        fakes: _twoRecords(),
      );
      await _tapCard(tester, 2);

      expect(fakes.pushed, isEmpty);
      final page = tester.widget<EmployeeWorkingLocationTransferDetailsScreen>(
        _inPane(find.byType(EmployeeWorkingLocationTransferDetailsScreen)),
      );
      expect(page.args.transferId, 2);
      expect(page.args.companyId, 7);
      expect(_isSelected(tester, 2), isTrue);
    });

    testWidgets('the list button sits in the list pane, clear of the pane', (
      tester,
    ) async {
      await _open(tester, FormFactor.desktop, hr, fakes: _twoRecords());
      await _tapCard(tester, 1);

      final paneRect = tester.getRect(_pane);
      final listButtons = [
        for (final e in find.byType(FloatingActionButton).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ].where((r) => r.right <= paneRect.left);
      expect(listButtons, hasLength(1));
      expect(_inPane(find.byType(FloatingActionButton)), findsOneWidget);
    });

    testWidgets('another company closes the pane', (tester) async {
      await _open(tester, FormFactor.desktop, hr, fakes: _twoRecords());
      await _tapCard(tester, 1);
      expect(_pane, findsOneWidget);

      final context = tester.element(
        find.byType(EmployeeWorkingLocationTransferManagementScreen),
      );
      await context
          .read<EmployeeWorkingLocationTransfersProvider>()
          .selectCompany(8);
      await tester.pumpAndSettle();

      expect(_pane, findsNothing);
    });
  });
}
