import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/app/app_shortcuts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_termination_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/employee_terminations_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignation_details_provider.dart';
import 'package:nexora/providers/offboardingProviders/my_resignations_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policies_provider.dart';
import 'package:nexora/providers/offboardingProviders/offboarding_policy_details_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/employee_termination_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/my_resignation_repository.dart';
import 'package:nexora/repositories/offboardingRepositories/offboarding_policy_repository_base.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import 'app_shell_fakes.dart';
import 'my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import 'offboarding_fixtures.dart';

/// Denies by action (like [FakePermissionsProvider]) and, to tell the five
/// offboarding features apart, by `feature|action`.
class OffboardingPermissions extends FakePermissionsProvider {
  final Set<String> deniedPairs;

  OffboardingPermissions({super.denied, this.deniedPairs = const {}});

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed:
            !denied.contains(request.action) &&
            !deniedPairs.contains('${request.feature}|${request.action}'),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

/// One fake repository per offboarding repository, and the routes the app was
/// asked to open (a list opens a record's page; the tests only need to know which).
class OffboardingFakes {
  final FakeMyResignationRepository my;
  final FakeEmployeeResignationRepository employee;
  final FakeResignationPolicyRepository resignationPolicy;
  final FakeTerminationPolicyRepository terminationPolicy;
  final FakeEmployeeTerminationRepository termination;
  final List<RouteSettings> pushed = [];

  OffboardingFakes({
    FakeMyResignationRepository? my,
    FakeEmployeeResignationRepository? employee,
    FakeResignationPolicyRepository? resignationPolicy,
    FakeTerminationPolicyRepository? terminationPolicy,
    FakeEmployeeTerminationRepository? termination,
  }) : my = my ?? FakeMyResignationRepository(),
       employee = employee ?? FakeEmployeeResignationRepository(),
       resignationPolicy =
           resignationPolicy ?? FakeResignationPolicyRepository(),
       terminationPolicy =
           terminationPolicy ?? FakeTerminationPolicyRepository(),
       termination = termination ?? FakeEmployeeTerminationRepository();
}

Widget offboardingApp(
  OffboardingFakes fakes, {
  required Widget home,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
  ThemeData? theme,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      fakeCommonPropertiesProvider(),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: OffboardingPermissions(denied: denied, deniedPairs: deniedPairs),
      ),
      Provider<MyResignationRepository>.value(value: fakes.my),
      Provider<EmployeeResignationRepository>.value(value: fakes.employee),
      Provider<ResignationPolicyRepository>.value(
        value: fakes.resignationPolicy,
      ),
      Provider<TerminationPolicyRepository>.value(
        value: fakes.terminationPolicy,
      ),
      Provider<EmployeeTerminationRepository>.value(value: fakes.termination),
      ChangeNotifierProvider(
        create: (_) => MyResignationsProvider(repository: fakes.my),
      ),
      ChangeNotifierProvider(
        create: (_) => MyResignationDetailsProvider(repository: fakes.my),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeResignationsProvider(repository: fakes.employee),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            EmployeeResignationDetailsProvider(repository: fakes.employee),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            ResignationPoliciesProvider(repository: fakes.resignationPolicy),
      ),
      ChangeNotifierProvider(
        create: (_) => ResignationPolicyDetailsProvider(
          repository: fakes.resignationPolicy,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            TerminationPoliciesProvider(repository: fakes.terminationPolicy),
      ),
      ChangeNotifierProvider(
        create: (_) => TerminationPolicyDetailsProvider(
          repository: fakes.terminationPolicy,
        ),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            EmployeeTerminationsProvider(repository: fakes.termination),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            EmployeeTerminationDetailsProvider(repository: fakes.termination),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        theme: theme,
        navigatorKey: AppRoutes.navigatorKey,
        builder: (context, child) => AppShortcuts(child: child!),
        home: home,
        onGenerateRoute: (settings) {
          fakes.pushed.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('opened')),
          );
        },
      ),
    ),
  );
}

/// A phone-width, very tall view, so a whole list or form is on screen at once (a
/// form is a lazy list: what is off screen is not built, and cannot be tapped).
void sizeForOffboarding(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps [home] and lets it load. [denied] / [deniedPairs] withhold permissions.
Future<OffboardingFakes> openOffboarding(
  WidgetTester tester,
  Widget home, {
  OffboardingFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForOffboarding(tester);
  final f = fakes ?? OffboardingFakes();
  await tester.pumpWidget(
    offboardingApp(f, home: home, denied: denied, deniedPairs: deniedPairs),
  );
  await tester.pumpAndSettle();
  return f;
}

/// A details page is pushed over a blank one so its back button, and the pop after
/// a delete, have somewhere to go.
Future<OffboardingFakes> openOffboardingDetails(
  WidgetTester tester,
  Widget details, {
  OffboardingFakes? fakes,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForOffboarding(tester);
  final f = fakes ?? OffboardingFakes();
  await tester.pumpWidget(
    offboardingApp(
      f,
      denied: denied,
      deniedPairs: deniedPairs,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => details)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return f;
}

/// The toast manager is global: let any toast a test raised expire.
Future<void> settleOffboardingToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Finder offboardingField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

/// Opens the dropdown showing [hint] and picks [option].
Future<void> pickOffboarding(
  WidgetTester tester,
  String hint,
  String option,
) async {
  // The sheet is on top of the page, whose own text may repeat the hint.
  await tester.tap(find.text(hint).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Finder offboardingDialogButton(String label) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

final offboardingMenuButtons = find.byWidgetPredicate(
  (w) => w is PopupMenuButton,
);

/// Opens the actions menu: the FAB is the widget's corner button, not its centre
/// (the widget spans the whole expanded menu).
Future<void> expandOffboardingFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the filter drawer through the tooltip the screen gives its filter icon.
Future<void> openOffboardingFilters(WidgetTester tester, String tooltip) async {
  await tester.tap(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
}
