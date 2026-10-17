import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/applicationTemplates/application_template_models.dart';
import 'package:nexora/providers/applicationTemplateProviders/module_settings_provider.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_application_template_repository.dart';
import '../helpers/my_advance_fixtures.dart';

late BuildContext _context;

/// Mounts the providers `checkActionPermissions` reads and keeps a context to
/// call it with; toasts need the wrapper.
Future<void> _host(
  WidgetTester tester, {
  Set<String> denied = const {},
  PermissionsProvider? permissions,
}) => tester.pumpWidget(
  MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: permissions ?? FakePermissionsProvider(denied: denied),
      ),
    ],
    child: ToastificationWrapper(
      child: MaterialApp(
        home: Builder(
          builder: (context) {
            _context = context;
            return const SizedBox();
          },
        ),
      ),
    ),
  ),
);

Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

ModuleSettingsProvider _provider(
  FakeApplicationTemplateRepository repo, {
  ApplicationTemplateModuleConfig module =
      ApplicationTemplateModuleConfig.advance,
}) => ModuleSettingsProvider(repository: repo, module: module);

Future<ModuleSettingsProvider> _loaded(
  WidgetTester tester,
  FakeApplicationTemplateRepository repo, {
  ApplicationTemplateModuleConfig module =
      ApplicationTemplateModuleConfig.advance,
}) async {
  final provider = _provider(repo, module: module);
  addTearDown(provider.dispose);
  await provider.checkActionPermissions(context: _context, forceRefresh: true);
  await provider.fetchUtils();
  return provider;
}

/// A permission service that cannot be reached.
class _UnreachablePermissions extends FakePermissionsProvider {
  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => throw ApiException(statusCode: 503, message: 'Service down');
}

