import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/my_salary_increments_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_details_providers.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_increment_management_provider.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_increment_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAppraisal/modals/salary_increment_form_modal.dart';
import 'package:nexora/screens/salaryAppraisal/my_salary_increment_details_screen.dart';
import 'package:nexora/screens/salaryAppraisal/my_salary_increments_screen.dart';
import 'package:nexora/screens/salaryAppraisal/salary_increment_management_details_screen.dart';
import 'package:nexora/screens/salaryAppraisal/salary_increment_management_screen.dart';
import 'package:nexora/screens/salaryAppraisal/utils/salary_increment_utils.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_increment_fixtures.dart';
import '../helpers/salary_structure_fixtures.dart' show apiError;

Widget _app({
  required FakeSalaryIncrementManagementRepository hr,
  required FakeMySalaryIncrementRepository mine,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<SalaryIncrementManagementRepository>.value(value: hr),
      Provider<MySalaryIncrementRepository>.value(value: mine),
      ChangeNotifierProvider(
        create: (_) => SalaryIncrementManagementProvider(repository: hr),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryIncrementManagementDetailsProvider(repository: hr),
      ),
      ChangeNotifierProvider(
        create: (_) => MySalaryIncrementsProvider(repository: mine),
      ),
      ChangeNotifierProvider(
        create: (_) => MySalaryIncrementDetailsProvider(repository: mine),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: {
          // Where creating a request sends the user.
          AppRoutes.salaryIncrementManagementDetails: (context) => Text(
            'opened hr ${(ModalRoute.of(context)!.settings.arguments as SalaryIncrementDetailsArgs).requestId}',
          ),
          AppRoutes.mySalaryIncrementDetails: (context) => Text(
            'opened mine ${(ModalRoute.of(context)!.settings.arguments as SalaryIncrementDetailsArgs).requestId}',
          ),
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
  final FakeSalaryIncrementManagementRepository hr;
  final FakeMySalaryIncrementRepository mine;
  _Repos(this.hr, this.mine);
}

Future<_Repos> _open(
  WidgetTester tester,
  Widget home, {
  FakeSalaryIncrementManagementRepository? hr,
  FakeMySalaryIncrementRepository? mine,
  Set<String> denied = const {},
  bool push = false,
}) async {
  _tall(tester);
  final repos = _Repos(
    hr ?? FakeSalaryIncrementManagementRepository(),
    mine ?? FakeMySalaryIncrementRepository(),
  );
  await tester.pumpWidget(
    _app(
      hr: repos.hr,
      mine: repos.mine,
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

Finder _formSubmit() => find.descendant(
  of: find.byType(SalaryIncrementFormModal),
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

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.bySubtype<ElevatedButton>(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pickEffectiveDate(WidgetTester tester) async {
  await tester.tap(_field('Effective From'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Fills everything the form needs below the employee/salary part.
Future<void> _fillRest(WidgetTester tester) async {
  await tester.enterText(_field('Increment Percentage (%)'), '10');
  await _pick(tester, 'Select Designation', 'Senior Engineer');
  await _pick(tester, 'Select Salary Structure', 'Senior');
  await _pick(tester, 'Select Working Location', 'Chattogram');
  await _pick(tester, 'Select Department', 'Store');
  await _pickEffectiveDate(tester);
}

void main() {
  group('Employee Salary Increment Management list', () {
    testWidgets('shows every employee\'s requests as cards', (tester) async {
      await _open(tester, const SalaryIncrementManagementScreen());

      expect(find.text('Salary Increment Management'), findsOneWidget);
      expect(find.text('Amina Rahman'), findsOneWidget);
      expect(find.text('Bilal Hossain'), findsOneWidget);
      expect(find.text('TCL001'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Applied'), findsOneWidget);
      expect(find.text('Not applied'), findsOneWidget);
      expect(find.text('Raised by HR'), findsOneWidget);
    });

    testWidgets('without view permission it says so', (tester) async {
      await _open(
        tester,
        const SalaryIncrementManagementScreen(),
        denied: {'view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Amina Rahman'), findsNothing);
    });

    testWidgets('an empty company offers to create', (tester) async {
      final hr = FakeSalaryIncrementManagementRepository()..requests = [];
      await _open(tester, const SalaryIncrementManagementScreen(), hr: hr);

      expect(find.text('No Salary Increment Requests'), findsOneWidget);
      expect(find.text('New Salary Increment Request'), findsWidgets);
    });

    testWidgets('the card menu offers the history, gated on audit-view', (
      tester,
    ) async {
      await _open(tester, const SalaryIncrementManagementScreen());
      expect(find.byType(PopupMenuButton), findsNWidgets(2));
    });

    testWidgets('no audit-view means no card menu', (tester) async {
      await _open(
        tester,
        const SalaryIncrementManagementScreen(),
        denied: {'audit-view'},
      );
      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('tapping a card opens its details with the company', (
      tester,
    ) async {
      await _open(tester, const SalaryIncrementManagementScreen());

      await tester.tap(find.text('Amina Rahman'));
      await tester.pumpAndSettle();

      expect(find.text('opened hr 11'), findsOneWidget);
    });

    testWidgets('the create form needs an employee and a percentage', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(
        tester,
        const SalaryIncrementManagementScreen(),
      );
      await _expandFab(tester);
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();

      // No employee picked yet.
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();
      expect(repos.hr.created, isEmpty);

      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      // The salary the employee is paid now is read from the backend.
      expect(repos.hr.salaryQueries, ['TCL001']);
      expect(find.text('Current Salary'), findsOneWidget);
      expect(find.text('৳40,000.00'), findsWidgets);

      // Still no percentage.
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();
      expect(repos.hr.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('the form previews the effect of the percentage', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _open(tester, const SalaryIncrementManagementScreen());
      await _expandFab(tester);
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      await tester.enterText(_field('Increment Percentage (%)'), '10');
      await tester.pumpAndSettle();

      expect(find.text('+৳4,000.00'), findsOneWidget);
      expect(find.text('৳44,000.00'), findsOneWidget);
    });

    testWidgets('creating sends the employee, the figures and the dates', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(
        tester,
        const SalaryIncrementManagementScreen(),
      );
      await _expandFab(tester);
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();
      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');
      await _fillRest(tester);

      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      expect(repos.hr.created.single, {
        'employee': 'TCL001',
        'increment_percentage': '10.00',
        'final_designation': 2,
        'final_salary_structure': 6,
        'final_working_location': 8,
        'final_department': 10,
        'effective_from': today,
        'effective_to': null,
        'remarks': '',
      });
      // The new draft opens straight into its details page.
      expect(find.text('opened hr 99'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('an employee with no salary structure cannot be raised', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final hr = FakeSalaryIncrementManagementRepository()
        ..salaryError = apiError('No active salary structure found');
      final repos = await _open(
        tester,
        const SalaryIncrementManagementScreen(),
        hr: hr,
      );
      await _expandFab(tester);
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();

      await _pick(tester, 'Select Employee', 'TCL001 - Amina Rahman');

      expect(find.text('No active salary structure found'), findsOneWidget);
      final button = tester.widget<ElevatedButton>(_formSubmit());
      expect(button.onPressed, isNull);
      expect(repos.hr.created, isEmpty);
    });
  });

  group('My Salary Increment Requests list', () {
    testWidgets('shows the employee\'s own requests', (tester) async {
      await _open(tester, const MySalaryIncrementsScreen());

      expect(find.text('My Salary Increment Requests'), findsOneWidget);
      expect(find.text('Request #11'), findsOneWidget);
      expect(find.text('+10% increment'), findsWidgets);
      // Their own list never names the employee.
      expect(find.text('Amina Rahman'), findsNothing);
      // And has no audit menu: the backend has no audit routes for it.
      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('the filter is in the app bar', (tester) async {
      await _open(tester, const MySalaryIncrementsScreen());

      expect(find.byTooltip('Salary Increment Filters'), findsOneWidget);
    });

    testWidgets('without create the FAB is gone', (tester) async {
      await _open(tester, const MySalaryIncrementsScreen(), denied: {'create'});

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('creating loads their own salary and sends no employee', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, const MySalaryIncrementsScreen());
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();

      expect(repos.mine.salaryQueries, [null]);
      expect(find.text('Amina Rahman'), findsOneWidget);
      await _fillRest(tester);
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      expect(repos.mine.created.single.containsKey('employee'), isFalse);
      expect(repos.mine.created.single['final_designation'], 2);
      expect(find.text('opened mine 99'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('an hourly employee sees rates, not a salary', (tester) async {
      _ignoreRenderOverflow();
      final mine = FakeMySalaryIncrementRepository()
        ..salary = currentSalary(hourly: true);
      await _open(tester, const MySalaryIncrementsScreen(), mine: mine);
      await tester.tap(find.byTooltip('New Salary Increment Request'));
      await tester.pumpAndSettle();

      expect(find.text('Current Rate'), findsOneWidget);
      expect(find.text('৳250.00 / hr'), findsOneWidget);
    });
  });

  group('details', () {
    Widget hrDetails() => const SalaryIncrementManagementDetailsScreen(
      args: SalaryIncrementDetailsArgs(requestId: 11, companyId: 1),
    );
    Widget myDetails() => const MySalaryIncrementDetailsScreen(
      args: SalaryIncrementDetailsArgs(requestId: 11, companyId: 1),
    );

    testWidgets('HR sees the figures, the comparison and the employee', (
      tester,
    ) async {
      await _open(tester, hrDetails(), push: true);

      expect(find.text('Salary Increment #11'), findsOneWidget);
      expect(find.text('Salary Breakdown'), findsOneWidget);
      expect(find.text('৳40,000.00'), findsOneWidget);
      expect(find.text('+৳4,000.00'), findsOneWidget);
      expect(find.text('Assignment Comparison'), findsOneWidget);
      expect(find.text('Senior Engineer'), findsOneWidget);
      // Only the moved assignments are flagged.
      expect(find.text('Changed'), findsNWidgets(2));
      expect(find.text('Employee ID'), findsOneWidget);
      expect(find.text('Annual review'), findsOneWidget);
      // No chain yet: nothing to open.
      expect(find.byTooltip('Signatories'), findsNothing);
    });

    testWidgets('the employee\'s own page leaves out the employee card', (
      tester,
    ) async {
      await _open(tester, myDetails(), push: true);

      expect(find.text('Salary Breakdown'), findsOneWidget);
      expect(find.text('Employee ID'), findsNothing);
    });

    testWidgets('a draft offers edit and submit, plus history for HR', (
      tester,
    ) async {
      await _open(tester, hrDetails(), push: true);
      await _expandFab(tester);

      expect(find.byTooltip('Edit Request'), findsOneWidget);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
      expect(find.byTooltip('View Audit History'), findsOneWidget);
      // The backend answers can_cancel false, so there is no cancel.
      expect(find.byTooltip('Cancel Request'), findsNothing);
    });

    testWidgets('the employee has no history action', (tester) async {
      await _open(tester, myDetails(), push: true);
      await _expandFab(tester);

      expect(find.byTooltip('View Audit History'), findsNothing);
      expect(find.byTooltip('Submit for Approval'), findsOneWidget);
    });

    testWidgets('submitting confirms, then reloads the record', (tester) async {
      final repos = await _open(tester, myDetails(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Submit for Approval'));
      await tester.pumpAndSettle();

      await _confirm(tester);

      expect(repos.mine.submitted, [11]);
      expect(find.text('Pending'), findsWidgets);
      // A submitted request can no longer be edited or submitted.
      expect(find.byType(FloatingActionButton), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('a request that can be cancelled offers it', (tester) async {
      final mine = FakeMySalaryIncrementRepository()
        ..detail = incrementDetail(canCancel: true);
      final repos = await _open(tester, myDetails(), mine: mine, push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Cancel Request'));
      await tester.pumpAndSettle();

      await _confirm(tester);

      expect(repos.mine.cancelled, [11]);
      await _settleToasts(tester);
    });

    testWidgets('permissions and the can_* flags both gate the actions', (
      tester,
    ) async {
      await _open(
        tester,
        myDetails(),
        push: true,
        denied: {'update', 'submit'},
      );
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('a submitted request has no actions', (tester) async {
      final mine = FakeMySalaryIncrementRepository()
        ..detail = incrementDetail(
          status: 'pending',
          canEdit: false,
          canSubmit: false,
        );
      await _open(tester, myDetails(), mine: mine, push: true);

      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('editing prefills the form and sends the change', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repos = await _open(tester, myDetails(), push: true);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Request'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Salary Increment Request'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(_field('Increment Percentage (%)'))
            .controller!
            .text,
        '10.00',
      );
      // The salary shown is the one the request was raised on, not reloaded.
      expect(repos.mine.salaryQueries, isEmpty);

      await tester.enterText(_field('Increment Percentage (%)'), '12');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      expect(repos.mine.updated.single.id, 11);
      expect(repos.mine.updated.single.data, {
        'increment_percentage': '12.00',
        'final_designation': 2,
        'final_salary_structure': 5,
        'final_working_location': 8,
        'final_department': 9,
        'effective_from': '2027-01-01',
        'effective_to': null,
        'remarks': 'Annual review',
      });
      await _settleToasts(tester);
    });

    testWidgets('without view permission the page says so', (tester) async {
      await _open(tester, myDetails(), push: true, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
    });

    testWidgets('a failed load shows the backend message', (tester) async {
      final mine = FakeMySalaryIncrementRepository()
        ..detailsError = apiError('Permission Denied');
      await _open(tester, myDetails(), mine: mine, push: true);

      expect(find.text('Permission Denied'), findsOneWidget);
    });
  });
}
