import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/industry_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/businessAndCompany/industry_screen.dart';
import 'package:nexora/screens/businessAndCompany/modals/industry_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/industry_fixtures.dart';
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;

Future<FakeIndustryRepository> _open(
  WidgetTester tester, {
  FakeIndustryRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeIndustryRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => IndustryProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const IndustryScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// A toast cannot be asserted after `pumpAndSettle` (its progress bar animates
/// until it closes), so step through its entrance by hand.
Future<void> _showToast(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

/// Opens the menu of the card showing [name] and picks [entry].
Future<void> _pickFromMenu(
  WidgetTester tester,
  String name,
  String entry,
) async {
  final card = find.ancestor(
    of: find.text(name),
    matching: find.byType(IndustryListCard),
  );
  await tester.tap(
    find.descendant(
      of: card,
      matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

final _menuButtons = find.byWidgetPredicate((w) => w is PopupMenuButton);

final _formSubmit = find.descendant(
  of: find.byType(IndustryFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

void main() {
  testWidgets('lists the industries as cards with the type\'s label', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Industry'), findsOneWidget);
    expect(find.text('Software Services'), findsOneWidget);
    expect(find.text('Retail Banking'), findsOneWidget);
    expect(find.text('Miscellaneous'), findsOneWidget);
    expect(find.text('Information Technology'), findsOneWidget);
    expect(find.text('Custom software and consulting.'), findsOneWidget);
  });

  testWidgets('a card shows at most three lines of the description', (
    tester,
  ) async {
    await _open(tester);

    final description = tester.widget<Text>(
      find.descendant(
        of: find.byType(IndustryListCard),
        matching: find.text('Custom software and consulting.'),
      ),
    );
    expect(description.maxLines, 3);
    expect(description.overflow, TextOverflow.ellipsis);
  });

  group('details', () {
    testWidgets('tapping a card opens everything, description in full', (
      tester,
    ) async {
      const long =
          'A very long description that would not fit on the card. '
          'It goes on and on across several sentences so that the card '
          'has to cut it off, while the details sheet shows all of it '
          'without any truncation at all, right to the very end.';
      await _open(
        tester,
        repository: FakeIndustryRepository(
          industries: [
            industry(
              id: 5,
              name: 'Long One',
              type: 'Finance',
              description: long,
            ),
          ],
        ),
      );

      await tester.tap(find.text('Long One'));
      await tester.pumpAndSettle();

      expect(find.byType(IndustryDetailsModal), findsOneWidget);
      expect(find.text('Industry Details'), findsOneWidget);
      final inModal = find.descendant(
        of: find.byType(IndustryDetailsModal),
        matching: find.text(long),
      );
      expect(inModal, findsOneWidget);
      expect(tester.widget<Text>(inModal).maxLines, isNull);
      expect(
        find.descendant(
          of: find.byType(IndustryDetailsModal),
          matching: find.text('Finance'),
        ),
        findsWidgets,
      );
    });

    testWidgets('an industry with no description says so', (tester) async {
      await _open(tester);

      await tester.tap(find.text('Retail Banking'));
      await tester.pumpAndSettle();

      expect(find.text('No description provided.'), findsOneWidget);
    });

    testWidgets('uses the type\'s label and closes with its close button', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.text('Software Services'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(IndustryDetailsModal),
          matching: find.text('Information Technology'),
        ),
        findsWidgets,
      );

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(IndustryDetailsModal), findsNothing);
    });

    testWidgets('the card menu does not also open the details', (tester) async {
      await _open(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.byType(IndustryDetailsModal), findsNothing);
    });
  });

  testWidgets('asks for the first page with no filters', (tester) async {
    final repo = await _open(tester);

    final query = repo.listQueries.single;
    expect(query['industry_type'], isNull);
    expect(query['search'], isNull);
    expect(query['page_size'], 20);
    expect(repo.utilsCalls, 1);
  });

  testWidgets('says so when there are no industries', (tester) async {
    await _open(tester, repository: FakeIndustryRepository(industries: []));

    expect(find.text('No Industries Found'), findsOneWidget);
    expect(find.text('Create Industry'), findsWidgets);
  });

  testWidgets('without view permission nothing is asked for', (tester) async {
    final repo = await _open(tester, denied: const {'view'});

    expect(find.byType(NoPermissionDialog), findsOneWidget);
    expect(find.text('Software Services'), findsNothing);
    expect(repo.listQueries, isEmpty);
    expect(repo.utilsCalls, 0);
  });

  testWidgets('a list error is shown as text', (tester) async {
    await _open(
      tester,
      repository: FakeIndustryRepository()..listError = apiError('Boom'),
    );

    expect(find.text('Boom'), findsOneWidget);
  });

  group('card menu', () {
    testWidgets('offers edit, delete and history when all are permitted', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('keeps only the actions that are permitted', (tester) async {
      await _open(tester, denied: const {'update', 'audit-view'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('is absent when nothing is permitted', (tester) async {
      await _open(
        tester,
        denied: const {'update', 'delete', 'audit-view', 'create'},
      );

      expect(_menuButtons, findsNothing);
    });

    testWidgets('View History asks for that record\'s trail', (tester) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Retail Banking', 'View History');

      expect(repo.historyRequests, [2]);
      expect(find.text('Industry History'), findsOneWidget);
    });
  });

  group('delete', () {
    testWidgets('confirms, deletes and reloads', (tester) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Software Services', 'Delete');
      expect(find.text('Delete Industry'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.text('Software Services'), findsNothing);
      expect(find.text('Retail Banking'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the industry', (tester) async {
      final repo = await _open(tester);
      repo.mutationError = apiError('Industry is used by companies.');

      await _pickFromMenu(tester, 'Software Services', 'Delete');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.text('Software Services'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('edit', () {
    testWidgets('is seeded from the row and sends the changes', (tester) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Software Services', 'Edit');
      expect(find.byType(IndustryFormModal), findsOneWidget);
      expect(find.text('Edit Industry'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Industry Name')).controller?.text,
        'Software Services',
      );

      await tester.enterText(_field('Industry Name'), '  Software  ');
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data, {
        'name': 'Software',
        'industry_type': 'IT',
        'description': 'Custom software and consulting.',
      });
      expect(find.byType(IndustryFormModal), findsNothing);
      await _settleToasts(tester);
    });
  });

  group('create', () {
    // Only create is permitted among the FAB's actions, so it is a plain FAB.
    const onlyCreate = {'audit-view-model'};

    testWidgets('sends the typed industry', (tester) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Industry'));
      await tester.pumpAndSettle();
      expect(find.byType(IndustryFormModal), findsOneWidget);

      await tester.enterText(_field('Industry Name'), '  Clinics  ');
      await tester.tap(find.text('Select Industry Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finance').last);
      await tester.pumpAndSettle();
      await tester.enterText(_field('Description'), '  Private clinics ');
      await tester.tap(_formSubmit);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'name': 'Clinics',
        'industry_type': 'Finance',
        'description': 'Private clinics',
      });
      expect(find.byType(IndustryFormModal), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a missing name stays in the form', (tester) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Industry'));
      await tester.pumpAndSettle();
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.text('Please enter an industry name'), findsOneWidget);
      expect(find.byType(IndustryFormModal), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a missing type stays in the form', (tester) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Industry'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Industry Name'), 'Clinics');
      await tester.tap(_formSubmit);
      await _showToast(tester);

      expect(find.text('Please select an industry type'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('is not offered without the create permission', (tester) async {
      await _open(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Industry'), findsNothing);
    });
  });

  testWidgets('the model history is offered with its permission', (
    tester,
  ) async {
    await _open(tester, denied: const {'create'});

    expect(find.byTooltip('View Industry History'), findsOneWidget);
  });
}
