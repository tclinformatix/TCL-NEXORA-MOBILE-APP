import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/assetManagement/asset_fuel_log_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_fuel_log_screen.dart';
import 'package:nexora/screens/assetManagement/asset_maintenance_plan_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_maintenance_plan_screen.dart';
import 'package:nexora/screens/assetManagement/asset_meter_reading_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_meter_reading_screen.dart';
import 'package:nexora/screens/assetManagement/asset_work_log_details_screen.dart';
import 'package:nexora/screens/assetManagement/asset_work_log_screen.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/general/no_permission.dart';

import '../helpers/asset_log_fixtures.dart';
import '../helpers/asset_setup_fixtures.dart';
import '../helpers/requisition_test_app.dart'
    show settleToasts, tap, tapFabAction;

Finder _field(String label) => find.byWidgetPredicate(
  (w) => w is CustomTextFormField && (w.label?.startsWith(label) ?? false),
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(of: _field(label), matching: find.byType(EditableText)),
    text,
  );
  await tester.pumpAndSettle();
}

/// Opens the dropdown that shows [placeholder] and picks [value].
Future<void> _pick(
  WidgetTester tester,
  String placeholder,
  String value,
) async {
  await tap(tester, find.text(placeholder).first);
  await tap(tester, find.text(value).last);
}

/// Picks the date or time a field opens on, which is now.
Future<void> _pickNow(WidgetTester tester, String label) async {
  await tap(tester, _field(label));
  await tap(tester, find.text('OK'));
}

Future<void> _submit(WidgetTester tester, String label) =>
    tap(tester, find.widgetWithText(ElevatedButton, label));

Future<void> _confirm(WidgetTester tester, String label) => tap(
  tester,
  find
      .descendant(of: find.byType(AlertDialog), matching: find.text(label))
      .last,
);

Future<void> _expectRefused(
  WidgetTester tester,
  FakeAssetLogApi api,
  String submit,
  String message,
) async {
  final before = find.text(message).evaluate().length;
  await tester.tap(find.widgetWithText(ElevatedButton, submit));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(message), findsNWidgets(before + 1));
  expect(api.writes, isEmpty);
  await settleToasts(tester);
}

/// A details page over a page to go back to.
class _Launcher extends StatelessWidget {
  final Widget page;
  final String label;

  const _Launcher(this.page, this.label);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => page)),
      child: Text(label),
    ),
  );
}

final _datePattern = matches(RegExp(r'^\d{4}-\d{2}-\d{2}$'));
final _timePattern = matches(RegExp(r'^\d{2}:\d{2}:00$'));

