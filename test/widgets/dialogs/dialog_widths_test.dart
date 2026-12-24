import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/theme/breakpoints.dart';
import 'package:nexora/widgets/dialogs/confirmation_dialogs.dart';
import 'package:nexora/widgets/general/selection_mode_widgets.dart';

const _phone = Size(390, 844);
const _desktop = Size(1440, 900);

Future<void> _show(WidgetTester tester, Size size, Widget dialog) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  showDialog<void>(context: context, builder: (_) => dialog),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

double _dialogWidth(WidgetTester tester) => tester
    .getSize(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    )
    .width;

void main() {
  group('dialogConstraints', () {
    test('caps the width and keeps a margin on a phone', () {
      final phone = dialogConstraints(390);
      expect(phone.maxWidth, 342);
      expect(phone.minWidth, kConfirmDialogMinWidth);

      final desktop = dialogConstraints(1440);
      expect(desktop.maxWidth, kConfirmDialogMaxWidth);
      expect(desktop.minWidth, kConfirmDialogMinWidth);

      final filled = dialogConstraints(
        1440,
        width: kDialogMaxWidth,
        fill: true,
      );
      expect(filled.minWidth, kDialogMaxWidth);
      expect(filled.maxWidth, kDialogMaxWidth);

      final tiny = dialogConstraints(300);
      expect(tiny.minWidth, tiny.maxWidth);
      expect(tiny.maxWidth, 252);
    });
  });

  for (final (label, size) in [('phone', _phone), ('desktop', _desktop)]) {
    testWidgets('a confirmation dialog stays within 320–560 on a $label', (
      tester,
    ) async {
      await _show(
        tester,
        size,
        const ActionConfirmationDialog(
          title: 'Approve?',
          isIrreversible: false,
        ),
      );
      final width = _dialogWidth(tester);
      expect(width, lessThanOrEqualTo(kConfirmDialogMaxWidth));
      expect(width, lessThanOrEqualTo(size.width - 48));
      expect(width, greaterThanOrEqualTo(280));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a confirmation dialog with content fills 560 on a $label', (
      tester,
    ) async {
      await _show(
        tester,
        size,
        const ActionConfirmationDialog(
          title: 'Reject?',
          isIrreversible: true,
          content: TextField(),
        ),
      );
      final width = _dialogWidth(tester);
      final expected = size == _desktop
          ? kConfirmDialogMaxWidth
          : size.width - 80;
      expect(width, expected);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a delete dialog is capped at 560 on a $label', (tester) async {
      await _show(
        tester,
        size,
        const DeleteDialog(
          title: 'Delete?',
          isIrreversible: true,
          content: Text('A long description of the thing about to be deleted'),
        ),
      );
      expect(_dialogWidth(tester), lessThanOrEqualTo(kConfirmDialogMaxWidth));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the bulk action bar is capped at 560 on a desktop', (
    tester,
  ) async {
    tester.view.physicalSize = _desktop;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          floatingActionButton: BulkActionBar(
            actions: [Text('Approve'), Text('Reject')],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(BulkActionBar)).width,
      kConfirmDialogMaxWidth,
    );
  });
}
