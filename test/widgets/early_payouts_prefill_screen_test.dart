import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/salaryAdvance/my_early_payout_models.dart';
import 'package:nexora/models/utils_paginated_list_model.dart';
import 'package:nexora/providers/authProviders/auth_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/providers/salaryAdvanceProviders/my_early_payouts_provider.dart';
import 'package:nexora/repositories/salaryAdvanceRepositories/my_early_payout_repository.dart';
import 'package:nexora/routes/app_routes.dart';
import 'package:nexora/screens/salaryAdvance/my_early_payouts_screen.dart';
import 'package:nexora/screens/salaryAdvance/utils/early_payout_prefill.dart';
import 'package:nexora/utils/permission_registry.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

import '../helpers/my_advance_fixtures.dart';

const _run = MyEarlyPayoutRunOptionModel(
  id: 337,
  runName: 'payout test 4',
  periodName: 'November 2026',
);

class _FakeRepository implements MyEarlyPayoutRepository {
  @override
  Future<MyEarlyPayoutUtilsResponse> fetchStaticUtils() async =>
      const MyEarlyPayoutUtilsResponse(
        companies: [MyEarlyPayoutCompanyModel(id: 7, name: 'Test Company')],
        statuses: {},
      );

  @override
  Future<UtilsPaginatedList<MyEarlyPayoutRunOptionModel>> fetchPayrollRuns({
    required int companyId,
    String? search,
    Map<String, dynamic>? pageParams,
  }) async => const UtilsPaginatedList(count: 1, next: null, results: [_run]);

  @override
  Future<MyEarlyPayoutListResponse> fetchRequests({
    int? companyId,
    int? payrollRunId,
    String? employeeId,
    String? status,
    String? search,
    int? page,
    int pageSize = 10,
    CancelToken? cancelToken,
  }) async => const MyEarlyPayoutListResponse(
    count: 0,
    totalPages: 1,
    currentPage: 1,
    pageSize: 10,
    next: null,
    previous: null,
    results: [],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _prefill = EarlyPayoutPrefill(
  payrollRunId: 337,
  companyId: 7,
  reason: 'Medical emergency',
  remarks: 'Urgent',
);

/// [settle] false pumps a few frames instead of waiting for the screen to go
/// quiet: a toast's progress bar animates until it closes, so settling would
/// only return once it had gone.
Future<void> _open(
  WidgetTester tester, {
  EarlyPayoutPrefill? prefill,
  Set<String> denied = const {},
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: FakeAuthProvider()),
        ChangeNotifierProvider<PermissionsProvider>.value(
          value: FakePermissionsProvider(denied: denied),
        ),
        ChangeNotifierProvider(
          create: (_) => MyEarlyPayoutsProvider(repository: _FakeRepository()),
        ),
      ],
      child: ToastificationWrapper(
        child: MaterialApp(
          navigatorKey: AppRoutes.navigatorKey,
          home: MyEarlyPayoutsScreen(prefill: prefill),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

void main() {
  testWidgets('arriving with a prefill opens the request form with it, once', (
    tester,
  ) async {
    await _open(tester, prefill: _prefill);

    expect(find.text('Create Request'), findsOneWidget);
    expect(find.text('November 2026 — payout test 4'), findsOneWidget);
    expect(find.text('Medical emergency'), findsOneWidget);
    expect(find.text('Urgent'), findsOneWidget);

    // Closing it leaves the screen as it was: nothing reopens it.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Create Request'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Create Request'), findsNothing);
  });

  testWidgets('without a prefill the form stays closed', (tester) async {
    await _open(tester);

    expect(find.text('Create Request'), findsNothing);
    expect(find.text('My Early Payouts'), findsOneWidget);
  });

  testWidgets('without the create permission it says so instead of opening '
      'the form', (tester) async {
    await _open(
      tester,
      prefill: _prefill,
      denied: {PermissionAction.create},
      settle: false,
    );

    expect(find.text('Create Request'), findsNothing);
    expect(
      find.text('You do not have permission to request an early payout.'),
      findsOneWidget,
    );

    // The global toast manager outlives the test unless it is let to expire.
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  });
}