void main() {
  group('Meter readings', () {
    const list = AssetMeterReadingScreen();
    const details = AssetMeterReadingDetailsScreen(id: '71');

    testWidgets('lists the readings in cards', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);

      expect(find.text('Excavator'), findsNWidgets(2));
      expect(find.text('EXC-0001'), findsNWidgets(2));
      expect(find.text('Hour Meter'), findsOneWidget);
      expect(find.text('Odometer'), findsOneWidget);
      expect(
        find.text('Reading: 1,250.500', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        api.callsTo(ApiEndpoints.assetMeterReadingFetch).single.query,
        containsPair('company_id', ownCompanyId),
      );
    });

    testWidgets('opens a reading', (tester) async {
      await openAssetPage(tester, FakeAssetLogApi(), list);
      await tap(tester, find.text('Excavator').first);

      expect(
        find.text('opened ${AppRoutes.assetMeterReadingDetails} 71'),
        findsOneWidget,
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Assets', 'Excavator (EXC-0001)');
      await _pick(tester, 'All Meter Types', 'Odometer');
      await _pickNow(tester, 'Date From');

      final query = api.callsTo(ApiEndpoints.assetMeterReadingFetch).last.query;
      expect(query['asset_id'], '5');
      expect(query['meter_type'], 'ODOMETER');
      expect(query['date_from'], _datePattern);

      await tap(tester, find.text('Reset Filters'));
      expect(
        api.callsTo(ApiEndpoints.assetMeterReadingFetch).last.query.keys,
        unorderedEquals(['company_id', 'page', 'page_size']),
      );
    });

    testWidgets('only offers to delete one no work log uses', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);

      await tap(tester, find.byTooltip('Actions for Excavator').first);
      expect(find.text('Delete'), findsOneWidget);
      await tap(tester, find.text('Delete'));
      await _confirm(tester, 'Delete');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMeterReadingDelete('71'),
      );
      await settleToasts(tester);
    });

    testWidgets('says so when there are none', (tester) async {
      final api = FakeAssetLogApi()..meters = [];
      await openAssetPage(tester, api, list);

      expect(find.text('There are no meter readings yet.'), findsOneWidget);
    });

    testWidgets('shows nothing without permission to view', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(
        tester,
        api,
        list,
        denied: {'asset-meter-reading:view'},
      );

      expect(find.byType(NoPermissionDialog), findsOneWidget);
      expect(api.callsTo(ApiEndpoints.assetMeterReadingFetch), isEmpty);
    });

    testWidgets('is recorded and opened', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Meter Reading');

      await _expectRefused(tester, api, 'Record Reading', 'Select an asset');
      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      await _expectRefused(
        tester,
        api,
        'Record Reading',
        'Enter the reading value',
      );
      await _enter(tester, 'Reading Value', '1300.5');
      await _submit(tester, 'Record Reading');

      expect(api.writes.single.endpoint, ApiEndpoints.assetMeterReadingCreate);
      expect(api.writes.single.data, {
        'asset': '5',
        'meter_type': 'HOUR_METER',
        'reading_value': 1300.5,
        'source_note': '',
      });
      expect(
        find.text('opened ${AppRoutes.assetMeterReadingDetails} 99'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('shows the reading in cards', (tester) async {
      await openAssetPage(tester, FakeAssetLogApi(), details);

      expect(find.text('Reading Overview'), findsOneWidget);
      expect(find.text('1,250.500'), findsOneWidget);
      expect(find.text('Hour Meter'), findsOneWidget);
      expect(find.text('Read at the start of the shift'), findsOneWidget);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, details);
      await tapFabAction(tester, 'Edit Meter Reading');

      await _expectRefused(tester, api, 'Save Changes', 'Nothing has changed');
      await _enter(tester, 'Reading Value', '1260');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMeterReadingUpdate('71'),
      );
      expect(api.writes.single.data, {'reading_value': 1260.0});
      expect(
        api.callsTo(ApiEndpoints.assetMeterReadingFetchById('71')),
        hasLength(2),
      );
      await settleToasts(tester);
    });

    testWidgets('cannot be deleted once a work log uses it', (tester) async {
      final api = FakeAssetLogApi()..meter = meterReadingJson(canDelete: false);
      await openAssetPage(tester, api, details);

      await tap(tester, find.byTooltip('Open Actions'));
      expect(find.byTooltip('Delete Meter Reading'), findsNothing);
      expect(find.byTooltip('Edit Meter Reading'), findsOneWidget);
    });

    testWidgets('is deleted and goes back', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(
        tester,
        api,
        const _Launcher(details, 'Open reading'),
      );
      await tap(tester, find.text('Open reading'));

      await tapFabAction(tester, 'Delete Meter Reading');
      await _confirm(tester, 'Delete');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMeterReadingDelete('71'),
      );
      expect(find.text('Open reading'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('offers a retry when it cannot load', (tester) async {
      final api = FakeAssetLogApi()
        ..failures[ApiEndpoints.assetMeterReadingFetchById('71')] = 'Gone';
      await openAssetPage(tester, api, details);

      expect(find.text('Gone'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Fuel logs', () {
    const list = AssetFuelLogScreen();
    const details = AssetFuelLogDetailsScreen(id: '81');

    testWidgets('lists the logs with the totals above them', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);

      expect(find.text('Excavator'), findsOneWidget);
      expect(find.text('Diesel'), findsOneWidget);
      expect(
        find.text('Total Cost: 4,400.000', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Supplier: Padma Oil', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Slip No: SL-77', findRichText: true), findsOneWidget);
      expect(find.text('Total Fuel Cost'), findsOneWidget);
      expect(find.text('9,000.000'), findsOneWidget);
      expect(find.text('Filtered Fuel Cost'), findsNothing);
    });

    testWidgets('shows what the filters keep once there are some', (
      tester,
    ) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Fuel Types', 'Diesel');

      expect(
        api.callsTo(ApiEndpoints.assetFuelLogFetch).last.query['fuel_type'],
        'DIESEL',
      );
      expect(find.text('Filtered Fuel Cost'), findsOneWidget);
    });

    testWidgets('is recorded with its total worked out', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Fuel Log');

      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      await _pickNow(tester, 'Fuel Date');
      await _enter(tester, 'Quantity', '40');
      await _enter(tester, 'Rate Per Unit', '110');
      expect(find.text('4,400.000'), findsOneWidget);
      await _expectRefused(tester, api, 'Record Fuel', 'Select the supplier');
      await _pick(tester, 'Select the supplier', 'Padma Oil');
      await _expectRefused(tester, api, 'Record Fuel', 'Enter the slip number');
      await _enter(tester, 'Slip No', 'SL-1');
      await _submit(tester, 'Record Fuel');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.assetFuelLogCreate);
      expect(write.data, {
        'asset': '5',
        'fuel_date': _datePattern,
        'fuel_type': 'GASOLINE_PETROL',
        'quantity': 40.0,
        'unit': 'LTR',
        'rate_per_unit': 110.0,
        'supplier': '3',
        'slip_no': 'SL-1',
        'notes': '',
      });
      expect(
        find.text('opened ${AppRoutes.assetFuelLogDetails} 99'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('does not take a quantity of zero', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Fuel Log');
      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      await _pickNow(tester, 'Fuel Date');
      await _enter(tester, 'Quantity', '0');

      await _expectRefused(
        tester,
        api,
        'Record Fuel',
        'Enter a quantity above zero',
      );
    });

    testWidgets('shows the log in cards', (tester) async {
      await openAssetPage(tester, FakeAssetLogApi(), details);

      expect(find.text('Fuel Overview'), findsOneWidget);
      expect(find.text('40.000 Ltr'), findsOneWidget);
      expect(find.text('Padma Oil'), findsOneWidget);
      expect(find.text('Filled at the site tank'), findsOneWidget);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, details);
      await tapFabAction(tester, 'Edit Fuel Log');

      await _enter(tester, 'Slip No', 'SL-78');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.endpoint, ApiEndpoints.assetFuelLogUpdate('81'));
      expect(api.writes.single.data, {'slip_no': 'SL-78'});
      await settleToasts(tester);
    });

    testWidgets('is deleted and goes back', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, const _Launcher(details, 'Open log'));
      await tap(tester, find.text('Open log'));

      await tapFabAction(tester, 'Delete Fuel Log');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.endpoint, ApiEndpoints.assetFuelLogDelete('81'));
      expect(find.text('Open log'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Work logs', () {
    const list = AssetWorkLogScreen();
    const details = AssetWorkLogDetailsScreen(id: '91');

    testWidgets('lists the logs with the run hours above them', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);

      expect(find.text('Excavator'), findsOneWidget);
      expect(
        find.text('Time: 08:00 – 16:30', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Run Hours: 8.500', findRichText: true), findsOneWidget);
      expect(
        find.text('Project: Road Works', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Operator: Rahim Uddin', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Total Run Hours'), findsOneWidget);
      expect(find.text('120.500'), findsOneWidget);
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Assets', 'Excavator (EXC-0001)');
      await _pick(tester, 'All Projects', 'Road Works (PRJ-2)');
      await _pick(tester, 'All Operators', 'Rahim Uddin (101)');
      await _pickNow(tester, 'Date To');

      final query = api.callsTo(ApiEndpoints.assetWorkLogFetch).last.query;
      expect(query['asset_id'], '5');
      expect(query['project_id'], 'PRJ-2');
      expect(query['operator_id'], '101');
      expect(query['date_to'], _datePattern);
    });

    testWidgets("is booked against the asset's own readings", (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Work Log');

      expect(find.text('Select the asset first'), findsNWidgets(2));
      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      final readings = api
          .callsTo(ApiEndpoints.assetWorkLogUtils)
          .where((c) => c.query['asset_id'] == '5');
      expect(readings, hasLength(1));
      expect(readings.single.query['company_id'], ownCompanyId);

      await _pick(tester, 'Select one', 'Hour Meter · 1250.500 · 2026-12-01');
      await _pick(tester, 'Select one', 'Diesel · 40.000 Ltr · 2026-12-02');
      await _pickNow(tester, 'Work Date');
      await _pickNow(tester, 'Start Time');
      await _pickNow(tester, 'End Time');
      expect(find.text('24.000'), findsOneWidget);
      await _enter(tester, 'Start Meter', '1250');
      await _enter(tester, 'End Meter', '1258.5');
      await _pick(tester, 'Select the project', 'Road Works (PRJ-2)');
      await _expectRefused(
        tester,
        api,
        'Record Work',
        'Describe the work done',
      );
      await _enter(tester, 'Work Description', 'Levelled the road');
      await _submit(tester, 'Record Work');

      final write = api.writes.single;
      expect(write.endpoint, ApiEndpoints.assetWorkLogCreate);
      expect(write.data, {
        'asset': '5',
        'asset_meter_reading': '71',
        'asset_fuel_reading': '81',
        'work_date': _datePattern,
        'start_time': _timePattern,
        'end_time': _timePattern,
        'start_meter': 1250.0,
        'end_meter': 1258.5,
        'project': 'PRJ-2',
        'cost_center': null,
        'operator': null,
        'work_description': 'Levelled the road',
        'remarks': '',
      });
      expect(
        // The list hands over its company, for the edit to offer readings.
        find.text(
          'opened ${AppRoutes.assetWorkLogDetails} {id: 99, companyId: $ownCompanyId}',
        ),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('asks for a reading before it is saved', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Work Log');
      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');

      await _expectRefused(
        tester,
        api,
        'Record Work',
        'Select the meter reading. Record one first if the asset has none',
      );
    });

    testWidgets('shows the log in cards', (tester) async {
      await openAssetPage(tester, FakeAssetLogApi(), details);

      expect(find.text('Work Overview'), findsOneWidget);
      expect(find.text('08:00 – 16:30'), findsOneWidget);
      expect(find.text('1,258.500'), findsOneWidget);
      expect(find.text('Road Works'), findsOneWidget);
      expect(find.text('Levelled the access road'), findsOneWidget);
      expect(find.text('Light rain after noon'), findsOneWidget);
    });

    testWidgets('sends only what an edit changed', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, details);
      await tapFabAction(tester, 'Edit Work Log');

      // Opened without its list, so the readings cannot be offered again.
      expect(find.text('#71'), findsWidgets);
      await _enter(tester, 'Remarks', 'Dry all day');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(api.writes.single.endpoint, ApiEndpoints.assetWorkLogUpdate('91'));
      expect(api.writes.single.data, {'remarks': 'Dry all day'});
      await settleToasts(tester);
    });

    testWidgets('is deleted and goes back', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, const _Launcher(details, 'Open work'));
      await tap(tester, find.text('Open work'));

      await tapFabAction(tester, 'Delete Work Log');
      await _confirm(tester, 'Delete');

      expect(api.writes.single.endpoint, ApiEndpoints.assetWorkLogDelete('91'));
      expect(find.text('Open work'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('Maintenance plans', () {
    const list = AssetMaintenancePlanScreen();
    const details = AssetMaintenancePlanDetailsScreen(id: '101');

    testWidgets('lists the plans in cards', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);

      expect(find.text('Engine oil change'), findsOneWidget);
      expect(find.text('Track check'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(
        find.text('Interval: 90 days', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.text('Next Due: 30 Nov 2026', findRichText: true),
        findsNWidgets(2),
      );
    });

    testWidgets('filters by everything in the drawer', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tap(tester, find.byTooltip('Filters'));

      await _pick(tester, 'All Assets', 'Excavator (EXC-0001)');
      await _pick(tester, 'All Statuses', 'Overdue');
      await _pick(tester, 'All Plans', 'Active Only');

      final query = api
          .callsTo(ApiEndpoints.assetMaintenancePlanFetch)
          .last
          .query;
      expect(query['asset_id'], '5');
      expect(query['status'], 'OVERDUE');
      expect(query['active'], 'true');
    });

    testWidgets('is planned by days and opened', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Maintenance Plan');

      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      await _expectRefused(
        tester,
        api,
        'Create Plan',
        'Enter a plan name of up to 150 characters',
      );
      await _enter(tester, 'Plan Name', 'Greasing');
      await _expectRefused(
        tester,
        api,
        'Create Plan',
        'Enter the interval in days, above zero',
      );
      await _enter(tester, 'Interval (Days)', '30');
      await _submit(tester, 'Create Plan');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMaintenancePlanCreate,
      );
      expect(api.writes.single.data, {
        'asset': '5',
        'name': 'Greasing',
        'interval_days': 30,
        'interval_hours': null,
        'last_service_date': null,
        'last_service_hour_meter': null,
        'active': true,
      });
      expect(
        find.text('opened ${AppRoutes.assetMaintenancePlanDetails} 99'),
        findsOneWidget,
      );
      await settleToasts(tester);
    });

    testWidgets('can be planned by hours instead', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, list);
      await tapFabAction(tester, 'New Maintenance Plan');

      await _pick(tester, 'Select the asset', 'Excavator (EXC-0001)');
      await _enter(tester, 'Plan Name', 'Hydraulics');
      await tap(tester, find.text('Every N hours'));
      await _enter(tester, 'Interval (Hours)', '250');
      await _submit(tester, 'Create Plan');

      expect(api.writes.single.data, containsPair('interval_days', null));
      expect(api.writes.single.data, containsPair('interval_hours', 250.0));
      await settleToasts(tester);
    });

    testWidgets('shows the plan and how it stands', (tester) async {
      await openAssetPage(tester, FakeAssetLogApi(), details);

      expect(find.text('Plan Overview'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('90 days'), findsOneWidget);
      expect(find.text('30 Nov 2026'), findsOneWidget);
      expect(find.text('1,100.000 hrs'), findsOneWidget);
    });

    testWidgets('sends both intervals when it moves to hours', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, details);
      await tapFabAction(tester, 'Edit Maintenance Plan');

      await tap(tester, find.text('Every N hours'));
      await _enter(tester, 'Interval (Hours)', '250');
      await _submit(tester, 'Save Changes');

      expect(api.writes.single.method, 'PATCH');
      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMaintenancePlanUpdate('101'),
      );
      expect(api.writes.single.data, {
        'interval_days': null,
        'interval_hours': 250.0,
      });
      await settleToasts(tester);
    });

    testWidgets('is deleted and goes back', (tester) async {
      final api = FakeAssetLogApi();
      await openAssetPage(tester, api, const _Launcher(details, 'Open plan'));
      await tap(tester, find.text('Open plan'));

      await tapFabAction(tester, 'Delete Maintenance Plan');
      await _confirm(tester, 'Delete');

      expect(
        api.writes.single.endpoint,
        ApiEndpoints.assetMaintenancePlanDelete('101'),
      );
      expect(find.text('Open plan'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('hides the actions without permission', (tester) async {
      await openAssetPage(
        tester,
        FakeAssetLogApi(),
        details,
        denied: {
          'asset-maintenance-plan:update',
          'asset-maintenance-plan:delete',
          'asset-maintenance-plan:audit-view',
        },
      );

      expect(find.text('Plan Overview'), findsOneWidget);
      expect(find.byTooltip('Open Actions'), findsNothing);
    });
  });
}
