// Units of measurement, end to end: a unit is made, read on its own page,
// renamed, then a file of units is uploaded, checked and imported; the unit an
// item uses cannot be deleted, the new one can. A fake ERP keeps the units
// between the steps.
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/inventoryManagement/uom_details_screen.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';

import '../../test/helpers/cancelled_file_picker.dart';
import '../../test/helpers/fake_server.dart';
import '../../test/helpers/repository_harness.dart' show tempUpload;
import 'app_flows.dart';

/// An ERP that holds one unit, which an item is counted in, and takes more.
class UomBackend {
  final units = <Map<String, dynamic>>[_unit('uom-1', 'Piece', 'PCS')];
  final writes = <RecordedRequest>[];
  var _jobStatus = 'VALIDATED';

  static Map<String, dynamic> _unit(String id, String name, String symbol) => {
    'id': id,
    'company': 'c-1',
    'company_name': 'TCL',
    'name': name,
    'symbol': symbol,
  };

  Map<String, dynamic> get _job => {
    'data': {
      'id': 'job-1',
      'status': _jobStatus,
      'status_display': _jobStatus,
      'total_rows': 2,
      'valid_rows': 2,
      'committed_rows': _jobStatus == 'COMPLETED' ? 2 : 0,
      'progress_percent': 100,
    },
  };

  FakeResponse? _answer(RecordedRequest r) {
    const base = '/inventory-management/uom';
    if (r.path.endsWith('$base/utils/')) {
      return const FakeResponse(200, {
        'companies': [
          {'id': 'c-1', 'reference_id': 1, 'company_name': 'TCL'},
        ],
      });
    }
    if (r.path.endsWith('$base/fetch-uoms/')) {
      return FakeResponse(200, {
        'count': units.length,
        'total_pages': 1,
        'current_page': 1,
        'next': null,
        'results': units,
      });
    }
    if (r.method == 'POST' && r.path.endsWith('$base/create-uom/')) {
      writes.add(r);
      final body = r.body as Map;
      final name = body['name'] as String;
      if (units.any(
        (u) => '${u['name']}'.toLowerCase() == name.toLowerCase(),
      )) {
        return FakeResponse(400, {
          'error':
              'Validation error: {\'name\': [ErrorDetail(string="Unit of '
              "measure with name '$name' already exists for this "
              'company.", code=\'invalid\')]}',
        });
      }
      final unit = _unit('uom-2', name, body['symbol'] as String);
      units.add(unit);
      return FakeResponse(201, unit);
    }
    if (r.path.endsWith('$base/bulk/options/')) {
      return const FakeResponse(200, {
        'data': [
          {'key': 'uom_create', 'label': 'Units of Measurement'},
        ],
      });
    }
    if (r.path.endsWith('$base/bulk/upload/excel/')) {
      writes.add(r);
      return FakeResponse(200, _job);
    }
    if (r.path.endsWith('$base/bulk/job-1/status/')) {
      return FakeResponse(200, _job);
    }
    if (r.path.endsWith('$base/bulk/job-1/commit/')) {
      writes.add(r);
      _jobStatus = 'COMPLETED';
      units.addAll([
        _unit('uom-3', 'Box', 'BOX'),
        _unit('uom-4', 'Dozen', 'DZ'),
      ]);
      return FakeResponse(200, _job);
    }
    final record = RegExp(
      '$base/([^/]+)/(details|update-uom|delete-uom)/\$',
    ).firstMatch(r.path);
    if (record == null) return null;
    final id = record.group(1)!;
    final index = units.indexWhere((u) => u['id'] == id);
    if (index < 0) return const FakeResponse(404, {'detail': 'Gone'});
    switch ((r.method, record.group(2))) {
      case ('GET', 'details'):
        return FakeResponse(200, {
          ...units[index],
          'conversions_as_from_count': id == 'uom-1' ? 1 : 0,
          'conversions_as_to_count': 0,
        });
      case ('PATCH', 'update-uom'):
        writes.add(r);
        units[index] = {...units[index], ...r.body as Map<String, dynamic>};
        return FakeResponse(200, {'message': 'ok', 'data': units[index]});
      case ('DELETE', 'delete-uom'):
        writes.add(r);
        if (id == 'uom-1') {
          return const FakeResponse(400, {
            'error':
                "Cannot delete UOM 'Piece'. It is currently in use by one or "
                'more items.',
          });
        }
        units.removeAt(index);
        return const FakeResponse(200, {'message': 'Deleted'});
    }
    return null;
  }

  void install(FakeServer server) => server.handle(_answer);
}

/// A person who picks [file] in the system's file picker.
class _Picker extends CancelledFilePicker {
  final PlatformFile file;

