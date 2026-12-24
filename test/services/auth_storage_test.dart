import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/services/auth_storage.dart';

/// A key store whose answers the test decides.
class _KeyStore extends Fake implements FlutterSecureStorage {
  _KeyStore(this.onRead);

  final Future<String?> Function() onRead;
  int reads = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #read) {
      reads++;
      return onRead();
    }
    return Future<void>.error(StateError('no keyring'));
  }
}

void main() {
  final tokens = AuthTokens(access: 'a1', refresh: 'r1');

  test('the access token is read from the key store once', () async {
    final store = _KeyStore(() async => 'stored');
    final storage = AuthStorage(storage: store);
    expect(await storage.readAccessToken(), 'stored');
    expect(await storage.readAccessToken(), 'stored');
    expect(store.reads, 1);
  });

  test('a failing key store reads as nothing', () async {
    final storage = AuthStorage(
      storage: _KeyStore(() async => throw StateError('no keyring')),
    );
    expect(await storage.readAccessToken(), isNull);
    expect(await storage.readRefreshToken(), isNull);
    expect(await storage.readUser(), isNull);
    await expectLater(storage.readRefreshTokenOrThrow(), throwsStateError);
  });

  test('a session outlives a key store that cannot keep it', () async {
    final storage = AuthStorage(
      storage: _KeyStore(() async => throw StateError('no keyring')),
    );
    await storage.saveTokens(tokens);
    expect(await storage.readAccessToken(), 'a1');
    expect(await storage.readRefreshToken(), 'r1');
    await storage.clearAll();
    expect(await storage.readAccessToken(), isNull);
  });

  test(
    'signing out during a slow read does not bring the token back',
    () async {
      final answer = Completer<String?>();
      final storage = AuthStorage(storage: _KeyStore(() => answer.future));
      final reading = storage.readAccessToken();
      await storage.clearTokens();
      answer.complete('old');
      expect(await reading, isNull);
    },
  );
}
