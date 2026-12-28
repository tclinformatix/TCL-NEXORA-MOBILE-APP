import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/profile_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/profile_provider.dart';
import 'package:nexora/repositories/auth_repository.dart';
import 'package:nexora/repositories/profile_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/payroll/payroll_disbursement_handoff.dart';
import 'package:nexora/screens/shell/shell_nav_state.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/services/auth_storage.dart';
import 'package:nexora/widgets/general/session_scope.dart';
import 'package:provider/provider.dart';

class _AuthRepository extends Fake implements AuthRepository {
  @override
  Future<void> signOut() async {}
}

/// Answers with whoever [account] currently is, as the server would.
class _ProfileRepository extends Fake implements ProfileRepository {
  String account = 'First Person';

  @override
  Future<UserProfileModel> fetchMyProfile() async =>
      UserProfileModel.fromJson({'full_name': account});
}

/// Like My Profile: asks for the profile on opening, and a loaded one is kept.
class _ProfilePage extends StatefulWidget {
  const _ProfilePage();

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ProfileProvider>().fetchProfile(),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Text(context.watch<ProfileProvider>().profile?.fullName ?? 'none'),
  );
}

void main() {
  final repository = _ProfileRepository();
  final device = ValueNotifier<String>('dark');

  Widget app() => SessionScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider<ValueNotifier<String>>.value(value: device),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            authRepository: _AuthRepository(),
            apiService: ApiService(authStorage: AuthStorage()),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileProvider(repository: repository),
        ),
      ],
      child: Builder(
        builder: (_) => MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: const Scaffold(body: Text('start')),
        ),
      ),
    ),
  );

  Future<void> openProfile(WidgetTester tester) async {
    AppRoutes.navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const _ProfilePage()),
    );
    await tester.pumpAndSettle();
  }

  BuildContext currentContext() => AppRoutes.navigatorKey.currentContext!;

  testWidgets('nothing of one account is left for the next', (tester) async {
    repository.account = 'First Person';
    await tester.pumpWidget(app());
    await openProfile(tester);
    expect(find.text('First Person'), findsOneWidget);

    final profile = currentContext().read<ProfileProvider>();
    final navigator = AppRoutes.navigatorKey;
    PayrollDisbursementHandoff.put(7, {'E-1'});

    ShellNavState.instance.expandedGroups.add('payroll');
    ShellNavState.instance.sidebarOffset = 120;

    await currentContext().read<AuthProvider>().signOut();
    await tester.pumpAndSettle();

    // Back at the start, on a new navigator, with the old screens gone.
    expect(find.text('start'), findsOneWidget);
    expect(find.text('First Person'), findsNothing);
    expect(AppRoutes.navigatorKey, isNot(same(navigator)));
    expect(AppRoutes.navigatorKey.currentState!.canPop(), isFalse);
    expect(PayrollDisbursementHandoff.take(7), isEmpty);
    expect(ShellNavState.instance.expandedGroups, isEmpty);
    expect(ShellNavState.instance.sidebarOffset, 0);

    // A new provider, and what was kept outside the session is still there.
    expect(currentContext().read<ProfileProvider>(), isNot(same(profile)));
    expect(currentContext().read<ValueNotifier<String>>(), same(device));

    repository.account = 'Second Person';
    await openProfile(tester);
    expect(find.text('Second Person'), findsOneWidget);
    expect(find.text('First Person'), findsNothing);
  });
}
