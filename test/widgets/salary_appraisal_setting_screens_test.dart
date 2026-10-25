import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_details_provider.dart';
import 'package:nexora/providers/salaryAppraisalProviders/salary_appraisal_setting_provider.dart';
import 'package:nexora/repositories/salaryAppraisalRepositories/salary_appraisal_setting_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAppraisal/modals/salary_appraisal_setting_modals.dart';
import 'package:nexora/screens/salaryAppraisal/salary_appraisal_setting_details_screen.dart';
import 'package:nexora/screens/salaryAppraisal/salary_appraisal_setting_exempted_tab.dart';
import 'package:nexora/screens/salaryAppraisal/salary_appraisal_settings_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/salary_appraisal_fixtures.dart';

Widget _app({
  required FakeSalaryAppraisalSettingRepository repo,
  Set<String> denied = const {},
  required Widget home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      Provider<SalaryAppraisalSettingRepository>.value(value: repo),
      ChangeNotifierProvider(
        create: (_) => SalaryAppraisalSettingProvider(repository: repo),
      ),
      ChangeNotifierProvider(
        create: (_) => SalaryAppraisalSettingDetailsProvider(repository: repo),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: {
          // Where creating a setting could send the user.
          AppRoutes.salaryAppraisalSettingDetails: (context) => Text(
            'opened setting ${ModalRoute.of(context)?.settings.arguments}',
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

Future<FakeSalaryAppraisalSettingRepository> _openList(
  WidgetTester tester, {
  FakeSalaryAppraisalSettingRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeSalaryAppraisalSettingRepository();
  await tester.pumpWidget(
    _app(
      repo: repo,
      denied: denied,
      home: const SalaryAppraisalSettingsScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<FakeSalaryAppraisalSettingRepository> _openDetails(
  WidgetTester tester, {
  FakeSalaryAppraisalSettingRepository? repository,
  Set<String> denied = const {},
}) async {
  _tall(tester);
  final repo = repository ?? FakeSalaryAppraisalSettingRepository();
  await tester.pumpWidget(
    _app(repo: repo, denied: denied, home: const SizedBox()),
  );
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => const SalaryAppraisalSettingDetailsScreen(settingId: 5),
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

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

/// `SelectionModeBar` overflows 420px in the test font; ignore only that.
void _ignoreRenderOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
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

Future<void> _openTab(WidgetTester tester, String title) async {
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text(title)),
  );
  await tester.pumpAndSettle();
}

Finder _formSubmit() => find.descendant(
  of: find.byType(SalaryAppraisalSettingFormModal),
  matching: find.bySubtype<ElevatedButton>(),
);

void main() {
  group('list', () {
    testWidgets('shows the company\'s setting as a card', (tester) async {
      await _openList(tester);

      expect(find.text('Salary Appraisal Settings'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsWidgets);
      expect(find.text('Policy 5%'), findsOneWidget);
      expect(find.text('4 exempted'), findsOneWidget);
      expect(find.textContaining('1 July', findRichText: true), findsOneWidget);
    });

    testWidgets('a company without a setting offers to create one', (
      tester,
    ) async {
      await _openList(
        tester,
        repository: FakeSalaryAppraisalSettingRepository(settings: []),
      );

      expect(find.text('No Salary Appraisal Setting Found'), findsOneWidget);
      expect(find.text('Create Setting'), findsOneWidget);
    });

    testWidgets('without view permission it says so', (tester) async {
      await _openList(tester, denied: {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Policy 5%'), findsNothing);
    });

    testWidgets('the filter lives in the app bar', (tester) async {
      await _openList(tester);

      expect(
        find.byTooltip('Salary Appraisal Setting Filters'),
        findsOneWidget,
      );
    });

    testWidgets('the card menu is gone without audit-view', (tester) async {
      await _openList(tester, denied: {'audit-view'});

      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('the create form refuses an out-of-range day', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeSalaryAppraisalSettingRepository(settings: []),
      );
      await tester.tap(find.text('Create Setting'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Appraisal Policy (%)'), '6');
      await tester.enterText(_field('Execution Day'), '32');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('creating sends the schedule and the company', (tester) async {
      final repo = await _openList(
        tester,
        repository: FakeSalaryAppraisalSettingRepository(settings: []),
      );
      await tester.tap(find.text('Create Setting'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Appraisal Policy (%)'), '6.5');
      await tester.enterText(_field('Execution Day'), '15');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      expect(repo.created.single, {
        'company': 1,
        'policy': '6.50',
        'date': 15,
        'month': 7,
        'skip_employees': <String>[],
      });
      await _settleToasts(tester);
    });
  });

  group('details', () {
    testWidgets('the details tab shows the policy and the schedule', (
      tester,
    ) async {
      await _openDetails(tester);

      expect(find.text('Appraisal Policy & Schedule'), findsOneWidget);
      expect(find.text('5%'), findsOneWidget);
      expect(find.text('July'), findsOneWidget);
      expect(find.text('Day 1'), findsOneWidget);
      expect(find.text('4 employees'), findsOneWidget);
    });

    testWidgets('the exempted tab lists everyone, unpaginated', (tester) async {
      await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');

      expect(find.text('Amina Rahman'), findsOneWidget);
      expect(find.text('Dipu Karim'), findsOneWidget);
      expect(find.text('TCL003'), findsOneWidget);
    });

    testWidgets('the search filters on the device', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');

      await tester.enterText(
        find.descendant(
          of: find.byType(SalaryAppraisalSettingExemptedTab),
          matching: find.byType(TextField),
        ),
        'bilal',
      );
      await tester.pumpAndSettle();

      expect(find.text('Bilal Hossain'), findsOneWidget);
      expect(find.text('Amina Rahman'), findsNothing);
      expect(repo.detailRequests, [5]);

      await tester.enterText(
        find.descendant(
          of: find.byType(SalaryAppraisalSettingExemptedTab),
          matching: find.byType(TextField),
        ),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No Results Found'), findsOneWidget);
    });

    testWidgets('an empty list offers to add', (tester) async {
      await _openDetails(
        tester,
        repository: FakeSalaryAppraisalSettingRepository(
          detail: settingDetail(exempted: const []),
        ),
      );
      await _openTab(tester, 'Exempted Employees');

      expect(find.text('No Exempted Employees'), findsOneWidget);
      expect(find.text('Add Exempted Employees'), findsWidgets);
    });

    testWidgets('Remove Exempted Employees selects everyone', (tester) async {
      _ignoreRenderOverflow();
      await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove Exempted Employees'));
      await tester.pumpAndSettle();

      expect(find.byType(Checkbox), findsNWidgets(5));
      expect(find.text('Remove All'), findsOneWidget);
      expect(find.text('4 selected'), findsOneWidget);
      // The per-card menu steps aside while selecting.
      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('unticking one turns the button into Remove Selected', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove Exempted Employees'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();

      expect(find.text('Remove Selected (3)'), findsOneWidget);
      expect(find.text('Remove All'), findsNothing);
    });

    testWidgets('Remove All confirms, then clears the list', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove Exempted Employees'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Remove All'));
      await tester.pumpAndSettle();
      expect(find.text('Remove All Exemptions'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {'skip_employees': <String>[]});
      expect(find.text('No Exempted Employees'), findsOneWidget);
      await _settleToasts(tester);
    });

    testWidgets('Remove Selected removes only the ticked ones', (tester) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove Exempted Employees'));
      await tester.pumpAndSettle();
      // Keep Amina and Bilal exempted.
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.tap(find.byType(Checkbox).at(2));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Remove Selected (2)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {
        'skip_employees': ['TCL001', 'TCL002'],
      });
      await _settleToasts(tester);
    });

    testWidgets('cancelling the confirmation keeps the selection', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Remove Exempted Employees'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Remove All'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(repo.updated, isEmpty);
      expect(find.text('Remove All'), findsOneWidget);
    });

    testWidgets('a long press on a card starts the same selection', (
      tester,
    ) async {
      _ignoreRenderOverflow();
      await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');

      await tester.longPress(find.text('Chitra Das'));
      await tester.pumpAndSettle();

      expect(find.text('Remove All'), findsOneWidget);
      expect(find.text('4 selected'), findsOneWidget);
    });

    testWidgets('a card\'s menu removes just that exemption', (tester) async {
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');

      await tester.tap(find.byType(PopupMenuButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove Exemption'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {
        'skip_employees': ['TCL002', 'TCL003', 'TCL004'],
      });
      await _settleToasts(tester);
    });

    testWidgets('adding offers only the employees not yet exempted', (
      tester,
    ) async {
      // The picker's option row is a hair too wide in the test font.
      _ignoreRenderOverflow();
      final repo = await _openDetails(tester);
      await _openTab(tester, 'Exempted Employees');
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Add Exempted Employees'));
      await tester.pumpAndSettle();

      expect(find.byType(SalaryAppraisalAddExemptModal), findsOneWidget);
      expect(repo.employeeQueries.last.companyId, 1);

      // Open the picker: TCL001 and TCL002 are exempted, TCL005 is not.
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryAppraisalAddExemptModal),
          matching: find.text('Search by name or ID…'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Eshita Roy'), findsOneWidget);
      // The one Amina left on screen is the card behind the sheet; the picker
      // does not offer her again.
      expect(find.text('Amina Rahman'), findsOneWidget);

      await tester.tap(find.text('Eshita Roy'));
      await tester.pumpAndSettle();
      // The panel stays open after a pick; tapping outside it closes it.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SalaryAppraisalAddExemptModal),
          matching: find.bySubtype<ElevatedButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {
        'skip_employees': ['TCL001', 'TCL002', 'TCL003', 'TCL004', 'TCL005'],
      });
      await _settleToasts(tester);
    });

    testWidgets('without update permission the exempted list is read-only', (
      tester,
    ) async {
      await _openDetails(tester, denied: {'update'});
      await _openTab(tester, 'Exempted Employees');

      expect(find.byType(ExpandableFab), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(PopupMenuButton), findsNothing);
      await tester.longPress(find.text('Chitra Das'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('delete asks first, then goes back to the list', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Delete Salary Appraisal Setting'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(repo.deleted, [5]);
      expect(find.byType(SalaryAppraisalSettingDetailsScreen), findsNothing);
      await _settleToasts(tester);
    });

    testWidgets('edit sends the schedule without touching the exemptions', (
      tester,
    ) async {
      final repo = await _openDetails(tester);
      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Salary Appraisal Setting'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Appraisal Policy (%)'), '8');
      await tester.tap(_formSubmit());
      await tester.pumpAndSettle();

      expect(repo.updated.single.data, {
        'policy': '8.00',
        'date': 1,
        'month': 7,
      });
      await _settleToasts(tester);
    });
  });
}
