import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/payroll/payroll_disbursement_settings_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/payrollProviders/attendance_pay_rule_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_disbursement_settings_provider.dart';
import 'package:nexora/providers/payrollProviders/payroll_settings_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/payrollRepositories/attendance_pay_rule_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/attendance_pay_rules_screen.dart';
import 'package:nexora/screens/payroll/modals/attendance_pay_rule_modals.dart';
import 'package:nexora/screens/payroll/modals/payroll_disbursement_modals.dart';
import 'package:nexora/screens/payroll/modals/payroll_settings_modals.dart';
import 'package:nexora/screens/payroll/payroll_settings_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/expandable_fab.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart'
    show FakeAuthProvider, FakePermissionsProvider;
import '../helpers/payroll_settings_fixtures.dart';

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

Widget _app({
  required Widget home,
  required List<SingleChildWidget> providers,
  Set<String> denied = const {},
  Map<String, WidgetBuilder> routes = const {},
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: FakePermissionsProvider(denied: denied),
      ),
      ...providers,
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        navigatorKey: AppRoutes.navigatorKey,
        home: home,
        routes: routes,
      ),
    ),
  );
}

/// A phone-width window, tall enough for a whole form. The test font is far
/// wider than the real one, so the two-button action row of a form sheet
/// overflows at 420px; nothing else is excused.
void _tallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// The rules list's FAB is an expandable one while history is permitted, so
/// the create action is behind it.
Future<void> _openCreateRule(WidgetTester tester) async {
  if (find.byType(ExpandableFab).evaluate().isNotEmpty) {
    await _expandFab(tester);
  }
  await tester.tap(find.byTooltip('Create Attendance Pay Rule'));
  await tester.pumpAndSettle();
}

/// The text field of the [CustomTextFormField] with this label.
Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(TextField),
);

Future<void> _expandFab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ExpandableFab),
      matching: find.byType(FloatingActionButton),
    ),
  );
  await tester.pumpAndSettle();
}

/// Picks [entry] from the dropdown showing [openedBy].
Future<void> _pickLoaded(
  WidgetTester tester, {
  required String openedBy,
  required String entry,
}) async {
  await tester.tap(find.text(openedBy).hitTestable().first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry).last);
  await tester.pumpAndSettle();
}

// ── Payroll settings screen ─────────────────────────────────────────────────

Future<
  ({
    FakePayrollSettingsRepository settings,
    FakePayrollDisbursementSettingsRepository disbursement,
  })
