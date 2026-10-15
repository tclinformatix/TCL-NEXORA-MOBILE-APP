import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/leaveManagement/employee_leave_management_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/providers/leaveManagementProviders/employee_leave_management_details_provider.dart';
import 'package:nexora/providers/permissions_provider.dart';
import 'package:nexora/repositories/leaveManagementRepositories/employee_leave_management_repository.dart';
import 'package:nexora/repositories/permissions_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';

Map<String, dynamic> _signatory({
  required int approvalId,
  String status = 'Pending',
  bool canApprove = true,
  bool canReject = true,
  bool canOverrideApprove = true,
  bool canOverrideReject = true,
}) => {
  'approval_id': approvalId,
  'employee_id': 'TCL99999',
  'employee_name': 'TCL Informatix Ltd Admin',
  'designation': 'Accounts & Store Officer',
  'status': status,
  'comments': null,
  'action_date': null,
  'can_approve': canApprove,
  'can_reject': canReject,
  'can_override_approve': canOverrideApprove,
  'can_override_reject': canOverrideReject,
};

EmployeeLeaveRequestDetailModel _request() =>
    EmployeeLeaveRequestDetailModel.fromJson({
      'id': 2251,
      'status': 'Pending',
      'approvals': [
        {
          'layer_type': 'Signatory',
          'layer_number': 1,
          'layer_name': 'Signatory Layer 1',
          'all_signatories': [_signatory(approvalId: 10723)],
          'layer_status': 'Pending',
        },
      ],
    });

class _FakeRepository extends Fake
    implements EmployeeLeaveManagementRepository {
  final List<String> decisions = [];
  Object? error;
  String? message;

  @override
  Future<EmployeeLeaveRequestDetailModel> fetchDetail(
    int leaveRequestId,
  ) async => _request();

  @override
  Future<String?> decideApproval({
    required int approvalId,
    required EmployeeLeaveApprovalAction action,
    required String comments,
  }) async {
    if (error != null) throw error!;
    decisions.add('${action.name}:$approvalId:$comments');
    return message;
  }
}

class _FakePermissionsRepository implements PermissionsRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePermissionsProvider extends PermissionsProvider {
  final Set<String> denied;

  _FakePermissionsProvider({this.denied = const {}})
    : super(repository: _FakePermissionsRepository());

  @override
  String? get loadedUserId => 'tester';

  @override
  Future<List<PermissionResult>> bulkCheckPermissions({
    required List<PermissionCheckRequest> requests,
    required String userId,
    String? companyId,
    bool forceRefresh = false,
  }) async => [
    for (final request in requests)
      PermissionResult(
        feature: request.feature,
        action: request.action,
        allowed: !denied.contains(request.action),
        details: PermissionResultDetails(source: 'test'),
      ),
  ];
}

void main() {
  late _FakeRepository repository;
  late EmployeeLeaveManagementDetailsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = EmployeeLeaveManagementDetailsProvider(repository: repository);
  });

  /// Loads the request and checks permissions with [denied] actions withheld.
  Future<void> load(
    WidgetTester tester, {
    Set<String> denied = const {},
  }) async {
    late BuildContext context;
    await tester.pumpWidget(
      ChangeNotifierProvider<PermissionsProvider>.value(
        value: _FakePermissionsProvider(denied: denied),
        child: ToastificationWrapper(
          child: MaterialApp(
            home: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    await provider.checkPermissions(context: context);
    await provider.fetchDetails(2251);
  }

  // The toast manager is global, so a toast still on screen when a test ends
  // would be displaced - with a dismiss animation to run - by the next test's.
  // `pump(duration)` elapses before it builds a frame, so three steps: show the
  // toast, let it expire, let it finish animating out.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
  }

  group('approvals', () {
    testWidgets(
      'keep every flag the server set when every permission is held',
      (tester) async {
        await load(tester);

        final entry = provider.approvals[1]!.single;
        expect(entry.pk, 10723);
        expect(entry.canApprove, isTrue);
        expect(entry.canReject, isTrue);
        expect(entry.canOverrideApprove, isTrue);
        expect(entry.canOverrideReject, isTrue);
      },
    );

    testWidgets(
      'drop an override the employee lacks the permission for, and only that',
      (tester) async {
        await load(tester, denied: {'override'});

        final entry = provider.approvals[1]!.single;
        expect(entry.canApprove, isTrue);
        expect(entry.canReject, isTrue);
        expect(entry.canOverrideApprove, isFalse);
        expect(entry.canOverrideReject, isFalse);
      },
    );

    testWidgets('drop approve without the approve permission, keep reject', (
      tester,
    ) async {
      await load(tester, denied: {'approve'});

      final entry = provider.approvals[1]!.single;
      expect(entry.canApprove, isFalse);
      expect(entry.canReject, isTrue);
    });

    testWidgets('drop reject without the reject permission, keep approve', (
      tester,
    ) async {
      await load(tester, denied: {'reject'});

      final entry = provider.approvals[1]!.single;
      expect(entry.canApprove, isTrue);
      expect(entry.canReject, isFalse);
    });

    testWidgets('offer nothing until permissions have been checked', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      await provider.fetchDetails(2251);

      final entry = provider.approvals[1]!.single;
      expect(entry.canApprove, isFalse);
      expect(entry.canReject, isFalse);
      expect(entry.canOverrideApprove, isFalse);
      expect(entry.canOverrideReject, isFalse);
    });

    test('are empty before the request has loaded', () {
      expect(provider.approvals, isEmpty);
    });
  });

  group('deciding', () {
    testWidgets('goes out keyed by the approval, not the leave request', (
      tester,
    ) async {
      await load(tester);
      final entry = provider.approvals[1]!.single;

      final decisions = provider.approvalDecisions;
      expect(await decisions.approve(entry, 'fine'), isTrue);
      expect(await decisions.reject(entry, 'no'), isTrue);
      expect(await decisions.overrideApprove(entry, 'go'), isTrue);
      expect(await decisions.overrideReject(entry, 'stop'), isTrue);
      await settleToasts(tester);

      expect(repository.decisions, [
        'approve:10723:fine',
        'reject:10723:no',
        'overrideApprove:10723:go',
        'overrideReject:10723:stop',
      ]);
    });

    testWidgets('reports false when the server refuses', (tester) async {
      await load(tester);
      repository.error = ApiException(message: 'You are not authorized');

      final ok = await provider.decideApproval(
        provider.approvals[1]!.single,
        EmployeeLeaveApprovalAction.approve,
        '',
      );
      await settleToasts(tester);

      expect(ok, isFalse);
      expect(repository.decisions, isEmpty);
    });

    testWidgets('reports false rather than throwing when the network drops', (
      tester,
    ) async {
      await load(tester);
      repository.error = StateError('socket closed');

      final ok = await provider.decideApproval(
        provider.approvals[1]!.single,
        EmployeeLeaveApprovalAction.reject,
        'x',
      );
      await settleToasts(tester);

      expect(ok, isFalse);
    });
  });
}
