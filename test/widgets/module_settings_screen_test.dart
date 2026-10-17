import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/providers/applicationTemplateProviders/module_settings_provider.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/applicationTemplateRepositories/application_template_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/applicationTemplates/application_template_editor_screen.dart';
import 'package:nexora/screens/applicationTemplates/application_template_list_tab.dart';
import 'package:nexora/screens/applicationTemplates/module_settings_screen.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_application_template_repository.dart';
import '../helpers/my_advance_fixtures.dart';

/// What the editor route was opened with.
ApplicationTemplateEditorArgs? _openedWith;

Future<FakeApplicationTemplateRepository> _open(
  WidgetTester tester, {
  FakeApplicationTemplateRepository? repository,
  ApplicationTemplateModuleConfig module =
      ApplicationTemplateModuleConfig.advance,
  Set<String> denied = const {},
}) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _openedWith = null;

  final repo = repository ?? FakeApplicationTemplateRepository();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<ApplicationTemplateRepository>.value(value: repo),
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          routes: {
            AppRoutes.applicationTemplateEditor: (context) {
              _openedWith =
                  ModalRoute.of(context)!.settings.arguments
                      as ApplicationTemplateEditorArgs;
              return const Scaffold(body: Text('editor page'));
            },
          },
          home: ModuleSettingsScreen(
            module: module,
            currentRoute: AppRoutes.salaryAdvanceSettings,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _goToTemplates(WidgetTester tester) async {
  await tester.tap(find.text('Application Templates'));
  await tester.pumpAndSettle();
}

/// The page's provider, from the tab view that holds both tabs.
ModuleSettingsProvider _provider(WidgetTester tester) =>
    tester.element(find.byType(TabBarView)).read<ModuleSettingsProvider>();

void main() {
  group('access', () {
    testWidgets('without view permission it says so and loads nothing', (
      tester,
    ) async {
      final repo = await _open(tester, denied: {PermissionAction.view});

      expect(find.text('Access Denied'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('each module is checked against its own feature', (
      tester,
    ) async {
      await _open(tester);
      expect(
        _provider(tester).module.permissionFeature,
        PermissionFeature.salaryAdvanceSettings,
      );
      expect(
        ApplicationTemplateModuleConfig.loan.permissionFeature,
        PermissionFeature.loanSettings,
      );
      expect(
        ApplicationTemplateModuleConfig.earlyPayout.permissionFeature,
        'payroll-payment-collection-settings',
      );
    });
  });

  group('General tab', () {
    testWidgets('shows the title, the company and the document rules', (
      tester,
    ) async {
      await _open(tester);

      expect(find.text('Salary Advance Settings'), findsOneWidget);
      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('Application Document Rules'), findsOneWidget);
      expect(
        find.text('Enforce the default application template'),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      // Salary Advance has no interest switch.
      expect(find.text('Charge interest on loans'), findsNothing);
    });

    testWidgets('Save stays off until a switch changes, then saves', (
      tester,
    ) async {
      final repo = await _open(tester);

      ElevatedButton save() => tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Save Changes'),
      );
      expect(save().onPressed, isNull);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(save().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Save Changes'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();

      expect(repo.updatedSettings.single.$1, 3);
      expect(repo.updatedSettings.single.$2['enforce_default_template'], false);
      expect(save().onPressed, isNull);
    });

    testWidgets(
      'a company that was never configured says the values are defaults',
      (tester) async {
        await _open(tester);
        expect(find.textContaining('has never been configured'), findsNothing);

        await _provider(tester).selectCompany(8);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('has never been configured'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Loan adds its interest switch and warns while it is on', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      repo.settingsByCompany[7] = settingsJson(id: 3, interest: false);
      await _open(
        tester,
        repository: repo,
        module: ApplicationTemplateModuleConfig.loan,
      );

      expect(find.text('Loan Settings'), findsOneWidget);
      expect(find.text('Charge interest on loans'), findsOneWidget);
      expect(
        find.textContaining('This changes payroll arithmetic'),
        findsNothing,
      );

      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('This changes payroll arithmetic'),
        findsOneWidget,
      );
    });

    testWidgets('without create or update the switches are read-only', (
      tester,
    ) async {
      await _open(
        tester,
        denied: {PermissionAction.create, PermissionAction.update},
      );

      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      expect(find.text('Save Changes'), findsNothing);
    });
  });

  group('Application Templates tab', () {
    testWidgets('lists each template with what tells them apart', (
      tester,
    ) async {
      await _open(tester);
      await _goToTemplates(tester);

      expect(find.text('Standard'), findsOneWidget);
      expect(find.text('Short Form'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('2 blocks'), findsNWidgets(2));
      expect(find.text('Edit Template'), findsNWidgets(2));
      expect(
        find.text('Enforced — every download uses the default template.'),
        findsOneWidget,
      );
    });

    testWidgets('says users may pick when the default is not enforced', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      repo.settingsByCompany[7] = settingsJson(id: 3, enforce: false);
      await _open(tester, repository: repo);
      await _goToTemplates(tester);

      expect(
        find.text('Users may pick any active template when downloading.'),
        findsOneWidget,
      );
    });

    testWidgets('an empty list offers the first template', (tester) async {
      final repo = FakeApplicationTemplateRepository()..templates = [];
      await _open(tester, repository: repo);
      await _goToTemplates(tester);

      expect(find.text('No application templates yet'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'New Template'));
      await tester.pumpAndSettle();

      expect(find.text('editor page'), findsOneWidget);
      expect(_openedWith!.template, isNull);
      expect(_openedWith!.canSave, isTrue);
    });

    testWidgets('Edit opens the editor with everything it needs', (
      tester,
    ) async {
      await _open(tester);
      await _goToTemplates(tester);

      await tester.tap(find.text('Edit Template').first);
      await tester.pumpAndSettle();

      expect(find.text('editor page'), findsOneWidget);
      final args = _openedWith!;
      expect(args.module, ApplicationTemplateModuleConfig.advance);
      expect(args.companyId, 7);
      expect(args.template!.name, 'Standard');
      expect(args.catalogue.blockTypes, contains('body'));
      expect(args.canSave, isTrue);
    });

    testWidgets('the FAB starts a new template', (tester) async {
      await _open(tester);
      await _goToTemplates(tester);

      await tester.tap(find.byTooltip('New Template'));
      await tester.pumpAndSettle();

      expect(_openedWith!.template, isNull);
    });

    testWidgets('without create there is no FAB; without update it is View', (
      tester,
    ) async {
      await _open(
        tester,
        denied: {PermissionAction.create, PermissionAction.update},
      );
      await _goToTemplates(tester);

      expect(find.byTooltip('New Template'), findsNothing);
      expect(find.text('View Template'), findsNWidgets(2));

      await tester.tap(find.text('View Template').first);
      await tester.pumpAndSettle();
      expect(_openedWith!.canSave, isFalse);
    });

    testWidgets('the menu offers Make default only where it applies', (
      tester,
    ) async {
      final repo = FakeApplicationTemplateRepository();
      repo.templates = [
        templateJson(id: 1, name: 'Standard', isDefault: true),
        templateJson(id: 2, name: 'Second'),
        templateJson(id: 3, name: 'Retired', isActive: false),
      ];
      await _open(tester, repository: repo);
      await _goToTemplates(tester);

      Future<List<String>> menuOf(String name) async {
        final card = find.ancestor(
          of: find.text(name),
          matching: find.byType(Card),
        );
        await tester.tap(
          find.descendant(
            of: card,
            matching: find.byType(PopupMenuButton<Object?>).evaluate().isEmpty
                ? find.byIcon(Icons.more_vert)
                : find.byType(PopupMenuButton<Object?>),
          ),
        );
        await tester.pumpAndSettle();
        final labels = [
          for (final label in [
            'Sample PDF',
            'Make default',
            'Duplicate',
            'Delete',
          ])
            if (find.text(label).evaluate().isNotEmpty) label,
        ];
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        return labels;
      }

      expect(await menuOf('Standard'), ['Sample PDF', 'Duplicate', 'Delete']);
      expect(await menuOf('Second'), [
        'Sample PDF',
        'Make default',
        'Duplicate',
        'Delete',
      ]);
      expect(await menuOf('Retired'), ['Sample PDF', 'Duplicate', 'Delete']);
    });

    testWidgets('Make default and Duplicate act and refresh the list', (
      tester,
    ) async {
      final repo = await _open(tester);
      await _goToTemplates(tester);
      // The second template is inactive, so make it active first.
      repo.templates[1] = {...repo.templates[1], 'is_active': true};
      await _provider(tester).fetchTemplates();
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make default'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();
      expect(repo.calls, contains('default:2'));

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();
      expect(repo.calls.any((c) => c.startsWith('duplicate:')), isTrue);
      expect(find.text('copy'), findsOneWidget);
    });

    testWidgets('Delete asks first, then removes the template', (tester) async {
      final repo = await _open(tester);
      await _goToTemplates(tester);

      await tester.tap(find.byIcon(Icons.more_vert).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Application Template'), findsOneWidget);
      expect(repo.calls.any((c) => c.startsWith('delete:')), isFalse);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await _settleToasts(tester);
      await tester.pumpAndSettle();

      expect(repo.calls, contains('delete:2'));
      expect(find.text('Short Form'), findsNothing);
      expect(find.byType(ApplicationTemplateListTab), findsOneWidget);
    });
  });
}
