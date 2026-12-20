// Measures the app on a real device or desktop, in profile mode, on sample data
// (so two versions of the app can be compared): memory before and after a visit
// to 14 pages, and frame times while scrolling a long list and a long report.
//
//   python3 -m http.server 8791 --bind 127.0.0.1      # in the app's root
//   flutter drive --profile --driver test_driver/perf_test.dart \
//     --target integration_test/perf_tour_test.dart -d emulator-5556 \
//     --flavor staging --no-dds --dart-define=FIXTURES_URL=http://10.0.2.2:8791/
//
// PERF_OUT names the file the driver writes. On a desktop, --dart-define
// HEAP_SNAPSHOT=/abs/file also saves the heap after the visit.
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate' show Isolate;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:vm_service/vm_service_io.dart';

import '../test/helpers/employee_fixtures.dart' show employeeRowJson;
import '../test/helpers/fake_server.dart';
import '../test/helpers/route_arguments.dart';
import '../test/helpers/sample_backend.dart';
import '../test/helpers/signed_in_app.dart';

const _fixturesUrl = String.fromEnvironment('FIXTURES_URL');
const _snapshotFile = String.fromEnvironment('HEAP_SNAPSHOT');

/// One or two pages of every module.
const _pages = [
  AppRoutes.employeesEmployeeList,
  AppRoutes.employeesEmployeeDetails,
  AppRoutes.employeesAddEmployee,
  AppRoutes.company,
  AppRoutes.payrollRun,
  AppRoutes.salaryStructures,
  AppRoutes.loanManagement,
  AppRoutes.salaryAdvanceManagement,
  AppRoutes.employeeLeaveManagement,
  AppRoutes.attendanceRecords,
  AppRoutes.accountingVoucherManagement,
  AppRoutes.project,
  AppRoutes.requisitionList,
  AppRoutes.asset,
];

const _people = 300;

Future<void> _fetchFixtures() async {
  final client = HttpClient();
  final texts = <String, String>{};
  for (final path in [
    'test/fixtures/sample_backend.json',
    'test/fixtures/synthesized_backend.json',
  ]) {
    final request = await client.getUrl(Uri.parse('$_fixturesUrl$path'));
    final response = await request.close();
    texts[path] = await response.transform(utf8.decoder).join();
  }
  client.close();
  fixtureTexts = texts;
}

/// Three hundred employees, a page at a time as the server gives them.
FakeResponse _employeePage(RecordedRequest r) {
  final query = r.uri.queryParameters;
  final size = int.tryParse(query['page_size'] ?? '') ?? 20;
  final page = int.tryParse(query['page'] ?? '') ?? 1;
  final pages = (_people / size).ceil();
  return FakeResponse(200, {
    'count': _people,
    'next': page < pages ? 'next' : null,
    'previous': page > 1 ? 'previous' : null,
    'results': [
      for (var i = (page - 1) * size + 1; i <= page * size && i <= _people; i++)
        employeeRowJson(id: 'EMP-$i', name: 'Rahim Uddin $i'),
    ],
    'total_pages': pages,
    'current_page': page,
    'page_size': size,
  });
}

/// The sample report with its tables made 200 rows long.
Object? _longReport(Object? answer) {
  if (answer is! Map || answer['sections'] is! List) return answer;
  return {
    ...answer,
    'sections': [
      for (final section in answer['sections'] as List)
        if (section is Map && section['kind'] == 'table')
          {
            ...section,
            'rows': [
              for (var i = 0; i < 100; i++) ...(section['rows'] as List),
            ],
          }
        else
          section,
    ],
  };
}

/// What is in use after a full collection, in MB.
Future<Map<String, Object?>> _memory() async {
  final uri = (await developer.Service.getInfo()).serverWebSocketUri;
  var heap = <String, Object?>{};
  if (uri != null) {
    try {
      final service = await vmServiceConnectUri(uri.toString());
      final id = developer.Service.getIsolateId(Isolate.current)!;
      await service.getAllocationProfile(id, gc: true);
      final usage = await service.getMemoryUsage(id);
      heap = {
        'heap_mb': (usage.heapUsage ?? 0) / 1048576,
        'external_mb': (usage.externalUsage ?? 0) / 1048576,
      };
      await service.dispose();
    } on SocketException {
      // A phone run without --no-dds: only the process size is known.
    }
  }
  return {...heap, 'rss_mb': ProcessInfo.currentRss / 1048576};
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Flings the tallest vertical list on screen down and back.
Future<void> _scroll(WidgetTester tester) async {
  Finder? tallest;
  var height = 0.0;
  for (final element in find.byType(Scrollable).hitTestable().evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    if (axisDirectionToAxis(state.axisDirection) != Axis.vertical) continue;
    if (state.position.maxScrollExtent <= 0) continue;
    final size = element.size!.height;
    if (size > height) {
      height = size;
      tallest = find.byElementPredicate((e) => identical(e, element));
    }
  }
  if (tallest == null) throw StateError('nothing scrolls on this page');
  for (var i = 0; i < 5; i++) {
    await tester.fling(tallest, const Offset(0, -500), 3000);
    await tester.pumpAndSettle();
  }
  for (var i = 0; i < 5; i++) {
    await tester.fling(tallest, const Offset(0, 500), 3000);
    await tester.pumpAndSettle();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  if (_fixturesUrl.isNotEmpty) setUpAll(_fetchFixtures);

  testWidgets('memory and scrolling', (tester) async {
    signIn();
    final server = FakeServer();
    serveSampleData(server, change: _longReport);
    grantEverything(server);
    server.on('GET', ApiEndpoints.employeesFetch, _employeePage);
    // Layout overflows are the form factor gate's business.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) {
        onError?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = onError);

    final report = binding.reportData = <String, dynamic>{};
    await pumpSignedInApp(tester, server);
    await _settle(tester);
    report['memory_dashboard'] = await _memory();

    final navigator = AppRoutes.navigatorKey.currentState!;
    for (final route in _pages) {
      navigator.pushNamed(route, arguments: argumentsFor(route));
      await _settle(tester);
      navigator.popUntil((r) => r.isFirst);
      await tester.pump(const Duration(seconds: 1));
    }
    await _settle(tester);
    report['memory_after_pages'] = await _memory();
    if (_snapshotFile.isNotEmpty) {
      developer.NativeRuntime.writeHeapSnapshotToFile(_snapshotFile);
    }

    navigator.pushNamed(AppRoutes.employeesEmployeeList);
    await _settle(tester);
    await binding.watchPerformance(
      () => _scroll(tester),
      reportKey: 'scroll_employees',
    );
    navigator.popUntil((r) => r.isFirst);
    await _settle(tester);

    navigator.pushNamed(
      AppRoutes.employeeReport,
      arguments: argumentsFor(AppRoutes.employeeReport),
    );
    await _settle(tester);
    await binding.watchPerformance(
      () => _scroll(tester),
      reportKey: 'scroll_report',
    );
    navigator.popUntil((r) => r.isFirst);
    await _settle(tester);
  }, timeout: const Timeout(Duration(minutes: 8)));
}
