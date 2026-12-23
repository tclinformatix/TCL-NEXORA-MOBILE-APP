import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/widgets/erp/erp_tabbed_form_sheet.dart';

/// A button that opens the sheet, and what the sheet did.
class _Host extends StatefulWidget {
  final List<ErpFormTab> tabs;
  final Future<bool> Function() onSubmit;
  final bool showSubmit;
  final String? confirmSaveOf;
  final Widget? summary;
  final List<Widget> headerActions;
  final void Function(TabController controller)? onController;

  const _Host({
    required this.tabs,
    required this.onSubmit,
    this.showSubmit = true,
    this.confirmSaveOf,
    this.summary,
    this.headerActions = const [],
    this.onController,
  });

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: widget.tabs.length,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    widget.onController?.call(_tabs);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ErpTabbedFormSheet(
    icon: Icons.edit_note_rounded,
    title: 'Edit Thing',
    submitLabel: 'Save Thing',
    controller: _tabs,
    tabs: widget.tabs,
    onSubmit: widget.onSubmit,
    showSubmit: widget.showSubmit,
    confirmSaveOf: widget.confirmSaveOf,
    summary: widget.summary,
    headerActions: widget.headerActions,
  );
}

Future<void> _open(
  WidgetTester tester, {
  required List<ErpFormTab> tabs,
  Future<bool> Function()? onSubmit,
  bool showSubmit = true,
  String? confirmSaveOf,
  Widget? summary,
  List<Widget> headerActions = const [],
  void Function(TabController controller)? onController,
}) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => _Host(
                  tabs: tabs,
                  onSubmit: onSubmit ?? () async => true,
                  showSubmit: showSubmit,
                  confirmSaveOf: confirmSaveOf,
                  summary: summary,
                  headerActions: headerActions,
                  onController: onController,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

const _tabs = [
  ErpFormTab(label: 'First', children: [Text('first body')]),
  ErpFormTab(label: 'Second', badge: '3', children: [Text('second body')]),
  ErpFormTab(label: 'Third', children: [Text('third body')]),
];

void main() {
  group('ErpTabbedFormSheet', () {
    testWidgets('shows the title, the tabs and the first tab', (tester) async {
      await _open(tester, tabs: _tabs);

      expect(find.text('Edit Thing'), findsOneWidget);
      for (final label in ['First', 'Second', 'Third']) {
        expect(
          find.descendant(of: find.byType(TabBar), matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(find.text('first body'), findsOneWidget);
      expect(find.text('second body'), findsNothing);
    });

    testWidgets('takes the height the window allows from the start', (
      tester,
    ) async {
      await _open(tester, tabs: _tabs);

      // A short tab does not make it a short sheet.
      expect(
        tester.getSize(find.byType(ErpTabbedFormSheet)).height,
        greaterThan(600),
      );
    });

    testWidgets('marks a tab with its badge', (tester) async {
      await _open(tester, tabs: _tabs);

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('moves between tabs by tap and by the controller', (
      tester,
    ) async {
      late TabController controller;
      await _open(tester, tabs: _tabs, onController: (c) => controller = c);

      await tester.tap(find.text('Second').first);
      await tester.pumpAndSettle();
      expect(find.text('second body'), findsOneWidget);

      controller.animateTo(2);
      await tester.pumpAndSettle();
      expect(find.text('third body'), findsOneWidget);
      expect(controller.index, 2);
    });

    testWidgets('keeps what was typed on a tab it has left', (tester) async {
      late TabController controller;
      await _open(
        tester,
        tabs: const [
          ErpFormTab(label: 'First', children: [TextField()]),
          ErpFormTab(label: 'Second', children: [Text('second body')]),
        ],
        onController: (c) => controller = c,
      );

      await tester.enterText(find.byType(TextField), 'typed');
      controller.animateTo(1);
      await tester.pumpAndSettle();
      controller.animateTo(0);
      await tester.pumpAndSettle();

      expect(find.text('typed'), findsOneWidget);
    });

    testWidgets('scrolls a long tab on its own, leaving the bar in place', (
      tester,
    ) async {
      await _open(
        tester,
        tabs: [
          ErpFormTab(
            label: 'Long',
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 60, child: Text('row $i')),
            ],
          ),
        ],
      );

      await tester.drag(find.byType(ListView).last, const Offset(0, -1500));
      await tester.pumpAndSettle();

      expect(find.text('row 0'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'Save Thing'), findsOneWidget);
      expect(find.byType(TabBar), findsOneWidget);
    });

    testWidgets('submits, then closes when it is saved', (tester) async {
      var submitted = 0;
      await _open(
        tester,
        tabs: _tabs,
        onSubmit: () async {
          submitted++;
          return true;
        },
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Thing'));
      await tester.pumpAndSettle();

      expect(submitted, 1);
      expect(find.byType(ErpTabbedFormSheet), findsNothing);
    });

    testWidgets('stays open when it is not saved', (tester) async {
      await _open(tester, tabs: _tabs, onSubmit: () async => false);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Thing'));
      await tester.pumpAndSettle();

      expect(find.byType(ErpTabbedFormSheet), findsOneWidget);
    });

    testWidgets('asks first when told to, and saves nothing on a no', (
      tester,
    ) async {
      var submitted = 0;
      await _open(
        tester,
        tabs: _tabs,
        confirmSaveOf: 'thing',
        onSubmit: () async {
          submitted++;
          return true;
        },
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Thing'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(submitted, 0);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(submitted, 0);
      expect(find.byType(ErpTabbedFormSheet), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Thing'));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Save'),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(submitted, 1);
    });

    testWidgets('shows a spinner and refuses a second tap while saving', (
      tester,
    ) async {
      var submitted = 0;
      await _open(
        tester,
        tabs: _tabs,
        onSubmit: () async {
          submitted++;
          await Future<void>.delayed(const Duration(seconds: 1));
          return false;
        },
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Thing'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(ElevatedButton).last, warnIfMissed: false);
      await tester.pump();
      expect(submitted, 1);

      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('can leave out the button', (tester) async {
      await _open(tester, tabs: _tabs, showSubmit: false);
      expect(find.widgetWithText(ElevatedButton, 'Save Thing'), findsNothing);
    });

    testWidgets('shows a summary and header actions', (tester) async {
      await _open(
        tester,
        tabs: _tabs,
        summary: const Text('Net payable 50'),
        headerActions: [
          IconButton(
            tooltip: 'Help',
            icon: const Icon(Icons.help_outline),
            onPressed: () {},
          ),
        ],
      );

      expect(find.text('Net payable 50'), findsOneWidget);
      expect(find.byTooltip('Help'), findsOneWidget);
    });

    testWidgets('closes with its close button', (tester) async {
      await _open(tester, tabs: _tabs);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(ErpTabbedFormSheet), findsNothing);
    });
  });
}
