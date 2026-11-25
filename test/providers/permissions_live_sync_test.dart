import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

import '../helpers/permission_sync_fixtures.dart';

void main() {
  late FakeGrants repo;
  late DateTime now;

  setUp(() {
    repo = FakeGrants();
    now = DateTime(2026, 11, 25, 9);
  });

  Future<List<bool>> ask(
    LivePermissions permissions, {
    bool forceRefresh = true,
  }) async {
    final results = await permissions.bulkCheckPermissions(
      requests: payrollChecks,
      userId: 'TCL001',
      forceRefresh: forceRefresh,
    );
    return [for (final result in results) result.allowed];
  }

  Future<LivePermissions> loaded() async {
    final permissions = LivePermissions(repo, clock: () => now);
    addTearDown(permissions.dispose);
    await permissions.open();
    return permissions;
  }

  /// Loaded, with the channel up and one screen's checks cached.
  Future<LivePermissions> live() async {
    final permissions = await loaded();
    permissions.applyPermissionVersion(1);
    await settle();
    await ask(permissions);
    repo.reset();
    return permissions;
  }

  test('without the channel every screen asks the server, as before', () async {
    final permissions = await loaded();
    await ask(permissions);
    repo.reset();

    await permissions.open();
    await ask(permissions);

    expect(repo.featureLoads, 1);
    expect(repo.bulkCalls, 2); // the view prefetch and the screen's checks
  });

  test('with it, opening a screen asks the server nothing', () async {
    final permissions = await live();

    await permissions.open();
    expect(await ask(permissions), [true, true]);

    expect(repo.featureLoads, 0);
    expect(repo.bulkCalls, 0);
  });

  test('a check not asked before still goes to the server, once', () async {
    final permissions = await live();

    for (var i = 0; i < 2; i++) {
      await permissions.checkPermission(
        feature: 'loan',
        action: 'view',
        userId: 'TCL001',
        forceRefresh: true,
      );
    }

    expect(repo.singleCalls, 1);
  });

  test('the first version after a load is checked against it', () async {
    final permissions = await loaded();
    await ask(permissions);
    // Changed between the load and the socket connecting.
    repo.denied.add('payroll-run:create');

    permissions.applyPermissionVersion(4);
    await settle();

    expect(await ask(permissions), [true, false]);
    expect(permissions.revision, 1);
  });

  test('a new version re-reads everything without a loading state', () async {
    final permissions = await live();
    final statuses = <DataUiStatus>[];
    permissions.addListener(
      () => statuses.add(permissions.featureDataUiStatus),
    );
    repo.denied.add('payroll-run:create');
    repo.hidden.add('payroll');

    permissions.applyPermissionVersion(2);
    await settle();

    expect(statuses, [DataUiStatus.loaded]);
    expect(permissions.features.single.hasPermission, isFalse);
    expect(permissions.changeAffects(0), isTrue);
    repo.reset();
    expect(await ask(permissions), [true, false]);
    expect(repo.bulkCalls, 0);
  });

  test('a change to something else leaves a screen alone', () async {
    final permissions = await live();
    // Asked by an earlier screen only.
    await permissions.checkPermission(
      feature: 'loan',
      action: 'view',
      userId: 'TCL001',
    );
    final mark = permissions.queryMark;
    await ask(permissions);
    repo.denied.add('loan:view');

    permissions.applyPermissionVersion(2);
    await settle();

    expect(permissions.revision, 1);
    expect(permissions.changeAffects(mark), isFalse);
    expect(permissions.changeAffects(0), isTrue);
  });

  test(
    'a version that changes nothing for this user redraws nothing',
    () async {
      final permissions = await live();

      permissions.applyPermissionVersion(2);
      await settle();

      expect(repo.featureLoads, 1);
      expect(permissions.revision, 0);
    },
  );

  test('the same version again, as on reconnecting, reads nothing', () async {
    final permissions = await live();

    permissions
      ..endLiveSync()
      ..applyPermissionVersion(1);
    await settle();

    expect(repo.featureLoads, 0);
    await ask(permissions);
    expect(repo.bulkCalls, 0);
  });

  test('losing the channel goes back to asking the server', () async {
    final permissions = await live();

    permissions.endLiveSync();
    await ask(permissions);

    expect(repo.bulkCalls, 1);
  });

  test('old answers are read again, for grants that start or end', () async {
    final permissions = await live();
    now = now.add(const Duration(minutes: 16));
    repo.denied.add('payroll-run:create');

    await permissions.open();
    await settle();

    expect(permissions.featureDataUiStatus, DataUiStatus.loaded);
    expect(repo.featureLoads, 1);
    expect(permissions.revision, 1);
  });

  test('a failed re-read keeps the answers but stops trusting them', () async {
    final permissions = await live();
    repo.error = ApiException(statusCode: 500, message: 'down');

    permissions.applyPermissionVersion(2);
    await settle();

    expect(permissions.featureDataUiStatus, DataUiStatus.loaded);
    expect(await ask(permissions, forceRefresh: false), [true, true]);
    repo
      ..error = null
      ..reset();
    await ask(permissions);
    expect(repo.bulkCalls, 1);
  });

  test('an answer overtaken by a change is not cached', () async {
    final permissions = await live();
    final gate = repo.gate = Completer<void>();
    final pending = permissions.checkPermission(
      feature: 'loan',
      action: 'view',
      userId: 'TCL001',
    );

    permissions.applyPermissionVersion(2);
    gate.complete();
    await pending;
    await settle();
    repo.reset();

    await permissions.checkPermission(
      feature: 'loan',
      action: 'view',
      userId: 'TCL001',
    );
    expect(repo.singleCalls, 1);
  });
}
