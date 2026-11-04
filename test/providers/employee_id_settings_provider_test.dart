import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/businessCompany/employee_id_settings_models.dart';
import 'package:nexora/providers/businessCompanyProviders/employee_id_settings_details_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/employee_id_settings_provider.dart';
import 'package:nexora/providers/businessCompanyProviders/employee_id_tools_provider.dart';
import 'package:nexora/utils/common_primitives.dart';
import 'package:toastification/toastification.dart';

import '../helpers/employee_id_settings_fixtures.dart';

Future<void> _withToasts(WidgetTester tester) => tester.pumpWidget(
  const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
);

/// The toast manager is global: let any toast a test raised expire.
Future<void> _settleToasts(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 10));
  await tester.pump(const Duration(seconds: 1));
}

const _form = EmployeeIdSettingsFormData(
  companyId: 2,
  useCompanyPrefix: true,
  useLocationPrefix: true,
  useDepartmentPrefix: false,
  idFormat: companyLocationFormat,
  idLength: 4,
  paddingType: '0',
  startingNumber: 1,
  caseFormat: 'upper',
);

/// A provider that has loaded its utils, so a company is selected.
Future<EmployeeIdSettingsProvider> _ready(
  FakeEmployeeIdSettingsRepository repo,
) async {
  final provider = EmployeeIdSettingsProvider(repository: repo);
  await provider.fetchUtils();
  return provider;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('list: utils', () {
    test('selects the first company and keeps the choice lists', () async {
      final provider = await _ready(FakeEmployeeIdSettingsRepository());

      expect(provider.utilsStatus, DataUiStatus.loaded);
      expect(provider.selectedCompanyId, 1);
      expect(provider.selectedCompany?.shortName, 'TCL');
      expect(provider.idFormats, hasLength(defaultIdFormats.length));
      expect(provider.paddingTypes.map((c) => c.value), ['0', 'none']);
      expect(provider.caseFormats.first.label, 'UPPERCASE');
    });

    test('a second load is skipped unless forced', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = await _ready(repo);

      await provider.fetchUtils();
      expect(repo.utilsCalls, 1);
      await provider.fetchUtils(force: true);
      expect(repo.utilsCalls, 2);
    });

    test(
      'a company the user can no longer see falls back to the first',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        repo.companies = [defaultIdCompanies.first];

        await provider.fetchUtils(force: true);

        expect(provider.selectedCompanyId, 1);
      },
    );

    test("a failed call reports the backend's message", () async {
      final provider = EmployeeIdSettingsProvider(
        repository: FakeEmployeeIdSettingsRepository()
          ..utilsError = apiError('Nope'),
      );

      await provider.fetchUtils();

      expect(provider.utilsStatus, DataUiStatus.error);
      expect(provider.utilsError, 'Nope');
      expect(provider.selectedCompanyId, isNull);
    });

    test('a network failure gets the generic message', () async {
      final provider = EmployeeIdSettingsProvider(
        repository: ThrowingIdSettingsRepository(),
      );

      await provider.fetchUtils();

      expect(provider.utilsError, contains('Network error'));
    });
  });

  group('list: fetching and filters', () {
    test('asks for the selected company and lists what comes back', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = await _ready(repo);

      await provider.fetchSettings();

      expect(repo.listQueries.single['company_id'], 1);
      expect(provider.listStatus, DataUiStatus.loaded);
      expect(provider.settings.single.id, 5);
      expect(provider.currentPage, 1);
    });

    test('without a company nothing is asked for', () async {
      final repo = FakeEmployeeIdSettingsRepository(companies: []);
      final provider = await _ready(repo);

      await provider.fetchSettings();

      expect(repo.listQueries, isEmpty);
      expect(provider.listStatus, DataUiStatus.initial);
    });

    test('an empty page is the empty state', () async {
      final provider = await _ready(
        FakeEmployeeIdSettingsRepository(settingsByCompany: {1: []}),
      );

      await provider.fetchSettings();

      expect(provider.listStatus, DataUiStatus.empty);
    });

    test(
      'the id format, the status and the search travel with the query',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = await _ready(repo);

        await provider.selectIdFormat(companyLocationFormat);
        await provider.selectStatus('false');
        await provider.handleSearch('tanvir');

        final query = repo.listQueries.last;
        expect(query['id_format'], companyLocationFormat);
        expect(query['is_active'], false);
        expect(query['search'], 'tanvir');
        expect(query['page'], 1);
        expect(provider.hasActiveFilters, isTrue);
        expect(provider.selectedIsActive, isFalse);
      },
    );

    test('"all statuses" clears the status filter', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = await _ready(repo);
      await provider.selectStatus('true');

      await provider.selectStatus(null);

      expect(provider.selectedIsActive, isNull);
      expect(repo.listQueries.last['is_active'], isNull);
    });

    test(
      'reset clears the filters and the search but keeps the company',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = await _ready(repo);
        await provider.selectCompany(2);
        await provider.selectStatus('true');
        await provider.handleSearch('x');

        await provider.resetFilters();

        expect(provider.selectedCompanyId, 2);
        expect(provider.hasActiveFilters, isFalse);
        expect(repo.listQueries.last['is_active'], isNull);
        expect(repo.listQueries.last['search'], isNull);
      },
    );

    test('changing the company starts at page one', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = await _ready(repo);

      await provider.selectCompany(2);

      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.settings.single.companyName, 'Apex Textiles');
    });

    test('an answer for a company the user has left is dropped', () async {
      final repo = FakeEmployeeIdSettingsRepository()..deferList = true;
      final provider = await _ready(repo);

      final first = provider.fetchSettings(page: 1);
      final second = provider.selectCompany(2);
      // Answer the newer request first, then the stale one.
      repo.pendingLists[1].complete(repo.page([apexSettings()], 1, 20));
      await second;
      repo.pendingLists[0].complete(repo.page([defaultSettings()], 1, 20));
      await first;

      expect(provider.settings.single.companyName, 'Apex Textiles');
    });

    test('a list error is kept as text', () async {
      final provider = await _ready(
        FakeEmployeeIdSettingsRepository()..listError = apiError('Boom'),
      );

      await provider.fetchSettings();

      expect(provider.listStatus, DataUiStatus.error);
      expect(provider.listError, 'Boom');
    });
  });

  group('list: create', () {
    testWidgets('sends the form, then lists the company it was made for', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository(
        settingsByCompany: {
          1: [defaultSettings()],
          2: [],
        },
      );
      final provider = await _ready(repo);
      await provider.fetchSettings();

      final ok = await provider.createSettings(_form);
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.created.single.companyId, 2);
      // The list moved to company 2, page one, and shows the new record.
      expect(provider.selectedCompanyId, 2);
      expect(repo.listQueries.last['company_id'], 2);
      expect(repo.listQueries.last['page'], 1);
      expect(provider.settings, hasLength(1));
    });

    testWidgets('a refusal is toasted and the list is left alone', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository()
        ..mutationError = apiError('Employee ID Settings already exist');
      final provider = await _ready(repo);
      await provider.fetchSettings();

      final ok = await provider.createSettings(_form);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Employee ID Settings already exist'), findsOneWidget);
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(repo.listQueries, hasLength(1));
      expect(provider.selectedCompanyId, 1);
    });
  });

  group('list: pages', () {
    test(
      'refreshing after a delete steps back from an emptied last page',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = await _ready(repo);
        await provider.changePageSize(1);
        repo.settingsByCompany[1] = [defaultSettings(), settings(id: 7)];
        await provider.fetchSettings(page: 2);
        expect(provider.currentPage, 2);
        expect(provider.settings, hasLength(1));

        await provider.refreshList(afterDelete: true);

        expect(repo.listQueries.last['page'], 1);
      },
    );
  });

  group('details', () {
    test('loads the record', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.loaded);
      expect(provider.details?.companyName, 'Tanvir Constructions');
      expect(provider.details?.combinationsPreview, hasLength(2));
    });

    test('a failed load keeps the message', () async {
      final provider = EmployeeIdSettingsDetailsProvider(
        repository: FakeEmployeeIdSettingsRepository()
          ..detailsError = apiError('Not found', statusCode: 404),
      );

      await provider.fetchDetails(5);

      expect(provider.detailsStatus, DataUiStatus.error);
      expect(provider.detailsError, 'Not found');
    });

    test('options are best effort', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);

      await provider.fetchOptions();
      expect(provider.idFormats, isNotEmpty);

      repo.utilsError = apiError('down');
      await provider.fetchOptions();
      expect(provider.idFormats, isNotEmpty);
    });

    testWidgets('an update is sent and the record is read again', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.updateSettings(
        5,
        const EmployeeIdSettingsFormData(
          companyId: 1,
          useCompanyPrefix: true,
          useLocationPrefix: true,
          useDepartmentPrefix: false,
          idFormat: companyLocationFormat,
          idLength: 6,
          paddingType: '0',
          startingNumber: 50,
          caseFormat: 'lower',
        ),
      );
      await _settleToasts(tester);

      expect(ok, isTrue);
      expect(repo.updated.single.data.idLength, 6);
      expect(repo.detailRequests, [5, 5]);
      expect(provider.details?.idLength, 6);
      expect(provider.details?.startingNumber, 50);
    });

    testWidgets('a refused update leaves the record as it was', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository()
        ..mutationError = apiError('No');
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      final ok = await provider.updateSettings(5, _form);
      await _settleToasts(tester);

      expect(ok, isFalse);
      expect(repo.detailRequests, [5]);
    });

    testWidgets('delete reports success and failure', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);

      expect(await provider.deleteSettings(5), isTrue);
      expect(repo.deleted, [5]);
      await _settleToasts(tester);

      repo.mutationError = apiError('Still in use');
      expect(await provider.deleteSettings(5), isFalse);
      await _settleToasts(tester);
    });

    testWidgets('validating keeps the per-location result', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);

      await provider.validateSettings(5);
      await _settleToasts(tester);

      expect(provider.validationStatus, DataUiStatus.loaded);
      expect(provider.validation?.rows, hasLength(2));
      expect(provider.validation?.invalidCount, 1);
    });

    testWidgets('an edit forgets the earlier validation', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);
      await provider.fetchDetails(5);
      await provider.validateSettings(5);
      await _settleToasts(tester);

      await provider.updateSettings(5, _form);
      await _settleToasts(tester);

      expect(provider.validation, isNull);
      expect(provider.validationStatus, DataUiStatus.initial);
    });

    testWidgets('a failed validation is toasted, not kept', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository()
        ..toolError = apiError('ID format requires company prefix');
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);

      await provider.validateSettings(5);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('ID format requires company prefix'), findsOneWidget);
      await _settleToasts(tester);

      expect(provider.validationStatus, DataUiStatus.error);
      expect(provider.validation, isNull);
    });

    testWidgets('syncing reloads the record to show the numbers found', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      await provider.syncWithData(5);
      await _settleToasts(tester);

      expect(repo.synced, [5]);
      expect(repo.detailRequests, [5, 5]);
      expect(provider.syncStatus, DataUiStatus.loaded);
    });

    testWidgets('a failed sync does not reload', (tester) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository()
        ..toolError = apiError('Broken');
      final provider = EmployeeIdSettingsDetailsProvider(repository: repo);
      await provider.fetchDetails(5);

      await provider.syncWithData(5);
      await _settleToasts(tester);

      expect(provider.syncStatus, DataUiStatus.error);
      expect(repo.detailRequests, [5]);
    });
  });

  group('tools', () {
    EmployeeIdToolsProvider tools(
      FakeEmployeeIdSettingsRepository repo, {
      int startingNumber = 1,
    }) => EmployeeIdToolsProvider(
      repository: repo,
      settingId: 5,
      companyId: 1,
      startingNumber: startingNumber,
    );

    test('loads both pickers and selects the first location', () async {
      final provider = tools(FakeEmployeeIdSettingsRepository());

      await provider.loadOptions();

      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(provider.locations, hasLength(3));
      expect(provider.departments, hasLength(2));
      expect(provider.locationId, 3);
      expect(provider.departmentId, isNull);
    });

    test('a failed load keeps the message and can be retried', () async {
      final repo = FakeEmployeeIdSettingsRepository()
        ..optionsError = apiError('No locations');
      final provider = tools(repo);

      await provider.loadOptions();
      expect(provider.optionsStatus, DataUiStatus.error);
      expect(provider.optionsError, 'No locations');

      repo.optionsError = null;
      await provider.loadOptions();
      expect(provider.optionsStatus, DataUiStatus.loaded);
      expect(provider.locationId, 3);
    });

    test('a search asks the server and replaces the list', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = tools(repo);
      await provider.loadOptions();

      await provider.searchLocations('rampura');

      expect(repo.optionRequests.last.list, 'locations');
      expect(repo.optionRequests.last.search, 'rampura');
      expect(provider.locations.map((l) => l.id), [2]);
    });

    test('Load More appends the next page', () async {
      final repo = FakeEmployeeIdSettingsRepository(optionPageSize: 2);
      final provider = tools(repo);
      await provider.loadOptions();
      expect(provider.locations, hasLength(2));
      expect(provider.locationsHasMore, isTrue);

      await provider.loadMoreLocations();

      expect(provider.locations, hasLength(3));
      expect(provider.locationsHasMore, isFalse);
      expect(repo.optionRequests.last.page, 2);
    });

    test('a location is required, a department is not', () async {
      final provider = tools(FakeEmployeeIdSettingsRepository());
      await provider.loadOptions();

      provider.selectLocation(null);
      expect(provider.locationId, 3);

      provider.selectDepartment(11);
      expect(provider.departmentId, 11);
      provider.selectDepartment(null);
      expect(provider.departmentId, isNull);
    });

    test(
      'a preview is asked for the picked scope and pins the settings',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = tools(repo);
        await provider.loadOptions();
        provider.selectDepartment(11);

        await provider.runPreview();

        final request = repo.previews.single;
        expect(request.location, 3);
        expect(request.department, 11);
        expect(request.company, 1);
        expect(request.setting, 5);
        expect(provider.preview?.previewId, 'PRV-L3-D11');
        expect(provider.previewStatus, DataUiStatus.loaded);
      },
    );

    testWidgets('generating replaces a preview, and the other way round', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = tools(repo);
      await provider.loadOptions();

      await provider.runPreview();
      expect(provider.preview, isNotNull);

      await provider.runGenerate();
      await _settleToasts(tester);
      expect(provider.generated?.employeeId, 'TCL1010013');
      expect(provider.preview, isNull);
      expect(repo.generations.single.location, 3);

      await provider.runPreview();
      expect(provider.preview, isNotNull);
      expect(provider.generated, isNull);
    });

    test(
      'changing the selection drops the results that described the old one',
      () async {
        final provider = tools(FakeEmployeeIdSettingsRepository());
        await provider.loadOptions();
        await provider.runPreview();
        await provider.analyzeSpecific();

        provider.selectLocation(2);

        expect(provider.preview, isNull);
        expect(provider.previewStatus, DataUiStatus.initial);
        expect(provider.specific, isNull);
      },
    );

    testWidgets('a failed preview is toasted and leaves no result', (
      tester,
    ) async {
      await _withToasts(tester);
      final repo = FakeEmployeeIdSettingsRepository()
        ..toolError = apiError('No ID prefix');
      final provider = tools(repo);
      await provider.loadOptions();

      await provider.runPreview();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('No ID prefix'), findsOneWidget);
      await _settleToasts(tester);

      expect(provider.previewStatus, DataUiStatus.error);
      expect(provider.preview, isNull);
    });

    test('the tools do nothing without a location', () async {
      final repo = FakeEmployeeIdSettingsRepository(locations: []);
      final provider = tools(repo);
      await provider.loadOptions();

      await provider.runPreview();
      await provider.runGenerate();
      await provider.analyzeSpecific();

      expect(provider.locationId, isNull);
      expect(repo.previews, isEmpty);
      expect(repo.generations, isEmpty);
      expect(repo.specificAnalyses, isEmpty);
    });

    test('the analysis loads once per request and keeps its error', () async {
      final repo = FakeEmployeeIdSettingsRepository();
      final provider = tools(repo);

      await provider.loadAnalysis();

      expect(repo.analyzed, [5]);
      expect(provider.analysis?.combinations, hasLength(2));
      expect(provider.analysis?.totalMatching, 12);

      repo.analyzeError = apiError('Cannot read employees');
      await provider.loadAnalysis();
      expect(provider.analysisStatus, DataUiStatus.error);
      expect(provider.analysisError, 'Cannot read employees');
    });

    test(
      'one combination: the next number is derived from the start',
      () async {
        final repo = FakeEmployeeIdSettingsRepository();
        final provider = tools(repo, startingNumber: 100);
        await provider.loadOptions();

        await provider.analyzeSpecific();

        expect(repo.specificAnalyses.single.location, 3);
        expect(provider.specific?.maxNumber, 12);
        // Highest + 1 is 13, but the sequence starts at 100.
        expect(provider.specificNextNumber, 100);
      },
    );

    test('a network failure gets the generic message', () async {
      final provider = EmployeeIdToolsProvider(
        repository: ThrowingIdSettingsRepository(),
        settingId: 5,
        companyId: 1,
      );

      await provider.loadOptions();
      await provider.loadAnalysis();

      expect(provider.optionsError, contains('Network error'));
      expect(provider.analysisError, contains('Network error'));
    });
  });
}
