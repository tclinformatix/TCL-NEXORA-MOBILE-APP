import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/modals/accounting/accounting_config_currency_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_period_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fiscal_year_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_form_modal.dart';
import 'package:nexora/modals/accounting/accounting_configuration_fxrate_form_modal.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_model.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fiscal_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_fxrate_model.dart';
import 'package:nexora/models/accounting/configuration/currency_model.dart';
import 'package:nexora/providers/accounting/accounting_configuration_provider.dart';
import 'package:nexora/repositories/accountingRepositories/acounting_configuration_repository.dart';
import 'package:nexora/theme/app_theme.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

final _usd = CurrencyModel(
  id: 1,
  companyUuid: 'c-1',
  code: 'USD',
  name: 'US Dollar',
  symbol: r'$',
  precision: 2,
);
final _bdt = CurrencyModel(
  id: 2,
  companyUuid: 'c-1',
  code: 'BDT',
  name: 'Taka',
  symbol: '৳',
  precision: 2,
);

final _fy2026 = FiscalYearModel(
  id: 'fy-26',
  companyId: 'c-1',
  companyName: 'Acme',
  startDate: DateTime(2026, 1, 1),
  endDate: DateTime(2026, 12, 31),
  isActive: true,
  isClosed: false,
  fiscalPeriods: const [],
);

/// Records the saves the modals ask for; a queued [failWith] fails the next one.
class _Repo extends Fake implements AcountingConfigurationRepository {
  final saves = <String, Map<String, Object?>>{};
  Object? failWith;

  Never _fail() {
    final e = failWith!;
    failWith = null;
    throw e;
  }

  @override
  Future<List<FiscalYearModel>> fetchFiscalYears({
    required String companyUuid,
  }) async => [_fy2026];

  @override
  Future<List<FiscalPeriodModel>> fetchFiscalPeriods({
    required String companyUuid,
  }) async => const [];

  @override
  Future<FiscalYearModel> createFiscalYear({
    required String companyUuid,
    required DateTime startDate,
    required DateTime endDate,
    required bool isActive,
    required bool isClosed,
  }) async {
    if (failWith != null) _fail();
    saves['createFiscalYear'] = {
      'company': companyUuid,
      'start': startDate,
      'end': endDate,
      'active': isActive,
      'closed': isClosed,
    };
    return _fy2026;
  }

  @override
  Future<FiscalYearModel> updateFiscalYear({
    required String fiscalYearId,
    DateTime? startDate,
    DateTime? endDate,
    bool? isActive,
    bool? isClosed,
  }) async {
    if (failWith != null) _fail();
    saves['updateFiscalYear'] = {
      'id': fiscalYearId,
      'start': startDate,
      'end': endDate,
      'active': isActive,
      'closed': isClosed,
    };
    return _fy2026;
  }

  @override
  Future<FiscalPeriodModel> createFiscalPeriod({
    required String companyUuid,
    required String fiscalYearUuid,
    required DateTime startDate,
    required DateTime endDate,
    required String name,
    required FiscalPeriodStatus status,
  }) async {
    if (failWith != null) _fail();
    saves['createFiscalPeriod'] = {
      'company': companyUuid,
      'fy': fiscalYearUuid,
      'start': startDate,
      'end': endDate,
      'name': name,
      'status': status,
    };
    return FiscalPeriodModel(
      id: 'p-1',
      fiscalYearId: fiscalYearUuid,
      name: name,
      startDate: startDate,
      endDate: endDate,
      status: status,
    );
  }

  @override
  Future<FiscalPeriodModel> updateFiscalPeriod({
    required String fiscalPeriodUuid,
    required String fiscalYearUuid,
    DateTime? startDate,
    DateTime? endDate,
    String? name,
    FiscalPeriodStatus? status,
  }) async {
    if (failWith != null) _fail();
    saves['updateFiscalPeriod'] = {
      'id': fiscalPeriodUuid,
      'name': name,
      'status': status,
    };
    return FiscalPeriodModel(
      id: fiscalPeriodUuid,
      fiscalYearId: fiscalYearUuid,
      name: name ?? '',
      startDate: startDate ?? DateTime(2026),
      endDate: endDate ?? DateTime(2026),
      status: status ?? FiscalPeriodStatus.open,
    );
  }
}