>
_openSettings(
  WidgetTester tester, {
  FakePayrollSettingsRepository? settings,
  FakePayrollDisbursementSettingsRepository? disbursement,
  Set<String> denied = const {},
}) async {
  _tallPhone(tester);
  final settingsRepo = settings ?? FakePayrollSettingsRepository();
  final disbursementRepo =
      disbursement ?? FakePayrollDisbursementSettingsRepository();

  await tester.pumpWidget(
    _app(
      denied: denied,
      providers: [
        ChangeNotifierProvider(
          create: (_) => PayrollSettingsProvider(repository: settingsRepo),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              PayrollDisbursementSettingsProvider(repository: disbursementRepo),
        ),
      ],
      routes: {
        AppRoutes.attendancePayRules: (context) => Scaffold(
          body: Text(
            'rules page for ${ModalRoute.of(context)?.settings.arguments}',
          ),
        ),
      },
      home: const PayrollSettingsScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return (settings: settingsRepo, disbursement: disbursementRepo);
}

void main() {
  group('Payroll settings screen', () {
    testWidgets('shows the cards and the two tiles', (tester) async {
      await _openSettings(tester);

      expect(find.text('Payroll Settings'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);

      // The tiles bracket the cards.
      expect(find.text('Attendance Pay Rules'), findsOneWidget);
      expect(find.text('Disbursement Defaults'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Attendance Pay Rules')).dy,
        lessThan(tester.getTopLeft(find.text('General & Pay Period')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Disbursement Defaults')).dy,
        greaterThan(tester.getTopLeft(find.text('Rules & Late Penalty')).dy),
      );

      expect(find.text('General & Pay Period'), findsOneWidget);
      expect(find.text('Monthly'), findsOneWidget);
      expect(find.text('BDT'), findsOneWidget);
      expect(find.text('Day 1 – Day 31'), findsOneWidget);
      expect(find.text('Day 5'), findsOneWidget);
      expect(find.text('Fixed 30 Days'), findsOneWidget);

      expect(find.text('Overtime Settings'), findsOneWidget);
      expect(find.text('8 hrs'), findsOneWidget);
      expect(find.text('1.5x rate'), findsOneWidget);

      expect(find.text('Tax & Statutory'), findsOneWidget);
      expect(find.text('Jul 01, 2026'), findsOneWidget);
      expect(find.text('Jun 30, 2027'), findsOneWidget);
      expect(find.text('450,000 BDT'), findsOneWidget);
      expect(find.text('3%'), findsOneWidget);

      expect(find.text('Rules & Late Penalty'), findsOneWidget);
      expect(find.text('1 day'), findsOneWidget);
      expect(find.text('3 days'), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
    });

    testWidgets('rows that do not apply are left out', (tester) async {
      await _openSettings(
        tester,
        settings: FakePayrollSettingsRepository(
          byCompany: {
            7: payrollSettings(
              overtime: false,
              autoTax: false,
              latePenalty: false,
            ),
          },
        ),
      );

      expect(find.text('Daily Hours'), findsNothing);
      expect(find.text('Multiplier'), findsNothing);
      expect(find.text('Fiscal Start'), findsNothing);
      expect(find.text('Tax Rate'), findsNothing);
      expect(find.text('Round Tax'), findsNothing);
      expect(find.text('Salary Deducted'), findsNothing);
      expect(find.text('Threshold'), findsNothing);
      // Tax is still calculated, just not automatically.
      expect(find.text('Statutory Deductions'), findsOneWidget);
    });

    testWidgets('a percentage exemption reads as a rate', (tester) async {
      await _openSettings(
        tester,
        settings: FakePayrollSettingsRepository(
          byCompany: {
            7: payrollSettings(
              exemptionType: 'PERCENTAGE',
              exemptionAmount: 10,
            ),
          },
        ),
      );

      expect(find.text('Exemption Rate'), findsOneWidget);
      expect(find.text('10%'), findsOneWidget);
    });

    testWidgets('an unconfigured company can still reach both tiles', (
      tester,
    ) async {
      await _openSettings(
        tester,
        settings: FakePayrollSettingsRepository(byCompany: {}),
      );

      expect(find.text('Initialize Payroll Settings'), findsOneWidget);
      expect(find.text('Configure Payroll Settings'), findsOneWidget);
      expect(find.text('Attendance Pay Rules'), findsOneWidget);
      expect(find.text('Disbursement Defaults'), findsOneWidget);
      expect(find.text('General & Pay Period'), findsNothing);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repos = await _openSettings(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.text('Attendance Pay Rules'), findsNothing);
      expect(repos.settings.settingsRequests, isEmpty);
    });

    testWidgets('a settings error offers a retry', (tester) async {
      final repos = await _openSettings(
        tester,
        settings: FakePayrollSettingsRepository()
          ..settingsError = apiError('Company ID is required'),
      );

      expect(find.text('Unable to Load Payroll Settings'), findsOneWidget);
      expect(find.text('Company ID is required'), findsOneWidget);

      repos.settings.settingsError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('General & Pay Period'), findsOneWidget);
    });

    testWidgets('the rules tile opens the list on this company', (
      tester,
    ) async {
      await _openSettings(tester);

      await tester.tap(find.text('Attendance Pay Rules'));
      await tester.pumpAndSettle();

      expect(find.text('rules page for 7'), findsOneWidget);
    });

    testWidgets('the disbursement tile opens the defaults in a sheet', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await tester.tap(find.text('Disbursement Defaults'));
      await tester.pumpAndSettle();

      expect(find.byType(PayrollDisbursementDefaultsSheet), findsOneWidget);
      expect(
        find.textContaining('Default Payment Method', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Bank Transfer'), findsOneWidget);
      // The saved bank account resolves to its name.
      expect(find.textContaining('City Bank'), findsOneWidget);
      expect(find.text('Save Defaults'), findsOneWidget);
      expect(repos.disbursement.saved, isEmpty);
    });

    testWidgets('create posts the defaults with the company', (tester) async {
      final repos = await _openSettings(
        tester,
        settings: FakePayrollSettingsRepository(byCompany: {}),
      );

      await tester.tap(find.text('Configure Payroll Settings').first);
      await tester.pumpAndSettle();
      expect(find.byType(PayrollSettingsFormModal), findsOneWidget);
      expect(find.text('Create Payroll Settings'), findsOneWidget);

      await tester.tap(find.text('Create Settings'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final body = repos.settings.created.single;
      expect(body['company'], 7);
      expect(body['payroll_frequency'], 'MONTHLY');
      expect(body['currency'], 'BDT');
      expect(body['pay_period_start_day'], 1);
      expect(body['pay_period_end_day'], 31);
      expect(body['default_payment_date'], 5);
      expect(body['standard_working_hours_per_day'], '8.00');
      expect(body['overtime_multiplier'], '1.50');
      expect(body['tax_calculation_enabled'], isTrue);
      expect(body['round_tax'], isTrue);
      expect(body['exemption_type'], 'FIXED');
      expect(body['exemption_amount'], 450000);
      expect(body['company_tax_percentage'], '100.00');
      expect(body['rebate_percentage'], '3.00');
      expect(body['fiscal_start'], matches(r'^\d{4}-07-01$'));
      expect(body['fiscal_end'], matches(r'^\d{4}-06-30$'));
      // The penalty is off, so its numbers are not sent.
      expect(body['allow_late_penalty'], isFalse);
      expect(body.containsKey('late_days_amount'), isFalse);

      // The screen shows what the server now holds.
      expect(find.text('General & Pay Period'), findsOneWidget);
    });

    testWidgets('edit sends the whole record under the same company', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Payroll Settings'), findsOneWidget);

      await tester.tap(find.text('Update Settings'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final update = repos.settings.updated.single;
      expect(update.id, '5');
      expect(update.data['company'], 7);
      expect(update.data['pay_period_end_day'], 31);
      expect(update.data['exemption_amount'], 450000);
      expect(update.data['allow_late_penalty'], isTrue);
      expect(update.data['late_days_amount'], '1.00');
      expect(update.data['late_days_threshold'], 3);
      expect(update.data['late_penalty_percentage'], '80.00');
    });

    testWidgets('a pay period that ends before it starts is refused here', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Pay Period Start Day'), '20');
      await tester.enterText(_field('Pay Period End Day'), '10');
      await tester.tap(find.text('Update Settings'));
      await _showToast(tester);

      expect(
        find.text('Pay period end day must be on or after the start day'),
        findsOneWidget,
      );
      expect(repos.settings.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('turning tax off leaves the tax details out of the body', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();

      await _openFormTab(tester, 'Tax');
      await tester.ensureVisible(find.text('Enable Tax Calculation'));
      await tester.tap(find.text('Enable Tax Calculation'));
      await tester.pumpAndSettle();
      expect(find.text('Fiscal Year Start'), findsNothing);

      await tester.ensureVisible(find.text('Update Settings'));
      await tester.tap(find.text('Update Settings'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final data = repos.settings.updated.single.data;
      expect(data['tax_calculation_enabled'], isFalse);
      // "Round tax" without "auto tax" is a 400, so it goes as false.
      expect(data['round_tax'], isFalse);
      expect(data.containsKey('fiscal_start'), isFalse);
      expect(data.containsKey('exemption_amount'), isFalse);
    });

    testWidgets('a percentage exemption of 100 or more is refused here', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();

      await _openFormTab(tester, 'Tax');
      await tester.ensureVisible(_labelled('Fiscal Year End'));
      await _pickLoaded(tester, openedBy: 'fixed', entry: 'percentage');
      await tester.enterText(_field('Exemption Rate (%)'), '100');
      await tester.ensureVisible(find.text('Update Settings'));
      await tester.tap(find.text('Update Settings'));
      await _showToast(tester);

      expect(
        find.text('A percentage exemption must be between 0 and 100'),
        findsOneWidget,
      );
      expect(repos.settings.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('the form is four tabs under a company field', (tester) async {
      await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();

      final tabs = find.byType(TabBar);
      for (final title in ['General', 'Overtime', 'Tax', 'Late Penalty']) {
        expect(
          find.descendant(of: tabs, matching: find.text(title)),
          findsOneWidget,
        );
      }
      // The company sits above the tab bar; only the General fields show.
      expect(
        tester.getTopLeft(_labelled('Pay Period Start Day')).dy,
        greaterThan(tester.getBottomLeft(tabs).dy),
      );
      expect(_tabIndex(tester), 0);

      await _openFormTab(tester, 'Overtime');
      expect(_tabIndex(tester), 1);
    });

    testWidgets('a mistake on another tab sends you to that tab', (
      tester,
    ) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Edit Settings'));
      await tester.pumpAndSettle();

      await _openFormTab(tester, 'Tax');
      await tester.enterText(_field('Company Tax Percentage (%)'), '0');
      await _openFormTab(tester, 'General');
      expect(_tabIndex(tester), 0);

      await tester.tap(find.text('Update Settings'));
      await _showToast(tester);

      expect(
        find.text('Company tax percentage must be above 0 and at most 100'),
        findsOneWidget,
      );
      expect(_tabIndex(tester), 2);
      expect(repos.settings.updated, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('reset asks first, then deletes the record', (tester) async {
      final repos = await _openSettings(tester);

      await _expandFab(tester);
      await tester.tap(find.byTooltip('Reset Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Payroll Settings'), findsOneWidget);
      expect(repos.settings.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repos.settings.deleted, ['5']);
      expect(find.text('Initialize Payroll Settings'), findsOneWidget);
    });

    testWidgets('without update the form and the edit action are absent', (
      tester,
    ) async {
      await _openSettings(tester, denied: const {'update', 'delete'});

      // History is still allowed, so the FAB is there — but not Edit / Reset.
      await _expandFab(tester);
      expect(find.byTooltip('Edit Settings'), findsNothing);
      expect(find.byTooltip('Reset Settings'), findsNothing);
      expect(find.byTooltip('Audit History'), findsOneWidget);
    });
  });

  group('Disbursement defaults sheet', () {
    Future<FakePayrollDisbursementSettingsRepository> open(
      WidgetTester tester, {
      FakePayrollDisbursementSettingsRepository? repository,
      Set<String> denied = const {},
    }) async {
      final repos = await _openSettings(
        tester,
        disbursement: repository,
        denied: denied,
      );
      await tester.tap(find.text('Disbursement Defaults'));
      await tester.pumpAndSettle();
      return repos.disbursement;
    }

    Finder saveButton() => _elevated('Save Defaults');

    testWidgets('save is off until something changes', (tester) async {
      await open(tester);

      expect(tester.widget<ElevatedButton>(saveButton()).onPressed, isNull);
    });

    testWidgets('saving a changed method updates by the row\'s id', (
      tester,
    ) async {
      final repo = await open(tester);

      await _pickLoaded(tester, openedBy: 'Bank Transfer', entry: 'Cash');
      expect(tester.widget<ElevatedButton>(saveButton()).onPressed, isNotNull);
      await tester.ensureVisible(saveButton());
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.saved.single.id, 3);
      final body = repo.saved.single.body;
      expect(body['company'], 7);
      expect(body['default_payment_method'], 'CASH');
      expect(body['default_erp_bank_account_id'], 'bank-1');
      expect(body['allow_method_override'], isTrue);
      expect(body['bank_advice_follows_approval'], isFalse);
      expect(body['bank_advice_ref_pattern'], '{company_short}/{serial:04d}');
      expect(body['default_advice_template'], isNull);
      // Saved, so the sheet closes.
      expect(find.byType(PayrollDisbursementDefaultsSheet), findsNothing);
    });

    testWidgets('holds bank advices to the approved bank and cash split', (
      tester,
    ) async {
      final repo = await open(tester);
      final follows = find.widgetWithText(
        SwitchListTile,
        'Bank advice covers only employees approved as bank',
      );
      expect(tester.widget<SwitchListTile>(follows).value, isFalse);

      await tester.ensureVisible(follows);
      await tester.tap(follows);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(follows).value, isTrue);
      await tester.ensureVisible(saveButton());
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.saved.single.body['bank_advice_follows_approval'], isTrue);
    });

    testWidgets('an unconfigured company says so, and saves as a create', (
      tester,
    ) async {
      final repo = await open(
        tester,
        repository: FakePayrollDisbursementSettingsRepository(
          settings: PayrollDisbursementSettingsModel.fromJson(
            disbursementSettingsJson(
              id: null,
              method: 'PER_EMPLOYEE',
              bankAccountId: '',
            ),
          ),
        ),
      );

      expect(find.textContaining('never been configured'), findsOneWidget);
      expect(find.text("Each employee's recorded method"), findsOneWidget);

      await _pickLoaded(
        tester,
        openedBy: "Each employee's recorded method",
        entry: 'Cheque',
      );
      await tester.ensureVisible(saveButton());
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.saved.single.id, isNull);
      expect(repo.saved.single.body['default_payment_method'], 'CHEQUE');
    });

    testWidgets('a refused bank account list says so and offers a retry', (
      tester,
    ) async {
      await open(
        tester,
        repository: FakePayrollDisbursementSettingsRepository()
          ..bankAccountsError = apiError('You do not have permission'),
      );

      expect(find.text('You do not have permission'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      // The saved account is still shown, not an empty field.
      expect(find.textContaining('Saved account'), findsOneWidget);
    });

    testWidgets('without create or update it is read-only', (tester) async {
      await open(tester, denied: const {'create', 'update'});

      expect(find.textContaining('view these defaults'), findsOneWidget);
      expect(saveButton(), findsNothing);
      expect(find.text('Close'), findsOneWidget);
    });
  });

  // ── Attendance pay rules screen ───────────────────────────────────────────

  group('Attendance pay rules screen', () {
    Future<FakeAttendancePayRuleRepository> openRules(
      WidgetTester tester, {
      FakeAttendancePayRuleRepository? repository,
      Set<String> denied = const {},
      int? initialCompanyId,
    }) async {
      _tallPhone(tester);
      final repo = repository ?? FakeAttendancePayRuleRepository();
      await tester.pumpWidget(
        _app(
          denied: denied,
          providers: [
            Provider<AttendancePayRuleRepository>.value(value: repo),
            ChangeNotifierProvider(
              create: (_) => AttendancePayRuleProvider(repository: repo),
            ),
          ],
          home: AttendancePayRulesScreen(initialCompanyId: initialCompanyId),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('lists the company\'s rules as cards', (tester) async {
      await openRules(tester);

      expect(find.text('Attendance Pay Rules'), findsOneWidget);
      expect(find.text('Tanvir Constructions'), findsOneWidget);
      expect(find.byType(AttendancePayRuleListCard), findsNWidgets(3));
      expect(find.text('Half Day'), findsOneWidget);
      expect(find.text('Late'), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.text('Ashulia Plant (all departments)'), findsOneWidget);
      expect(
        find.textContaining('Each day of half day is paid at 50.00%'),
        findsOneWidget,
      );
      expect(find.text('Paid: 50%', findRichText: true), findsOneWidget);
      expect(find.text('Paid: 0%', findRichText: true), findsOneWidget);
      expect(find.text('Active'), findsNWidgets(2));
      expect(find.text('Inactive'), findsOneWidget);
      // Threshold rules show their penalty instead of a paid percentage.
      expect(
        find.text('Penalty: every 3 days · 1 day × 80%', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('a card leads with its scope, then what the rule does', (
      tester,
    ) async {
      await openRules(tester);

      final card = find.byType(AttendancePayRuleListCard).first;
      // The scope is the outlined chip; the summary and then the status chip
      // follow it, above the panel of the numbers.
      final chip = find.descendant(
        of: card,
        matching: find.text('Company-wide'),
      );
      final summary = find.descendant(
        of: card,
        matching: find.textContaining('Each day of half day is paid at'),
      );
      final status = find.descendant(
        of: card,
        matching: find.textContaining('Attendance Status:', findRichText: true),
      );
      final panel = find.descendant(
        of: card,
        matching: find.text('Rule Type: Per Occurrence', findRichText: true),
      );
      expect(chip, findsOneWidget);
      expect(
        tester.getTopLeft(chip).dy,
        lessThan(tester.getTopLeft(summary).dy),
      );
      expect(
        tester.getTopLeft(summary).dy,
        lessThan(tester.getTopLeft(status).dy),
      );
      expect(
        tester.getTopLeft(status).dy,
        lessThan(tester.getTopLeft(panel).dy),
      );
      // The status chip is the half-day label, no longer in the header.
      expect(
        find.descendant(of: card, matching: find.text('Half Day')),
        findsOneWidget,
      );
    });

    testWidgets('opens on the company the settings screen was on', (
      tester,
    ) async {
      final repo = await openRules(tester, initialCompanyId: 8);

      expect(find.text('Tanvir Textiles'), findsOneWidget);
      expect(repo.ruleQueries.single['company_id'], 8);
    });

    testWidgets('says so when there are no rules', (tester) async {
      await openRules(
        tester,
        repository: FakeAttendancePayRuleRepository(rules: []),
      );

      expect(find.text('No Attendance Pay Rules'), findsOneWidget);
      expect(find.text('Create Attendance Pay Rule'), findsWidgets);
    });

    testWidgets('without view permission nothing is asked for', (tester) async {
      final repo = await openRules(tester, denied: const {'view'});

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(find.byType(AttendancePayRuleListCard), findsNothing);
      expect(repo.ruleQueries, isEmpty);
    });

    testWidgets('the info button opens what the web prints as a banner', (
      tester,
    ) async {
      await openRules(tester);
      // Not on the page itself.
      expect(find.textContaining('narrowest wins'), findsNothing);

      await tester.tap(find.byTooltip('About attendance pay rules'));
      await tester.pumpAndSettle();

      expect(find.byType(AttendancePayRulesInfoSheet), findsOneWidget);
      expect(
        find.textContaining('what a day of each attendance status'),
        findsOneWidget,
      );
      expect(find.textContaining('narrowest wins'), findsOneWidget);
      expect(
        find.textContaining('Location + department', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Company-wide — the fallback', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card opens what the row carries', (tester) async {
      await openRules(tester);

      await tester.tap(find.text('Ashulia Plant (all departments)'));
      await tester.pumpAndSettle();

      expect(find.byType(AttendancePayRuleDetailsModal), findsOneWidget);
      expect(find.text('Attendance Pay Rule'), findsOneWidget);
      // The details are InfoRows: a label and its value.
      expect(find.text('Applies To'), findsOneWidget);
      expect(find.text('Attendance Status'), findsWidgets);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Effective From'), findsOneWidget);
      expect(find.text('Jul 01, 2026'), findsOneWidget);
      expect(find.text('Effective To'), findsOneWidget);
      expect(find.text('Open-ended'), findsOneWidget);
      expect(find.text('Oct 01, 2026  09:30 AM'), findsOneWidget);
      // The scope is the card's chip, and the sheet's row.
      expect(find.text('Ashulia Plant (all departments)'), findsNWidgets(2));
    });

    testWidgets('searching asks the server', (tester) async {
      final repo = await openRules(tester);

      await tester.enterText(find.byType(TextField).first, 'half');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();

      expect(repo.ruleQueries.last['search'], 'half');
    });

    testWidgets('create posts the rule for the company', (tester) async {
      final repo = await openRules(tester);

      await _openCreateRule(tester);
      expect(find.byType(AttendancePayRuleFormModal), findsOneWidget);

      await _pickLoaded(
        tester,
        openedBy: 'Select attendance status',
        entry: 'Present',
      );
      await tester.enterText(_field('Paid Percentage (%)'), '75');
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is CustomTextFormField && w.label == 'Effective From',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create Rule'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final body = repo.created.single;
      expect(body['company'], 7);
      expect(body['status'], 'present');
      expect(body['mode'], 'PER_OCCURRENCE');
      expect(body['pay_percentage'], '75.00');
      expect(body['location'], isNull);
      expect(body['department'], isNull);
      expect(body['effective_from'], matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(body['effective_to'], isNull);
      expect(body['is_active'], isTrue);
      // The list refreshed with what the server now holds.
      expect(find.byType(AttendancePayRuleListCard), findsNWidgets(4));
    });

    testWidgets('a rule without a status or a date is refused here', (
      tester,
    ) async {
      final repo = await openRules(tester);

      await _openCreateRule(tester);

      await tester.tap(find.text('Create Rule'));
      await _showToast(tester);
      expect(find.text('Please select an attendance status'), findsOneWidget);
      await _settleToasts(tester);

      await _pickLoaded(
        tester,
        openedBy: 'Select attendance status',
        entry: 'Present',
      );
      await tester.tap(find.text('Create Rule'));
      await _showToast(tester);
      expect(
        find.text('Please select the effective from date'),
        findsOneWidget,
      );
      expect(repo.created, isEmpty);
      await _settleToasts(tester);
    });

    testWidgets('a threshold rule asks for its three numbers', (tester) async {
      await openRules(tester);

      await _openCreateRule(tester);
      expect(_labelled('Paid Percentage (%)'), findsOneWidget);
      expect(_labelled('Penalty Days'), findsNothing);

      await _pickLoaded(tester, openedBy: 'Per Occurrence', entry: 'Threshold');

      expect(_labelled('Paid Percentage (%)'), findsNothing);
      expect(_labelled('Every N Days'), findsOneWidget);
      expect(_labelled('Penalty Days'), findsOneWidget);
      expect(_labelled('Penalty Percentage (%)'), findsOneWidget);
    });

    testWidgets('pricing unrecorded days below full pay is warned about', (
      tester,
    ) async {
      await openRules(tester);

      await _openCreateRule(tester);
      await _pickLoaded(
        tester,
        openedBy: 'Select attendance status',
        entry: 'Unrecorded (No Attendance Record)',
      );
      expect(find.textContaining('no attendance record at'), findsNothing);

      await tester.enterText(_field('Paid Percentage (%)'), '50');
      await tester.pumpAndSettle();

      expect(find.textContaining('no attendance record at'), findsOneWidget);
    });

    testWidgets('the form reads the numbers back in plain English', (
      tester,
    ) async {
      await openRules(tester);

      await _openCreateRule(tester);
      await _pickLoaded(
        tester,
        openedBy: 'Select attendance status',
        entry: 'Half Day',
      );
      await tester.enterText(_field('Paid Percentage (%)'), '50');
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Each day of half day is paid at 50% of the daily wage (50% deducted).',
        ),
        findsOneWidget,
      );
    });

    testWidgets('editing the company-wide late rule says it is mirrored', (
      tester,
    ) async {
      await openRules(tester);

      // The second card is the company-wide late rule.
      await tester.tap(
        find.descendant(
          of: find.byType(AttendancePayRuleListCard).at(1),
          matching: find.byType(PopupMenuButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Attendance Pay Rule'), findsOneWidget);
      expect(find.textContaining('kept in step with'), findsOneWidget);
      // A threshold rule, so its three numbers are on the form.
      expect(_labelled('Every N Days'), findsOneWidget);
      expect(_labelled('Paid Percentage (%)'), findsNothing);
    });

    testWidgets('edit patches the rule by id', (tester) async {
      final repo = await openRules(tester);

      // The first card is the company-wide half-day rule.
      await tester.tap(
        find.descendant(
          of: find.byType(AttendancePayRuleListCard).first,
          matching: find.byType(PopupMenuButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      await tester.enterText(_field('Paid Percentage (%)'), '60');
      await tester.tap(find.text('Update Rule'));
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      final update = repo.updated.single;
      expect(update.id, '1');
      expect(update.data['pay_percentage'], '60.00');
      expect(update.data['status'], 'half_day');
      expect(update.data.containsKey('company'), isFalse);
    });

    testWidgets('delete asks first and says what a company-wide delete does', (
      tester,
    ) async {
      final repo = await openRules(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(AttendancePayRuleListCard).first,
          matching: find.byType(PopupMenuButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Attendance Pay Rule'), findsOneWidget);
      expect(find.textContaining('paid in full'), findsOneWidget);
      expect(repo.deleted, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      await _settleToasts(tester);

      expect(repo.deleted, ['1']);
      expect(find.byType(AttendancePayRuleListCard), findsNWidgets(2));
    });

    testWidgets('without update / delete / history there is no menu', (
      tester,
    ) async {
      await openRules(
        tester,
        denied: const {'update', 'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.byType(AttendancePayRuleListCard), findsNWidgets(3));
      expect(find.byType(PopupMenuButton), findsNothing);
    });

    testWidgets('without create there is no create action', (tester) async {
      await openRules(tester, denied: const {'create', 'audit-view-model'});

      expect(find.byTooltip('Create Attendance Pay Rule'), findsNothing);
    });

    testWidgets('preview: both pickers are needed before it runs', (
      tester,
    ) async {
      final repo = await openRules(tester);

      await tester.tap(find.byTooltip('Preview deductions'));
      await tester.pumpAndSettle();
      expect(find.text('Preview Attendance Deductions'), findsOneWidget);
      expect(find.textContaining('Nothing is saved'), findsOneWidget);

      Finder run() => _elevated('Run Preview');
      expect(tester.widget<ElevatedButton>(run()).onPressed, isNull);

      await _pickLoaded(
        tester,
        openedBy: 'Search employee',
        entry: 'Ahsanul Amin Shanto (TCL10125)',
      );
      expect(tester.widget<ElevatedButton>(run()).onPressed, isNull);
      await _pickLoaded(
        tester,
        openedBy: 'Search pay period',
        entry: 'October 2026',
      );
      expect(tester.widget<ElevatedButton>(run()).onPressed, isNotNull);

      await tester.tap(run());
      await tester.pumpAndSettle();

      expect(repo.previews.single, (employeeId: 'TCL10125', payPeriodId: 21));
      expect(find.text('Daily Wage'), findsOneWidget);
      expect(find.text('1,666.67'), findsWidgets);
      expect(find.text('Rules Resolved Against'), findsOneWidget);
      expect(find.text('Ashulia Plant'), findsWidgets);
      expect(find.text('Total Deduction'), findsOneWidget);
      expect(find.text('Half Day: 2'), findsOneWidget);
      expect(find.text('Half Day Deduction'), findsOneWidget);
      expect(find.text('2 half day(s) at 50% pay.'), findsOneWidget);
    });

    testWidgets('preview: a refusal shows the backend\'s reason', (
      tester,
    ) async {
      await openRules(
        tester,
        repository: FakeAttendancePayRuleRepository()
          ..previewError = apiError(
            'This employee has no salary structure covering that pay period.',
          ),
      );

      await tester.tap(find.byTooltip('Preview deductions'));
      await tester.pumpAndSettle();
      await _pickLoaded(
        tester,
        openedBy: 'Search employee',
        entry: 'Ahsanul Amin Shanto (TCL10125)',
      );
      await _pickLoaded(
        tester,
        openedBy: 'Search pay period',
        entry: 'October 2026',
      );
      await tester.tap(find.text('Run Preview'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'This employee has no salary structure covering that pay period.',
        ),
        findsOneWidget,
      );
    });
  });
}

/// The `ElevatedButton.icon` labelled [label] (`byType` would miss its private
/// subclass).
Finder _elevated(String label) => find.ancestor(
  of: find.text(label),
  matching: find.bySubtype<ElevatedButton>(),
);

/// The [CustomTextFormField] with this label (its label is rich text, which
/// `find.text` does not see).
Finder _labelled(String label) =>
    find.byWidgetPredicate((w) => w is CustomTextFormField && w.label == label);

/// Opens a tab of the settings form (its sections are tabs under the company
/// field).
Future<void> _openFormTab(WidgetTester tester, String title) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(title),
  );
  // The bar scrolls: a tab can be out of view once another is selected.
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The index of the tab the settings form is showing.
int _tabIndex(WidgetTester tester) =>
    tester.widget<TabBar>(find.byType(TabBar)).controller!.index;
