import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAppraisal/salary_appraisal_record_models.dart';
import 'package:nexora/models/salaryAppraisal/salary_increment_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_list_providers.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_record_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAppraisal/auto_salary_appraisal_details_screen.dart';
import 'package:nexora/screens/salaryAppraisal/auto_salary_appraisal_screen.dart';
import 'package:nexora/screens/salaryAppraisal/hr_salary_appraisal_details_screen.dart';
import 'package:nexora/screens/salaryAppraisal/hr_salary_appraisal_screen.dart';
import 'package:nexora/screens/salaryAppraisal/modals/salary_appraisal_record_modals.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/salary_increment_fixtures.dart' show currentSalaryJson;
import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_appraisal_record_fixtures.dart';
import '../helpers/salary_increment_fixtures.dart' show currentSalary;
import '../helpers/salary_structure_fixtures.dart' show apiError;

Widget _app({
  required FakeHrSalaryAppraisalRepository hr,
  required FakeAutoSalaryAppraisalRepository auto,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<HrSalaryAppraisalRepository>.value(value: hr),
      Provider<AutoSalaryAppraisalRepository>.value(value: auto),
      ChangeNotifierProvider(
        create: (_) => HrSalaryAppraisalProvider(repository: hr),
      ),
      ChangeNotifierProvider(
        create: (_) => HrSalaryAppraisalDetailsProvider(repository: hr),
      ),
      ChangeNotifierProvider(
        create: (_) => AutoSalaryAppraisalProvider(repository: auto),
      ),
      ChangeNotifierProvider(
        create: (_) => AutoSalaryAppraisalDetailsProvider(repository: auto),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: {
          // Where a card, or creating an appraisal, sends the user.
          AppRoutes.hrSalaryAppraisalDetails: (context) =>
              Text('opened hr ${ModalRoute.of(context)!.settings.arguments}'),
          AppRoutes.autoSalaryAppraisalDetails: (context) =>
              Text('opened auto ${ModalRoute.of(context)!.settings.arguments}'),
        },
      ),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1260, 7200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

class _Repos {
  final FakeHrSalaryAppraisalRepository hr;
  final FakeAutoSalaryAppraisalRepository auto;
  _Repos(this.hr, this.auto);
}

Future<_Repos> _open(
  WidgetTester tester,
  Widget home, {
  FakeHrSalaryAppraisalRepository? hr,
  FakeAutoSalaryAppraisalRepository? auto,
  Set<String> denied = const {},
  bool push = false,
}) async {
  _tall(tester);
  final repos = _Repos(
    hr ?? FakeHrSalaryAppraisalRepository(),
    auto ?? FakeAutoSalaryAppraisalRepository(),
  );
  await tester.pumpWidget(
    _app(
      hr: repos.hr,
      auto: repos.auto,
      denied: denied,
      home: push ? const SizedBox() : home,
    ),
  );
  if (push) {
    // A details page is pushed over a blank one so its back button has
    // somewhere to go.
    AppRoutes.navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => home),
    );
  }
  await tester.pumpAndSettle();
  return repos;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

/// Dropdown panels and the sheet's widest rows overflow by a hair in the test
/// font; ignore only that.
void _ignoreRenderOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Finder _hrFormSubmit() => find.descendant(
  of: find.byType(SalaryAppraisalFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Finder _approveSubmit() => find.descendant(
  of: find.byType(SalaryAppraisalApproveModal),
  matching: find.bySubtype<ElevatedButton>(),
);

Future<void> _pick(WidgetTester tester, String from, String to) async {
  await tester.tap(find.text(from).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(to).last);
  await tester.pumpAndSettle();
}

Future<void> _expandFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openCreateForm(WidgetTester tester) async {
  await _expandFab(tester);
  await tester.tap(find.byTooltip('Create Employee Promotion and Appraisal'));
  await tester.pumpAndSettle();
}

Future<void> _pickEffectiveDate(WidgetTester tester) async {
  await tester.tap(_field('Effective From'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Fills everything the create form needs below the employee/salary part.
Future<void> _fillRest(
  WidgetTester tester, {
  String finalSalary = '44000',
}) async {
  await tester.enterText(_field('Final Salary (৳)'), finalSalary);
  await _pick(tester, 'Select Designation', 'Senior Engineer');
  await _pick(tester, 'Select Salary Structure', 'Senior');
  await _pick(tester, 'Select Working Location', 'Chattogram');
  await _pick(tester, 'Select Department', 'Store');
  await _pickEffectiveDate(tester);
}

void main() {
  group('Employee Promotion and Appraisals list', () {
    testWidgets('shows every appraisal HR raised as a card', (tester) async {
      await _open(tester, const HrSalaryAppraisalScreen());

      expect(find.text('Employee Promotion and Appraisals'), findsOneWidget);
      expect(find.text('Amina Rahman'), findsOneWidget);
      expect(find.text('Bilal Hossain'), findsOneWidget);
      expect(find.text('TCL001'), findsOneWidget);
      // Rows from before the approval step show only where they stand.
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Applied'), findsOneWidget);
      expect(find.text('Pending'), findsNothing);
      expect(find.text('Increment'), findsOneWidget);
      expect(find.text('Decrement'), findsOneWidget);
    });

    testWidgets('a promotion names the designation it moves to', (
      tester,
    ) async {
      final hr = FakeHrSalaryAppraisalRepository();
      hr.records = [
        SalaryAppraisalListItem.fromJson({
          ...appraisalListJson(),
          'action_type': 'promotion',
          'current_designation_title': 'Engineer',
          'final_designation_title': 'Senior Engineer',
        }),
      ];
      await _open(tester, const HrSalaryAppraisalScreen(), hr: hr);

      expect(
        find.textContaining('Engineer → Senior Engineer', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('without view permission it says so', (tester) async {
      await _open(tester, const HrSalaryAppraisalScreen(), denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Amina Rahman'), findsNothing);
    });

    testWidgets('an empty company offers to create', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()..records = [];
      await _open(tester, const HrSalaryAppraisalScreen(), hr: hr);

      expect(find.text('No Salary Appraisals'), findsOneWidget);
      expect(
        find.text('Create Employee Promotion and Appraisal'),
        findsWidgets,
      );
    });

    testWidgets('without create there is no create action', (tester) async {
      await _open(tester, const HrSalaryAppraisalScreen(), denied: {'create'});

      // Only the audit history is left, so the FAB is a plain one.
      expect(find.byType(ExpandableFab), findsNothing);
      expect(
        find.byTooltip('Create Employee Promotion and Appraisal'),
        findsNothing,
      );
      expect(
        find.byTooltip('View Employee Promotion and Appraisal Audit History'),
        findsOneWidget,
      );
    });

    testWidgets('the card menu offers the history, gated on audit-view', (
      tester,
    ) async {
      await _open(tester, const HrSalaryAppraisalScreen());
      // One per card; the report menu is a typed button of its own.
      expect(find.byType(PopupMenuButton), findsNWidgets(2));
    });

    testWidgets('no audit-view means no card menu', (tester) async {
      await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        denied: {'audit-view'},
      );
      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('tapping a card opens its details', (tester) async {
      await _open(tester, const HrSalaryAppraisalScreen());

      await tester.tap(find.text('Amina Rahman'));
      await tester.pumpAndSettle();

      expect(find.text('opened hr 21'), findsOneWidget);
    });

    testWidgets('the report menu offers PDF and Excel, each by permission', (
      tester,
    ) async {
      final repos = await _open(tester, const HrSalaryAppraisalScreen());

      await tester.tap(find.byTooltip('Export Report'));
      await tester.pumpAndSettle();
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Export Excel'), findsOneWidget);

      await tester.tap(find.text('Export Excel'));
      await tester.pumpAndSettle();
      expect(repos.hr.reports.single, (
        excel: true,
        companyId: 1,
        employeeId: null,
      ));
      await _settleToasts(tester);
    });

    testWidgets('only the permitted report formats are offered', (
      tester,
    ) async {
      await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        denied: {'excel_export'},
      );

      await tester.tap(find.byTooltip('Export Report'));
      await tester.pumpAndSettle();
      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Export Excel'), findsNothing);
    });

    testWidgets('no export permission means no report menu', (tester) async {
      await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        denied: {'export', 'excel_export'},
      );
      expect(find.byTooltip('Export Report'), findsNothing);
    });

    testWidgets('the create form needs an employee and a change', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);

      // No employee picked yet.
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();
      expect(repos.hr.created, isEmpty);

      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      // The salary the employee is paid now is read from the backend.
      expect(repos.hr.salaryQueries, ['TCL001']);
      expect(find.text('Current Salary'), findsOneWidget);
      expect(find.text('৳40,000.00'), findsWidgets);

      // Still no change.
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();
      expect(repos.hr.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('the form previews the effect of an increment', (tester) async {
      _ignoreRenderOverflow();
      await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await tester.enterText(_field('Final Salary (৳)'), '44000');
      await tester.pumpAndSettle();

      expect(find.text('+৳4,000.00 (10.00%)'), findsOneWidget);
      expect(find.text('৳44,000.00'), findsOneWidget);
    });

    testWidgets('the form previews the effect of a decrement', (tester) async {
      _ignoreRenderOverflow();
      await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await tester.enterText(_field('Final Salary (৳)'), '30000');
      await tester.pumpAndSettle();

      expect(find.text('-৳10,000.00 (25.00%)'), findsOneWidget);
      expect(find.text('৳30,000.00'), findsOneWidget);
    });

    testWidgets('a final salary equal to the current one is refused', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      await _fillRest(tester, finalSalary: '40000');

      expect(
        find.text(
          'Final salary must differ from the current salary for a salary '
          'change.',
        ),
        findsOneWidget,
      );
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('the form asks for the action type, as the web does', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);

      expect(
        find.textContaining('Action Type', findRichText: true),
        findsWidgets,
      );
      // Increment or decrement follows from the final salary; nobody picks it.
      expect(
        find.textContaining('Appraisal Type', findRichText: true),
        findsNothing,
      );
      expect(find.textContaining('Only the salary changes.'), findsOneWidget);
    });

    testWidgets('picking an employee starts from what they have now', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        // HR's endpoint names the placement only in `current_placement`.
        ..salary = SalaryIncrementCurrentSalary.fromJson(
          currentSalaryJson(placement: true)
            ..remove('employee_department')
            ..remove('employee_designation'),
        );
      await _open(tester, const HrSalaryAppraisalScreen(), hr: hr);
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      // The card names the employee; nothing of the raw answer shows.
      expect(find.text('TCL001'), findsWidgets);
      expect(find.textContaining('employee_id'), findsNothing);
      expect(find.textContaining('{'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(SalaryAppraisalFormModal),
          matching: find.text('Engineer • Civil'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(_field('Final Salary (৳)')).controller!.text,
        '40000.00',
      );
      expect(find.text('No salary change'), findsOneWidget);
    });

    testWidgets('creating sends the employee, the figures and the dates', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      await _fillRest(tester);

      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      expect(repos.hr.created.single, {
        'employee': 'TCL001',
        'action_type': 'salary_change',
        'final_salary': '44000.00',
        'final_designation': 2,
        'final_salary_structure': 6,
        'final_working_location': 8,
        'final_department': 10,
        'effective_from': today,
        'effective_to': null,
        'exclude': false,
      });
      // The new draft opens straight into its details page.
      expect(find.text('opened hr 99'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('the final placement defaults to where the employee sits', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        ..salary = currentSalary(placement: true);
      final repos = await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        hr: hr,
      );
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      // Only the pay changes: the four picks are already where they are today.
      expect(find.text('Engineer'), findsWidgets);
      expect(find.text('Select Designation'), findsNothing);
      expect(find.text('Select Salary Structure'), findsNothing);
      expect(find.text('Select Working Location'), findsNothing);
      expect(find.text('Select Department'), findsNothing);

      await tester.enterText(_field('Final Salary (৳)'), '44000');
      await _pickEffectiveDate(tester);
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.created.single['final_designation'], 1);
      expect(repos.hr.created.single['final_salary_structure'], 5);
      expect(repos.hr.created.single['final_working_location'], 7);
      expect(repos.hr.created.single['final_department'], 9);
      await _settleToasts(tester);
    });

    testWidgets('a defaulted pick can still be changed', (tester) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        ..salary = currentSalary(placement: true);
      final repos = await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        hr: hr,
      );
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await _pick(tester, 'Engineer', 'Senior Engineer');
      await tester.enterText(_field('Final Salary (৳)'), '44000');
      await _pickEffectiveDate(tester);
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.created.single['final_designation'], 2);
      expect(repos.hr.created.single['final_salary_structure'], 5);
      await _settleToasts(tester);
    });

    testWidgets('a promotion may keep the salary as it is', (tester) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        ..salary = currentSalary(placement: true);
      final repos = await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        hr: hr,
      );
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await _pick(tester, 'Salary Change', 'Promotion');
      await _pick(tester, 'Engineer', 'Senior Engineer');
      // The same salary: no error for a promotion.
      await tester.enterText(_field('Final Salary (৳)'), '40000');
      await tester.pumpAndSettle();
      expect(find.textContaining('Final salary must differ'), findsNothing);
      await _pickEffectiveDate(tester);
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      final sent = repos.hr.created.single;
      expect(sent['action_type'], 'promotion');
      // The server derives these from the final salary.
      expect(sent, isNot(contains('appraisal_type')));
      expect(sent, isNot(contains('change_by')));
      expect(sent['final_salary'], '40000.00');
      expect(sent['final_designation'], 2);
      await _settleToasts(tester);
    });

    testWidgets('a promotion must change the designation', (tester) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        ..salary = currentSalary(placement: true);
      final repos = await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        hr: hr,
      );
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await _pick(tester, 'Salary Change', 'Promotion');
      // The designation stays the one the employee holds today.
      expect(
        find.text('Select a new designation for this promotion.'),
        findsOneWidget,
      );
      await tester.enterText(_field('Final Salary (৳)'), '44000');
      await _pickEffectiveDate(tester);
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('without a placement in the answer the four stay to pick', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      expect(find.text('Select Designation'), findsOneWidget);
      expect(find.text('Select Department'), findsOneWidget);
    });

    testWidgets('excluding from the policy is sent', (tester) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, const HrSalaryAppraisalScreen());
      await _openCreateForm(tester);
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      await _fillRest(tester);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();

      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.created.single['exclude'], isTrue);
      await _settleToasts(tester);
    });

    testWidgets('an employee with no salary structure cannot be raised', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final hr = FakeHrSalaryAppraisalRepository()
        ..salaryError = apiError('No active salary structure found');
      final repos = await _open(
        tester,
        const HrSalaryAppraisalScreen(),
        hr: hr,
      );
      await _openCreateForm(tester);

      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      expect(find.text('No active salary structure found'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(_hrFormSubmit());
      expect(button.onPressed, isNull);
      expect(repos.hr.created, isEmpty);
    });
  });

  group('the names of the appraisal type', () {
    Future<void> openFilters(WidgetTester tester) async {
      tester.firstState<ScaffoldState>(find.byType(Scaffold)).openEndDrawer();
      await tester.pumpAndSettle();
    }

    Finder label(String text) => find.descendant(
      of: find.byType(Drawer),
      matching: find.textContaining(text, findRichText: true),
    );

    testWidgets('HR\'s filter calls it Salary Change', (tester) async {
      _ignoreRenderOverflow();
      await _open(tester, const HrSalaryAppraisalScreen());
      await openFilters(tester);

      expect(label('All Salary Changes'), findsOneWidget);
      expect(label('Appraisal Type'), findsNothing);
    });

    testWidgets('the automated filter keeps Appraisal Type', (tester) async {
      _ignoreRenderOverflow();
      await _open(tester, const AutoSalaryAppraisalScreen());
      await openFilters(tester);

      expect(label('All Appraisal Types'), findsOneWidget);
      expect(label('Salary Change'), findsNothing);
    });

    testWidgets('and so do the two details pages', (tester) async {
      _ignoreRenderOverflow();
      await _open(
        tester,
        const HrSalaryAppraisalDetailsScreen(recordId: 21),
        push: true,
      );
      expect(find.text('Appraisal Type'), findsNothing);
      expect(find.text('Action Type'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await _open(
        tester,
        const AutoSalaryAppraisalDetailsScreen(recordId: 21),
        push: true,
      );
      expect(find.text('Appraisal Type'), findsOneWidget);
    });
  });

  group('Automated Salary Appraisals list', () {
    testWidgets('shows the policy\'s appraisals with their approval', (
      tester,
    ) async {
      await _open(tester, const AutoSalaryAppraisalScreen());

      expect(find.text('Automated Salary Appraisals'), findsOneWidget);
      expect(find.text('Amina Rahman'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      // Whether it has been applied is a second fact beside the approval.
      expect(find.text('Applied'), findsOneWidget);
      expect(find.text('Scheduled'), findsNothing);
    });

    testWidgets('nothing is created by hand and there is no report', (
      tester,
    ) async {
      await _open(tester, const AutoSalaryAppraisalScreen());

      expect(find.byType(ExpandableFab), findsNothing);
      expect(
        find.byTooltip('Create Employee Promotion and Appraisal'),
        findsNothing,
      );
      expect(find.byTooltip('Export Report'), findsNothing);
      expect(
        find.byTooltip('View Automated Salary Appraisal Audit History'),
        findsOneWidget,
      );
    });

    testWidgets('an empty list says the policy has created nothing', (
      tester,
    ) async {
      final auto = FakeAutoSalaryAppraisalRepository()..records = [];
      await _open(tester, const AutoSalaryAppraisalScreen(), auto: auto);

      expect(find.text('No Salary Appraisals'), findsOneWidget);
      expect(find.textContaining('yearly policy'), findsOneWidget);
    });

    testWidgets('without view permission it says so', (tester) async {
      await _open(tester, const AutoSalaryAppraisalScreen(), denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
    });

    testWidgets('tapping a card opens its details', (tester) async {
      await _open(tester, const AutoSalaryAppraisalScreen());

      await tester.tap(find.text('Bilal Hossain'));
      await tester.pumpAndSettle();

      expect(find.text('opened auto 22'), findsOneWidget);
    });
  });

  group('Employee Promotion and Appraisals details', () {
    Widget details() => const HrSalaryAppraisalDetailsScreen(recordId: 21);

    testWidgets('shows the figures, the comparison and the employee', (
      tester,
    ) async {
      await _open(tester, details(), push: true);

      expect(find.text('Appraisal #21'), findsOneWidget);
      expect(find.text('Salary Breakdown'), findsOneWidget);
      expect(find.text('৳40,000.00'), findsOneWidget);
      expect(find.text('+৳4,000.00'), findsOneWidget);
      expect(find.text('Position & Structure Comparison'), findsOneWidget);
      expect(find.text('Senior Engineer'), findsOneWidget);
      // Only the moved assignments are flagged.
      expect(find.text('Changed'), findsNWidgets(2));
      expect(find.text('Employee ID'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      // No approval layers, so nothing to open.
      expect(find.byTooltip('Signatories'), findsNothing);
    });

    testWidgets('a draft shows its status and can be submitted', (
      tester,
    ) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(signoff: 'draft', canSubmit: true);
      await _open(tester, details(), hr: hr, push: true);

      expect(find.text('Approval Status'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Workflow Status'), findsOneWidget);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Submit for Approval'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Submit'),
        ),
      );
      await tester.pumpAndSettle();

      expect(hr.submitted, [21]);
      expect(find.text('Pending'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('submitting needs the permission', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(signoff: 'draft', canSubmit: true);
      await _open(tester, details(), hr: hr, push: true, denied: {'submit'});
      await _expandFab(tester);

      expect(find.byTooltip('Edit Appraisal'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsNothing);
    });

    testWidgets('a submitted appraisal offers its signatories', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(
          signoff: 'pending',
          canEdit: false,
          canDelete: false,
          signatory: {
            'overall_status': 'PENDING',
            'task_type': 'salary_appraisal',
            'task_object_id': '21',
            'data': {
              '1': [
                {'approval_id': 1, 'layer': 1, 'status': 'PENDING'},
              ],
            },
          },
        );
      await _open(tester, details(), hr: hr, push: true);

      expect(find.byTooltip('Signatories'), findsOneWidget);
    });

    testWidgets('a decrement is shown as one', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(type: 'decrement');
      await _open(tester, details(), hr: hr, push: true);

      expect(find.text('Decrement Amount'), findsOneWidget);
      expect(find.text('-৳4,000.00'), findsOneWidget);
    });

    testWidgets('a scheduled appraisal offers edit, delete and history', (
      tester,
    ) async {
      await _open(tester, details(), push: true);
      await _expandFab(tester);

      expect(find.byTooltip('Edit Appraisal'), findsOneWidget);
      expect(find.byTooltip('Delete Appraisal'), findsOneWidget);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
    });

    testWidgets('an applied appraisal is final: only the history is left', (
      tester,
    ) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detail = appraisalDetail(
          applied: true,
          canEdit: false,
          canDelete: false,
        );
      await _open(tester, details(), hr: hr, push: true);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      expect(find.byTooltip('Edit Appraisal'), findsNothing);
      expect(find.byTooltip('Delete Appraisal'), findsNothing);
    });

    testWidgets('the permission gates the action as well as the flag', (
      tester,
    ) async {
      await _open(tester, details(), push: true, denied: {'update', 'delete'});

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
    });

    testWidgets('without view permission it says so', (tester) async {
      await _open(tester, details(), push: true, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Salary Breakdown'), findsNothing);
    });

    testWidgets('a failed load shows the message', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..detailsError = apiError('Not found', statusCode: 404);
      await _open(tester, details(), hr: hr, push: true);

      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('editing starts from the record and sends the changes', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Appraisal'));
      await tester.pumpAndSettle();

      // The salary it was raised on, and its own values.
      expect(find.text('Edit Promotion / Appraisal'), findsOneWidget);
      expect(
        tester.widget<TextField>(_field('Final Salary (৳)')).controller!.text,
        '44000.00',
      );

      await tester.enterText(_field('Final Salary (৳)'), '44800');
      await tester.pumpAndSettle();
      await tester.tap(_hrFormSubmit());
      await tester.pumpAndSettle();

      expect(repos.hr.updated.single.id, 21);
      expect(repos.hr.updated.single.data, {
        'action_type': 'salary_change',
        'final_salary': '44800.00',
        'final_designation': 2,
        'final_salary_structure': 5,
        'final_working_location': 8,
        'final_department': 9,
        'effective_from': '2027-01-01',
        'effective_to': null,
        'exclude': false,
      });
      await _settleToasts(tester);
    });

    testWidgets('deleting confirms, deletes and leaves the page', (
      tester,
    ) async {
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Appraisal'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repos.hr.deleted, [21]);
      expect(find.text('Salary Breakdown'), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a refused delete stays on the page', (tester) async {
      final hr = FakeHrSalaryAppraisalRepository()
        ..mutationError = apiError('Cannot delete an applied appraisal');
      final repos = await _open(tester, details(), hr: hr, push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Appraisal'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repos.hr.deleted, isEmpty);
      expect(find.text('Salary Breakdown'), findsOneWidget);
      await _settleToasts(tester);
    });
  });

  group('Automated Salary Appraisals details', () {
    Widget details() => const AutoSalaryAppraisalDetailsScreen(recordId: 21);

    testWidgets('shows the approval and that the policy created it', (
      tester,
    ) async {
      await _open(tester, details(), push: true);

      expect(find.text('Automated Appraisal #21'), findsOneWidget);
      expect(find.text('Approval'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Yearly policy'), findsOneWidget);
      expect(find.text('Salary Breakdown'), findsOneWidget);
    });

    testWidgets('a pending appraisal can be approved, rejected or deleted', (
      tester,
    ) async {
      await _open(tester, details(), push: true);
      await _expandFab(tester);

      expect(find.byTooltip('Approve Appraisal'), findsOneWidget);
      expect(find.byTooltip('Reject Appraisal'), findsOneWidget);
      expect(find.byTooltip('Delete Appraisal'), findsOneWidget);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      // The policy's appraisals are decided, never edited.
      expect(find.byTooltip('Edit Appraisal'), findsNothing);
    });

    testWidgets('a decided appraisal offers only the history', (tester) async {
      final auto = FakeAutoSalaryAppraisalRepository()
        ..detail = appraisalDetail(
          auto: true,
          applied: true,
          approval: 'Approved',
          canEdit: false,
          canDelete: false,
        );
      await _open(tester, details(), auto: auto, push: true);

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      expect(find.byTooltip('Approve Appraisal'), findsNothing);
    });

    testWidgets('the permission gates a decision as well as the flag', (
      tester,
    ) async {
      await _open(tester, details(), push: true, denied: {'approve'});
      await _expandFab(tester);

      expect(find.byTooltip('Approve Appraisal'), findsNothing);
      expect(find.byTooltip('Reject Appraisal'), findsOneWidget);
    });

    testWidgets('approving as proposed sends the record\'s own values', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Approve Appraisal'));
      await tester.pumpAndSettle();

      expect(find.text('Approve Salary Appraisal'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(_field('Adjustment Rate (%)'))
            .controller!
            .text,
        '10.00',
      );
      await tester.tap(_approveSubmit());
      await tester.pumpAndSettle();

      expect(repos.auto.approved.single.id, 21);
      expect(repos.auto.approved.single.data, {
        'change_by': '10.00',
        'final_designation': 2,
        'final_salary_structure': 5,
        'final_working_location': 8,
        'final_department': 9,
      });
      // The page reads the record again and shows the decision.
      expect(find.text('Approved'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('HR may adjust the rate and the placement first', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Approve Appraisal'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Adjustment Rate (%)'), '8');
      await tester.pumpAndSettle();
      // The preview follows the rate: 8% of 40,000.
      expect(find.text('+৳3,200.00'), findsOneWidget);
      expect(find.text('৳43,200.00'), findsOneWidget);
      await _pick(tester, 'Senior Engineer', 'Engineer');
      await tester.tap(_approveSubmit());
      await tester.pumpAndSettle();

      final data = repos.auto.approved.single.data;
      expect(data['change_by'], '8.00');
      expect(data['final_designation'], 1);
      await _settleToasts(tester);
    });

    testWidgets('a rate of zero is not approved', (tester) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Approve Appraisal'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Adjustment Rate (%)'), '0');
      await tester.tap(_approveSubmit());
      await tester.pumpAndSettle();

      expect(repos.auto.approved, isEmpty);
      expect(find.text('Approve Salary Appraisal'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('rejecting confirms, then shows the appraisal as rejected', (
      tester,
    ) async {
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Reject Appraisal'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repos.auto.rejected, [21]);
      expect(find.text('Rejected'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('deleting a pending appraisal leaves the page', (tester) async {
      final repos = await _open(tester, details(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Appraisal'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repos.auto.deleted, [21]);
      expect(find.text('Salary Breakdown'), findsNothing);
      await _settleToasts(tester);
    });
  });

  testWidgets('an hourly employee sees rates, not a salary', (tester) async {
    _ignoreRenderOverflow();
    final hr = FakeHrSalaryAppraisalRepository()
      ..salary = currentSalary(hourly: true);
    await _open(tester, const HrSalaryAppraisalScreen(), hr: hr);
    await _openCreateForm(tester);
    await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

    expect(find.text('Current Rate'), findsOneWidget);
    expect(find.text('৳250.00 / hr'), findsOneWidget);
  });
}
