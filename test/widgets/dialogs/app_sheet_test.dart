import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/nexora_app.dart' show ClearFocusObserver;
import 'package:nexora/widgets/dialogs/app_sheet.dart';
import 'package:nexora/widgets/general/modal_header_sliver_app_bar.dart';

import '../../helpers/form_factors.dart';

/// Opens [showAppSheet] from a button and returns what it resolved with via
/// [results].
Future<void> _open(
  WidgetTester tester,
  FormFactor form, {
  required WidgetBuilder builder,
  bool forceSheet = false,
  List<Object?>? results,
}) async {
  form.apply(tester);
  await tester.pumpWidget(
    MaterialApp(
      // The app's own observer, which drops focus on every push.
      navigatorObservers: [ClearFocusObserver()],
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final r = await showAppSheet<String>(
                  context: context,
                  forceSheet: forceSheet,
                  requestFocus: false,
                  builder: builder,
                );
                results?.add(r);
              },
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

Widget _form(BuildContext context) => CustomScrollView(
  slivers: [
    ModalHeaderSliverAppBar(
      icon: Icons.edit,
      title: 'Form',
      onClose: () => Navigator.of(context).pop(),
    ),
    SliverList.list(
      children: [
        const TextField(key: Key('field')),
        TextButton(
          onPressed: () => Navigator.of(context).pop('saved'),
          child: const Text('save'),
        ),
      ],
    ),
  ],
);

Widget _menu(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    ListTile(
      title: const Text('one'),
      onTap: () => Navigator.of(context).pop('one'),
    ),
    ListTile(
      title: const Text('two'),
      onTap: () => Navigator.of(context).pop('two'),
    ),
  ],
);

bool _isDialogIn(WidgetTester tester, Finder content) =>
    AppSheetScope.isDialogOf(tester.element(content));

void main() {
  testWidgets('a phone gets a bottom sheet', (tester) async {
    await _open(tester, FormFactor.phone, builder: _form);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(_isDialogIn(tester, find.byKey(const Key('field'))), isFalse);
  });

  for (final form in [
    FormFactor.tablet,
    FormFactor.narrowDesktop,
    FormFactor.desktop,
  ]) {
    testWidgets('${form.name} gets a dialog at most 720 wide and 90% high', (
      tester,
    ) async {
      await _open(tester, form, builder: _form);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(Dialog), findsOneWidget);
      expect(_isDialogIn(tester, find.byKey(const Key('field'))), isTrue);

      final box = tester.getSize(find.byType(CustomScrollView));
      expect(box.width, lessThanOrEqualTo(720));
      expect(box.width, lessThanOrEqualTo(form.size.width - 48));
      // A non-shrink-wrapped scroll view fills the dialog's height cap.
      expect(
        box.height,
        closeTo(form.size.height * kAppSheetDialogMaxHeightFactor, 1),
      );
      final rect = tester.getRect(find.byType(CustomScrollView));
      expect(rect.center.dx, closeTo(form.size.width / 2, 1));
    });
  }

  testWidgets('a short menu shrinks to fit in the dialog', (tester) async {
    await _open(tester, FormFactor.desktop, builder: _menu);
    final h = tester.getSize(find.byType(Column).last).height;
    expect(h, lessThan(200));
  });

  testWidgets('forceSheet keeps a sheet on a wide window', (tester) async {
    await _open(tester, FormFactor.desktop, builder: _menu, forceSheet: true);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  for (final form in [FormFactor.phone, FormFactor.desktop]) {
    testWidgets('${form.name}: the result comes back', (tester) async {
      final results = <Object?>[];
      await _open(tester, form, builder: _form, results: results);
      await tester.tap(find.text('save'));
      await tester.pumpAndSettle();
      expect(results, ['saved']);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(results, ['saved', null]);
    });
  }

  testWidgets('desktop: a barrier tap dismisses with null', (tester) async {
    final results = <Object?>[];
    await _open(tester, FormFactor.desktop, builder: _menu, results: results);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(results, [null]);
  });

  testWidgets(
    'desktop: Esc closes the dialog even with requestFocus false and focus cleared on push',
    (tester) async {
      final results = <Object?>[];
      await _open(tester, FormFactor.desktop, builder: _menu, results: results);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(results, [null]);
    },
  );

  testWidgets('the dialog takes the sheet background colour', (tester) async {
    await _open(tester, FormFactor.desktop, builder: _menu);
    final dialog = tester.widget<Dialog>(find.byType(Dialog));
    final theme = Theme.of(tester.element(find.byType(Dialog)));
    expect(
      dialog.backgroundColor,
      theme.bottomSheetTheme.modalBackgroundColor ??
          theme.bottomSheetTheme.backgroundColor,
    );
  });
}
