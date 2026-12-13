@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';

/// The app against a real backend: staging (nightly) or any other the build's
/// environment file names. Read-only: it signs in and sends GETs.
///
///   NEXORA_CONTRACT_USER=... NEXORA_CONTRACT_PASSWORD=... \
///     flutter test test/contract/live_api_test.dart --tags live \
///     --dart-define-from-file=config/staging.json
///
/// Without the two variables, or without an environment file, it is skipped.
void main() {
  final user = Platform.environment['NEXORA_CONTRACT_USER'] ?? '';
  final password = Platform.environment['NEXORA_CONTRACT_PASSWORD'] ?? '';
  final configured = BackendConfig.apiBaseUrl(
    BackendSource.hrm,
  ).startsWith('https://');
  final skip = user.isEmpty || password.isEmpty
      ? 'set NEXORA_CONTRACT_USER and NEXORA_CONTRACT_PASSWORD'
      : !configured
      ? 'pass --dart-define-from-file=config/<env>.json'
      : null;

  late ApiService api;
  late AuthStorage storage;

  setUpAll(() async {
    if (skip != null) return;
    FlutterSecureStorage.setMockInitialValues({});
    storage = AuthStorage();
    api = ApiService(authStorage: storage);
    // The sign-in answer must still parse into the app's (strict) models.
    final login = await AuthRepository(
      apiService: api,
      authStorage: storage,
    ).signIn(identifier: user, password: password);
    expect(login.tokens.access, isNotEmpty);
  });

  test('permission checks answer in the shape the app reads', () async {
    final me = (await storage.readUser())!;
    final results = await PermissionsRepository(apiService: api)
        .bulkCheckPermissions(
          requests: [PermissionCheckRequest('employee-list', 'view')],
          userId: me.username,
        );
    expect(results.single.feature, 'employee-list');
  }, skip: skip);

  test(
    'every list and utils endpoint the app reads is there and does not fail',
    () async {
      final endpoints =
          (jsonDecode(
                    File('test/contract/app_endpoints.json').readAsStringSync(),
                  )
                  as List)
              .cast<Map<String, dynamic>>()
              .where((e) => e['method'] == 'GET')
              // Only paths without a record id: no made-up ids against real data.
              .where(
                (e) => !RegExp(
                  r'/(\d+|[0-9a-f-]{36}|[a-zA-Z]+-\d+|[A-Z]\d+)/',
                ).hasMatch(e['path'] as String),
              );

      final broken = <String>[];
      for (final e in endpoints) {
        final backend = e['backend'] == 'erp'
            ? BackendSource.erp
            : BackendSource.hrm;
        final path = (e['path'] as String).replaceFirst(RegExp('^/api'), '');
        final response = await api.get(
          path,
          requiresAuth: true,
          backend: backend,
        );
        final status = response.statusCode ?? 0;
        // 400 (a filter the call needs) and 403 (this user's access) still mean
        // the endpoint is there; 404 and 5xx mean the app and the API disagree.
        if (status == 404 || status >= 500) {
          broken.add('$status GET ${e['path']} ($backend)');
        }
      }
      expect(broken, isEmpty);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 15)),
  );

  tearDownAll(() {
    if (skip == null) api.dispose();
  });
}
