// The app with Android's own UI: the notification permission prompt, the
// notification shade, the system file picker and the Downloads folder. These
// need a device or emulator and the Patrol CLI:
//
//   dart pub global activate patrol_cli
//   patrol test -d <device>          (runs everything in patrol_test/)
// The page tests' fakes are used here as in test/.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart' show MimeType;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/app/bootstrap.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/leaveManagement/utils/leave_request_form_widgets.dart';
import 'package:nexora/services/download_manager.dart';
import 'package:nexora/services/notification_service.dart';
import 'package:nexora/services/push/push_payload.dart';
import 'package:nexora/services/push/push_service.dart';
import 'package:nexora/theme/theme_provider.dart';
import 'package:nexora/utils/api_endpoints.dart';
import 'package:patrol/patrol.dart';

import '../test/helpers/app_harness.dart';
import '../test/helpers/fake_server.dart';

/// A server that knows the signed-in user and grants every permission.
FakeServer _server() => FakeServer()
  ..handle((_) => const FakeResponse(200, <String, dynamic>{}))
  ..on('POST', ApiEndpoints.checkBulkPermissions, (r) {
    final checks = ((r.body as Map)['checks'] as List).cast<Map>();
    return FakeResponse(200, {
      'results': [
        for (final c in checks)
          {
            'feature': c['feature_name'],
            'action': c['action_name'],
            'has_permission': true,
          },
      ],
    });
  });

void _signedIn() => FlutterSecureStorage.setMockInitialValues({
  'access_token': 'access',
  'refresh_token': 'refresh',
  'user_data': jsonEncode({
    'id': 'u-1',
    'employee_id': 'TCL-0001',
    'company_id': 1,
    'username': 'rahim',
    'email': 'rahim@example.com',
    'is_active': true,
    'is_verified': true,
    'super_user': false,
    'date_joined': '2024-01-01T00:00:00Z',
  }),
});

Future<void> _grantIfAsked(PatrolIntegrationTester $) async {
  if (await $.platform.mobile.isPermissionDialogVisible(
    timeout: const Duration(seconds: 5),
  )) {
    await $.platform.mobile.grantPermissionWhenInUse();
  }
}

void main() {
  patrolTest('the notification permission prompt can be answered', ($) async {
    await $.pumpWidgetAndSettle(
      const MaterialApp(home: Scaffold(body: Text('asking'))),
    );
    final notifications = NotificationService();
    await notifications.initialize();

    final asking = notifications.requestPermissions();
    // Android 13 and later ask; older versions allow notifications already.
    await _grantIfAsked($);
    await asking;
    expect(await $.platform.mobile.isPermissionDialogVisible(), isFalse);
  });

  patrolTest('a notification tapped in the shade opens the page it links to', (
    $,
  ) async {
    _signedIn();
    final server = _server();
    final notifications = NotificationService();
    await notifications.initialize();
    final asking = notifications.requestPermissions();
    await _grantIfAsked($);
    await asking;
    // As bootstrap does: the push service takes the notification taps.
    final push = PushService(
      transport: OffPushTransport(),
      notifications: notifications,
    );
    await push.initialize();

    await $.pumpWidget(
      buildApp(
        themeProvider: ThemeProvider(),
        notificationService: notifications,
        pushService: push,
        dio: server.dio(),
      ),
    );
    await $.pump(const Duration(seconds: 2));
    await $.pumpAndSettle();

    await notifications.showPush(
      const PushPayload(
        title: 'Bonus records updated',
        body: 'Eid bonus for 2026 is ready to review',
        link: 'salary/bonus-records?company=1',
        type: 'info',
      ),
    );
    await $.platform.mobile.openNotifications();
    await $.platform.mobile.tapOnNotificationBySelector(
      Selector(textContains: 'Bonus records updated'),
      timeout: const Duration(seconds: 10),
    );
    await $.pump(const Duration(seconds: 2));
    await $.pumpAndSettle();

    expect(AppNavigation.history.current?.route, AppRoutes.bonusRecords);
    await notifications.cancelAll();
  });

  patrolTest('closing the file picker without a file attaches nothing', (
    $,
  ) async {
    List<Object>? picked;
    await $.pumpWidgetAndSettle(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async => picked = await pickLeaveDocuments(),
              child: const Text('Attach'),
            ),
          ),
        ),
      ),
    );
    await $('Attach').tap();
    // The system picker is a separate app; give it time to come up.
    await Future<void>.delayed(const Duration(seconds: 3));
    await $.platform.android.pressBack();
    await $.pumpAndSettle();

    expect(picked, isEmpty);
    expect($('Attach'), findsOneWidget);
  });

  patrolTest(
    'a downloaded file is saved into Downloads through the app\'s own channel',
    ($) async {
      final server = FakeServer()
        ..on(
          'GET',
          '/payslip.pdf',
          (_) => FakeResponse(
            200,
            Uint8List.fromList(utf8.encode('%PDF-1.4 payslip')),
            {
              'content-disposition':
                  'attachment; filename="payslip-jan-2026.pdf"',
            },
          ),
        );
      final notifications = NotificationService();
      await notifications.initialize();
      await $.pumpWidgetAndSettle(
        const MaterialApp(home: Scaffold(body: Text('downloading'))),
      );

      final result =
          await DownloadManager(
            dio: server.dio(),
            notifications: notifications,
            target: DownloadTarget.android,
          ).downloadToDownloads(
            url: 'https://api.test/payslip.pdf',
            fileName: 'payslip.pdf',
            mimeType: MimeType.pdf,
          );

      // MediaStore gives back a content:// address (Android 10 and later), or a
      // path in Download/NEXORA before that.
      expect(
        result.savedPath,
        anyOf(startsWith('content://'), contains('Download')),
      );
      expect(result.fileName, 'payslip-jan-2026.pdf');
      await notifications.cancelAll();
    },
  );
}
