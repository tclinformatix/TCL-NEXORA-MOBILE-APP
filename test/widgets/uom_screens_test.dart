import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/uom_details_screen.dart';
import 'package:nexora/screens/inventoryManagement/uom_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../helpers/requisition_fixtures.dart' show ApiCall, FakeDownloadManager;
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;
import '../helpers/uom_fixtures.dart';

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder _button(String label) => find.widgetWithText(ElevatedButton, label);

Iterable<ApiCall> _writes(FakeUomApi api) =>
    api.calls.where((c) => c.method != 'GET');

Iterable<ApiCall> _reads(FakeUomApi api, String endpoint) =>
    api.calls.where((c) => c.method == 'GET' && c.endpoint == endpoint);

/// The card menu of the unit called [name].
Future<void> _cardMenu(WidgetTester tester, String name) =>
    tap(tester, find.byTooltip('Actions for $name'));

/// Taps and pumps only while the toast it raises is still up.
Future<void> _tapForToast(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The confirmation dialog's own button, not one behind it.
Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

void main() {
  late FakeUomApi api;

  setUp(() => api = FakeUomApi());

  group('the list', () {
    testWidgets('shows the own company\'s units, name and symbol', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen());

      expect(find.text('Unit of Measurement'), findsOneWidget);
      expect(find.text('Kilogram'), findsOneWidget);
      expect(find.text('KG'), findsOneWidget);
      expect(find.text('Metre'), findsOneWidget);
      final query = _reads(api, ApiEndpoints.uomList).single.query;
      expect(query['company_id'], ownCompanyId);
      expect(query['page'], 1);
    });

    testWidgets('searches by name or symbol', (tester) async {
      await openUomPage(tester, api, const UomScreen());

      await tester.enterText(find.byType(EditableText).first, 'metre');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Metre'), findsOneWidget);
      expect(find.text('Kilogram'), findsNothing);
      expect(_reads(api, ApiEndpoints.uomList).last.query['search'], 'metre');

      await tester.enterText(find.byType(EditableText).first, 'zzz');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('No units match this search.'), findsOneWidget);
    });

    testWidgets('says when the company has no units', (tester) async {
      api.rows = [];
      await openUomPage(tester, api, const UomScreen());

      expect(
        find.text('No Unit of Measurement Records Found.'),
        findsOneWidget,
      );
    });

    testWidgets('shows the server\'s refusal and reads again on retry', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomList] = 'The units are unavailable.';
      await openUomPage(tester, api, const UomScreen());

      expect(find.text('The units are unavailable.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('Kilogram'), findsOneWidget);
    });

    testWidgets('a card opens the unit, and the list reads again after', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen());

      await tap(tester, find.text('Kilogram'));
      expect(
        find.text('opened ${AppRoutes.unitOfMeasurementDetails} $uomId'),
        findsOneWidget,
      );

      api.rows = [uomRowJson(name: 'Kilo')];
      AppRoutes.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Kilo'), findsOneWidget);
    });

    testWidgets('a user who may not view sees no units and no actions', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen(), denied: {'view'});

      expect(find.text('Kilogram'), findsNothing);
      expect(find.byTooltip('Bulk'), findsNothing);
      expect(find.byTooltip('Export'), findsNothing);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(_reads(api, ApiEndpoints.uomList), isEmpty);
    });
  });

  group('creating', () {
    testWidgets('sends the company, name and symbol, then opens the unit', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen());

      await tapFabAction(tester, 'Create UOM');
      await tester.enterText(_field('UOM Name'), '  Litre ');
      await tester.enterText(_field('Symbol'), 'L');
      await tap(tester, _button('Create UOM'));

      final write = _writes(api).single;
      expect(write.method, 'POST');
      expect(write.endpoint, ApiEndpoints.uomCreate);
      expect(write.data, {
        'company': ownCompanyId,
        'name': 'Litre',
        'symbol': 'L',
      });
      expect(
        find.text('opened ${AppRoutes.unitOfMeasurementDetails} uom-9'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('needs both a name and a symbol', (tester) async {
      await openUomPage(tester, api, const UomScreen());
      await tapFabAction(tester, 'Create UOM');

      await tester.enterText(_field('UOM Name'), 'Litre');
      await tester.enterText(_field('Symbol'), '   ');
      await _tapForToast(tester, _button('Create UOM'));

      expect(find.text('Name and Symbol are required.'), findsOneWidget);
      expect(_writes(api), isEmpty);
      expect(_button('Create UOM'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('keeps the form open and says why the server refused', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomCreate] =
          "Unit of measure with name 'Litre' already exists for this company.";
      await openUomPage(tester, api, const UomScreen());
      await tapFabAction(tester, 'Create UOM');

      await tester.enterText(_field('UOM Name'), 'Litre');
      await tester.enterText(_field('Symbol'), 'L');
      await _tapForToast(tester, _button('Create UOM'));

      expect(
        find.text(
          "Unit of measure with name 'Litre' already exists for this company.",
        ),
        findsOneWidget,
      );
      expect(_button('Create UOM'), findsOneWidget);
      expect(_field('UOM Name'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a name stops at the hundred characters the server holds', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen());
      await tapFabAction(tester, 'Create UOM');

      await tester.enterText(_field('UOM Name'), 'x' * 130);
      await tester.enterText(_field('Symbol'), 'y' * 130);
      await tap(tester, _button('Create UOM'));

      final data = _writes(api).single.data!;
      expect(data['name'], 'x' * 100);
      expect(data['symbol'], 'y' * 100);
      await settleToasts(tester);
    });

    testWidgets('is not offered without the create permission', (tester) async {
      await openUomPage(tester, api, const UomScreen(), denied: {'create'});

      expect(find.byTooltip('Create UOM'), findsNothing);
      // The one action left is the button itself.
      expect(find.byTooltip('View All History'), findsOneWidget);
    });
  });

  group('the card menu', () {
    testWidgets('deletes after asking', (tester) async {
      await openUomPage(tester, api, const UomScreen());

      await _cardMenu(tester, 'Metre');
      await tap(tester, find.text('Delete'));
      expect(
        find.text('Are you sure you want to delete "Metre"?'),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(_writes(api), isEmpty);

      await _cardMenu(tester, 'Metre');
      await tap(tester, find.text('Delete'));
      api.rows = [uomRowJson()];
      await _tapForToast(tester, _confirm('Delete'));

      expect(_writes(api).single.endpoint, ApiEndpoints.uomDelete('uom-2'));
      expect(find.text('UOM deleted successfully'), findsOneWidget);
      expect(find.text('Metre'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a unit in use stays, with the server\'s reason', (
      tester,
    ) async {
      api.failures[ApiEndpoints.uomDelete(uomId)] =
          "Cannot delete UOM 'Kilogram'. It is currently in use by one or "
          'more items.';
      await openUomPage(tester, api, const UomScreen());

      await _cardMenu(tester, 'Kilogram');
      await tap(tester, find.text('Delete'));
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('currently in use'), findsOneWidget);
      expect(find.text('Kilogram'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opens the unit\'s history', (tester) async {
      await openUomPage(tester, api, const UomScreen());

      await _cardMenu(tester, 'Kilogram');
      await tap(tester, find.text('View History'));

      expect(_reads(api, ApiEndpoints.uomHistoryById(uomId)), hasLength(1));
      expect(find.text('UOM History'), findsOneWidget);
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openUomPage(
        tester,
        api,
        const UomScreen(),
        denied: {'delete', 'audit-view', 'audit-view-model'},
      );

      expect(find.byTooltip('Actions for Kilogram'), findsNothing);
      expect(find.byTooltip('View All History'), findsNothing);
      expect(find.byTooltip('Create UOM'), findsOneWidget);
    });

    testWidgets('the floating button opens every unit\'s history', (
      tester,
    ) async {
      await openUomPage(tester, api, const UomScreen());

      await tapFabAction(tester, 'View All History');

      expect(_reads(api, ApiEndpoints.uomHistory), hasLength(1));
    });
  });

  group('export', () {
    for (final (label, segment, extension) in const [
      ('Export PDF', 'pdf', 'pdf'),
      ('Export Excel', 'excel', 'xlsx'),
    ]) {
      testWidgets('$label saves the company\'s report', (tester) async {
        final downloads = FakeDownloadManager();
        await openUomPage(tester, api, const UomScreen(), downloads: downloads);

        await tap(tester, find.byTooltip('Export'));
        await _tapForToast(tester, find.text(label));

        final saved = downloads.downloads.single;
        expect(
          saved.url,
          'erp:/inventory-management/reports/uom/$segment/'
          '?company_id=$ownCompanyId',
        );
        expect(saved.fileName, startsWith('UnitsOfMeasurement_'));
        expect(saved.fileName, endsWith('.$extension'));
        expect(find.textContaining('Exported: '), findsOneWidget);
        await settleToasts(tester);
      });
    }

    testWidgets('says when the file could not be saved', (tester) async {
      final downloads = FakeDownloadManager()..fails = true;
      await openUomPage(tester, api, const UomScreen(), downloads: downloads);

      await tap(tester, find.byTooltip('Export'));
      await _tapForToast(tester, find.text('Export PDF'));

      expect(find.text('Failed to export the report'), findsOneWidget);
      // The menu can be used again.
      downloads.fails = false;
      await settleToasts(tester);
      await tap(tester, find.byTooltip('Export'));
      await tap(tester, find.text('Export PDF'));
      expect(downloads.downloads, hasLength(1));
      await settleToasts(tester);
    });

    testWidgets('needs the inventory reports export permission', (
      tester,
    ) async {
      await openUomPage(
        tester,
        api,
        const UomScreen(),
        denied: {'inventory-reports:export'},
      );

      expect(find.byTooltip('Export'), findsNothing);
      expect(find.byTooltip('Bulk'), findsOneWidget);
    });
  });

  group('bulk upload', () {
    testWidgets('offers the three formats and downloads each template', (
      tester,
    ) async {
      final downloads = FakeDownloadManager();
      await openUomPage(tester, api, const UomScreen(), downloads: downloads);

      await tap(tester, find.byTooltip('Bulk'));
      await tap(tester, find.text('Bulk Upload'));

      expect(find.text('Bulk Upload UOM'), findsOneWidget);
      expect(
        find.textContaining(
          'Create units of measurement for Tanvir',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('One unit per row.'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(
        _reads(api, '${ApiEndpoints.uomBulkBaseUrl}/options/').single.query,
        containsPair('company_id', ownCompanyId),
      );

      await _tapForToast(tester, find.text('Download Excel Template'));
      expect(
        downloads.downloads.single.url,
        startsWith('erp:/inventory-management/uom/bulk/template/excel/?'),
      );
      expect(downloads.downloads.single.url, contains('spec=uom_create'));
      expect(
        downloads.downloads.single.fileName,
        'uom_bulk_upload_template.xlsx',
      );
      await settleToasts(tester);
    });

    testWidgets('offers only the formats the user may upload', (tester) async {
      await openUomPage(
        tester,
        api,
        const UomScreen(),
        denied: {'bulk-upload-excel', 'bulk-upload-json'},
      );

      await tap(tester, find.byTooltip('Bulk'));
      await tap(tester, find.text('Bulk Upload'));

      // One format leaves nothing to choose.
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Download CSV Template'), findsOneWidget);
    });

    testWidgets('without any upload permission only the history is offered', (
      tester,
    ) async {
      await openUomPage(
        tester,
        api,
        const UomScreen(),
        denied: {'bulk-upload-excel', 'bulk-upload-csv', 'bulk-upload-json'},
      );

      await tap(tester, find.byTooltip('Bulk'));
      expect(find.text('Bulk Upload'), findsNothing);
      expect(find.text('Upload History'), findsOneWidget);
    });

    testWidgets('lists the company\'s past uploads', (tester) async {
      api.uploads = [
        {
          'id': 'job-1',
          'status': 'COMPLETED',
          'status_display': 'Completed',
          'total_rows': 4,
          'committed_rows': 4,
          'original_filename': 'units.xlsx',
          'created_at': '2026-12-20T09:30:00+06:00',
          'created_by_name': 'Rahim Uddin',
        },
      ];
      await openUomPage(tester, api, const UomScreen());

      await tap(tester, find.byTooltip('Bulk'));
      await tap(tester, find.text('Upload History'));

      expect(find.text('UOM Bulk Upload History'), findsOneWidget);
      expect(find.textContaining('units.xlsx'), findsOneWidget);
      expect(
        _reads(api, '${ApiEndpoints.uomBulkBaseUrl}/history/').single.query,
        containsPair('company_id', ownCompanyId),
      );
    });
  });

  group('the record page', () {
    testWidgets('shows the unit and its conversion rules', (tester) async {
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      expect(find.text('UOM Specifications'), findsOneWidget);
      expect(find.text('Kilogram'), findsWidgets);
      expect(find.text('KG'), findsOneWidget);
      expect(find.text('Conversion Rules'), findsOneWidget);
      expect(find.text('Conversions From This Unit'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Conversions To This Unit'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('renames the unit and reads it again', (tester) async {
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      await tapFabAction(tester, 'Edit UOM');
      expect(find.text('Edit UOM'), findsOneWidget);
      // The form starts with what the unit holds.
      expect(find.text('Kilogram'), findsWidgets);
      await tester.enterText(_field('UOM Name'), 'Kilogramme');
      api.record = uomRecordJson(name: 'Kilogramme');
      await tap(tester, _button('Save Changes'));
      // Saving an existing record is confirmed, as everywhere in the app.
      await _tapForToast(tester, _confirm('Save'));

      final write = _writes(api).single;
      expect(write.method, 'PATCH');
      expect(write.endpoint, ApiEndpoints.uomUpdate(uomId));
      expect(write.data, {'name': 'Kilogramme', 'symbol': 'KG'});
      expect(find.text('UOM updated successfully'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Kilogramme'), findsWidgets);
      await settleToasts(tester);
    });

    testWidgets('a rename that is not confirmed sends nothing', (tester) async {
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      await tapFabAction(tester, 'Edit UOM');
      await tester.enterText(_field('UOM Name'), 'Kilogramme');
      await tap(tester, _button('Save Changes'));
      await tap(tester, _confirm('Cancel'));

      expect(_writes(api), isEmpty);
      expect(_field('UOM Name'), findsOneWidget);
    });

    testWidgets('deletes the unit and goes back', (tester) async {
      await openUomPage(tester, api, const UomScreen());
      AppRoutes.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const UomDetailsScreen(id: uomId),
        ),
      );
      await tester.pumpAndSettle();

      await tapFabAction(tester, 'Delete UOM');
      await tap(tester, _confirm('Delete'));

      expect(_writes(api).single.endpoint, ApiEndpoints.uomDelete(uomId));
      expect(find.byType(UomDetailsScreen), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('stays when the unit is in use', (tester) async {
      api.failures[ApiEndpoints.uomDelete(uomId)] =
          "Cannot delete UOM 'Kilogram'. It is currently in use by one or "
          'more items.';
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      await tapFabAction(tester, 'Delete UOM');
      await _tapForToast(tester, _confirm('Delete'));

      expect(find.textContaining('currently in use'), findsOneWidget);
      expect(find.byType(UomDetailsScreen), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opens its history', (tester) async {
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      await tapFabAction(tester, 'Audit History');

      expect(_reads(api, ApiEndpoints.uomHistoryById(uomId)), hasLength(1));
    });

    testWidgets('offers only what the user may do', (tester) async {
      await openUomPage(
        tester,
        api,
        const UomDetailsScreen(id: uomId),
        denied: {'update', 'delete', 'audit-view'},
      );

      expect(find.text('UOM Specifications'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
      expect(find.byTooltip('Edit UOM'), findsNothing);
    });

    testWidgets('a user who may not view reads nothing', (tester) async {
      await openUomPage(
        tester,
        api,
        const UomDetailsScreen(id: uomId),
        denied: {'view'},
      );

      expect(find.text('UOM Specifications'), findsNothing);
      expect(_reads(api, ApiEndpoints.uomDetails(uomId)), isEmpty);
    });

    testWidgets('shows why it could not be read, and retries', (tester) async {
      api.failures[ApiEndpoints.uomDetails(uomId)] = 'No such unit.';
      await openUomPage(tester, api, const UomDetailsScreen(id: uomId));

      expect(find.text('No such unit.'), findsOneWidget);

      api.failures.clear();
      await tap(tester, find.text('Retry'));
      expect(find.text('UOM Specifications'), findsOneWidget);
    });
  });
}
