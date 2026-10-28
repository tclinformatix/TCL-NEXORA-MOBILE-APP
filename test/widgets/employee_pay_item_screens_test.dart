import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/employee/employee_bulk_models.dart';
import 'package:nexora/models/employee/employee_pay_item_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_item_details_provider.dart';
import 'package:nexora/providers/employeeProviders/employee_pay_items_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/employeeRepositories/employee_bulk_repository.dart';
import 'package:nexora/repositories/employeeRepositories/employee_pay_item_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/employees/employee_benefits_screen.dart';
import 'package:nexora/screens/employees/employee_deductions_screen.dart';
import 'package:nexora/screens/employees/employee_pay_items_screen.dart'
    show EmployeePayItemListCard;
import 'package:nexora/screens/employees/utils/employee_pay_item_utils.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_app.dart';
import '../helpers/employee_fixtures.dart'
    show FakeEmployeeBulkRepository, bulkJob;
import '../helpers/employee_pay_item_fixtures.dart';
import '../helpers/my_advance_fixtures.dart' show FakeAuthProvider;

class _BenefitBulk extends FakeEmployeeBulkRepository
    implements EmployeeBenefitBulkRepository {}

class _DeductionBulk extends FakeEmployeeBulkRepository
    implements EmployeeDeductionBulkRepository {}

/// Everything the two features register, as fakes, and what the app was asked
/// to open.
class _Env {
  final benefits = FakeEmployeeBenefitRepository();
  final deductions = FakeEmployeeDeductionRepository();
  final benefitBulk = _BenefitBulk();
  final deductionBulk = _DeductionBulk();
  final List<RouteSettings> pushed = [];

  FakePayItemApi repo(EmployeePayItemKind kind) =>
      kind.isDeduction ? deductions : benefits;

  FakeEmployeeBulkRepository bulk(EmployeePayItemKind kind) =>
      kind.isDeduction ? deductionBulk : benefitBulk;
}

Widget _app(
  _Env env, {
  required Widget home,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: EmployeePermissions(denied: denied, deniedPairs: deniedPairs),
      ),
      Provider<EmployeeBenefitRepository>.value(value: env.benefits),
      Provider<EmployeeDeductionRepository>.value(value: env.deductions),
      Provider<EmployeeBenefitBulkRepository>.value(value: env.benefitBulk),
      Provider<EmployeeDeductionBulkRepository>.value(value: env.deductionBulk),
      ChangeNotifierProvider(
        create: (_) => EmployeeBenefitsProvider(repository: env.benefits),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeBenefitDetailsProvider(repository: env.benefits),
      ),
      ChangeNotifierProvider(
        create: (_) => EmployeeDeductionsProvider(repository: env.deductions),
      ),
      ChangeNotifierProvider(
        create: (_) =>
            EmployeeDeductionDetailsProvider(repository: env.deductions),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        onGenerateRoute: (settings) {
          env.pushed.add(settings);
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('details page')),
          );
        },
      ),
    ),
  );
}

Future<_Env> _open(
  WidgetTester tester,
  Widget home, {
  _Env? env,
  Set<String> denied = const {},
  Set<String> deniedPairs = const {},
}) async {
  sizeForEmployees(tester);
  final e = env ?? _Env();
  await tester.pumpWidget(
    _app(e, home: home, denied: denied, deniedPairs: deniedPairs),
  );
  await tester.pumpAndSettle();
  return e;
}

/// The details page is pushed over a blank page so that its back button and the
/// pop after a delete have somewhere to go.
Future<_Env> _openDetails(
  WidgetTester tester,
  Widget Function() screen, {
  _Env? env,
  Set<String> denied = const {},
}) async {
  sizeForEmployees(tester);
  final e = env ?? _Env();
  await tester.pumpWidget(_app(e, home: const SizedBox(), denied: denied));
  AppRoutes.navigatorKey.currentState!.push(
    MaterialPageRoute<void>(builder: (_) => screen()),
  );
  await tester.pumpAndSettle();
  return e;
}

/// A button by its label (the labels repeat in headers and tooltips).
Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.bySubtype<ButtonStyleButton>(),
);

