import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryProviders/salary_grade_provider.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salary/modals/salary_grade_modals.dart';
import 'package:nexora/screens/salary/salary_grades_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_grade_fixtures.dart';

Future<FakeSalaryGradeRepository> _open(
  WidgetTester tester, {
  FakeSalaryGradeRepository? repository,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeSalaryGradeRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => SalaryGradeProvider(repository: repo),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const SalaryGradesScreen(),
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

/// Opens the menu of the card showing [gradeName] and picks [entry].
Future<void> _pickFromMenu(
  WidgetTester tester,
  String gradeName,
  String entry,
) async {
  final card = find.ancestor(
    of: find.text(gradeName),
    matching: find.byType(SalaryGradeListCard),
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

void main() {
  testWidgets('lists the company\'s grades as cards', (tester) async {
    await _open(tester);

    expect(find.text('Salary Grades'), findsOneWidget);
    expect(find.text('Tanvir Constructions'), findsOneWidget);
    expect(find.text('Executive'), findsOneWidget);
    expect(find.text('Senior Level'), findsOneWidget);
    expect(find.text('Junior Level'), findsOneWidget);
    expect(find.text('GRADE-EXE'), findsOneWidget);
    expect(
      find.textContaining('Min Salary: ৳90,000.00', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Max Salary: ৳150,000.00', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Min Salary: ৳15,000.00', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Max Salary: ৳25,000.00', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Active'), findsNWidgets(2));
    expect(find.text('Inactive'), findsOneWidget);
    // The description is on the details, not the card.
    expect(
      find.textContaining(
        'Directors and heads of department.',
        findRichText: true,
      ),
      findsNothing,
    );
  });

  testWidgets('asks for the first company\'s list with no filters', (
    tester,
  ) async {
    final repo = await _open(tester);

    final query = repo.listQueries.single;
    expect(query['company_id'], 7);
    expect(query['is_active'], isNull);
    expect(query['min_salary'], '');
    expect(query['search'], isNull);
    expect(query['page_size'], 30);
  });

  testWidgets('says so when there are no grades', (tester) async {
    await _open(tester, repository: FakeSalaryGradeRepository(grades: []));

    expect(find.text('No Salary Grades Found'), findsOneWidget);
    expect(find.text('Create Salary Grade'), findsWidgets);
  });

  testWidgets('without view permission nothing is asked for', (tester) async {
    final repo = await _open(tester, denied: const {'view'});

    expect(find.byType(NoPermissionDialog), findsOneWidget);
    expect(find.text('Executive'), findsNothing);
    expect(repo.listQueries, isEmpty);
  });

  group('details', () {
    testWidgets('tapping a card opens what the list row carries', (
      tester,
    ) async {
      await _open(tester);

      await tester.tap(find.text('Executive'));
      await tester.pumpAndSettle();

      expect(find.byType(SalaryGradeDetailsModal), findsOneWidget);
      expect(find.text('Salary Grade Details'), findsOneWidget);
      expect(find.text('Salary Range'), findsOneWidget);
      expect(find.text('৳90,000.00'), findsOneWidget);
      expect(find.text('৳150,000.00'), findsOneWidget);
      expect(find.text('Tanvir Constructions (TCL)'), findsOneWidget);
      expect(find.text('Oct 01, 2026  09:30 AM'), findsOneWidget);
      expect(find.text('Directors and heads of department.'), findsWidgets);
    });

    testWidgets('a grade with no description says so', (tester) async {
      await _open(tester);

      await tester.tap(find.text('Senior Level'));
      await tester.pumpAndSettle();

      expect(find.text('No description provided.'), findsOneWidget);
    });

    testWidgets('closes with its close button', (tester) async {
      await _open(tester);
      await tester.tap(find.text('Executive'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(SalaryGradeDetailsModal), findsNothing);
    });
  });

  group('card menu', () {
    testWidgets('offers every action when all are permitted', (tester) async {
      await _open(tester);

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Clone'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.text('View History'), findsOneWidget);
    });

    testWidgets('keeps only the actions that are permitted', (tester) async {
      await _open(tester, denied: const {'update', 'delete', 'audit-view'});

      await tester.tap(_menuButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Clone'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('View History'), findsNothing);
    });

    testWidgets('has no menu at all when none is permitted', (tester) async {
      await _open(
        tester,
        denied: const {'create', 'update', 'delete', 'audit-view'},
      );

      expect(_menuButtons, findsNothing);
      expect(find.text('Executive'), findsOneWidget);
    });
  });

  group('clone', () {
    testWidgets('asks first, then copies and reloads the list', (tester) async {
      final repo = await _open(tester);
      final asked = repo.listQueries.length;

      await _pickFromMenu(tester, 'Executive', 'Clone');
      expect(find.text('Clone Salary Grade'), findsOneWidget);
      expect(repo.cloned, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.cloned, [3]);
      expect(repo.listQueries, hasLength(asked + 1));
      expect(find.byType(AlertDialog), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('cancelling copies nothing', (tester) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Executive', 'Clone');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repo.cloned, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('delete', () {
    testWidgets('asks first, then deletes and reloads the list', (
      tester,
    ) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Executive', 'Delete');
      expect(find.text('Delete Salary Grade'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, [3]);
      expect(find.text('Executive'), findsNothing);
      expect(find.text('Senior Level'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete keeps the grade', (tester) async {
      final repo = await _open(tester);
      repo.mutationError = apiError('Salary grade is in use.');

      await _pickFromMenu(tester, 'Executive', 'Delete');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.deleted, isEmpty);
      expect(find.text('Executive'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('create', () {
    // Only create is permitted among the FAB's actions, so it is a plain FAB.
    const onlyCreate = {'audit-view-model'};

    testWidgets('sends the typed grade for the filtered company', (
      tester,
    ) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Salary Grade'));
      await tester.pumpAndSettle();
      expect(find.byType(SalaryGradeFormModal), findsOneWidget);

      await tester.enterText(_field('Grade Name'), '  Staff  ');
      await tester.enterText(_field('Minimum Salary (৳)'), '10000');
      await tester.enterText(_field('Maximum Salary (৳)'), '20000.5');
      await tester.enterText(_field('Description'), 'Entry level');
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryGradeFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.created.single, {
        'company': 7,
        'grade_name': 'Staff',
        'min_salary': '10000.00',
        'max_salary': '20000.50',
        'description': 'Entry level',
        'is_active': true,
      });
      expect(find.byType(SalaryGradeFormModal), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a maximum below the minimum stays in the form', (
      tester,
    ) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Salary Grade'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Grade Name'), 'Staff');
      await tester.enterText(_field('Minimum Salary (৳)'), '30000');
      await tester.enterText(_field('Maximum Salary (৳)'), '20000');
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryGradeFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await _showToast(tester);

      expect(
        find.text('Maximum salary cannot be less than minimum salary'),
        findsOneWidget,
      );
      expect(find.byType(SalaryGradeFormModal), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a missing name stays in the form', (tester) async {
      final repo = await _open(tester, denied: onlyCreate);

      await tester.tap(find.byTooltip('Create Salary Grade'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryGradeFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await _showToast(tester);

      expect(find.text('Please enter a grade name'), findsOneWidget);
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('is not offered without the create permission', (tester) async {
      await _open(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Salary Grade'), findsNothing);
    });
  });

  group('edit', () {
    testWidgets('starts from the row, keeps the company out of the payload', (
      tester,
    ) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Executive', 'Edit');

      expect(find.byType(SalaryGradeFormModal), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Grade Name')).controller?.text,
        'Executive',
      );
      expect(
        tester.widget<TextField>(_field('Minimum Salary (৳)')).controller?.text,
        '90000.00',
      );
      expect(
        tester.widget<TextField>(_field('Maximum Salary (৳)')).controller?.text,
        '150000.00',
      );

      await tester.enterText(_field('Grade Name'), 'Executive Plus');
      await tester.enterText(_field('Maximum Salary (৳)'), '175000');
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryGradeFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.id, 3);
      expect(repo.updated.single.data, {
        'grade_name': 'Executive Plus',
        'min_salary': '90000.00',
        'max_salary': '175000.00',
        'description': 'Directors and heads of department.',
        'is_active': true,
      });
      await _settleToasts(tester);
    });

    testWidgets('an inactive grade stays inactive unless switched', (
      tester,
    ) async {
      final repo = await _open(tester);

      await _pickFromMenu(tester, 'Junior Level', 'Edit');
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryGradeFormModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      expect(repo.updated.single.data['is_active'], false);
      await _settleToasts(tester);
    });
  });

  group('filters', () {
    testWidgets('a salary range is sent once typing settles', (tester) async {
      final repo = await _open(tester);

      await tester.tap(find.byTooltip('Salary Grade Filters'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Min Salary (at least)'), '20000');
      await tester.enterText(_field('Max Salary (at most)'), '80000');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      final query = repo.listQueries.last;
      expect(query['min_salary'], '20000');
      expect(query['max_salary'], '80000');
      // Typing two fields in a row made one request, not one per keystroke.
      expect(repo.listQueries, hasLength(2));
    });

    testWidgets('searching asks the backend, once typing settles', (
      tester,
    ) async {
      final repo = await _open(tester);

      await tester.enterText(find.byType(TextField).first, 'senior');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['search'], 'senior');
    });

    testWidgets('reset clears them and asks for the unfiltered list', (
      tester,
    ) async {
      final repo = await _open(tester);
      await tester.tap(find.byTooltip('Salary Grade Filters'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('Min Salary (at least)'), '20000');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();

      expect(repo.listQueries.last['min_salary'], '');
      expect(
        tester
            .widget<TextField>(_field('Min Salary (at least)'))
            .controller
            ?.text,
        isEmpty,
      );
    });
  });
}