  _Picker(this.file);

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => file;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // A toast from the last step may sit over what is tapped next.
  await clearToasts(tester);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the expandable button if it is shut, then picks [tooltip] from it.
Future<void> _fab(WidgetTester tester, String tooltip) async {
  await clearToasts(tester);
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Open Actions'));
    await settle(tester);
  }
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester);
}

/// The open button's backdrop covers the page: a tap beside it closes it.
Future<void> _closeFab(WidgetTester tester) async {
  if (find.byTooltip('Collapse Actions').evaluate().isEmpty) return;
  await tester.tapAt(const Offset(200, 400));
  await settle(tester);
}

/// Sending a file reads it from disk, which only happens outside the test's
/// own clock: gives it turns until the request has gone and been answered.
Future<void> _readFile(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w is CustomTextFormField && w.label == label,
  ),
  matching: find.byType(EditableText),
);

Finder _button(String label) => find.widgetWithText(ElevatedButton, label);

Finder _confirm(String label) => find
    .descendant(of: find.byType(AlertDialog), matching: find.text(label))
    .last;

void unitOfMeasurementFlows() {
  testWidgets('a unit is made, renamed, joined by an upload and deleted', (
    tester,
  ) async {
    final backend = UomBackend();
    final platformPicker = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = platformPicker);
    FilePickerPlatform.instance = _Picker(tempUpload('units.xlsx'));
    await startApp(tester, signedIn: true, configure: backend.install);

    AppRoutes.navigatorKey.currentState!.pushNamed(AppRoutes.unitOfMeasurement);
    await settle(tester);
    expect(find.text('Piece'), findsOneWidget);

    // ── A name already taken is refused, in the server's words ──────────────
    await _fab(tester, 'Create UOM');
    await tester.enterText(_field('UOM Name'), 'piece');
    await tester.enterText(_field('Symbol'), 'pc');
    await clearToasts(tester);
    await tester.tap(_button('Create UOM'));
    await settle(tester);
    expect(
      find.text(
        "Unit of measure with name 'piece' already exists for this company.",
      ),
      findsOneWidget,
    );

    // ── A new one is made and opens ─────────────────────────────────────────
    await tester.enterText(_field('UOM Name'), 'Carton');
    await tester.enterText(_field('Symbol'), 'CTN');
    await _tap(tester, _button('Create UOM'));

    expect(backend.writes.last.body, {
      'company': 'c-1',
      'name': 'Carton',
      'symbol': 'CTN',
    });
    expect(find.byType(UomDetailsScreen), findsOneWidget);
    expect(find.text('UOM Specifications'), findsOneWidget);

    // ── Renamed, after being asked ──────────────────────────────────────────
    await _fab(tester, 'Edit UOM');
    await tester.enterText(_field('UOM Name'), 'Master Carton');
    await _tap(tester, _button('Save Changes'));
    await _tap(tester, _confirm('Save'));

    expect(backend.writes.last.method, 'PATCH');
    expect(find.text('Master Carton'), findsWidgets);

    // The list behind has read it again.
    await clearToasts(tester);
    await _closeFab(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);
    expect(find.text('Master Carton'), findsOneWidget);
    // The button the form was opened from is still open over the list.
    await _closeFab(tester);

    // ── A file of units is checked, reviewed and imported ───────────────────
    await _tap(tester, find.byTooltip('Bulk'));
    await _tap(tester, find.text('Bulk Upload'));
    await _tap(tester, find.text('Choose File'));
    expect(find.text('units.xlsx'), findsOneWidget);
    await _tap(tester, _button('Upload & Check'));
    await _readFile(tester);
    await _tap(tester, find.text('Import 2 valid rows'));
    await _tap(tester, find.text('Done'));

    expect(find.text('Box'), findsOneWidget);
    expect(find.text('Dozen'), findsOneWidget);

    // ── The unit an item uses stays ─────────────────────────────────────────
    await _tap(tester, find.text('Piece'));
    await _fab(tester, 'Delete UOM');
    await tester.tap(_confirm('Delete'));
    await settle(tester);
    expect(find.textContaining('currently in use'), findsOneWidget);
    expect(find.byType(UomDetailsScreen), findsOneWidget);
    await clearToasts(tester);
    await _closeFab(tester);
    AppRoutes.navigatorKey.currentState!.pop();
    await settle(tester);

    // ── The new one goes ────────────────────────────────────────────────────
    await _tap(tester, find.byTooltip('Actions for Master Carton'));
    await _tap(tester, find.text('Delete'));
    await _tap(tester, _confirm('Delete'));

    expect(backend.writes.last.method, 'DELETE');
    expect(find.text('Master Carton'), findsNothing);
    await clearToasts(tester);
  });
}