/// A toast raised by a client-side check cannot be asserted after
/// `pumpAndSettle`: pump it in, look, then let it expire.
Future<void> _showToasts(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _Case {
  final EmployeePayItemKind kind;
  final Widget list;
  final Widget Function() details;
  final String title;
  final String singular;
  final String typeLabel;
  final String modelName;
  final String route;

  const _Case({
    required this.kind,
    required this.list,
    required this.details,
    required this.title,
    required this.singular,
    required this.typeLabel,
    required this.modelName,
    required this.route,
  });

  String get feature =>
      kind.isDeduction ? 'employee-deductions' : 'employee-allowances';
}

final _cases = [
  _Case(
    kind: EmployeePayItemKind.benefit,
    list: const EmployeeBenefitsScreen(),
    details: () => const EmployeeBenefitDetailsScreen(
      args: EmployeePayItemDetailsArgs(id: 5, companyId: 7),
    ),
    title: 'Employee Benefits',
    singular: 'Benefit',
    typeLabel: 'Benefit Type',
    modelName: 'Employee Benefit',
    route: AppRoutes.employeeBenefitDetails,
  ),
  _Case(
    kind: EmployeePayItemKind.deduction,
    list: const EmployeeDeductionsScreen(),
    details: () => const EmployeeDeductionDetailsScreen(
      args: EmployeePayItemDetailsArgs(id: 5, companyId: 7),
    ),
    title: 'Employee Deductions',
    singular: 'Deduction',
    typeLabel: 'Deduction Type',
    modelName: 'Employee Deduction',
    route: AppRoutes.employeeDeductionDetails,
  ),
];

void main() {
  for (final c in _cases) {
    group('${c.title} list', () {
      testWidgets('shows each record and the company', (tester) async {
        await _open(tester, c.list);

        expect(find.text(c.title), findsWidgets);
        expect(find.text('Tanvir Constructions'), findsOneWidget);
        expect(find.text('Carl Base'), findsOneWidget);
        expect(find.text('Bob Hourly'), findsOneWidget);
        expect(find.text('EMP-003'), findsOneWidget);
        expect(find.text('House Rent (HR)'), findsNWidgets(2));
        expect(find.text('Medical (MED)'), findsOneWidget);
        expect(find.text('Inactive'), findsOneWidget);
        expect(
          find.textContaining('৳5,000.00', findRichText: true),
          findsWidgets,
        );
      });

      testWidgets('a card shows what is particular to its kind', (
        tester,
      ) async {
        await _open(tester, c.list);

        if (c.kind.isDeduction) {
          // Bob's deduction has a cap; the category is a chip on every card.
          expect(
            find.textContaining('Max:', findRichText: true),
            findsOneWidget,
          );
          expect(find.text('Statutory'), findsWidgets);
          expect(find.textContaining('Tax:', findRichText: true), findsNothing);
        } else {
          expect(find.textContaining('Tax:', findRichText: true), findsWidgets);
          expect(find.textContaining('Max:', findRichText: true), findsNothing);
        }
      });

      testWidgets('a tap opens the details with the id and the company', (
        tester,
      ) async {
        final env = await _open(tester, c.list);

        await tester.tap(find.text('Bob Hourly'));
        await tester.pumpAndSettle();

        final opened = env.pushed.last;
        expect(opened.name, c.route);
        final args = opened.arguments as EmployeePayItemDetailsArgs;
        expect(args.id, 2);
        expect(args.companyId, 7);
      });

      testWidgets('the card menu has the record history', (tester) async {
        final env = await _open(tester, c.list);

        await tester.tap(
          find.descendant(
            of: find.byType(EmployeePayItemListCard).first,
            matching: find.byType(PopupMenuButton<dynamic>),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('View History'));
        await tester.pumpAndSettle();

        expect(env.repo(c.kind).historyRequests, ['3']);
        expect(find.text('${c.modelName} History'), findsOneWidget);
      });

      testWidgets('without view permission it says so', (tester) async {
        await _open(tester, c.list, denied: const {'view'});

        expect(find.byType(NoPermissionDialog), findsOneWidget);
        expect(find.text('Carl Base'), findsNothing);
      });

      testWidgets('an empty list offers to create the first one', (
        tester,
      ) async {
        final env = _Env();
        env.repo(c.kind).items = [];
        await _open(tester, c.list, env: env);

        expect(find.text('No ${c.title} Found'), findsOneWidget);
        expect(find.text('Create ${c.singular}'), findsOneWidget);
      });

      testWidgets('a failed list can be retried', (tester) async {
        final env = _Env();
        env.repo(c.kind).listError = payItemError('Company ID is required');
        await _open(tester, c.list, env: env);

        expect(find.text('Company ID is required'), findsOneWidget);

        env.repo(c.kind).listError = null;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('Carl Base'), findsOneWidget);
      });
    });

    group('${c.title} app bar', () {
      testWidgets('has Bulk Assign and the Bulk menu', (tester) async {
        await _open(tester, c.list);

        expect(find.byTooltip('Bulk Assign'), findsOneWidget);
        expect(find.byTooltip('Bulk'), findsOneWidget);

        await tester.tap(find.byTooltip('Bulk'));
        await tester.pumpAndSettle();

        expect(find.text('Bulk Upload'), findsOneWidget);
        expect(find.text('Upload History'), findsOneWidget);
      });

      testWidgets('Bulk Assign needs the create permission', (tester) async {
        await _open(tester, c.list, denied: const {'create'});

        expect(find.byTooltip('Bulk Assign'), findsNothing);
        expect(find.byTooltip('Bulk'), findsOneWidget);
      });

      testWidgets('the Bulk menu needs a bulk upload permission', (
        tester,
      ) async {
        await _open(
          tester,
          c.list,
          denied: const {
            'bulk_upload',
            'bulk-upload-excel',
            'bulk-upload-csv',
            'bulk-upload-json',
          },
        );

        expect(find.byTooltip('Bulk'), findsNothing);
        expect(find.byTooltip('Bulk Assign'), findsOneWidget);
      });

      testWidgets('a single format permission is enough', (tester) async {
        await _open(
          tester,
          c.list,
          denied: const {
            'bulk_upload',
            'bulk-upload-excel',
            'bulk-upload-json',
          },
        );

        expect(find.byTooltip('Bulk'), findsOneWidget);
      });
    });

    group('${c.title} bulk upload', () {
      Future<void> openUpload(
        WidgetTester tester,
        Widget list, {
        _Env? env,
        Set<String> denied = const {},
      }) async {
        await _open(tester, list, env: env, denied: denied);
        await tester.tap(find.byTooltip('Bulk'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bulk Upload'));
        await tester.pumpAndSettle();
      }

      testWidgets('opens its own sheet with a format chooser', (tester) async {
        final env = _Env();
        await openUpload(tester, c.list, env: env);

        expect(find.text('Bulk Upload ${c.title}'), findsOneWidget);
        expect(env.bulk(c.kind).optionRequests, [7]);
        expect(find.text('Excel'), findsOneWidget);
        expect(find.text('CSV'), findsOneWidget);
        expect(find.text('JSON'), findsOneWidget);
        expect(find.text('Download Excel Template'), findsOneWidget);
        // The other feature's repository was not touched.
        expect(
          env
              .bulk(
                c.kind.isDeduction
                    ? EmployeePayItemKind.benefit
                    : EmployeePayItemKind.deduction,
              )
              .optionRequests,
          isEmpty,
        );
      });

      testWidgets('the template follows the chosen format', (tester) async {
        final env = _Env();
        await openUpload(tester, c.list, env: env);

        await tester.tap(find.text('JSON'));
        await tester.pumpAndSettle();
        expect(find.text('Download JSON Template'), findsOneWidget);
        expect(find.textContaining('JSON (.json)'), findsOneWidget);

        await tester.tap(find.text('Download JSON Template'));
        await _showToasts(tester);

        expect(env.bulk(c.kind).templateFormats, [EmployeeBulkFormat.json]);
        await settleEmployeeToasts(tester);
      });

      testWidgets('only the permitted formats are offered', (tester) async {
        await openUpload(
          tester,
          c.list,
          denied: const {'bulk_upload', 'bulk-upload-excel'},
        );

        expect(find.text('Excel'), findsNothing);
        expect(find.text('CSV'), findsOneWidget);
        expect(find.text('JSON'), findsOneWidget);
        expect(find.text('Download CSV Template'), findsOneWidget);
      });

      testWidgets('a lone format has no chooser', (tester) async {
        await openUpload(
          tester,
          c.list,
          denied: const {
            'bulk_upload',
            'bulk-upload-excel',
            'bulk-upload-json',
          },
        );

        expect(find.text('File format'), findsNothing);
        expect(find.text('Download CSV Template'), findsOneWidget);
      });

      testWidgets('the history sheet is the feature\'s own', (tester) async {
        final env = _Env();
        env.bulk(c.kind).history = [
          bulkJob(id: 'a', status: 'COMPLETED', statusDisplay: 'Completed'),
        ];
        await _open(tester, c.list, env: env);

        await tester.tap(find.byTooltip('Bulk'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Upload History'));
        await tester.pumpAndSettle();

        expect(find.text('${c.modelName} Bulk Upload History'), findsOneWidget);
        expect(env.bulk(c.kind).historyRequests, isNotEmpty);
        expect(find.text('Completed'), findsOneWidget);
      });
    });

    group('${c.title} create', () {
      Future<void> openForm(WidgetTester tester, _Env env) async {
        await _open(tester, c.list, env: env);
        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Create ${c.singular}'));
        await tester.pumpAndSettle();
      }

      testWidgets('sends the employee, the type and the amount', (
        tester,
      ) async {
        final env = _Env();
        await openForm(tester, env);

        expect(find.text('Create ${c.modelName}'), findsOneWidget);
        await pickEmployee(tester, 'Select Employee', 'EMP-001 - Jane Doe');
        await pickEmployee(tester, 'Select ${c.typeLabel}', 'House Rent (HR)');
        await tester.enterText(employeeField('Amount (৳)'), '5000');
        await tester.tap(_button('Create ${c.singular}'));
        await tester.pumpAndSettle();

        final created = env.repo(c.kind).created.single;
        expect(created['employee'], 'EMP-001');
        expect(created[c.kind.typeKey], 3);
        expect(created['amount'], '5000.00');
        expect(created['is_active'], true);
        expect(created['effective_to'], isNull);
        expect(created['effective_from'], isA<String>());
        await settleEmployeeToasts(tester);
      });

      testWidgets('asks for what is missing before sending', (tester) async {
        final env = _Env();
        await openForm(tester, env);

        await tester.tap(_button('Create ${c.singular}'));
        await _showToasts(tester);
        expect(find.text('Please select an employee'), findsOneWidget);
        await settleEmployeeToasts(tester);

        await pickEmployee(tester, 'Select Employee', 'EMP-001 - Jane Doe');
        await tester.tap(_button('Create ${c.singular}'));
        await _showToasts(tester);
        expect(
          find.text('Please select a ${c.typeLabel.toLowerCase()}'),
          findsOneWidget,
        );
        await settleEmployeeToasts(tester);

        await pickEmployee(tester, 'Select ${c.typeLabel}', 'House Rent (HR)');
        await tester.enterText(employeeField('Amount (৳)'), '0');
        await tester.tap(_button('Create ${c.singular}'));
        await _showToasts(tester);
        expect(
          find.text('Please enter a valid positive amount'),
          findsOneWidget,
        );
        expect(env.repo(c.kind).created, isEmpty);
        await settleEmployeeToasts(tester);
      });

      testWidgets('the company is shown but cannot be changed', (tester) async {
        await openForm(tester, _Env());

        expect(find.text('Tanvir Constructions'), findsWidgets);
        expect(employeeField('Amount (৳)'), findsOneWidget);
      });
    });

    group('${c.title} bulk assign', () {
      Future<void> openSheet(WidgetTester tester, _Env env) async {
        await _open(tester, c.list, env: env);
        await tester.tap(find.byTooltip('Bulk Assign'));
        await tester.pumpAndSettle();
      }

      testWidgets('opens on batch mode with nothing to send yet', (
        tester,
      ) async {
        await openSheet(tester, _Env());

        expect(find.text('Bulk Assign ${c.title}'), findsOneWidget);
        expect(find.text('Batch Assign'), findsOneWidget);
        expect(find.text('Line Items'), findsOneWidget);
        expect(
          find.textContaining('Select Employees', findRichText: true),
          findsOneWidget,
        );
        final submit = tester.widget<ButtonStyleButton>(
          _button('Assign ${c.singular}s'),
        );
        expect(submit.onPressed, isNull);
      });

      testWidgets('line items are sent together in one call', (tester) async {
        final env = _Env();
        await openSheet(tester, env);

        await tester.tap(find.text('Line Items'));
        await tester.pumpAndSettle();
        expect(find.text('Row 1'), findsOneWidget);

        await pickEmployee(tester, 'Select Employee', 'EMP-001 - Jane Doe');
        await pickEmployee(tester, 'Select ${c.typeLabel}', 'House Rent (HR)');
        await tester.enterText(employeeField('Amount (৳)'), '2500');
        await tester.pumpAndSettle();
        expect(find.textContaining('Ready to assign 1'), findsOneWidget);

        await tester.tap(_button('Assign 1 ${c.singular}'));
        await tester.pumpAndSettle();

        final sent = env.repo(c.kind).bulkCreated.single;
        expect(sent, hasLength(1));
        expect(sent.single['employee'], 'EMP-001');
        expect(sent.single[c.kind.typeKey], 3);
        expect(sent.single['amount'], '2500.00');
        expect(sent.single['effective_from'], isA<String>());
        await settleEmployeeToasts(tester);
      });

      testWidgets('an incomplete row is named instead of being skipped', (
        tester,
      ) async {
        final env = _Env();
        await openSheet(tester, env);
        await tester.tap(find.text('Line Items'));
        await tester.pumpAndSettle();
        await pickEmployee(tester, 'Select Employee', 'EMP-001 - Jane Doe');
        // A type and an amount are still missing, so there is nothing ready.
        await tester.enterText(employeeField('Amount (৳)'), '10');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Another Row'));
        await tester.pumpAndSettle();

        expect(find.text('Row 2'), findsOneWidget);
        expect(env.repo(c.kind).bulkCreated, isEmpty);
      });

      testWidgets('a row can be removed, but the last one stays', (
        tester,
      ) async {
        await openSheet(tester, _Env());
        await tester.tap(find.text('Line Items'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Another Row'));
        await tester.pumpAndSettle();
        expect(find.text('Row 2'), findsOneWidget);

        await tester.tap(find.byTooltip('Remove row').last);
        await tester.pumpAndSettle();

        expect(find.text('Row 2'), findsNothing);
        final remove = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.delete_outline_rounded),
        );
        expect(remove.onPressed, isNull);
      });
    });

    group('${c.title} details', () {
      testWidgets('shows the record in cards', (tester) async {
        await _openDetails(tester, c.details);

        expect(find.text('${c.singular} Details'), findsOneWidget);
        expect(find.text('${c.modelName} Information'), findsOneWidget);
        expect(find.text('Employee Profile'), findsOneWidget);
        expect(find.text('${c.singular} Specifications'), findsOneWidget);
        expect(find.text('Validity & Timeline'), findsOneWidget);
        expect(find.text('Jane Doe'), findsWidgets);
        expect(find.text('Finance'), findsOneWidget);
        expect(find.text('Assigned Amount'), findsOneWidget);
        expect(find.text('Override Amount'), findsOneWidget);
        expect(find.text('Type Default'), findsOneWidget);
        expect(find.text('Present / Open-ended'), findsOneWidget);
      });

      testWidgets('a deduction shows its category and limit, a benefit its '
          'tax status', (tester) async {
        await _openDetails(tester, c.details);

        if (c.kind.isDeduction) {
          expect(find.text('Max Deduction Limit'), findsOneWidget);
          expect(find.text('Category'), findsOneWidget);
          expect(find.text('Statutory'), findsOneWidget);
          expect(find.text('Taxable Status'), findsNothing);
        } else {
          expect(find.text('Taxable Status'), findsOneWidget);
          expect(find.text('Taxable'), findsOneWidget);
          expect(find.text('Max Deduction Limit'), findsNothing);
        }
      });

      testWidgets('a record without an amount of its own says so', (
        tester,
      ) async {
        final env = _Env();
        env.repo(c.kind).detail = EmployeePayItemDetail.fromJson(
          payItemDetailJson(c.kind, id: 5, overrideAmount: '0.00'),
          c.kind,
        );
        await _openDetails(tester, c.details, env: env);

        expect(find.text('Not overridden'), findsOneWidget);
      });

      testWidgets('a percentage type shows its default as a rate', (
        tester,
      ) async {
        final env = _Env();
        env.repo(c.kind).detail = EmployeePayItemDetail.fromJson(
          payItemDetailJson(
            c.kind,
            id: 5,
            amount: '40.00',
            overrideAmount: '0.00',
            calculationType: 'PERCENTAGE',
          ),
          c.kind,
        );
        await _openDetails(tester, c.details, env: env);

        expect(find.text('40%'), findsOneWidget);
        expect(find.text('Percentage'), findsOneWidget);
      });

      testWidgets('without view permission it says so', (tester) async {
        await _openDetails(tester, c.details, denied: const {'view'});

        expect(find.byType(NoPermissionDialog), findsOneWidget);
      });

      testWidgets('edit sends only what can change', (tester) async {
        final env = await _openDetails(tester, c.details);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Edit ${c.singular}'));
        await tester.pumpAndSettle();

        expect(find.text('Edit ${c.modelName}'), findsOneWidget);
        // The employee and the type are fixed: shown, not offered.
        expect(find.text('Select Employee'), findsNothing);
        expect(find.text('Select ${c.typeLabel}'), findsNothing);
        await tester.enterText(employeeField('Amount (৳)'), '6000');
        await tester.tap(_button('Update ${c.singular}'));
        await tester.pumpAndSettle();

        final update = env.repo(c.kind).updated.single;
        expect(update.id, 5);
        expect(update.data.keys.toSet(), {
          'amount',
          'effective_from',
          'effective_to',
          'is_active',
          'remarks',
        });
        expect(update.data['amount'], '6000.00');
        expect(update.data['effective_from'], '2026-01-01');
        await settleEmployeeToasts(tester);
      });

      testWidgets('the amount is not sent over the deduction\'s cap', (
        tester,
      ) async {
        if (!c.kind.isDeduction) return;
        final env = await _openDetails(tester, c.details);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Edit ${c.singular}'));
        await tester.pumpAndSettle();
        await tester.enterText(employeeField('Amount (৳)'), '9500');
        await tester.tap(_button('Update ${c.singular}'));
        await _showToasts(tester);

        expect(
          find.textContaining('cannot exceed the maximum of ৳9,000.00'),
          findsOneWidget,
        );
        expect(env.repo(c.kind).updated, isEmpty);
        await settleEmployeeToasts(tester);
      });

      testWidgets('delete asks first and then leaves the page', (tester) async {
        final env = await _openDetails(tester, c.details);

        await expandEmployeeFab(tester);
        await tester.tap(find.byTooltip('Delete ${c.singular}'));
        await tester.pumpAndSettle();
        expect(find.text('Delete ${c.modelName}'), findsOneWidget);
        expect(env.repo(c.kind).deleted, isEmpty);

        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();

        expect(env.repo(c.kind).deleted, [5]);
        expect(find.text('${c.singular} Details'), findsNothing);
        await settleEmployeeToasts(tester);
      });

      testWidgets('without update and delete only the history is left', (
        tester,
      ) async {
        await _openDetails(
          tester,
          c.details,
          denied: const {'update', 'delete'},
        );

        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byTooltip('Audit History'), findsOneWidget);
      });
    });
  }

  group('both features', () {
    testWidgets('are separate lists over their own repositories', (
      tester,
    ) async {
      final env = _Env();
      env.benefits.items = [
        payItem(
          EmployeePayItemKind.benefit,
          id: 1,
          employeeName: 'Only Benefit',
        ),
      ];
      env.deductions.items = [
        payItem(
          EmployeePayItemKind.deduction,
          id: 1,
          employeeName: 'Only Deduction',
        ),
      ];

      await _open(tester, const EmployeeDeductionsScreen(), env: env);

      expect(find.text('Only Deduction'), findsOneWidget);
      expect(find.text('Only Benefit'), findsNothing);
      expect(env.benefits.listQueries, isEmpty);
    });

    testWidgets('the feature keys are the backend\'s', (tester) async {
      expect(employeeBenefitsConfig.feature, 'employee-allowances');
      expect(employeeDeductionsConfig.feature, 'employee-deductions');
    });
  });
}