class _Launch {
  Object? result;
  bool closed = false;
}

void main() {
  late _Repo repo;
  late AccountingConfigurationProvider provider;

  setUp(() {
    repo = _Repo();
    provider = AccountingConfigurationProvider(repository: repo);
  });

  /// Opens [modal] as a page over a launcher and returns what it pops.
  Future<_Launch> open(WidgetTester tester, Widget modal) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final launch = _Launch();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: ToastificationWrapper(
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async {
                      launch.result = await Navigator.push<Object?>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => Scaffold(body: modal),
                        ),
                      );
                      launch.closed = true;
                    },
                    child: const Text('launch'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('launch'));
    await tester.pumpAndSettle();
    return launch;
  }

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (w) =>
          w.runtimeType.toString() == 'CustomTextFormField' &&
          (w as dynamic).label == label,
    ),
    matching: find.byType(TextField),
  );

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  /// Taps without settling, so a toast is still on screen afterwards.
  Future<void> tapNoSettle(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    for (final ms in [0, 16, 300]) {
      await tester.pump(Duration(milliseconds: ms));
    }
  }

  Future<void> toggle(WidgetTester tester, String title) async {
    final box = find
        .ancestor(of: find.text(title), matching: find.byType(Row))
        .first;
    await tester.tap(find.descendant(of: box, matching: find.byType(Checkbox)));
    await tester.pumpAndSettle();
  }

  /// Lets toasts finish so no timer outlives the test.
  Future<void> drainToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  }

  group('currency form', () {
    testWidgets('create needs every field, then returns the currency', (
      tester,
    ) async {
      provider = AccountingConfigurationProvider(repository: repo);
      final launch = await open(
        tester,
        const AccountingConfigCurrencyFormModal(
          mode: AccountingConfigurationCurrencyFormMode.create,
        ),
      );
      expect(find.text('Add Currency'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Precision')).controller!.text,
        '2',
      );

      await tapText(tester, 'Create Currency');
      expect(find.text('This field is required'), findsNWidgets(3));
      expect(launch.closed, isFalse);

      await tester.enterText(field('Currency Code'), 'EUR');
      await tester.enterText(field('Currency Symbol'), '€');
      await tester.enterText(field('Currency Name'), 'Euro');
      await tester.enterText(field('Precision'), '3');
      await tapText(tester, 'Create Currency');

      final c = launch.result as CurrencyModel;
      expect(
        [c.id, c.code, c.symbol, c.name, c.precision],
        [-1, 'EUR', '€', 'Euro', 3],
      );
    });

    testWidgets('edit keeps the code fixed and the id', (tester) async {
      final launch = await open(
        tester,
        AccountingConfigCurrencyFormModal(
          mode: AccountingConfigurationCurrencyFormMode.edit,
          initialCurrency: _usd,
        ),
      );
      expect(find.text('Edit Currency'), findsOneWidget);
      expect(
        find.text('Currency code cannot be changed after creation'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(field('Currency Code')).readOnly, isTrue);

      await tester.enterText(field('Currency Name'), 'Dollar');
      await tapText(tester, 'Update Currency');
      final c = launch.result as CurrencyModel;
      expect(
        [c.id, c.code, c.name, c.companyUuid],
        [1, 'USD', 'Dollar', 'c-1'],
      );
    });

    testWidgets('view has no submit, and close returns nothing', (
      tester,
    ) async {
      final launch = await open(
        tester,
        AccountingConfigCurrencyFormModal(
          mode: AccountingConfigurationCurrencyFormMode.view,
          initialCurrency: _usd,
        ),
      );
      expect(find.text('Currency Details'), findsOneWidget);
      expect(find.text('Update Currency'), findsNothing);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(launch.closed, isTrue);
      expect(launch.result, isNull);
    });
  });

  group('FX rate form', () {
    testWidgets('create picks both currencies and a positive rate', (
      tester,
    ) async {
      final launch = await open(
        tester,
        AccountingConfigurationFxRateFormModal(
          mode: AccountingConfigurationFxRateFormMode.create,
          currencies: [_usd, _bdt],
          companyUuid: 'c-1',
        ),
      );
      expect(find.text('Add FX Rate'), findsOneWidget);

      // Not a number: refused by the form, and the page does not crash.
      await tester.enterText(field('Exchange Rate'), 'abc');
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tapText(tester, 'Create FX Rate');
      expect(find.text('Enter a rate above zero'), findsOneWidget);

      // A rate but no currencies: refused with a message, not a crash.
      await tester.enterText(field('Exchange Rate'), '121.5');
      await tapNoSettle(tester, 'Create FX Rate');
      expect(tester.takeException(), isNull);
      expect(launch.closed, isFalse);
      expect(find.text('Select both currencies'), findsOneWidget);
      await drainToasts(tester);

      await tester.tap(find.text('Select currency').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'USD - US Dollar');
      await tester.tap(find.text('Select currency').last);
      await tester.pumpAndSettle();
      await tapText(tester, 'BDT - Taka');

      // Both chosen and a rate: the breakdown appears.
      expect(find.textContaining('121.5', findRichText: true), findsWidgets);

      await tapText(tester, 'Create FX Rate');
      final r = launch.result as FxRateModel;
      expect(
        [
          r.fromCurrencyId,
          r.toCurrencyId,
          r.fromCurrencyCode,
          r.toCurrencyCode,
          r.rate,
          r.companyUuid,
        ],
        [1, 2, 'USD', 'BDT', '121.5', 'c-1'],
      );
    });

    testWidgets('edit shows the fixed currencies and changes only the rate', (
      tester,
    ) async {
      final launch = await open(
        tester,
        AccountingConfigurationFxRateFormModal(
          mode: AccountingConfigurationFxRateFormMode.edit,
          currencies: [_usd, _bdt],
          companyUuid: 'c-1',
          initialFxRate: FxRateModel(
            id: 'fx-1',
            fromCurrencyId: 1,
            toCurrencyId: 2,
            fromCurrencyCode: 'USD',
            toCurrencyCode: 'BDT',
            rate: '120',
            date: DateTime(2026, 1, 1),
            companyUuid: 'c-1',
          ),
        ),
      );
      expect(find.text('Edit FX Rate'), findsOneWidget);
      expect(
        find.text('Currencies cannot be changed after creation'),
        findsNWidgets(2),
      );

      await tester.enterText(field('Exchange Rate'), '122');
      await tapText(tester, 'Update FX Rate');
      final r = launch.result as FxRateModel;
      expect([r.id, r.rate, r.fromCurrencyCode], ['fx-1', '122', 'USD']);
    });
  });

  group('fiscal year form', () {
    testWidgets('create needs both dates, then saves and closes', (
      tester,
    ) async {
      final launch = await open(
        tester,
        const AccountingConfigurationFiscalYearFormModal(
          mode: AccountingConfigurationFiscalYearFormMode.create,
          companyUuid: 'c-1',
        ),
      );
      await tapText(tester, 'Create Fiscal Year');
      expect(find.text('This field is required'), findsNWidgets(2));
      expect(repo.saves, isEmpty);

      await tester.tap(field('Start Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(field('End Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 days', findRichText: true), findsWidgets);

      await toggle(tester, 'Active Fiscal Year');
      expect(
        find.text('Active fiscal years cannot be closed.'),
        findsOneWidget,
      );

      await tapText(tester, 'Create Fiscal Year');
      await drainToasts(tester);
      expect(repo.saves['createFiscalYear']!['active'], isTrue);
      expect(repo.saves['createFiscalYear']!['closed'], isFalse);
      expect(repo.saves['createFiscalYear']!['company'], 'c-1');
      expect(launch.closed, isTrue);
    });

    testWidgets('a server field error stays on the form under its field', (
      tester,
    ) async {
      final launch = await open(
        tester,
        AccountingConfigurationFiscalYearFormModal(
          mode: AccountingConfigurationFiscalYearFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalYear: _fy2026,
        ),
      );
      expect(find.text('Edit Fiscal Year'), findsOneWidget);

      repo.failWith = ApiException(
        statusCode: 400,
        message: 'start_date: Overlaps FY 2025 | end_date: Too long',
      );
      await toggle(tester, 'Active Fiscal Year'); // was active → now inactive
      await tapText(tester, 'Update Fiscal Year');
      await drainToasts(tester);

      expect(launch.closed, isFalse);
      expect(find.text('Overlaps FY 2025'), findsOneWidget);
      expect(find.text('Too long'), findsOneWidget);

      // The second try sends only what changed.
      await tapText(tester, 'Update Fiscal Year');
      await drainToasts(tester);
      expect(repo.saves['updateFiscalYear'], {
        'id': 'fy-26',
        'start': null,
        'end': null,
        'active': false,
        'closed': null,
      });
      expect(launch.closed, isTrue);
    });

    testWidgets('a uniqueness refusal is shown on the active switch', (
      tester,
    ) async {
      await open(
        tester,
        AccountingConfigurationFiscalYearFormModal(
          mode: AccountingConfigurationFiscalYearFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalYear: _fy2026,
        ),
      );
      repo.failWith = ApiException(
        statusCode: 400,
        message: 'unique constraint on is_active',
      );
      await toggle(tester, 'Active Fiscal Year');
      await tapText(tester, 'Update Fiscal Year');
      await drainToasts(tester);
      expect(
        find.text('Only one fiscal year can be active per company'),
        findsWidgets,
      );
    });

    testWidgets('an unreached server keeps the form open', (tester) async {
      final launch = await open(
        tester,
        AccountingConfigurationFiscalYearFormModal(
          mode: AccountingConfigurationFiscalYearFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalYear: _fy2026,
        ),
      );
      repo.failWith = StateError('socket closed');
      await toggle(tester, 'Active Fiscal Year');
      await tapText(tester, 'Update Fiscal Year');
      await drainToasts(tester);
      expect(launch.closed, isFalse);
    });
  });

  group('fiscal period form', () {
    Future<_Launch> openPeriod(
      WidgetTester tester, {
      FiscalPeriodModel? initial,
      bool view = false,
    }) async {
      await provider.selectCompany('c-1');
      return open(
        tester,
        AccountingConfigurationFiscalPeriodFormModal(
          mode: view
              ? AccountingConfigurationFiscalPeriodFormMode.view
              : initial == null
              ? AccountingConfigurationFiscalPeriodFormMode.create
              : AccountingConfigurationFiscalPeriodFormMode.edit,
          companyUuid: 'c-1',
          initialFiscalPeriod: initial,
        ),
      );
    }

    testWidgets('create needs a year, a name and dates inside the year', (
      tester,
    ) async {
      final launch = await openPeriod(tester);
      expect(find.text('Add Fiscal Period'), findsOneWidget);

      await tapText(tester, 'Create Period');
      expect(find.text('This field is required'), findsNWidgets(4));

      await tapText(tester, 'Select fiscal year');
      await tapText(tester, '01-01-2026 to 31-12-2026 (Active)');
      await tester.enterText(field('Period Name'), 'January 2026');

      await tester.tap(field('Start Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(field('End Date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tapText(tester, 'Create Period');
      await drainToasts(tester);
      final saved = repo.saves['createFiscalPeriod']!;
      expect(saved['fy'], 'fy-26');
      expect(saved['name'], 'January 2026');
      expect(saved['status'], FiscalPeriodStatus.open);
      expect(saved['start'], DateTime(2026, 1, 1));
      expect(launch.closed, isTrue);
    });

    testWidgets('a field error from the server lands under the field', (
      tester,
    ) async {
      final launch = await openPeriod(
        tester,
        initial: FiscalPeriodModel(
          id: 'p-1',
          fiscalYearId: 'fy-26',
          name: 'Jan',
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 31),
          status: FiscalPeriodStatus.open,
        ),
      );
      expect(find.text('Edit Fiscal Period'), findsOneWidget);
      expect(
        find.text('Fiscal year cannot be changed after creation'),
        findsOneWidget,
      );

      repo.failWith = ApiException(
        statusCode: 400,
        message: 'end_date: Overlaps February',
      );
      await tapText(tester, 'Update Period');
      await drainToasts(tester);
      expect(find.text('Overlaps February'), findsOneWidget);
      expect(launch.closed, isFalse);

      await tapText(tester, 'Update Period');
      await drainToasts(tester);
      expect(repo.saves['updateFiscalPeriod']!['id'], 'p-1');
      expect(launch.closed, isTrue);
    });

    testWidgets('an unreached server keeps the form open', (tester) async {
      final launch = await openPeriod(
        tester,
        initial: FiscalPeriodModel(
          id: 'p-1',
          fiscalYearId: 'fy-26',
          name: 'Jan',
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 31),
          status: FiscalPeriodStatus.open,
        ),
      );
      repo.failWith = StateError('socket closed');
      await tapText(tester, 'Update Period');
      await drainToasts(tester);
      expect(launch.closed, isFalse);
      expect(repo.saves, isEmpty);
    });

    testWidgets('a locked period cannot be changed', (tester) async {
      final launch = await openPeriod(
        tester,
        initial: FiscalPeriodModel(
          id: 'p-1',
          fiscalYearId: 'fy-26',
          name: 'Jan',
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 31),
          status: FiscalPeriodStatus.locked,
        ),
      );
      await tapNoSettle(tester, 'Update Period');
      expect(find.text('Locked periods cannot be modified'), findsOneWidget);
      await drainToasts(tester);
      expect(repo.saves, isEmpty);
      expect(launch.closed, isFalse);
    });

    testWidgets('view mode shows the period without a submit', (tester) async {
      await openPeriod(
        tester,
        view: true,
        initial: FiscalPeriodModel(
          id: 'p-1',
          fiscalYearId: 'fy-26',
          name: 'Jan',
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 31),
          status: FiscalPeriodStatus.closed,
        ),
      );
      expect(find.text('Fiscal Period Details'), findsOneWidget);
      expect(find.text('Update Period'), findsNothing);
      expect(find.textContaining('31 days', findRichText: true), findsWidgets);
    });
  });

  group('configuration form', () {
    AccountingConfig initialConfig({String coaType = 'SINGLE'}) =>
        AccountingConfig(
          primaryKey: 'cfg-1',
          companyUuid: 'c-1',
          companyName: 'Acme',
          codeFormat: 'HIERARCHICAL',
          spacingStrategy: 'LARGE',
          getSpacingStrategyDisplay: null,
          maxHierarchyDepth: 5,
          allowTransactionsOnHeader: false,
          coaType: coaType,
          syncDepth: 0,
          coaEntityType: null,
          coaEntityTypeDisplay: null,
          enforceParentTypeMatch: false,
          fiscalYearStartMonth: 7,
          fiscalYearStartDay: 1,
          currency: 2,
          currencyCode: 'BDT',
          enableMultiCurrency: false,
          industryTemplate: '',
          createdAt: null,
          updatedAt: null,
        );

    Future<_Launch> openConfig(
      WidgetTester tester, {
      AccountingConfigurationFormMode mode =
          AccountingConfigurationFormMode.create,
    }) => open(
      tester,
      AccountingConfigurationFormModal(
        mode: mode,
        initialConfig: initialConfig(),
        currencies: [_usd, _bdt],
        coaEntityTypes: const [
          ['PROJECT', 'Project'],
          ['DEPARTMENT', 'Department'],
        ],
      ),
    );

    Future<void> section(WidgetTester tester, String title) =>
        tapText(tester, title);

    String submitLabel(WidgetTester tester) =>
        find.textContaining('Configuration').evaluate().isNotEmpty
        ? (tester
              .widget<Text>(
                find.descendant(
                  of: find.byType(ElevatedButton),
                  matching: find.byType(Text),
                ),
              )
              .data!)
        : '';

    testWidgets('unchanged, it returns the starting configuration as SINGLE', (
      tester,
    ) async {
      final launch = await openConfig(tester);
      await tapText(tester, submitLabel(tester));
      final c = launch.result as AccountingConfig;
      expect(
        [
          c.primaryKey,
          c.coaType,
          c.syncDepth,
          c.coaEntityType,
          c.currencyCode,
          c.fiscalYearStartMonth,
        ],
        ['cfg-1', 'SINGLE', 0, null, 'BDT', 7],
      );
    });

    testWidgets('multiple COA needs an entity type and a sync depth up to 10', (
      tester,
    ) async {
      final launch = await openConfig(
        tester,
        mode: AccountingConfigurationFormMode.edit,
      );
      await section(tester, 'Chart of Accounts Setup');
      await tapText(tester, 'Multiple COA');

      final label = submitLabel(tester);
      await tapText(tester, label);
      expect(
        find.text('Entity type is required for Multiple COA'),
        findsOneWidget,
      );
      expect(launch.closed, isFalse);

      await tapText(tester, 'Select Entity Type');
      await tapText(tester, 'Department');
      await tester.enterText(field('Sync Depth'), '11');
      await tapText(tester, label);
      expect(find.text('Sync depth must be between 0 and 10'), findsOneWidget);

      await tester.enterText(field('Sync Depth'), '3');
      await tapText(tester, label);
      final c = launch.result as AccountingConfig;
      expect(
        [c.coaType, c.coaEntityType, c.syncDepth],
        ['MULTIPLE', 'DEPARTMENT', 3],
      );
    });

    testWidgets('a wrong depth in a closed section still stops the save', (
      tester,
    ) async {
      final launch = await openConfig(tester);
      await section(tester, 'Code Generation Settings');
      await tester.enterText(field('Max Hierarchy Depth'), '50');
      // Opening another section closes this one.
      await section(tester, 'Industry Template');
      await tapText(tester, submitLabel(tester));
      expect(launch.closed, isFalse);

      await section(tester, 'Code Generation Settings');
      expect(
        find.text('Max hierarchy depth must be between 2 and 10'),
        findsOneWidget,
      );
      await tester.enterText(field('Max Hierarchy Depth'), '');
      await tapText(tester, submitLabel(tester));
      expect(find.text('This field is required'), findsOneWidget);
      await tester.enterText(field('Max Hierarchy Depth'), '4');

      await tapText(tester, 'Hierarchical (1000, 1100, 1110)');
      await tapText(tester, 'Sequential (1000, 1001, 1002)');
      await tapText(tester, 'Large Spacing (1000)');
      await tapText(tester, 'Small Spacing (10)');

      await section(tester, 'Account Settings');
      await tapText(tester, 'Allow Transactions on Header Accounts');
      await tapText(tester, 'Enforce Parent Type Match');

      await section(tester, 'Fiscal Year Settings');
      await tapText(tester, 'July');
      await tapText(tester, 'January');

      await section(tester, 'Currency Settings');
      await tapText(tester, 'BDT - Taka');
      await tapText(tester, 'USD - US Dollar');
      await tapText(tester, 'Enable Multi-Currency Support');

      await section(tester, 'Industry Template');
      await tester.enterText(
        field('Industry Template (Optional)'),
        'Construction',
      );

      await tapText(tester, submitLabel(tester));
      final c = launch.result as AccountingConfig;
      expect(c.maxHierarchyDepth, 4);
      expect(c.codeFormat, 'SEQUENTIAL');
      expect(c.spacingStrategy, 'SMALL');
      expect(c.allowTransactionsOnHeader, isTrue);
      expect(c.enforceParentTypeMatch, isTrue);
      expect(c.fiscalYearStartMonth, 1);
      expect([c.currency, c.currencyCode], [1, 'USD']);
      expect(c.enableMultiCurrency, isTrue);
      expect(c.industryTemplate, 'Construction');
    });
  });
}
