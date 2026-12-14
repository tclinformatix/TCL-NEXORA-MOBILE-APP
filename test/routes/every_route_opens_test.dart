@Tags(['smoke'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:toastification/toastification.dart';

import '../helpers/fake_server.dart';
import '../helpers/form_factors.dart';
import '../helpers/route_arguments.dart';
import '../helpers/sample_backend.dart';
import '../helpers/signed_in_app.dart';

/// How the fake server answers data requests; permission checks are granted
/// unless the mode says otherwise.
enum _Server {
  /// Permission checks are refused too, so every page shows what it shows
  /// someone without access.
  deniesAccess,

  /// Every data request is refused.
  refuses,

  /// Every request succeeds with an empty JSON object: no field the page
  /// expects is there.
  answersEmpty,

  /// The connection fails.
  unreachable,

  /// Every request the repository tests know gets their realistic answer.
  answersWithSampleData,
}

void main() {
  for (final mode in _Server.values) {
    testWidgets('every page opens and closes when the server ${mode.name}', (
      tester,
    ) async {
      signIn();
      FormFactor.phone.apply(tester);

      final server = FakeServer()
        ..handle(
          (_) => switch (mode) {
            _Server.deniesAccess || _Server.refuses => const FakeResponse(403, {
              'detail': 'You do not have permission.',
            }),
            _Server.answersEmpty => const FakeResponse(
              200,
              <String, dynamic>{},
            ),
            _Server.unreachable => throw StateError('connection refused'),
            _Server.answersWithSampleData => null,
          },
        );
      if (mode == _Server.answersWithSampleData) serveSampleData(server);
      // Every action is allowed, so pages go on to load their data.
      if (mode != _Server.deniesAccess) grantEverything(server);
      await pumpSignedInApp(tester, server);

      // The test font is far wider than the app's, so text that fits on a
      // phone overflows here; layout has its own screen tests. Any other error
      // still fails.
      final onError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        onError?.call(details);
      };
      addTearDown(() => FlutterError.onError = onError);

      final failures = <String, Set<String>>{};
      void collect(String route) {
        final e = tester.takeException();
        if (e != null) {
          (failures[route] ??= {}).add(e.toString().split('\n').first);
        }
      }

      final names =
          AppRoutes.routes.keys
              .where((n) => !notOpenedByName.contains(n))
              .toList()
            ..sort();
      for (final name in names) {
        final navigator = AppRoutes.navigatorKey.currentState!;
        navigator.pushNamed(name, arguments: argumentsFor(name));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          collect(name);
        }
        navigator.popUntil((r) => r.isFirst);
        await tester.pump(const Duration(seconds: 1));
        collect(name);
      }

      // Let every toast the pages raised expire.
      toastification.dismissAll();
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 2));

      expect(
        failures.entries
            .map((e) => '${e.key}: ${e.value.join(' | ')}')
            .toList(),
        isEmpty,
        reason: 'pages that threw while open',
      );
      expect(names.length, greaterThan(190));
      if (mode == _Server.answersWithSampleData) {
        expect(
          sampleHits.length,
          greaterThan(150),
          reason: 'pages got realistic answers',
        );
      }
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
