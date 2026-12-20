import 'dart:developer' as developer;
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:vm_service/vm_service.dart' show RPCError, VmService;
import 'package:vm_service/vm_service_io.dart';

VmService? _service;
String? _isolateId;
bool _unavailable = false;

/// Runs a full garbage collection, when the VM service is on: with
/// `--enable-vmservice`, or with `--coverage` (as CI runs).
///
/// A test VM gets none of the idle time a running app collects garbage in, so a
/// test that goes on for minutes (the page crawl) keeps everything it ever
/// allocated: a crawl's process grew to 2.5-4 GB while what it still used stayed
/// under 300 MB. Called between steps, it keeps such a test near its real size.
/// Without the service it does nothing.
Future<void> collectGarbage(WidgetTester tester) async {
  if (_unavailable) return;
  await tester.runAsync(() async {
    if (_service == null) {
      final uri = (await developer.Service.getInfo()).serverWebSocketUri;
      if (uri == null) {
        _unavailable = true;
        return;
      }
      _service = await vmServiceConnectUri(uri.toString());
      _isolateId = developer.Service.getIsolateId(Isolate.current);
    }
    // The VM's own collect-everything call: private, but about 1 s per crawled
    // page cheaper than getAllocationProfile(gc: true), which does the same
    // and also lists every class. That stays as the fallback.
    try {
      await _service!.callMethod('_collectAllGarbage', isolateId: _isolateId);
    } on RPCError {
      await _service!.getAllocationProfile(_isolateId!, gc: true);
    }
  });
}
