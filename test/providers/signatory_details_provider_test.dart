import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/signatory_details_model.dart';
import 'package:nexora/providers/signatory_details_provider.dart';
import 'package:nexora/repositories/erpSignatoryRepositories/erp_signatory_approvals_repository.dart';
import 'package:nexora/services/api_service.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:toastification/toastification.dart';

class _OverrideCall {
  final String taskTypeId;
  final String taskObjectId;
  final String comments;
  final BackendSource? backend;
  final String? taskType;

  _OverrideCall(
    this.taskTypeId,
    this.taskObjectId,
    this.comments,
    this.backend,
    this.taskType,
  );
}

class _FakeRepository implements ErpSignatoryApprovalsRepository {
  final List<String> decisions = [];
  final List<BackendSource?> decisionBackends = [];
  final List<String?> contentTypeLookups = [];
  final List<_OverrideCall> approveOverrides = [];
  final List<_OverrideCall> rejectOverrides = [];
  Object? error;

  @override
  BackendSource get backend => BackendSource.erp;

  @override
  Future<void> approve(
    String approvalPk,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    if (error != null) throw error!;
    decisions.add('approve:$approvalPk:$comments');
    decisionBackends.add(backendOverride);
  }

  @override
  Future<void> reject(
    String approvalPk,
    String comments, {
    BackendSource? backendOverride,
  }) async {
    if (error != null) throw error!;
    decisions.add('reject:$approvalPk:$comments');
    decisionBackends.add(backendOverride);
  }

  @override
  Future<List<SignatoryApprovalTaskContentType>> getTaskContentTypes({
    String? modelName,
  }) async {
    contentTypeLookups.add(modelName);
    return [SignatoryApprovalTaskContentType(id: '36', modelName: modelName!)];
  }

  @override
  Future<void> overrideApprove(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
    String? taskType,
  }) async {
    if (error != null) throw error!;
    approveOverrides.add(
      _OverrideCall(
        taskTypeId,
        taskObjectId,
        comments,
        backendOverride,
        taskType,
      ),
    );
  }

  @override
  Future<void> overrideReject(
    String taskTypeId,
    String taskObjectId,
    String comments, {
    BackendSource? backendOverride,
    String? taskType,
  }) async {
    if (error != null) throw error!;
    rejectOverrides.add(
      _OverrideCall(
        taskTypeId,
        taskObjectId,
        comments,
        backendOverride,
        taskType,
      ),
    );
  }
}

SignatoryDetailModel _entry(int pk) => SignatoryDetailModel.fromJson({
  'pk': pk,
  'layer_final_status': 'Pending',
  'sequence_no': 1,
  'status': 'Pending',
  'role': 'Signatory',
  'can_approve': true,
  'can_reject': true,
  'can_override_approve': true,
  'can_override_reject': true,
  'sequence_approver_informtion': {
    'id': 'TCL1',
    'full_name': 'Approver',
    'comments': '',
    'layer_status': 'Pending',
  },
  'action_by_information': const <String, dynamic>{},
  'extra_informations': const <String, dynamic>{},
});

HrmSignatoryDetails _hrmDetails({int? taskContentTypeId = 355}) =>
    HrmSignatoryDetails(
      overallStatus: 'Pending',
      taskType: 'salary_advance',
      taskContentTypeId: taskContentTypeId,
      taskObjectId: '105',
      layers: const {},
    );

