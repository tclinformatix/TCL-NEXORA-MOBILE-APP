import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/screens/nexoraAi/utils/nexora_ai_access.dart';
import 'package:provider/provider.dart';

import '../helpers/permission_sync_fixtures.dart';

class _SignedIn extends ChangeNotifier implements AuthProvider {
  @override
  User? get currentUser => User(
    id: 'u-1',
    employeeId: 'TCL10104',
    companyId: 1,
    username: 'TCL10104',
    email: null,
    isStaff: false,
    isEmployee: true,
    isActive: true,
    isVerified: true,
    isSuperUser: false,
    dateJoined: DateTime(2026),
    lastLogin: null,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<bool> ask(WidgetTester tester, FakeGrants grants) async {
    final permissions = PermissionsProvider(repository: grants);
    late BuildContext context;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _SignedIn()),
          ChangeNotifierProvider<PermissionsProvider>.value(value: permissions),
        ],
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return checkNexoraAiAccess(context, forceRefresh: true);
  }

  // `check-permission/` only answers sibling services; a user's token is
  // refused there, which hid the drawer button for everyone (2026-12-03).
  testWidgets('access is asked through bulk-check, never check-permission', (
    tester,
  ) async {
    final grants = FakeGrants();
    expect(await ask(tester, grants), isTrue);
    expect(grants.bulkCalls, 1);
    expect(grants.singleCalls, 0);
  });

  testWidgets('without the grant there is no access', (tester) async {
    final grants = FakeGrants()..denied.add('nexora-ai:view');
    expect(await ask(tester, grants), isFalse);
  });

  testWidgets('a failed check is no access, not a crash', (tester) async {
    final grants = FakeGrants()..error = Exception('offline');
    expect(await ask(tester, grants), isFalse);
  });

  // The drawer reads `cachedNexoraAiAccess` on every build, and the route of
  // the chat is wrapped in `PermissionReload`: both follow this cache.
  group('a change pushed by the live channel', () {
    Future<(LivePermissions, BuildContext)> asked(
      WidgetTester tester,
      FakeGrants grants,
    ) async {
      final permissions = LivePermissions(grants);
      late BuildContext context;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => _SignedIn()),
            ChangeNotifierProvider<PermissionsProvider>.value(
              value: permissions,
            ),
          ],
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        await permissions.open();
        permissions.applyPermissionVersion(1);
        await settle();
        await checkNexoraAiAccess(context);
      });
      return (permissions, context);
    }

    testWidgets('a revoke is in the cache without asking again', (
      tester,
    ) async {
      final grants = FakeGrants();
      final (permissions, context) = await asked(tester, grants);
      expect(cachedNexoraAiAccess(context), isTrue);

      grants.denied.add('nexora-ai:view');
      await tester.runAsync(() async {
        permissions.applyPermissionVersion(2);
        await settle();
      });
      expect(cachedNexoraAiAccess(context), isFalse);
      expect(permissions.changeAffects(0), isTrue);
    });

    testWidgets('so is a grant', (tester) async {
      final grants = FakeGrants()..denied.add('nexora-ai:view');
      final (permissions, context) = await asked(tester, grants);
      expect(cachedNexoraAiAccess(context), isFalse);

      grants.denied.clear();
      await tester.runAsync(() async {
        permissions.applyPermissionVersion(2);
        await settle();
      });
      expect(cachedNexoraAiAccess(context), isTrue);
    });
  });
}
