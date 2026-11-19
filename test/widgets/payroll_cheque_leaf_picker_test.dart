import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_models.dart';
import 'package:nexora/screens/payroll/utils/payroll_cheque_leaf_picker.dart';
import 'package:nexora/utils/api_exception.dart';

List<PayrollChequeLeaf> _book(int pages) => [
  for (var i = 1; i <= pages; i++)
    PayrollChequeLeaf(id: 'l$i', label: '0001${i.toString().padLeft(2, '0')}'),
];

typedef _Choice = ({List<String> ids, Map<String, String> labels});

/// A picker on a phone-sized stage, and what it told its owner.
class _Stage {
  final List<_Choice> choices = [];
  final List<String> asked = [];
  Future<List<PayrollChequeLeaf>> Function(String book)? loader;

  Widget picker({
    String? book = 'book-1',
    bool multiple = false,
    int count = 1,
    List<String> value = const [],
    int pages = 5,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: PayrollChequeLeafPicker(
            chequeBookId: book,
            multiple: multiple,
            count: count,
            value: value,
            loadLeaves:
                loader ??
                (id) async {
                  asked.add(id);
                  return _book(pages);
                },
            onChanged: (ids, labels) => choices.add((ids: ids, labels: labels)),
          ),
        ),
      ),
    );
  }
}

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('shows nothing, and asks for nothing, without a book', (
    tester,
  ) async {
    phone(tester);
    final stage = _Stage();
    await tester.pumpWidget(stage.picker(book: null));
    await tester.pumpAndSettle();

    expect(find.byType(PayrollChequeLeafPicker), findsOneWidget);
    expect(
      find.textContaining('Cheque Page', findRichText: true),
      findsNothing,
    );
    expect(stage.asked, isEmpty);
    expect(stage.choices, isEmpty);
  });

  group('one consolidated cheque', () {
    testWidgets('opens on the next free page', (tester) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker());
      await tester.pumpAndSettle();

      expect(stage.asked, ['book-1']);
      expect(stage.choices.single.ids, ['l1']);
      // The labels carry the whole book, in page order, for the Review step.
      expect(stage.choices.single.labels.keys, ['l1', 'l2', 'l3', 'l4', 'l5']);
      expect(stage.choices.single.labels['l2'], '000102');
      expect(find.textContaining('5 free page(s)'), findsOneWidget);
    });

    testWidgets('keeps a page already chosen', (tester) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(value: ['l3']));
      await tester.pumpAndSettle();

      expect(stage.choices, isEmpty);
      expect(find.text('000103'), findsOneWidget);
    });

    testWidgets('a page from another book is replaced by the default', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(value: ['elsewhere']));
      await tester.pumpAndSettle();

      expect(stage.choices.single.ids, ['l1']);
    });

    testWidgets('a book with no free page says so and chooses nothing', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(pages: 0));
      await tester.pumpAndSettle();

      expect(find.text('No free page in this book'), findsOneWidget);
      expect(stage.choices, isEmpty);
    });
  });

  group('one cheque each', () {
    testWidgets('opens on the next page for every cheque', (tester) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(multiple: true, count: 3));
      await tester.pumpAndSettle();

      expect(stage.choices.single.ids, ['l1', 'l2', 'l3']);
    });

    testWidgets('a short book opens on all it has, and says it is short', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(multiple: true, count: 4, pages: 2));
      await tester.pumpAndSettle();

      expect(stage.choices.single.ids, ['l1', 'l2']);
      // The owner is handed the short list; the picker explains it.
      await tester.pumpWidget(
        stage.picker(multiple: true, count: 4, pages: 2, value: ['l1', 'l2']),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This book has only 2 free page(s) but 4 cheque(s) are needed.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the number of cheques changing opens on that many pages', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(multiple: true, count: 2));
      await tester.pumpAndSettle();
      expect(stage.choices.last.ids, ['l1', 'l2']);

      // Somebody was ticked: three cheques now.
      await tester.pumpWidget(
        stage.picker(multiple: true, count: 3, value: ['l1', 'l2']),
      );
      await tester.pumpAndSettle();

      expect(stage.choices.last.ids, ['l1', 'l2', 'l3']);
    });

    testWidgets('editing the choice is never undone by the default', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(multiple: true, count: 3));
      await tester.pumpAndSettle();
      final seeded = stage.choices.length;

      // The user takes a page off, and swaps one: fewer than the cheques, and
      // not the default. The owner hands it straight back as the value.
      await tester.pumpWidget(
        stage.picker(multiple: true, count: 3, value: ['l1', 'l4']),
      );
      await tester.pumpAndSettle();

      expect(stage.choices, hasLength(seeded));
      expect(
        find.text('Select exactly 3 cheque page(s) — 2 selected.'),
        findsOneWidget,
      );
    });

    testWidgets('switching from one cheque to one each re-seeds', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker(value: ['l2']));
      await tester.pumpAndSettle();
      expect(stage.choices, isEmpty);

      await tester.pumpWidget(
        stage.picker(multiple: true, count: 3, value: ['l2']),
      );
      await tester.pumpAndSettle();

      expect(stage.choices.last.ids, ['l1', 'l2', 'l3']);
    });
  });

  group('the book', () {
    testWidgets('another book loads its own pages and re-seeds', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      await tester.pumpWidget(stage.picker());
      await tester.pumpAndSettle();

      await tester.pumpWidget(stage.picker(book: 'book-2', value: ['l1']));
      await tester.pumpAndSettle();

      expect(stage.asked, ['book-1', 'book-2']);
      expect(stage.choices, isNotEmpty);
    });

    testWidgets('a slow answer for a book no longer chosen is ignored', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage();
      final first = Completer<List<PayrollChequeLeaf>>();
      stage.loader = (book) async {
        stage.asked.add(book);
        return book == 'book-1' ? first.future : _book(2);
      };
      await tester.pumpWidget(stage.picker());
      await tester.pump();

      await tester.pumpWidget(stage.picker(book: 'book-2'));
      await tester.pumpAndSettle();
      expect(stage.choices.last.labels.keys, ['l1', 'l2']);
      final before = stage.choices.length;

      first.complete(_book(5));
      await tester.pumpAndSettle();

      expect(stage.choices, hasLength(before));
    });

    testWidgets('a refused list shows what the server said', (tester) async {
      phone(tester);
      final stage = _Stage()
        ..loader = (_) async => throw ApiException(
          statusCode: 403,
          message: 'You may not read cheque pages.',
        );
      await tester.pumpWidget(stage.picker());
      await tester.pumpAndSettle();

      expect(find.text('You may not read cheque pages.'), findsOneWidget);
      expect(stage.choices, isEmpty);
    });

    testWidgets('any other failure is a plain line, not a stack dump', (
      tester,
    ) async {
      phone(tester);
      final stage = _Stage()..loader = (_) async => throw StateError('boom');
      await tester.pumpWidget(stage.picker());
      await tester.pumpAndSettle();

      expect(find.text('Could not load the cheque pages.'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
    });
  });
}
