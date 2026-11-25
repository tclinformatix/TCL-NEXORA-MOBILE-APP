import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nexora/models/feature_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/permissions_repository.dart';

final payrollChecks = [
  PermissionCheckRequest('payroll-run', 'view'),
  PermissionCheckRequest('payroll-run', 'create'),
];

/// A server that allows everything not named in [denied], counting the calls.
class FakeGrants implements PermissionsRepository {
  final Set<String> denied = {};

  /// Feature groups the menu no longer shows.
  final Set<String> hidden = {};

  int featureLoads = 0;
  int bulkCalls = 0;
  int singleCalls = 0;
  Object? error;

  /// When set, single checks wait for it.
  Completer<void>? gate;

  void reset() => featureLoads = bulkCalls = singleCalls = 0;

  PermissionResult _result(PermissionCheckRequest request) => PermissionResult(
    feature: request.feature,
    action: request.action,
    allowed: !denied.contains('${request.feature}:${request.action}'),
    details: PermissionResultDetails(source: 'test'),
  );

  @override
  Future<List<PrimaryFeatureModel>> fetchAllFeaturePermissions({
    String? userId,
  }) async {
    featureLoads++;
    if (error != null) throw error!;
    return [
      PrimaryFeatureModel(
        key: 'payroll',
        priority: 1,
        icon: Icons.payments,
        id: 1,
        label: 'Payroll',
        hasPermission: !hidden.contains('payroll'),
        children: const [],
      ),
    ];
  }

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
  }) async {
    bulkCalls++;
    if (error != null) throw error!;
    return [for (final request in requests) _result(request)];
  }

  @override
  Future<PermissionResult> checkPermission({
    required PermissionCheckRequest request,
    required String userId,
    String? companyId,
  }) async {
    singleCalls++;
    final answer = _result(request);
    await gate?.future;
    gate = null;
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The real provider, with no wait before a refresh.
class LivePermissions extends PermissionsProvider {
  LivePermissions(FakeGrants repo, {super.clock})
    : super(repository: repo, refreshDelay: Duration.zero);

  /// What a screen opening does.
  Future<void> open() =>
      ensureLoaded(isSuperUser: false, userId: 'TCL001', force: true);
}

/// Lets a scheduled refresh run to its end.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));
