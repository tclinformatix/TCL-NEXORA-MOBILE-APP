import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/models/user_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/routes/app_navigation.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/routes/navigation_history.dart';
import 'package:nexora/services/live_socket.dart';
import 'package:nexora/widgets/general/permission_reload.dart';
import 'package:nexora/widgets/general/live_sync.dart';
import 'package:nexora/widgets/general/no_permission.dart';
import 'package:provider/provider.dart';

import '../helpers/permission_sync_fixtures.dart';

class _Auth extends ChangeNotifier implements AuthProvider {
  User? user;

  void enter(String username, {bool superUser = false}) {
    user = User(
      id: '1',
      employeeId: username,
      companyId: 1,
      username: username,
      email: null,
      isStaff: false,
      isEmployee: true,
      isActive: true,
      isVerified: true,
      isSuperUser: superUser,
      dateJoined: DateTime(2026),
      lastLogin: DateTime(2026),
    );
    notifyListeners();
  }

  void leave() {
    user = null;
    notifyListeners();
  }

  @override
  User? get currentUser => user;

  @override
  bool get isAuthenticated => user != null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Socket extends LiveSocket {
  _Socket() : super(fetchTicket: () async => null, socketUri: (_) => Uri());

  final List<String> calls = [];
  bool running = false;

  @override
  void start() {
    if (running) return;
    running = true;
    calls.add('start');
  }

  @override
  void stop() {
    if (!running) return;
    running = false;
    calls.add('stop');
  }
}

/// A screen that checks as it opens, like the real ones.
class _Screen extends StatefulWidget {
  const _Screen();

  static int opened = 0;
  static Map<String, Object?>? restored;
  static String filter = '';

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  bool? _canCreate;

  @override
  void initState() {
    super.initState();
    _Screen.opened++;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _Screen.restored = AppNavigation.bindState(
        context,
        capture: () => {'filter': _Screen.filter},
      );
      final results = await context
          .read<PermissionsProvider>()
          .bulkCheckPermissions(
            requests: payrollChecks,
            userId: 'TCL001',
            forceRefresh: true,
          );
      if (mounted) setState(() => _canCreate = results.last.allowed);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('can create: $_canCreate'),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const AlertDialog(content: Text('a form')),
          ),
          child: const Text('open'),
        ),
        if (_canCreate == false)
          Expanded(
            child: NoPermissionDialog(
              requiredPermission: PermissionCheckRequest(
                'payroll-run',
                'create',
              ),
            ),
          ),
      ],
    ),
  );
}

void main() {
  group('LiveSync', () {
    late _Auth auth;
    late _Socket socket;
    late LivePermissions permissions;

    Future<void> pump(WidgetTester tester) async {
      auth = _Auth();
      socket = _Socket();
      permissions = LivePermissions(FakeGrants());
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<PermissionsProvider>.value(
              value: permissions,
            ),
          ],
          child: LiveSync(socket: (_) => socket, child: const SizedBox()),
        ),
      );
    }

    testWidgets('runs only while someone is signed in', (tester) async {
      await pump(tester);
      expect(socket.calls, isEmpty);

      auth.enter('TCL001');
      expect(socket.calls, ['start']);

      auth.leave();
      expect(socket.calls, ['start', 'stop']);
    });

    testWidgets('closes in the background and comes back', (tester) async {
      await pump(tester);
      auth.enter('TCL001');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(socket.running, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(socket.running, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(socket.running, isTrue);
    });

    testWidgets('another account gets its own connection', (tester) async {
      await pump(tester);
      auth.enter('TCL001');
      auth.enter('TCL002');

      expect(socket.calls, ['start', 'stop', 'start']);
    });

    testWidgets('a superuser gets it too, for the notifications', (
      tester,
    ) async {
      await pump(tester);
      auth.enter('admin', superUser: true);

      expect(socket.calls, ['start']);
    });

    testWidgets('hands the versions to the permissions', (tester) async {
      await pump(tester);

      socket.onVersion!(3);
      expect(permissions.isLive, isTrue);

      socket.onDisconnected!();
      expect(permissions.isLive, isFalse);
    });
  });

  group('PermissionReload', () {
    late FakeGrants repo;
    late LivePermissions permissions;

    setUp(() {
      _Screen.opened = 0;
      _Screen.restored = null;
      _Screen.filter = '';
      AppNavigation.history.reset(const [HistoryEntry(AppRoutes.payrollRun)]);
    });

    tearDown(AppNavigation.reset);

    Route<void> route(RouteSettings settings) => MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => PermissionReload(builder: (_) => const _Screen()),
    );

    Future<void> pump(WidgetTester tester) async {
      repo = FakeGrants();
      permissions = LivePermissions(repo);
      await permissions.open();
      permissions.applyPermissionVersion(1);
      await tester.pumpWidget(
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: permissions,
          child: MaterialApp(
            initialRoute: AppRoutes.payrollRun,
            onGenerateRoute: route,
            onGenerateInitialRoutes: (name) => [
              route(RouteSettings(name: name)),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> change(WidgetTester tester, int version) async {
      permissions.applyPermissionVersion(version);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
    }

    testWidgets('an open screen shows a change at once', (tester) async {
      await pump(tester);
      expect(find.text('can create: true'), findsOneWidget);
      _Screen.filter = 'November';
      repo.denied.add('payroll-run:create');

      await change(tester, 2);

      expect(find.text('can create: false'), findsOneWidget);
      expect(_Screen.opened, 2);
      // Its filters came back, as on back navigation.
      expect(_Screen.restored, {'filter': 'November'});
    });

    testWidgets('a change elsewhere leaves it as it is', (tester) async {
      await pump(tester);

      await change(tester, 2);

      expect(_Screen.opened, 1);
    });

    testWidgets('Refresh Permissions asks again', (tester) async {
      await pump(tester);
      repo.denied.add('payroll-run:create');
      await change(tester, 2);
      _Screen.filter = 'November';
      // Refused while the server was away, say; no version is pushed for that.
      repo.denied.clear();
      permissions.endLiveSync();

      await tester.ensureVisible(find.text('Refresh Permissions'));
      await tester.tap(find.text('Refresh Permissions'));
      await tester.pumpAndSettle();

      expect(find.text('can create: true'), findsOneWidget);
      expect(find.text('Refresh Permissions'), findsNothing);
      expect(_Screen.restored, {'filter': 'November'});
    });

    testWidgets('waits for an open dialog to close', (tester) async {
      await pump(tester);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      repo.denied.add('payroll-run:create');

      await change(tester, 2);
      expect(find.text('a form'), findsOneWidget);
      expect(_Screen.opened, 1);

      Navigator.of(tester.element(find.text('a form'))).pop();
      await tester.pumpAndSettle();
      expect(_Screen.opened, 2);
      expect(find.text('can create: false'), findsOneWidget);
    });
  });
}
