import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/services/store_update_service.dart';
import 'package:nexora/widgets/general/force_update_gate.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _FakeUpdater implements AppUpdater {
  @override
  bool hasStorePrompt;

  /// The next answer; null makes the check fail.
  UpdateState? state;
  int prompts = 0;
  int updates = 0;

  _FakeUpdater(this.state, {this.hasStorePrompt = true});

  @override
  Future<UpdateState> check() async => state ?? (throw Exception('offline'));

  @override
  Future<void> prompt() async => prompts++;

  @override
  Future<void> update() async => updates++;
}

void main() {
  Future<void> pumpGate(WidgetTester tester, AppUpdater updater) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => ForceUpdateGate(updater: updater, child: child!),
        home: const Scaffold(body: Text('the app')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> resume(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('an up to date app is left alone', (tester) async {
    final updater = _FakeUpdater(UpdateState.none);
    await pumpGate(tester, updater);

    expect(find.text('the app'), findsOneWidget);
    expect(updater.prompts, 0);
  });

  testWidgets('an update blocks the app and opens the store page once', (
    tester,
  ) async {
    final updater = _FakeUpdater(UpdateState.available);
    await pumpGate(tester, updater);

    expect(find.text('the app'), findsNothing);
    expect(find.text('Update required'), findsOneWidget);
    expect(updater.prompts, 1);

    await resume(tester);
    expect(updater.prompts, 1);

    await tester.tap(find.text('Update'));
    expect(updater.updates, 1);
  });

  testWidgets('an update under way is picked up again on return', (
    tester,
  ) async {
    final updater = _FakeUpdater(UpdateState.inProgress);
    await pumpGate(tester, updater);
    await resume(tester);

    expect(updater.prompts, 2);
  });

  testWidgets('a failed check lets in, but does not lift a block', (
    tester,
  ) async {
    final updater = _FakeUpdater(null);
    await pumpGate(tester, updater);
    expect(find.text('the app'), findsOneWidget);

    updater.state = UpdateState.available;
    await resume(tester);
    updater.state = null;
    await resume(tester);
    expect(find.text('the app'), findsNothing);

    updater.state = UpdateState.none;
    await resume(tester);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets('without a store page an alert waits for the tap', (
    tester,
  ) async {
    final updater = _FakeUpdater(UpdateState.available, hasStorePrompt: false);
    await pumpGate(tester, updater);

    expect(find.byType(CupertinoAlertDialog), findsOneWidget);
    expect(updater.prompts, 0);
    expect(updater.updates, 0);

    await tester.tap(find.text('Update'));
    expect(updater.updates, 1);
  });

  group('App Store lookup', () {
    setUp(() {
      PackageInfo.setMockInitialValues(
        appName: 'NEXORA',
        packageName: 'com.tclinformatix.nexora',
        version: '1.2.0',
        buildNumber: '4',
        buildSignature: '',
      );
    });

    Future<UpdateState> check(String? storeVersion) {
      final client = MockClient((request) async {
        expect(
          request.url.queryParameters['bundleId'],
          'com.tclinformatix.nexora',
        );
        return http.Response(
          jsonEncode({
            'results': [
              if (storeVersion != null)
                {
                  'version': storeVersion,
                  'trackViewUrl': 'https://apps.apple.com/app/id1',
                },
            ],
          }),
          200,
        );
      });
      return AppStoreUpdater(client: client, countryCode: 'BD').check();
    }

    test('only a newer released version asks for an update', () async {
      expect(await check('1.10.0'), UpdateState.available);
      expect(await check('1.2'), UpdateState.none);
      expect(await check('1.1.9'), UpdateState.none);
    });

    test('an app that is not on the store is not blocked', () async {
      expect(await check(null), UpdateState.none);
    });
  });
}