void main() {
  late FakeApplicationTemplateRepository repo;

  setUp(() => repo = FakeApplicationTemplateRepository());

  testWidgets('loads the companies, selects the first and loads its data', (
    tester,
  ) async {
    await _host(tester);
    final provider = await _loaded(tester, repo);

    expect(provider.permissionStatus, DataUiStatus.loaded);
    expect(provider.hasViewPermission, isTrue);
    expect(provider.utilsStatus, DataUiStatus.loaded);
    expect(provider.selectedCompanyId, 7);
    expect(provider.settingsStatus, DataUiStatus.loaded);
    expect(provider.settings!.id, 3);
    expect(provider.templatesStatus, DataUiStatus.loaded);
    expect(provider.templates.map((t) => t.name), ['Standard', 'Short Form']);
    expect(provider.catalogueStatus, DataUiStatus.loaded);
    expect(repo.catalogueFetches, 1);
  });

  testWidgets('an unreachable permission service is an error, not a denial', (
    tester,
  ) async {
    await _host(tester, permissions: _UnreachablePermissions());
    final provider = _provider(repo);
    addTearDown(provider.dispose);

    await provider.checkActionPermissions(context: _context);

    expect(provider.permissionStatus, DataUiStatus.error);
    expect(provider.permissionError, 'Service down');
    expect(provider.hasViewPermission, isFalse);
  });

  testWidgets('permissions come from the module\'s own feature', (
    tester,
  ) async {
    await _host(
      tester,
      denied: {PermissionAction.update, PermissionAction.delete},
    );
    final provider = await _loaded(tester, repo);

    expect(provider.hasViewPermission, isTrue);
    expect(provider.hasCreatePermission, isTrue);
    expect(provider.hasUpdatePermission, isFalse);
    expect(provider.hasDeletePermission, isFalse);
    // Create alone is enough to edit the General tab: it saves through create
    // when there is no row yet.
    expect(provider.canEditSettings, isTrue);
  });

  testWidgets('an empty template list is its own state', (tester) async {
    await _host(tester);
    repo.templates = [];
    final provider = await _loaded(tester, repo);
    expect(provider.templatesStatus, DataUiStatus.empty);
  });

  testWidgets(
    'switching company drops the old company\'s data and loads the new',
    (tester) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);

      await provider.selectCompany(8);

      expect(provider.selectedCompanyId, 8);
      expect(provider.settings!.configured, isFalse);
      expect(provider.settings!.id, isNull);
      expect(provider.templatesStatus, DataUiStatus.empty);
    },
  );

  group('General settings', () {
    testWidgets('a switch makes the form dirty until it is put back', (
      tester,
    ) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);

      expect(provider.isSettingsDirty, isFalse);
      provider.setFlag('enforce_default_template', false);
      expect(provider.isSettingsDirty, isTrue);
      expect(provider.formFlag('enforce_default_template'), isFalse);

      provider.setFlag('enforce_default_template', true);
      expect(provider.isSettingsDirty, isFalse);
    });

    testWidgets('a saved row is updated', (tester) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);
      provider.setFlag('enforce_default_template', false);

      expect(await provider.saveSettings(), isTrue);
      await _settleToasts(tester);

      expect(repo.createdSettings, isEmpty);
      final (id, payload) = repo.updatedSettings.single;
      expect(id, 3);
      expect(payload, {'company': 7, 'enforce_default_template': false});
      expect(provider.isSettingsDirty, isFalse);
      expect(provider.settings!.flag('enforce_default_template'), isFalse);
    });

    testWidgets('a company never configured is created', (tester) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);
      await provider.selectCompany(8);
      provider.setFlag('enforce_default_template', false);

      expect(await provider.saveSettings(), isTrue);
      await _settleToasts(tester);

      expect(repo.updatedSettings, isEmpty);
      expect(repo.createdSettings.single['company'], 8);
      expect(provider.settings!.configured, isTrue);
    });

    testWidgets('Loan carries its interest switch; Advance does not', (
      tester,
    ) async {
      await _host(tester);
      repo.settingsByCompany[7] = settingsJson(id: 3, interest: false);
      final loan = await _loaded(
        tester,
        repo,
        module: ApplicationTemplateModuleConfig.loan,
      );
      expect(loan.module.toggles.map((t) => t.key), [
        'enforce_default_template',
        'enable_interest',
      ]);

      loan.setFlag('enable_interest', true);
      await loan.saveSettings();
      await _settleToasts(tester);
      expect(repo.updatedSettings.single.$2, {
        'company': 7,
        'enforce_default_template': true,
        'enable_interest': true,
      });

      expect(
        ApplicationTemplateModuleConfig.advance.toggles.map((t) => t.key),
        ['enforce_default_template'],
      );
    });

    testWidgets('a refused save leaves the switch where the user put it', (
      tester,
    ) async {
      await _host(tester);
      repo.saveError = ApiException(statusCode: 403, message: 'no');
      final provider = await _loaded(tester, repo);
      provider.setFlag('enforce_default_template', false);

      expect(await provider.saveSettings(), isFalse);
      await _settleToasts(tester);
      // Re-read from the server, which still holds the old value.
      expect(provider.settings!.flag('enforce_default_template'), isTrue);
    });

    testWidgets('nothing can be changed without create or update', (
      tester,
    ) async {
      await _host(
        tester,
        denied: {PermissionAction.create, PermissionAction.update},
      );
      final provider = await _loaded(tester, repo);

      provider.setFlag('enforce_default_template', false);
      expect(provider.isSettingsDirty, isFalse);
    });

    testWidgets('reset deletes the row and falls back to the defaults', (
      tester,
    ) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);

      expect(await provider.resetSettings(), isTrue);
      await _settleToasts(tester);

      expect(repo.calls, contains('reset:3'));
      expect(provider.settings!.id, isNull);
      expect(provider.settings!.configured, isFalse);
    });
  });

  group('template actions', () {
    testWidgets('make default, duplicate and delete each refresh the list', (
      tester,
    ) async {
      await _host(tester);
      final provider = await _loaded(tester, repo);
      final second = provider.templates[1];

      await provider.setDefaultTemplate(second);
      await _settleToasts(tester);
      expect(repo.calls, contains('default:2'));
      expect(provider.templates.firstWhere((t) => t.id == 2).isDefault, isTrue);

      await provider.duplicateTemplate(second);
      await _settleToasts(tester);
      expect(provider.templates, hasLength(3));

      await provider.deleteTemplate(second);
      await _settleToasts(tester);
      expect(provider.templates.map((t) => t.id), isNot(contains(2)));
      expect(provider.busyTemplateId, isNull);
    });
  });

  testWidgets('the editor catalogue is fetched again if the first try failed', (
    tester,
  ) async {
    await _host(tester);
    final provider = _provider(repo);
    addTearDown(provider.dispose);
    expect(provider.catalogueStatus, DataUiStatus.initial);

    expect(await provider.ensureCatalogue(), isNotNull);
    expect(provider.catalogue!.blockTypes, contains('body'));
    // Already loaded: no second request.
    await provider.ensureCatalogue();
    expect(repo.catalogueFetches, 1);
  });
}