void main() {
  late _FakeRepository repository;
  late SignatoryDetailsProvider provider;

  setUp(() {
    repository = _FakeRepository();
    provider = SignatoryDetailsProvider(repository: repository);
  });

  // Every decision toasts its outcome, which needs a mounted ToastificationWrapper.
  Future<void> pumpToastHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const ToastificationWrapper(child: MaterialApp(home: SizedBox())),
    );
  }

  // The toast manager is global, so a toast still on screen when a test ends
  // would be displaced - with a dismiss animation to run - by the next test's.
  // `pump(duration)` elapses before it builds a frame, so three steps: show the
  // toast, let it expire, let it finish animating out.
  Future<T> settleToasts<T>(WidgetTester tester, Future<T> action) async {
    final result = await action;
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    return result;
  }

  group('ERP records', () {
    testWidgets('approve and reject pass the entry\'s pk on the ERP host', (
      tester,
    ) async {
      await pumpToastHost(tester);
      final decisions = SignatoryDecisions.erp(
        provider,
        taskType: SignatoryTaskType.requisition,
        taskObjectId: 'req-9',
      );

      expect(
        await settleToasts(tester, decisions.approve(_entry(11), 'ok')),
        isTrue,
      );
      expect(
        await settleToasts(tester, decisions.reject(_entry(12), 'no')),
        isTrue,
      );

      expect(repository.decisions, ['approve:11:ok', 'reject:12:no']);
      expect(repository.decisionBackends, [null, null]);
    });

    testWidgets(
      'an override asks ERP for the content type once, by model name',
      (tester) async {
        await pumpToastHost(tester);
        final decisions = SignatoryDecisions.erp(
          provider,
          taskType: SignatoryTaskType.requisition,
          taskObjectId: 'req-9',
        );

        await settleToasts(tester, decisions.overrideApprove(_entry(1), 'a'));
        await settleToasts(tester, decisions.overrideReject(_entry(1), 'b'));

        expect(repository.contentTypeLookups, ['requisition']);
        final approve = repository.approveOverrides.single;
        expect(approve.taskTypeId, '36');
        expect(approve.taskObjectId, 'req-9');
        expect(approve.backend, isNull);
        expect(repository.rejectOverrides.single.taskTypeId, '36');
      },
    );
  });

  group('HRM records', () {
    testWidgets('approve and reject go through the HRM bridge', (tester) async {
      await pumpToastHost(tester);
      final decisions = SignatoryDecisions.hrm(
        provider,
        details: _hrmDetails(),
      );

      await settleToasts(tester, decisions.approve(_entry(21), 'ok'));
      await settleToasts(tester, decisions.reject(_entry(22), 'no'));

      expect(repository.decisions, ['approve:21:ok', 'reject:22:no']);
      expect(repository.decisionBackends, [
        BackendSource.hrm,
        BackendSource.hrm,
      ]);
    });

    testWidgets(
      'an override uses the ids HRM sent and never asks ERP for a content type',
      (tester) async {
        await pumpToastHost(tester);
        final decisions = SignatoryDecisions.hrm(
          provider,
          details: _hrmDetails(),
        );

        expect(
          await settleToasts(
            tester,
            decisions.overrideApprove(_entry(1), 'go'),
          ),
          isTrue,
        );
        await settleToasts(tester, decisions.overrideReject(_entry(1), 'stop'));

        expect(repository.contentTypeLookups, isEmpty);
        final approve = repository.approveOverrides.single;
        expect(approve.taskTypeId, '355');
        expect(approve.taskObjectId, '105');
        expect(approve.taskType, 'salary_advance');
        expect(approve.backend, BackendSource.hrm);
        expect(repository.rejectOverrides.single.taskType, 'salary_advance');
      },
    );

    testWidgets(
      'an override without a content-type id is refused here, not sent to fail there',
      (tester) async {
        await pumpToastHost(tester);
        final decisions = SignatoryDecisions.hrm(
          provider,
          details: _hrmDetails(taskContentTypeId: null),
        );

        final ok = await settleToasts(
          tester,
          decisions.overrideApprove(_entry(1), 'go'),
        );

        expect(ok, isFalse);
        expect(repository.approveOverrides, isEmpty);
        expect(repository.contentTypeLookups, isEmpty);
      },
    );
  });

  group('failures', () {
    testWidgets('a refused decision reports false', (tester) async {
      await pumpToastHost(tester);
      repository.error = ApiException(message: 'Not your turn');

      final ok = await settleToasts(
        tester,
        provider.signatoryApprove('1', 'x', backend: BackendSource.hrm),
      );

      expect(ok, isFalse);
    });

    testWidgets('a dropped connection reports false rather than throwing', (
      tester,
    ) async {
      await pumpToastHost(tester);
      repository.error = StateError('socket closed');

      final ok = await settleToasts(tester, provider.signatoryReject('1', 'x'));

      expect(ok, isFalse);
    });
  });
}
